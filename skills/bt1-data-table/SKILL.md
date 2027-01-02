---
name: bt1-data-table
description: 'Pantalla de listado SvelteKit con @bnexchile/data-table: columnas, data.remote.ts autorizado por organización (PostgreSQL o MongoDB), búsqueda, filtros, orden, paginación, totales, agrupación, exportación a Excel, edición en celda, ficha y prueba e2e. Para "data table", "listar X" o una tabla de registros. No para tablas estáticas chicas.'
---

# bt1-data-table

Genera una pantalla de listado que consume el paquete `@bnexchile/data-table`. La aplicación declara columnas, consultas y acciones. El paquete pone la tabla: búsqueda, filtros, orden, paginación, totales, agrupación, selección, exportación, edición en celda, ficha, columnas y temas. La base de datos resuelve cada consulta.

La pantalla no copia componentes a la aplicación, no agrega TanStack, UI SDK ni Excel como dependencias y no guarda filas en el navegador (la tabla solo recuerda el orden, la visibilidad, el ancho y la agrupación de las columnas y, en la pestaña, lo que la persona miraba: búsqueda, filtros, orden, página, densidad y vista en uso).

## Lo que esta skill no genera

Genera lectura en el servidor o en el navegador, columnas, filtros, orden, totales, agrupación, selección, exportación a Excel, edición en celda, ficha y temas. No tiene plantilla para kanban, tarjetas ni vistas guardadas. No las simules.

Una pantalla que ya existe y usa kanban o tarjetas conserva su versión anterior: no la migres y dilo. Para una pantalla nueva que pida algo de esa lista, informa que la skill todavía no lo genera.

## Pasos

Antes de escribir, lee `$PLUGIN_ROOT/skills/b2-build-feature/SKILL.md` (`$PLUGIN_ROOT` se define en el paso 6): la pantalla sigue su layout (carpeta de ruta = carpeta del feature), sus nombres `snake_case`, sus guards, `<Region>` y su prueba en navegador. Las reglas del `CLAUDE.md` del repo ganan.

### 1. Reconocer el proyecto

Averigua en el repo, sin preguntar:

| Dato | Dónde mirar |
| --- | --- |
| SvelteKit ≥ 3.7, Svelte ≥ 5.63, Zod ≥ 4.6 | `package.json` y lockfile |
| Motor: PostgreSQL o MongoDB, y cliente de datos (drizzle, `pg`, driver `mongodb`) | `package.json`, `src/lib/server/` |
| Autenticación: guard, usuario y campo de organización de la sesión | `requireUser`, `requirePermission`, `hooks.server.ts`, `app.d.ts` |
| Zona horaria del negocio | configuración o utilidades de fecha; si no hay, `America/Santiago` |
| Tema: tokens de CSS y modo oscuro | CSS global, `components.json` |
| Gestor de paquetes | lockfile |

Si el proyecto no es SvelteKit 3.7 con Svelte 5.63 o posterior, detente e informa la versión que falta. Si usa otro motor de base de datos, detente: no hay plantilla.

### 2. Aclarar solo lo necesario

Completa desde el pedido y el repo. Pregunta lo que falte en **un único mensaje**, numerado y con tu propuesta en cada punto. Lo que el pedido ya dice no se pregunta.

- Fuente (tabla o colección) y su clave única.
- Columnas, en orden, con su etiqueta y unidad (moneda, decimales).
- Permiso `verbo:sustantivo` y regla de organización: qué filas puede ver quien consulta.
- Búsqueda, filtros, orden inicial y tamaño de página. Por defecto: 20 filas por página; sin búsqueda ni filtros si el pedido no los nombra; orden por la fecha principal descendente. Si no hay fecha, no pases `sort`: la consulta ordena por la clave ascendente.
- Detalle desde una columna, totales, selección con acciones, filtros propios como «Mis asignaciones».
- Agrupación, exportación y edición en celda: solo las que pida el pedido (tabla siguiente).

| Si el pedido dice | La pantalla lleva | Leer |
| --- | --- | --- |
| agrupar, subtotales, «por estado» con cifras de cada grupo | agrupación en el servidor | `references/agrupacion.md` |
| exportar, descargar, Excel | exportación por flujo con permiso, límite y registro | `references/exportacion.md` |
| editar o corregir en la tabla o en la celda | edición con control de versión | `references/edicion.md` |

Una función que el pedido no nombra no se agrega. Exportación y edición necesitan su permiso (`exportar:<sustantivo>`, `editar:<sustantivo>`): si el repo no lo define ni el pedido lo nombra, propónlo en la misma pregunta. La edición necesita además saber qué columnas se corrigen, en qué filas y con qué regla de valor.

Sin regla de organización o de permiso no generes la consulta: es la única pregunta sin valor por defecto. Si la aplicación no tiene organizaciones, la regla puede ser por usuario o «todo quien tenga el permiso», y debe quedar confirmada.

### 3. Elegir el modo de ejecución

Lee `references/modo.md`. El modo por defecto es `server`. `client` exige evidencia medida. La decisión y su evidencia quedan escritas en el archivo de la pantalla.

### 4. Instalar el paquete y el tema

Si `pnpm ls @bnexchile/data-table --depth 0` (o `npm ls`) ya muestra el paquete (instalado o como `workspace:*`), salta el `.npmrc` y la instalación. Sigue en `vite.config.ts`.

El paquete se publica en GitHub Packages. En el `.npmrc` del proyecto, sin borrar lo que ya tenga:

```ini
@bnexchile:registry=https://npm.pkg.github.com
//npm.pkg.github.com/:_authToken=${NODE_AUTH_TOKEN}
```

El paquete es privado. El token es un token clásico de GitHub con `read:packages`, de una cuenta con acceso a la organización `bnexchile`. Va en la variable de entorno `NODE_AUTH_TOKEN`. Nunca lo escribas en un archivo ni lo imprimas. Comprueba solo que existe:

```bash
[ -n "${NODE_AUTH_TOKEN:-}" ] && echo definido || echo falta
```

Instala con el gestor del proyecto (`pnpm add`, `npm install`, `bun add` o `yarn add`): `pnpm add @bnexchile/data-table@next zod`. La versión de hoy es la candidata `1.0.0-rc.3`, publicada en GitHub Packages con la etiqueta `next` desde el 01-01-2027; cuando salga la 1.0.0, instala sin etiqueta. El CI y la construcción de la imagen necesitan el mismo token (en Docker, como secreto de construcción). Si el gestor no lee ese `.npmrc` (Yarn usa `npmScopes` en `.yarnrc.yml`), configura el mismo registro y la misma variable en su formato.

Si falta el token o el registro responde 401, 403 o 404, informa el bloqueo con el error exacto. No copies el componente al proyecto ni instales un sustituto. Puedes dejar el resto generado y decir que no está comprobado. La única salida sin token es el archivo `.tgz` del paquete en `vendor/` (`references/migracion.md`, paso 2).

En `vite.config.ts`, dentro de `sveltekit({...})`, deja activas:

```ts
compilerOptions: { experimental: { async: true } },
experimental: { remoteFunctions: true }
```

El paquete no tiene archivo CSS que importar: los estilos vienen con el componente. Registra el tema **una sola vez** en el CSS global del proyecto, con sus tokens. Con shadcn-svelte:

```css
:root {
	--dt-surface: var(--background);
	--dt-text: var(--foreground);
	--dt-action: var(--primary);
	--dt-on-action: var(--primary-foreground);
	--dt-border: var(--border);
	--dt-radius: var(--radius);
}
```

Si el CSS global ya define variables `--dt-*`, no las repitas. Si el proyecto tiene modo oscuro por clase, esa clase debe declarar también `color-scheme: dark`.

### 5. Generar la pantalla

En `src/routes/<feature>/` (dentro del grupo de rutas que use el proyecto):

| Archivo | Contenido | Plantilla |
| --- | --- | --- |
| `columnas.ts` | tipo de la fila, columnas y zona horaria; lo usan pantalla y servidor | `references/columnas.md` |
| `data.remote.ts` | funciones remotas: guard, esquemas y llamada a la consulta | `references/remoto.md` |
| `consulta.server.ts` | filtros, búsqueda, orden, página, totales y opciones en la base | `references/postgresql.md` o `references/mongodb.md` |
| `+page.svelte` | bloque de la decisión de modo, `<Region>` y `<DataTable>` | `references/pantalla.md` |
| `<feature>.e2e.ts` | prueba en navegador, con un caso por función | `references/prueba.md` |
| `exportar/+server.ts` (solo con exportación) | ruta que autoriza y entrega el archivo | `references/exportacion.md` |

Los comentarios de las plantillas explican la plantilla a quien lee la skill. No los copies al proyecto. La única excepción es el bloque `bt1-modo`.

Reglas que no se negocian:

- La primera línea de cada función remota autoriza. La organización y el usuario salen de la sesión, nunca de la petición. Los filtros propios (`scope`) solo reducen lo que ya está autorizado.
- Toda lectura y escritura filtra por organización, también el detalle, las opciones, la selección y el conteo.
- Las columnas salen de una lista fija del servidor. Del navegador nunca llegan nombres de campo, SQL, expresiones regulares ni operadores de la base: solo claves declaradas y valores validados.
- Filtros, búsqueda, orden, paginación, totales y opciones los resuelve la base. Nada de traer filas y procesarlas en JavaScript.
- Todo orden termina en la clave única. Los nulos van al final en ambos sentidos.
- Una exportación o una edición tiene su propio permiso, además del de lectura.
- Los subtotales los calcula la base, nunca un `reduce` sobre las filas.
- Después de una escritura fuera de la edición en celda, la pantalla llama a `refresh()` de la tabla.
- Si la pantalla es nueva, el guard de página de `hooks.server.ts` debe cubrir la ruta. La ruta `exportar` queda fuera de esa redirección y responde 401 o 403 por su cuenta.

### 6. Comprobar

1. Formato y tipos: formatea los archivos generados con el formateador del proyecto, si tiene, y deja su chequeo (`svelte-check`) sin errores.
2. `bash "$PLUGIN_ROOT/scripts/browser-check.sh" . --crear` si el repo no tiene `playwright.config.*`, `e2e/fixtures.ts` o `Region.svelte`.
3. Navegador real: `bash "$PLUGIN_ROOT/scripts/browser-check.sh" .` hasta `BROWSER_CHECK=pass`. `specs=0` o cero pruebas ejecutadas es una falla, no un éxito.
4. `bash "$PLUGIN_ROOT/skills/b2-build-feature/scripts/check-slice.sh" <base>` hasta `SLICE_CHECK ok`. `<base>` es el commit anterior a tu trabajo (anota `git rev-parse HEAD` antes de escribir). Sin él compara contra la rama principal e incluye lo que la rama ya traía. Un hallazgo en un archivo que la pantalla no tocó no bloquea: infórmalo.

En un monorepo, el `.` de `browser-check.sh` es la carpeta de la aplicación (la que tiene `package.json`), y `check-slice.sh` se corre desde esa carpeta.

```bash
PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT}"; [ -d "$PLUGIN_ROOT/skills" ] || PLUGIN_ROOT="$(cat "$HOME/.claude/b-pipeline.root" 2>/dev/null || ls -d "$HOME"/.claude/plugins/marketplaces/b-pipeline* 2>/dev/null | head -1)"
```

En el informe final: versión instalada del paquete, motor, ruta, commit, modo elegido con su motivo y el resultado real de cada comprobación.

## Evaluaciones

`evals/evals.json` tiene ocho casos para medir la skill; no forman parte de los pasos para generar una pantalla. Cada caso trae el pedido, la aplicación de ejemplo del repositorio de `@bnexchile/data-table` (`app`: `apps/postgres` o `apps/mongo`), la carpeta que debe crear (`route`) y criterios que comprueba un script.

1. En una copia de ese repositorio, quita `src/routes/(generadas)` de la aplicación y confirma el cambio: así la skill no copia una pantalla ya hecha.
2. Ejecuta el `prompt` del caso en esa aplicación.
3. `bash "$PLUGIN_ROOT/skills/bt1-data-table/evals/check.sh" <caso> <carpeta-de-la-aplicación>`: pasa con `EVAL=pass`. Si la pantalla ya quedó confirmada, antepón `EVAL_BASE=<commit anterior>`.
4. Las pantallas se prueban además con `browser-check.sh`.

`bash "$PLUGIN_ROOT/skills/bt1-data-table/evals/check.sh" --formato` valida el archivo, y `bash scripts/tests/evals.test.sh` prueba el script.

## Referencias

| Archivo | Cuándo leerlo |
| --- | --- |
| `references/modo.md` | Elegir `server` o `client` y dejar la evidencia |
| `references/columnas.md` | Declarar columnas, filtros, medidas y formatos |
| `references/remoto.md` | Escribir `data.remote.ts` |
| `references/postgresql.md` | Consultas con drizzle sobre PostgreSQL |
| `references/mongodb.md` | Consultas con el driver de MongoDB |
| `references/pantalla.md` | Escribir `+page.svelte` |
| `references/agrupacion.md` | El pedido pide agrupar |
| `references/exportacion.md` | El pedido pide exportar |
| `references/edicion.md` | El pedido pide editar en la celda |
| `references/prueba.md` | Escribir `<feature>.e2e.ts` |
