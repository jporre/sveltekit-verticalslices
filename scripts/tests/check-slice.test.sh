#!/usr/bin/env bash
# Pruebas de skills/b2-build-feature/scripts/check-slice.sh con un repo de juguete.
#
# Uso: bash scripts/tests/check-slice.test.sh
set -uo pipefail

C="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/skills/b2-build-feature/scripts/check-slice.sh"
TMP="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$TMP"' EXIT

unset CLAUDE_PLUGIN_ROOT PLUGIN_ROOT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
export GIT_AUTHOR_NAME=prueba GIT_AUTHOR_EMAIL=prueba@example.invalid
export GIT_COMMITTER_NAME=prueba GIT_COMMITTER_EMAIL=prueba@example.invalid

ok=0; fails=0
check() { if [ "$2" = 0 ]; then echo "ok   - $1"; ok=$((ok + 1)); else echo "FAIL - $1"; printf '%s\n' "$out" | sed 's/^/       /'; fails=$((fails + 1)); fi; }
correr() { out="$(cd "$r" && bash "$C" main 2>&1)"; rc=$?; ult="$(printf '%s\n' "$out" | tail -n 1)"; }
tiene() { printf '%s\n' "$out" | grep -qE -- "$1"; }
limpio() { git -C "$r" reset -q --hard && git -C "$r" clean -qfd; }

r="$TMP/repo"
git init -q -b main "$r"
mkdir -p "$r/src/routes/viejo" "$r/src/lib/components"
cat >"$r/src/routes/viejo/+page.svelte" <<'SV'
<script lang="ts">
  import { page } from '$app/stores'
  export let titulo
</script>
{#if true}{@const x = 1}{x}{/if}
<button on:click={() => 1}>{titulo}</button>
SV
git -C "$r" add -A && git -C "$r" commit -q -m base
git -C "$r" checkout -q -b feat/x

correr
check "sin cambios: ok" "$([ "$rc" = 0 ] && [ "$ult" = 'SLICE_CHECK ok' ]; echo $?)"

mkdir -p "$r/src/routes/pedidos"
cat >"$r/src/routes/pedidos/data.remote.ts" <<'TS'
import { query } from '$app/server'
import { requireUser } from '#lib/server/auth.ts'
export const get_pedidos = query(async () => {
  requireUser()
  return []
})
TS
cat >"$r/src/routes/pedidos/+page.svelte" <<'SV'
<script lang="ts">
  import Region from '#lib/components/Region.svelte'
  import { get_pedidos } from './data.remote.ts'
  let abierto = $state(false)
</script>
<Region nombre="pedidos">
  {const pedidos = $derived(await get_pedidos())}
  <button onclick={() => (abierto = !abierto)} class={['base', abierto && 'activo']}>{pedidos.length}</button>
</Region>
SV
correr
check "pantalla vigente de dos archivos: ok y sin avisos" "$([ "$rc" = 0 ] && [ "$ult" = 'SLICE_CHECK ok' ] && ! tiene 'WARNING|VIOLATION'; echo $?)"

echo '<p>texto</p>' >>"$r/src/routes/viejo/+page.svelte"
correr
check "editar un archivo antiguo sin sumar sintaxis vieja: ok" "$([ "$rc" = 0 ] && ! tiene 'VIOLATION'; echo $?)"
limpio

mkdir -p "$r/src/routes/pedidos"
cat >"$r/src/routes/pedidos/+page.server.ts" <<'TS'
export const load = async () => ({})
export const actions = { default: async () => {} }
TS
correr
check "+page.server.ts con load y actions: violaciones" "$([ "$rc" = 1 ] && tiene 'VIOLATION: \+page.server.ts NUEVO' && tiene 'VIOLATION: load\(\) o form actions.*2 línea' && tiene '^SLICE_CHECK violations=2$'; echo $?)"
limpio

mkdir -p "$r/src/routes/malo"
cat >"$r/src/routes/malo/+page.svelte" <<'SV'
<script lang="ts">
  import { enhance } from '$app/forms'
  import { page } from '$app/stores'
  import { env } from '$env/dynamic/private'
  import { Button } from '$lib/components/ui/button'
  import { createEventDispatcher, onMount } from 'svelte'
  export let titulo
  $: doble = titulo + titulo
  onMount(async () => {})
</script>
<form method="POST" use:enhance>
  {#if true}{@const x = 1}{x}{/if}
  <slot />
  <button on:click={() => 1} class:activo={true}>ok</button>
  <svelte:component this={Button} />
  {#await Promise.resolve(1)}…{/await}
</form>
SV
correr
check "sintaxis vieja en un .svelte nuevo: cada regla se reporta" "$([ "$rc" = 1 ] \
  && tiene 'VIOLATION: \$app/forms.*3 línea' && tiene 'VIOLATION: use:enhance' && tiene 'VIOLATION: on:evento' \
  && tiene 'VIOLATION: export let' && tiene 'VIOLATION: \$: ' && tiene 'VIOLATION: <slot>' && tiene 'VIOLATION: \{@const\}' \
  && tiene 'VIOLATION: createEventDispatcher.*2 línea' && tiene 'WARNING:   \$lib/' && tiene 'WARNING:   \{#await\}' \
  && tiene 'WARNING:   \$effect/onMount'; echo $?)"
limpio

mkdir -p "$r/src/routes/suelta"
cat >"$r/src/routes/suelta/+page.svelte" <<'SV'
<script lang="ts">
  import { get_pedidos } from '../pedidos/data.remote.ts'
  const pedidos = $derived(await get_pedidos())
</script>
{pedidos.length}
SV
correr
check "await de datos sin región: aviso, no violación" "$([ "$rc" = 0 ] && tiene 'WARNING:   lee datos con await sin <Region>'; echo $?)"
limpio

mkdir -p "$r/src/routes/opciones"
echo 'export const prerender = true' >"$r/src/routes/opciones/+page.ts"
correr
check "+page.ts solo con opciones de página: ok" "$([ "$rc" = 0 ] && ! tiene 'VIOLATION'; echo $?)"
echo 'export const load = () => ({})' >>"$r/src/routes/opciones/+page.ts"
correr
check "+page.ts con load: violación" "$([ "$rc" = 1 ] && tiene 'VIOLATION: load\(\)'; echo $?)"
limpio

mkdir -p "$r/src/lib/server" "$r/src/lib/features/x" "$r/src/routes/pedidos"
echo 'export const a = 1' >"$r/src/lib/server/x.remote.ts"
echo 'export const a = 1' >"$r/src/lib/features/x/a.ts"
echo 'export const a = 1' >"$r/src/routes/pedidos/util.js"
correr
check "reglas de estructura anteriores siguen vigentes" "$([ "$rc" = 1 ] && tiene 'remote.ts NUEVO bajo src/lib/' && tiene 'src/lib/features' && tiene 'archivo .js NUEVO'; echo $?)"
limpio

mkdir -p "$r/src/routes/pedidos"
printf 'export const get_x = async () => [3, 1].filter(Boolean).sort()\n' >"$r/src/routes/pedidos/data.remote.ts"
correr
check "filtrar y ordenar en un remote: aviso SQL-first" "$([ "$rc" = 0 ] && tiene 'WARNING:   \.filter/\.reduce/\.sort'; echo $?)"

limpio
mkdir -p "$r/apps/uno/src/routes/pedidos"
echo 'export const load = () => ({})' >"$r/apps/uno/src/routes/pedidos/+page.server.ts"
r="$r/apps/uno" correr
check "monorepo: desde la app revisa sus archivos" "$([ "$rc" = 1 ] && tiene 'VIOLATION: \+page.server.ts NUEVO' && tiene 'VIOLATION: load\(\)'; echo $?)"

# Pantallas con tabla. La muestra buena es el recorte de una pantalla generada por bt1-data-table.
r="$TMP/repo"; limpio
F="$(dirname "$C")/../../../scripts/tests/fixtures/pantalla-tabla"
pantalla() { mkdir -p "$r/src/routes/operaciones" && cp "$F"/* "$r/src/routes/operaciones/"; }
p="$r/src/routes/operaciones"

pantalla
correr
check "pantalla que importa el paquete: ok" "$([ "$rc" = 0 ] && [ "$ult" = 'SLICE_CHECK ok' ]; echo $?)"

mkdir -p "$r/src/lib/components/ui/data-table"
echo '<table></table>' >"$r/src/lib/components/ui/data-table/data-table.svelte"
sed "s|import { DataTable } from '@bnexchile/data-table';|import { DataTable } from '\$lib/components/ui/data-table';|" "$F/+page.svelte" >"$p/+page.svelte"
correr
check "pantalla que copia la tabla: falla y nombra archivo y motivo" "$([ "$rc" = 1 ] \
  && tiene 'VIOLATION: tabla hecha a mano.*src/lib/components/ui/data-table/data-table.svelte' \
  && tiene 'VIOLATION: componente de tabla NUEVO.*data-table.svelte' \
  && tiene 'VIOLATION: infraestructura de tabla.*src/routes/operaciones/\+page.svelte' \
  && tiene 'VIOLATION: DataTable que no viene del paquete.*operaciones/\+page.svelte'; echo $?)"
limpio

mkdir -p "$p"
printf '<Table.Root>\n<table class="x">\n</table></Table.Root>\n' >"$p/+page.svelte"
correr
check "tabla a mano en una pantalla: falla" "$([ "$rc" = 1 ] && tiene 'VIOLATION: tabla hecha a mano.*operaciones/\+page.svelte'; echo $?)"
limpio

pantalla
printf "export const get_operaciones = query(async () => []);\n" >"$p/data.remote.ts"
correr
check "pantalla sin función remota conforme: falla" "$([ "$rc" = 1 ] && tiene 'VIOLATION: pantalla con tabla sin función remota conforme.*src/routes/operaciones' && tiene '^SLICE_CHECK violations=1$'; echo $?)"
rm "$p/data.remote.ts"
correr
check "pantalla sin archivo remoto: falla" "$([ "$rc" = 1 ] && tiene 'sin función remota conforme'; echo $?)"
limpio

pantalla
sed '/^<!--$/,/^-->$/d' "$F/+page.svelte" >"$p/+page.svelte"
correr
check "pantalla sin modo declarado: falla" "$([ "$rc" = 1 ] && tiene 'VIOLATION: pantalla con tabla sin modo declarado.*operaciones/\+page.svelte' && tiene '^SLICE_CHECK violations=1$'; echo $?)"
mkdir -p "$p/[id]"; echo '<p>detalle</p>' >"$p/[id]/+page.svelte"
git -C "$r" add -A && git -C "$r" commit -q -m tabla
git -C "$r" checkout -q -b feat/tabla
echo '<p>más</p>' >>"$p/[id]/+page.svelte"
out="$(cd "$r" && bash "$C" feat/tabla 2>&1)"; rc=$?
check "tocar una sub-ruta revisa la tabla de su feature" "$([ "$rc" = 1 ] && tiene 'sin modo declarado'; echo $?)"
limpio

echo ""
echo "check-slice.test: ok=$ok fails=$fails"
[ "$fails" = 0 ]
