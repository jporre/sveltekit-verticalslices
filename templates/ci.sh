#!/usr/bin/env bash
# CI del repo: un solo script. Se detiene en la primera compuerta que falla.
# La lista de compuertas vive solo aquí; hooks y skills llaman a este script y no copian sus pasos.
#
#   ./ci.sh            nivel «cambio»: una vez sobre el commit final de la rama, antes del push o del PR
#   ./ci.sh completo   antes de un bump de versión, un despliegue a producción o un release
#
# cambio    tipos del repo; formato y lint de los archivos cambiados; tests afectados por el cambio
# completo  tipos, formato y lint del repo, todos los tests y el build
#
# «Archivos cambiados» = diferencia contra la base: commits de la rama, cambios sin commit y archivos nuevos.
# La base es origin/main. Otra base: CI_BASE=<rama o commit> ./ci.sh  (un lote usa el commit previo al lote).
# Si la base no existe en el clon, «cambio» revisa el repo completo.
#
# «Tests afectados» = los que importan un archivo cambiado (vitest related) más todos los tests de la
# carpeta de cada archivo cambiado y de sus subcarpetas directas. Lo segundo cubre lo que un import no une:
# un +page.svelte, un .sql o un archivo que el test lee del disco.
# Un cambio en dependencias o en la configuración de TypeScript, Vite o SvelteKit corre todos los tests.
#
# Requiere en package.json: check (o check:machine), lint, "test:unit": "vitest", build.
set -euo pipefail
cd "$(dirname "$0")"

PM=pnpm
case "$PM" in
  npm) RUN='npm run' SEP='--' EXEC='npx --no-install' ;;
  bun) RUN='bun run' SEP='' EXEC='bunx' ;;
  *) RUN="$PM run" SEP='' EXEC="$PM exec" ;;
esac

NIVEL="${1:-cambio}"
case "$NIVEL" in
  cambio | completo) ;;
  *) echo "ci.sh: nivel desconocido «${NIVEL}». Uso: ./ci.sh [cambio|completo]" >&2; exit 2 ;;
esac

paso() { printf '\n== %s ==\n' "$1"; }
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

# Deja en $TMP/<nombre> los archivos de $TMP/<lista> que calzan con la expresión, separados por NUL.
filtrar() {
  grep -zE "$2" "$TMP/$3" >"$TMP/$1" || true
  [ -s "$TMP/$1" ]
}

# Las listas van separadas por NUL: una ruta puede llevar espacios o paréntesis, como src/routes/(app)/.
TODO=si
if [ "$NIVEL" = cambio ]; then
  if BASE=$(git merge-base HEAD "${CI_BASE:-origin/main}" 2>/dev/null); then
    TODO=no
    git ls-files -z --others --exclude-standard >"$TMP/nuevos"
    { git diff --name-only -z --diff-filter=d "$BASE"; cat "$TMP/nuevos"; } >"$TMP/cambiados"
    { git diff --name-only -z --no-renames "$BASE"; cat "$TMP/nuevos"; } >"$TMP/tocados"
  else
    echo "ci.sh: no existe la base ${CI_BASE:-origin/main}; se revisa el repo completo" >&2
  fi
fi

paso 'Tipos'
if grep -q '"check:machine"' package.json; then $RUN check:machine; else $RUN check; fi

if [ "$TODO" = si ] || filtrar config '^(eslint\.config\.[jt]s|prettier\.config\.[jt]s|\.prettierrc.*|\.prettierignore|\.gitignore|package\.json|pnpm-lock\.yaml|package-lock\.json|yarn\.lock|bun\.lockb?|tsconfig\.json)$' tocados; then
  paso 'Formato y lint (repo completo)'
  $RUN lint
elif [ -s "$TMP/cambiados" ]; then
  paso 'Formato y lint (archivos cambiados)'
  xargs -0 $EXEC prettier --check --ignore-unknown <"$TMP/cambiados"
  if filtrar codigo '\.(js|mjs|cjs|ts|svelte)$' cambiados; then xargs -0 $EXEC eslint --no-warn-ignored <"$TMP/codigo"; fi
fi

if [ "$TODO" = si ] || filtrar entorno '^(package\.json|pnpm-lock\.yaml|package-lock\.json|yarn\.lock|bun\.lockb?|tsconfig\.json|vite\.config\.[jt]s|svelte\.config\.js)$' tocados; then
  paso 'Tests (todos)'
  $RUN test:unit $SEP --run
elif [ -s "$TMP/tocados" ]; then
  paso 'Tests (afectados por el cambio)'
  cp "$TMP/cambiados" "$TMP/relacionados"
  while IFS= read -r -d '' f; do
    d=$(dirname "$f")
    if [ "$d" != . ] && [ -d "$d" ]; then find "$d" -maxdepth 2 -name '*.test.[jt]s' -print0; fi
  done <"$TMP/tocados" >>"$TMP/relacionados"
  if [ -s "$TMP/relacionados" ]; then sort -zu "$TMP/relacionados" | xargs -0 $RUN test:unit $SEP related --run; fi
else
  paso 'Tests (sin cambios contra la base: no corre ninguno)'
fi

if [ "$NIVEL" = completo ]; then
  paso 'Build'
  $RUN build
fi

printf '\nCI OK (%s)\n' "$NIVEL"
