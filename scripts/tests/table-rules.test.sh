#!/usr/bin/env bash
# Pruebas de skills/b6-pr-review: table-rules.sh con las muestras de fixtures/tabla, y el paso de
# pr-context.sh y verdict.sh con un repo de juguete y un doble de gh.
#
# Uso: bash scripts/tests/table-rules.test.sh
set -uo pipefail

R="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
T="$R/skills/b6-pr-review/scripts/table-rules.sh"
C="$R/skills/b6-pr-review/scripts/pr-context.sh"
V="$R/skills/b6-pr-review/scripts/verdict.sh"
F="$R/scripts/tests/fixtures/tabla"
TMP="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$TMP"' EXIT

export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
export GIT_AUTHOR_NAME=prueba GIT_AUTHOR_EMAIL=prueba@example.invalid
export GIT_COMMITTER_NAME=prueba GIT_COMMITTER_EMAIL=prueba@example.invalid

ok=0; fails=0
check() { if [ "$2" = 0 ]; then echo "ok   - $1"; ok=$((ok + 1)); else echo "FAIL - $1"; echo "       rc=${rc:-} out=${out:-}"; fails=$((fails + 1)); fi; }
correr() { out="$("$@" 2>&1)"; rc=$?; ult="$(printf '%s\n' "$out" | tail -n 1)"; }
tiene() { printf '%s\n' "$out" | grep -qE -- "$1"; }

# regla y archivo del ejemplo negativo
while read -r regla archivo; do
  correr bash "$T" "$F/$regla/mal"
  check "$regla: el negativo se rechaza con regla y archivo" "$([ "$rc" = 1 ] && tiene "^TABLE_RULE=$regla file=$archivo line=[0-9]+$" && [ "$(printf '%s\n' "$out" | grep -c '^TABLE_RULE=')" = 1 ] && [ "$ult" = 'TABLE_RULES=fail findings=1' ]; echo $?)"
  correr bash "$T" "$F/$regla/bien"
  check "$regla: el positivo se acepta" "$([ "$rc" = 0 ] && [ "$out" = 'TABLE_RULES=pass findings=0' ]; echo $?)"
done <<'CASOS'
tabla-orden-en-navegador src/routes/operaciones/\+page.svelte
tabla-suma-en-javascript src/routes/operaciones/\+page.svelte
tabla-descarga-sin-autorizacion src/routes/operaciones/data.remote.ts
tabla-client-sin-evidencia src/routes/tipos/\+page.svelte
CASOS

m="$TMP/otra"; mkdir -p "$m/src/routes/menu"
echo '<script>const total = rows.reduce((t, f) => t + f.monto, 0); rows.sort();</script>' >"$m/src/routes/menu/+page.svelte"
correr bash "$T" "$m"
check "una pantalla sin el paquete no se revisa" "$([ "$rc" = 0 ]; echo $?)"

correr bash "$T" "$F/tabla-suma-en-javascript/mal" src/routes/operaciones/columnas.ts
check "solo se miran los archivos pedidos" "$([ "$rc" = 0 ]; echo $?)"

a="$TMP/armado/src/routes/operaciones"; mkdir -p "$a"
cat >"$a/+page.svelte" <<'PAGE'
<script lang="ts">
	import { DataTable } from '@bnexchile/data-table';
	const bajar = (filas) => new Blob([filas.join('\n')], { type: 'text/csv' });
	const suma = (lista) => { let t = 0; for (const f of lista.rows) t += f.monto; return t; };
</script>
PAGE
correr bash "$T" "$TMP/armado"
check "CSV armado en el navegador y suma con +=" "$(tiene 'tabla-descarga-sin-autorizacion .*line=3$' && tiene 'tabla-suma-en-javascript .*line=4$'; echo $?)"

cat >"$a/+page.svelte" <<'PAGE'
<script lang="ts">
	import { DataTable } from '@bnexchile/data-table';
</script>
PAGE
cat >"$a/consulta.ts" <<'CODE'
import type { Sort } from '@bnexchile/data-table';
export const pagina = async (orden) => (await coleccion.find(donde(datos.org)).sort(orden).toArray()).map(aFila);
CODE
cat >"$a/+server.ts" <<'CODE'
import { exportSchema } from '@bnexchile/data-table/server';
const esquema = exportSchema(config);
export async function POST({ locals }) {
	const persona = requirePermission(locals, 'exportar:operaciones');
	return fuente.exportar({ org: persona.organizacionId }, await esquema.parseAsync({}));
}
CODE
correr bash "$T" "$TMP/armado"
check "cursor de MongoDB y esquema declarado fuera del handler se aceptan" "$([ "$rc" = 0 ]; echo $?)"

# La ruta de exportación tal como la enseña la skill, y la misma sin el guard.
e="$TMP/ruta/src/routes/operaciones/exportar"; mkdir -p "$e"
awk '/^## exportar\/\+server\.ts/{s=1} s&&/^```ts$/{p=1;next} p&&/^```$/{exit} p' \
  "$R/skills/bt1-data-table/references/exportacion.md" >"$e/+server.ts"
correr bash "$T" "$TMP/ruta"
check "exportar/+server.ts de la plantilla se acepta" "$([ "$rc" = 0 ] && grep -q "requirePermission('exportar:" "$e/+server.ts"; echo $?)"
grep -v 'requirePermission(' "$e/+server.ts" >"$TMP/sin-guard" && cp "$TMP/sin-guard" "$e/+server.ts"
correr bash "$T" "$TMP/ruta"
check "la plantilla sin guard se rechaza" "$([ "$rc" = 1 ] && tiene '^TABLE_RULE=tabla-descarga-sin-autorizacion file=src/routes/operaciones/exportar/\+server.ts line=[0-9]+$'; echo $?)"
printf "%s\n" "import { x } from '@bnexchile/data-table/server';" "export const POST = async ({ locals }) => {" \
  "	const { org } = quien(locals);" "	return consulta.generar({ org });" "};" >"$e/+server.ts"
correr bash "$T" "$TMP/ruta"
check "en la carpeta exportar la sesión sola no basta" "$([ "$rc" = 1 ] && tiene 'tabla-descarga-sin-autorizacion .*line=2$'; echo $?)"

# Nombres genéricos: cuentan como filas solo si las reciben.
for caso in 'const items = await get_operaciones(); items.filter(Boolean);' 'let datos = []; datos = resultado.rows; datos.sort();' \
  'const v = (resultado.rows ?? []).slice().sort();'; do
  printf "<script lang=\"ts\">\n\timport { DataTable } from '@bnexchile/data-table';\n\t%s\n</script>\n" "$caso" >"$a/+page.svelte"
  correr bash "$T" "$TMP/armado" src/routes/operaciones/+page.svelte
  check "orden en navegador: $caso" "$([ "$rc" = 1 ] && tiene 'tabla-orden-en-navegador .*line=3$'; echo $?)"
done

# --- veredicto: TABLE_RULES=fail impide aprobar ---
printf '# r\nTABLE_RULES=fail findings=1\n' >"$TMP/reporte.md"
correr bash "$V" stamp "$TMP/reporte.md"
check "verdict: TABLE_RULES=fail sin líneas BLOCKER pide cambios" "$(tiene 'verdict=request-changes blockers=1'; echo $?)"
correr bash "$V" check "$TMP/reporte.md"
check "verdict: check coincide con stamp" "$([ "$rc" = 0 ]; echo $?)"

# --- revisión de un PR: evidencia de navegador y reglas sobre el commit del PR ---
r="$TMP/repo"; git init -q -b main "$r"
mkdir -p "$TMP/bin"
cat >"$TMP/bin/gh" <<'GH'
#!/usr/bin/env bash
case "$*" in
  *headRefOid*) jq -n --arg o "$PR_OID" --arg b "$PR_BODY" '{headRefOid: $o, body: $b, headRefName: "feat/x", additions: 1, deletions: 0, changedFiles: 1}' ;;
  *--name-only*) echo "${PR_FILE:-src/routes/operaciones/+page.svelte}" ;;
  *) : ;;
esac
GH
chmod +x "$TMP/bin/gh"

publicar() { # publicar <mal|bien>
  rm -rf "$r/src"; cp -R "$F/tabla-suma-en-javascript/$1/src" "$r/src"
  git -C "$r" add -A && git -C "$r" commit -q -m "$1"
  PR_OID="$(git -C "$r" rev-parse HEAD)"; export PR_OID
}
revisar() { # revisar <línea BROWSER_CHECK sin sha>
  export PR_BODY="$1 sha=${PR_OID:0:7} secs=1 log=-"
  correr env PATH="$TMP/bin:$PATH" bash -c "cd '$r' && bash '$C' 7"
}

publicar bien
revisar 'BROWSER_CHECK=pass specs=2'
check "pantalla con pass y specs>0 acredita" "$(tiene 'BROWSER_OK=true' && tiene '^TABLE_RULES=pass' && tiene '^\(ninguno\)$'; echo $?)"
revisar 'BROWSER_CHECK=pass specs=0'
check "specs=0 no acredita" "$(tiene 'BROWSER_OK=false' && tiene '^- \*\*BLOCKER\*\*: #7 .*specs mayor que 0'; echo $?)"
revisar 'BROWSER_CHECK=fail specs=2'
check "BROWSER_CHECK=fail no acredita" "$(tiene 'BROWSER_OK=false' && tiene '^- \*\*BLOCKER\*\*: #7 '; echo $?)"

for caso in true:src/routes/ops/consulta.server.ts true:apps/uno/src/routes/ops/columnas.ts \
  'true:src/routes/ops/exportar/+server.ts' 'false:src/routes/api/export/+server.ts' false:src/lib/util.ts; do
  export PR_FILE="${caso#*:}"
  revisar 'BROWSER_CHECK=pass specs=1'
  check "TOCA_UI=${caso%%:*} con $PR_FILE" "$(tiene "^TOCA_UI=${caso%%:*} "; echo $?)"
done
unset PR_FILE

publicar mal
echo '<p>checkout local distinto</p>' >"$r/src/routes/operaciones/+page.svelte"
revisar 'BROWSER_CHECK=pass specs=1'
check "la revisión del PR nombra regla y archivo del último commit" "$(tiene '^- \*\*BLOCKER\*\*: src/routes/operaciones/\+page.svelte:[0-9]+ regla tabla-suma-en-javascript' && tiene '^TABLE_RULES=fail'; echo $?)"

echo ""
echo "table-rules.test: ok=$ok fails=$fails"
[ "$fails" = 0 ]
