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

Debe mostrar Svelte 5.63 o superior, SvelteKit 3.7 o superior y zod 4.6 o superior (ver la matriz en `README.md`, sección «Compatibilidad con @bnexchile/data-table»). Revisa también el motor: PostgreSQL 18 con `drizzle-orm`, o MongoDB 8.

Comprobación: cada versión está en el rango. Si una falta, detente y actualiza ese paquete en un commit propio antes de seguir. La receta no sirve con SvelteKit 2 ni Svelte 4.

### 2. Instalar el paquete

El paquete se publica en GitHub Packages. En el `.npmrc` de la raíz de la aplicación, sin borrar lo que ya tenga:

```ini
@bnexchile:registry=https://npm.pkg.github.com
//npm.pkg.github.com/:_authToken=${NODE_AUTH_TOKEN}
```

El token es de solo lectura y vive en la variable de entorno `NODE_AUTH_TOKEN`. No lo escribas en ningún archivo ni lo imprimas. Comprueba solo que existe:

```bash
[ -n "${NODE_AUTH_TOKEN:-}" ] && echo definido || echo falta
```

Instala:

```bash
pnpm add @bnexchile/data-table      # o: npm install @bnexchile/data-table
pnpm add zod@^4.6.0                 # solo si zod no está en package.json
```

Mientras el paquete no esté publicado, o el registro responda 401, 403 o 404, instala desde un archivo `.tgz` generado en el repositorio de la librería:

```bash
pnpm --dir <ruta-de-la-librería>/packages/data-table pack     # genera bnexchile-data-table-<versión>.tgz
pnpm add <ruta-de-la-librería>/packages/data-table/bnexchile-data-table-<versión>.tgz
```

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

Y registra el tema **una sola vez** en el CSS global, con sus tokens (ver `SKILL.md`, paso 4). Si ya existen, no los repitas.

### 3. Dejar la pantalla anterior intacta y crear la nueva

Crea `src/routes/<feature>-tabla/` dentro del mismo grupo de rutas que `src/routes/<feature>/`. No edites ni borres ningún archivo de `src/routes/<feature>/`.

Declara el interruptor en `src/env.ts` como variable pública de texto, con `defineEnvVars` de `@sveltejs/kit/env` y `public: true` (`b2-build-feature/references/remote-functions.md`, sección de variables de entorno). Léela desde `$app/env/public`.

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

Comprobación: `git diff --stat` muestra cambios solo en el enlace, `src/env.ts` y la carpeta nueva. `grep -c '<table' src/routes/<feature>/+page.svelte` da el mismo número que antes.

### 4. Escribir la pantalla nueva

Sigue `SKILL.md`, paso 5, dentro de `src/routes/<feature>-tabla/`:

- `columnas.ts`: `references/columnas.md`. Las columnas salen de la pantalla anterior: el mismo orden, las mismas etiquetas y los mismos formatos.
- `consulta.server.ts`: `references/postgresql.md` o `references/mongodb.md`. Los filtros de la pantalla anterior pasan a `filters` y `scope`.
- `data.remote.ts`: `references/remoto.md`.
- `+page.svelte`: `references/pantalla.md`. Usa un `id` nuevo, por ejemplo `id="operaciones.tabla"`, para que las preferencias de la tabla no choquen con otra pantalla.
- `<feature>-tabla.e2e.ts`: `references/prueba.md`.

Declara el modo en el bloque `bt1-modo` de `+page.svelte`. Sin ventaja medida, el modo es `server`:

```svelte
<!--
bt1-modo
modo: server
motivo: requiere-totales
filas: -
bytes: -
cambios: -
permisos-por-fila: -
medicion: -
decidido: <yyyy-MM-dd>
-->
```

Usa la razón real de `references/modo.md`. Si la pantalla anterior se descarga completa y el modo sería `client`, la evidencia medida va en ese mismo bloque.

Comprobación: `npx svelte-check` (o `pnpm check`, el script del proyecto) sin errores en la carpeta nueva.

### 5. Comparar las dos pantallas con las mismas consultas

Escribe una prueba unitaria temporal en `src/routes/<feature>-tabla/comparar.test.ts` (usa el nombre de prueba unitaria que ya tenga el proyecto). Para cada juego de criterios (sin filtros, con búsqueda, con un filtro, con orden y página 2):

1. Llama a la consulta anterior con esos criterios.
2. Llama a `consulta.pagina` de la pantalla nueva con los mismos criterios y la misma organización.
3. Compara el total y las filas, en el mismo orden.

```ts
expect(nueva.total).toBe(antigua.total);
expect(nueva.rows).toEqual(antigua.rows);
```

Si la consulta anterior suma o filtra en JavaScript, la diferencia es el error que se quiere corregir: la nueva tiene la razón solo si la base responde lo mismo para el mismo criterio. Anota cada diferencia y su causa en la descripción del PR.

Corre la prueba: `pnpm test:unit --run src/routes/<feature>-tabla/comparar.test.ts`. Debe pasar. Bórrala antes del commit final del paso 8 o déjala fuera del commit.

### 6. Correr las tres comprobaciones

Desde la carpeta de la aplicación:

```bash
bash "$PLUGIN_ROOT/skills/b2-build-feature/scripts/check-slice.sh"          # última línea: SLICE_CHECK ok
bash "$PLUGIN_ROOT/skills/b6-pr-review/scripts/table-rules.sh" .            # última línea: TABLE_RULES=pass findings=0
bash "$PLUGIN_ROOT/scripts/browser-check.sh" .                              # última línea: BROWSER_CHECK=pass specs=<n>
```

Si `browser-check.sh` falta el archivo de prueba o Playwright, corre primero `bash "$PLUGIN_ROOT/scripts/browser-check.sh" . --crear`.

Criterio de paso: `SLICE_CHECK ok`, `TABLE_RULES=pass` y `BROWSER_CHECK=pass` con `specs` mayor que 0. `specs=0` es fallo, no éxito. Corrige la pantalla nueva y repite hasta que las tres pasen. No toques la pantalla anterior para hacerlas pasar.

### 7. Encender el interruptor

Pon `PUBLIC_TABLA_NUEVA_OPERACIONES=true` en las variables de entorno del despliegue (en Coolify, las variables del servicio) y reinicia o despliega la aplicación. El cambio de variable no pasa por un commit.

Comprobación: el enlace abre `/operaciones-tabla`, la pantalla muestra el total de la pantalla anterior con los mismos criterios y `browser-check.sh .` sigue en `BROWSER_CHECK=pass`.

Durante el piloto, las dos rutas responden por su dirección directa. El interruptor cambia solo el enlace; no es una barrera de acceso. La ruta nueva debe quedar cubierta por el guard de página de `hooks.server.ts`, como exige `SKILL.md`, paso 5.

### 8. Retirar la pantalla anterior

Cuando el piloto termine sin incidentes:

1. Borra en un commit propio la carpeta `src/routes/<feature>/`, sus funciones remotas y su consulta, si ya no tienen consumidores. Busca consumidores con `grep -rn "<feature>/data.remote\|<feature>/consulta" src`.
2. Mueve la carpeta nueva a la ruta de siempre: `git mv src/routes/<feature>-tabla src/routes/<feature>`. Cambia el enlace para que apunte de nuevo a `/<feature>`.
3. Quita el interruptor de `src/env.ts` y del enlace.
4. Corre las tres comprobaciones del paso 6.

Comprobación: `grep -rn "<table\|Table.Root\|@tanstack/svelte-table" src` no encuentra la tabla anterior.

## Reversión

Revierte en orden inverso. Cada etapa dice qué ve la persona.

| Etapa | Qué se revierte | Comando exacto | Efecto para las personas |
| --- | --- | --- | --- |
| Pasos 2 a 6 (antes de encender) | Commit de migración | `git revert --no-edit <sha-del-commit-de-migración>` y luego `git push` | Ninguno. La pantalla anterior nunca cambió. |
| Paso 7 (encendido) | Interruptor | Quita `PUBLIC_TABLA_NUEVA_OPERACIONES` o ponla en `false` en el despliegue y reinicia | El enlace vuelve a `/operaciones` en el siguiente arranque. La pantalla anterior está intacta. |
| Paso 8 (anterior ya retirada) | Commit de retiro | `git revert --no-edit <sha-del-commit-de-retiro>` y luego `git push` | La pantalla anterior vuelve con su código y sus funciones remotas. Si hubo datos en la base, no cambian: la pantalla anterior los lee como antes. |
| Desinstalar el paquete | Dependencia | `pnpm remove @bnexchile/data-table` (o `npm uninstall @bnexchile/data-table`) | Ninguno si ya no hay pantalla que lo use. Quita también las dos líneas `@bnexchile` del `.npmrc` solo si esta migración las agregó. Quita las dos opciones de `vite.config.ts` solo si esta migración las agregó y ninguna otra pantalla las usa. |

Después de revertir, corre `bash "$PLUGIN_ROOT/skills/b2-build-feature/scripts/check-slice.sh"` y `bash "$PLUGIN_ROOT/scripts/browser-check.sh" .` en la aplicación. Ambos tienen que pasar con el código anterior.

### Preferencias guardadas

La tabla guarda en el navegador de cada persona el orden y la visibilidad de sus columnas, con la clave `dt:<id>`, donde `<id>` es el valor de `id` de `<DataTable>`. La receta no borra ni convierte las preferencias de la pantalla anterior, que usa su propio almacenamiento:

- Al encender el interruptor, la pantalla nueva empieza con sus valores por defecto, porque su `id` es nuevo.
- Al apagar el interruptor, la pantalla anterior vuelve a leer sus preferencias sin cambios.
- Las claves `dt:<id>` quedan en el navegador. No afectan a la pantalla anterior ni hace falta borrarlas. Si una persona necesita volver a los valores por defecto de la pantalla nueva, borra la clave `dt:operaciones.tabla` desde las herramientas del navegador.
- Las preferencias guardan solo orden y visibilidad de columnas, nunca filas.
