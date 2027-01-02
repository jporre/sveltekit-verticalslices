# Migrar una pantalla con tabla al paquete `@bnexchile/data-table`

Receta para una pantalla que ya existe y muestra su tabla hecha a mano (`<table>`, `Table.Root`, TanStack) o copiada desde otro proyecto. La pantalla nueva se construye con `bt1-data-table` (`SKILL.md`, pasos 1 a 6). Esta receta agrega el orden de migración, el interruptor y la reversión.

Principio: la pantalla anterior no se toca hasta el paso 8. Durante el piloto, las dos conviven. Apagar el interruptor devuelve a las personas a la pantalla anterior.

Variables usadas en los pasos:

- `<feature>`: carpeta de la pantalla anterior, por ejemplo `operaciones`.
- `<feature>-tabla`: carpeta de la pantalla nueva, en la misma ruta de grupo que la anterior.
- `TABLA_NUEVA`: nombre del interruptor, en mayúsculas, por ejemplo `PUBLIC_TABLA_NUEVA_OPERACIONES`.
- `$PLUGIN_ROOT`: raíz del plugin, como en `SKILL.md`, paso 6.

## Pasos

### 1. Comprobar versiones

Corre desde la carpeta de la aplicación (la que tiene `package.json`):

```bash
npm ls svelte @sveltejs/kit zod --depth=0      # o: pnpm ls svelte @sveltejs/kit zod --depth 0
```

Debe mostrar Svelte 5.63 o superior, SvelteKit 3.7 o superior y zod 4.6 o superior (ver la matriz en `$PLUGIN_ROOT/README.md`, sección «Compatibilidad con @bnexchile/data-table»).

Revisa también el motor: PostgreSQL 18 con `drizzle-orm`, o MongoDB 8.

```bash
pnpm ls drizzle-orm mongodb --depth 0     # cuál de los dos usa la aplicación
```

La versión del servidor se lee con `select version()` en PostgreSQL o `db.version()` en MongoDB, por la conexión que ya usa la aplicación.

Comprobación: cada versión está en el rango. Si una falta, detente y actualiza ese paquete en un commit propio antes de seguir. La receta no sirve con SvelteKit 2 ni Svelte 4.

### 2. Instalar el paquete

Si `pnpm ls @bnexchile/data-table --depth 0` ya muestra el paquete (instalado o como `workspace:*`), salta el `.npmrc` y la instalación. Sigue en las opciones de `vite.config.ts`.

El paquete se publica en GitHub Packages. En el `.npmrc` de la raíz de la aplicación, sin borrar lo que ya tenga:

```ini
@bnexchile:registry=https://npm.pkg.github.com
//npm.pkg.github.com/:_authToken=${NODE_AUTH_TOKEN}
```

El paquete es privado. El token es un token clásico de GitHub con `read:packages`, de una cuenta con acceso a la organización `bnexchile`. Vive en la variable de entorno `NODE_AUTH_TOKEN`. No lo escribas en ningún archivo ni lo imprimas. Comprueba solo que existe:

```bash
[ -n "${NODE_AUTH_TOKEN:-}" ] && echo definido || echo falta
```

Instala:

```bash
pnpm add @bnexchile/data-table@next zod      # o: npm install @bnexchile/data-table@next zod
```

La versión de hoy es la candidata `1.0.0-rc.3`, publicada en GitHub Packages con la etiqueta `next` desde el 01-01-2027. Cuando salga la 1.0.0, instala sin etiqueta.

El mismo token hace falta en cada lugar donde se instalan dependencias: la máquina de desarrollo, el CI y la construcción de la imagen. En Docker pásalo como secreto de construcción, nunca como `ARG` ni en una capa.

Si el despliegue todavía no tiene ese token, o el registro responde 401, 403 o 404, instala desde un archivo `.tgz` versionado en la aplicación:

```bash
pnpm --dir <ruta-de-la-librería>/packages/data-table pack --pack-destination <ruta-absoluta-de-la-aplicación>/vendor
pnpm add ./vendor/bnexchile-data-table-<versión>.tgz          # package.json queda con file:vendor/...
```

Con el `.tgz`, el `Dockerfile` copia `vendor/` antes de instalar. Sin esa línea, `pnpm install --frozen-lockfile` falla dentro de la imagen. Agrega solo la línea `COPY vendor`; conserva las demás que ya tenga el `Dockerfile`:

```dockerfile
COPY package.json pnpm-lock.yaml ./
COPY vendor ./vendor
RUN pnpm install --frozen-lockfile
```

Cuando el despliegue tenga el token, cambia la dependencia a la versión del registro y borra `vendor/` y su línea. El `Dockerfile` copia entonces el `.npmrc`, que solo nombra la variable, y recibe el token como secreto:

```dockerfile
COPY package.json pnpm-lock.yaml .npmrc ./
RUN --mount=type=secret,id=node_auth_token \
	NODE_AUTH_TOKEN="$(cat /run/secrets/node_auth_token)" pnpm install --frozen-lockfile
```

La construcción entrega el secreto con `docker build --secret id=node_auth_token,env=NODE_AUTH_TOKEN .`

Si el gestor no lee `.npmrc` (Yarn usa `npmScopes` en `.yarnrc.yml`), configura el mismo registro y la misma variable en su formato.

Comprobación:

```bash
pnpm ls @bnexchile/data-table --depth 0      # muestra la versión instalada
grep -c '@bnexchile/data-table' package.json # debe dar 1 o más
```

Si el registro da error, informa el error exacto. No copies el componente al proyecto ni instales un sustituto.

Después, en `vite.config.ts`, dentro de `sveltekit({...})`, deja activas las dos opciones experimentales:

```ts
compilerOptions: { experimental: { async: true } },
experimental: { remoteFunctions: true }
```

El tema: el paquete trae valores por defecto. Si el CSS global ya define alguna variable `--dt-*`, no agregues nada. Si no define ninguna y la aplicación tiene sus propios tokens, regístralos **una sola vez** en el CSS global (ver `SKILL.md`, paso 4).

### 3. Dejar la pantalla anterior intacta y crear la nueva

Crea `src/routes/<feature>-tabla/` dentro del mismo grupo de rutas que `src/routes/<feature>/`. No edites ni borres ningún archivo de `src/routes/<feature>/`.

Declara el interruptor en `src/env.ts` como variable pública de texto, con `defineEnvVars` de `@sveltejs/kit/env` y `public: true` (`$PLUGIN_ROOT/skills/b2-build-feature/references/remote-functions.md`, sección de variables de entorno). Si `src/env.ts` no existe, créalo. El `schema` deja la variable opcional y apagada por defecto:

```ts
// src/env.ts
import { defineEnvVars } from '@sveltejs/kit/env';

export const variables = defineEnvVars({
	PUBLIC_TABLA_NUEVA_OPERACIONES: { public: true, schema: (valor) => valor ?? 'false' }
});
```

Léela desde `$app/env/public`.

Localiza el enlace que lleva a la pantalla anterior:

```bash
grep -rn "href=\"/<feature>\"\|resolve('/<feature>'" src
```

Cambia ese enlace para que apunte a la pantalla nueva solo cuando el interruptor esté encendido:

```svelte
<script lang="ts">
	import { PUBLIC_TABLA_NUEVA_OPERACIONES } from '$app/env/public';
</script>

<a href={PUBLIC_TABLA_NUEVA_OPERACIONES === 'true' ? '/operaciones-tabla' : '/operaciones'}>Operaciones</a>
```

Ajusta la ruta, el nombre de la variable y la forma de la comparación a lo que declare `src/env.ts`. Con el interruptor apagado, la persona ve el mismo destino de antes.

Si el repo ya tiene su propio mecanismo de interruptores (parámetros del sistema, banderas en la base), úsalo en vez de la variable de entorno: las reglas del repo ganan. La receta sigue con dos rutas y el interruptor cambia solo el enlace. En ese caso:

- Lee el interruptor con una `query` de un `*.remote.ts` que autoriza en su primera línea. Quien muestra el enlace la espera dentro de una `<Region>`: `{#if await get_tabla_nueva()}`. No agregues un `load`.
- El interruptor tiene un solo valor para toda la lista. No lo leas según un parámetro de la URL (país, sucursal) si la lista junta datos de varios.
- Las pruebas de componente que ya simulan ese `*.remote.ts` deben simular también la `query`, apagada. Sin eso fallan al cargar.
- En la comprobación de este paso, `src/env.ts` no cambia: cambian el enlace, el `*.remote.ts` de la `query`, las pruebas que lo simulan y la carpeta nueva.
- En el paso 7, enciende el interruptor en ese mecanismo. En el paso 8, quita la `query` y el valor guardado. En la reversión del paso 7, apágalo ahí: el enlace vuelve a la pantalla anterior al recargar.

Comprobación: `git status --short` muestra cambios solo en el enlace, `src/env.ts` y la carpeta nueva (`git diff --stat` no lista los archivos nuevos). `grep -c '<table' src/routes/<feature>/+page.svelte` da el mismo número que antes.

### 4. Escribir la pantalla nueva

Sigue `SKILL.md`, paso 5, dentro de `src/routes/<feature>-tabla/`:

- `columnas.ts`: `references/columnas.md`. Las columnas salen de la pantalla anterior: el mismo orden, las mismas etiquetas y los mismos formatos. Un filtro por columna de la pantalla anterior pasa a `filter` en la columna.
- `consulta.server.ts`: `references/postgresql.md` o `references/mongodb.md`. Un control propio de la pantalla anterior (un selector de estado sobre la tabla, por ejemplo) va en `toolbarActions` y viaja en `scope`, que el servidor valida.
- `data.remote.ts`: `references/remoto.md`.
- `+page.svelte`: `references/pantalla.md`. Usa un `id` nuevo, por ejemplo `id="operaciones.tabla"`, para que las preferencias de la tabla no choquen con otra pantalla.
- `<feature>-tabla.e2e.ts`: `references/prueba.md`.

Declara el modo en el bloque `bt1-modo` de `+page.svelte`. Sin ventaja medida, el modo es `server`:

```svelte
<!--
bt1-modo
modo: server
motivo: sin-medicion
filas: -
bytes: -
cambios: -
permisos-por-fila: -
medicion: -
decidido: <yyyy-MM-dd>
-->
```

Si la pantalla nueva reutiliza la consulta de la anterior en vez de escribir `consulta.server.ts` desde la plantilla, revisa estos cuatro puntos. Son los errores que encontró el primer piloto:

- **Formato por fila.** Un formato que en la pantalla anterior dependía de la fila (la moneda del país de cada fila, por ejemplo) usa `type: 'number'` con `format: (valor, fila) => ...`. No uses `type: 'currency'`: exige una moneda fija. `format` también recibe los valores nulos: devuelve `''` para ellos. No declares `aggregates` ni `groupable` en esa columna: los totales no usan `format` y el encabezado de un grupo no recibe la fila completa. El Excel tampoco usa `format`: deja la moneda en su propia columna.
- **Filas de un grupo abierto.** Cada nivel de `path` es una condición más de la misma consulta paginada. No armes en el servidor una lista de ids con la función de agrupar anterior.
- **Conteo de grupos.** Los grupos se cuentan en la base sin traer sus filas. Una función anterior que devuelve cada grupo con sus filas no sirve para `GroupsResult`: escribe el conteo aparte.
- **Selección y exportación.** `ids` y `except` se suman con `AND` a todos los demás criterios, también a un atajo de búsqueda que reemplaza el filtro (buscar por ID, por ejemplo). Una fila desmarcada no se exporta aunque la búsqueda la encuentre.

Usa la razón real de `references/modo.md`: `requiere-totales` solo si la tabla declara `aggregates`. Si la pantalla anterior se descarga completa y el modo sería `client`, la evidencia medida va en ese mismo bloque.

Comprobación: `pnpm check` (el script del proyecto, o `npx svelte-check`) sin errores en la carpeta nueva.

### 5. Comparar las dos pantallas con las mismas consultas

Escribe una prueba temporal en `src/routes/<grupo>/<feature>-tabla/comparar.test.ts`. La ruta incluye el grupo de rutas si la pantalla está en uno. Usa el nombre de archivo y el ejecutor de pruebas que ya tenga el proyecto.

Para cada juego de criterios (sin filtros, con búsqueda, con un filtro, con orden y página 2):

1. Obtén las filas de la pantalla anterior con esos criterios. Si la pantalla anterior es un `load` que trae todo y filtra en el navegador, llama a su consulta y aplica en la prueba el mismo filtro, orden y corte de página que hace la pantalla.
2. Llama a `consulta.pagina` y a `consulta.totales` de la pantalla nueva con los mismos criterios y la misma organización.
3. Compara el total y las filas, en el mismo orden.

`consulta.pagina` devuelve solo filas. El total sale de `consulta.totales`. El criterio `q` lleva todos los campos del contrato:

```ts
const q = {
	mode: 'server' as const,
	search: '',
	filters: [],
	scope: {},
	sort: [{ key: 'fecha', dir: 'desc' as const }],
	group: [],
	path: [],
	page: { index: 0, size: 50 },
	measures: []
};
// La organización y la persona con que se compara.
const quien = { org: organizacion, id: usuario };
const nueva = await consulta.pagina(quien, q);
const { filteredTotal } = await consulta.totales(quien, q);

assert.equal(filteredTotal, antigua.total);
assert.deepEqual(nueva.rows, antigua.rows);
```

`page.index` parte de cero. El tipo es `TableQuery`, de `@bnexchile/data-table`.

Si la pantalla agrupa o exporta, agrega estos casos a la comparación:

- Con agrupación: los mismos grupos y el mismo conteo de cada grupo que la pantalla anterior, y las filas de un grupo abierto (`group` y `path`).
- Con exportación: el número de filas de la selección `type: 'all'` con un `except`, y de `type: 'ids'`, cada una sola y combinada con una búsqueda. Con `type: 'all'`, una búsqueda que encuentra una sola fila y esa fila en `except` da cero filas.

Si la consulta anterior suma o filtra en JavaScript, la diferencia es el error que se quiere corregir: la nueva tiene la razón solo si la base responde lo mismo para el mismo criterio. Anota cada diferencia y su causa en la descripción del PR.

Corre la prueba con el ejecutor del proyecto (`pnpm test:unit --run <archivo>` si existe ese script). Si el proyecto no tiene ejecutor, usa el de Node: `node --test <archivo>`. Para cargar `consulta.server.ts` fuera de SvelteKit, sustituye antes del `await import` el módulo de autenticación y `@bnexchile/data-table` (`defineColumns`) con `registerHooks` de `node:module`.

La prueba debe pasar. Déjala en el commit de migración: es la evidencia de la comparación. Bórrala en el paso 8.

### 6. Correr las tres comprobaciones

Corre antes `pnpm check`. Después, desde la carpeta de la aplicación, con `<base>` igual al commit anterior a la migración:

```bash
bash "$PLUGIN_ROOT/skills/b2-build-feature/scripts/check-slice.sh" <base>   # última línea: SLICE_CHECK ok
{ git diff --relative --name-only <base>; git ls-files --others --exclude-standard; } |
	bash "$PLUGIN_ROOT/skills/b6-pr-review/scripts/table-rules.sh" . -       # última línea: TABLE_RULES=pass findings=0
bash "$PLUGIN_ROOT/scripts/browser-check.sh" .                              # última línea: BROWSER_CHECK=pass specs=<n>
```

Las dos primeras revisan solo los archivos de la migración. Un hallazgo en un archivo que la migración no tocó no la bloquea: anótalo en la descripción del PR.

Si a `browser-check.sh` le falta la configuración de Playwright, corre primero `bash "$PLUGIN_ROOT/scripts/browser-check.sh" . --crear`.

Criterio de paso: `SLICE_CHECK ok`, `TABLE_RULES=pass` y `BROWSER_CHECK=pass` con `specs` mayor que 0. `specs=0` es fallo, no éxito. Corrige la pantalla nueva y repite hasta que las tres pasen. No toques la pantalla anterior para hacerlas pasar.

Antes del commit, `git status --short` no debe listar capturas ni reportes de pruebas (`test-results/`, `playwright-report/`, `.vitest/`). Si aparecen, agrega esas carpetas a `.gitignore`; no las versiones.

### 7. Encender el interruptor

Pon `PUBLIC_TABLA_NUEVA_OPERACIONES=true` en las variables de entorno del despliegue (en Coolify, las variables del servicio) y reinicia o despliega la aplicación. El cambio de variable no pasa por un commit.

Comprobación: el enlace abre `/operaciones-tabla`, la pantalla muestra el total de la pantalla anterior con los mismos criterios y `browser-check.sh .` sigue en `BROWSER_CHECK=pass`.

Durante el piloto, las dos rutas responden por su dirección directa. El interruptor cambia solo el enlace; no es una barrera de acceso. La ruta nueva debe quedar cubierta por el guard de página de `hooks.server.ts`, como exige `SKILL.md`, paso 5.

### 8. Retirar la pantalla anterior

Cuando el piloto termine sin incidentes, haz todo este paso en un solo commit de retiro. Antes, anota `git rev-parse HEAD`: es el `<base>` de las comprobaciones.

1. Borra la carpeta `src/routes/<feature>/`, sus funciones remotas y su consulta, si ya no tienen consumidores. Busca consumidores con `grep -rn "<feature>/data.remote\|<feature>/consulta" src`.
2. Mueve la carpeta nueva a la ruta de siempre: `git mv src/routes/<feature>-tabla src/routes/<feature>`. Cambia el enlace para que apunte de nuevo a `/<feature>`.
3. Dentro de la carpeta movida:
   - Reemplaza `/<feature>-tabla` por `/<feature>` en sus archivos (`page.goto` de la prueba, `fetch('/<feature>-tabla/exportar')` de la pantalla). Encuéntralos con `grep -rn "<feature>-tabla" src/routes/<feature>`.
   - Renombra la prueba: `git mv src/routes/<feature>/<feature>-tabla.e2e.ts src/routes/<feature>/<feature>.e2e.ts`.
   - Borra la prueba de comparación del paso 5: `git rm src/routes/<feature>/comparar.test.ts`.
4. Quita el interruptor de `src/env.ts` y del enlace.
5. Corre las tres comprobaciones del paso 6.

Comprobación: `grep -rn "<table\|Table.Root\|@tanstack/svelte-table" src` no encuentra la tabla anterior.

## Reversión

Revierte en orden inverso. Cada etapa dice qué ve la persona.

| Etapa | Qué se revierte | Comando exacto | Efecto para las personas |
| --- | --- | --- | --- |
| Pasos 2 a 6 (antes de encender) | Commit de migración | `git revert --no-edit <sha-del-commit-de-migración>` y luego `git push` | Ninguno. La pantalla anterior nunca cambió. |
| Paso 7 (encendido) | Interruptor | Quita `PUBLIC_TABLA_NUEVA_OPERACIONES` o ponla en `false` en el despliegue y reinicia | El enlace vuelve a `/operaciones` en el siguiente arranque. La pantalla anterior está intacta. |
| Paso 8 (anterior ya retirada) | Commit de retiro | `git revert --no-edit <sha-del-commit-de-retiro>` y luego `git push` | La pantalla anterior vuelve con su código y sus funciones remotas. Si hubo datos en la base, no cambian: la pantalla anterior los lee como antes. |
| Desinstalar el paquete | Dependencia | `pnpm remove @bnexchile/data-table` (o `npm uninstall @bnexchile/data-table`) | Ninguno si ya no hay pantalla que lo use. Quita también las dos líneas `@bnexchile` del `.npmrc` solo si esta migración las agregó. Quita las dos opciones de `vite.config.ts` solo si esta migración las agregó y ninguna otra pantalla las usa. Si se instaló desde el `.tgz`, borra también ese archivo de `vendor/` y, si `vendor/` queda vacía, la carpeta y la línea `COPY vendor ./vendor` del `Dockerfile`, en el mismo commit. |

Después de un `git revert`, comprueba en la aplicación que el código volvió a ser el anterior. `<base>` es el commit anterior al que revertiste (`<sha-del-commit>~1`):

```bash
bash "$PLUGIN_ROOT/skills/b2-build-feature/scripts/check-slice.sh" <base>   # SLICE_CHECK ok
CI_BASE=<base> bash "$PLUGIN_ROOT/scripts/browser-check.sh" .               # BROWSER_CHECK=pass specs=0 ... motivo=sin-interfaz
```

En una reversión de emergencia ese es el resultado esperado: no hay diferencia contra `<base>`. No significa que la pantalla se probó en un navegador; la pantalla anterior no tiene esa prueba. Ábrela y confirma que carga. Si hubo otros commits después del que revertiste, las dos comprobaciones también los revisan. No las corras sin `<base>`: comparan contra la rama principal, y la pantalla anterior, con `<table>` y sin prueba de navegador, no las pasa.

### Preferencias guardadas

La tabla guarda en el navegador de cada persona el orden, la visibilidad, el ancho y la agrupación de sus columnas, con la clave `dt:<id>`, donde `<id>` es el valor de `id` de `<DataTable>`. La receta no borra ni convierte las preferencias de la pantalla anterior, que usa su propio almacenamiento:

- Al encender el interruptor, la pantalla nueva empieza con sus valores por defecto, porque su `id` es nuevo.
- Al apagar el interruptor, la pantalla anterior vuelve a leer sus preferencias sin cambios.
- Las claves `dt:<id>` quedan en el navegador. No afectan a la pantalla anterior ni hace falta borrarlas. Si una persona necesita volver a los valores por defecto de la pantalla nueva, borra la clave `dt:operaciones.tabla` desde las herramientas del navegador.
- Las preferencias guardan solo orden, visibilidad, ancho y agrupación de columnas, nunca filas.
