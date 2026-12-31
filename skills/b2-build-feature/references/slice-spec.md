# Slice Spec — fuente única del layout vertical-slice

Esta es la definición canónica de la arquitectura que el pipeline construye y revisa.
b2 (construcción), b6 (revisión) y los carriles de b7/b10 apuntan acá. Si otra instrucción contradice este archivo, gana este archivo.

## Objetivos (por qué vertical slices)

1. **Todo el feature en UNA carpeta del filesystem** — evita confusión, evita cruce
   entre features, mantiene el contexto de trabajo acotado a una carpeta.
2. **Debug simple** — un error en la pantalla X se investiga en la carpeta X
   (empezando por su documentación, ver abajo).
3. **Optimización recurrente por pantalla** — cada slice se puede revisar, medir y
   refactorizar de forma aislada sin tocar el resto.

Calidad transversal exigida en todo slice: **cero duplicidad, cero código muerto,
funciones simples, one-liners donde alcance** (ver simplicity-ladder.md).

## Estructura: un feature es una carpeta de rutas

Un feature vive completo en su carpeta bajo `src/routes/` (o dentro de un route group / param:
`src/routes/(app)/<feature>/`, `src/routes/[country]/<feature>/` — la constante es UNA carpeta).
El layout interno por defecto es plano. Si el `CLAUDE.md` del repo define otro (`server/`, `ui/`,
`tests/`, `docs/` dentro de la carpeta del feature), se sigue ese. La mayoría de los features son
dos archivos, más su prueba de navegador:

```
src/routes/<feature>/
  +page.svelte        presentación: markup, estado de interfaz y regiones
  data.remote.ts      seguridad y datos: guard, validación, SQL y refresco
  <feature>.e2e.ts    prueba de navegador de la pantalla (siempre)
```

Otros archivos se agregan en la misma carpeta solo cuando hacen falta:

| Archivo                                     | Cuándo se justifica                                                                 |
| ------------------------------------------- | ----------------------------------------------------------------------------------- |
| `columnas.ts`, `consulta.server.ts`         | Pantalla con tabla (ver «Pantallas con tabla»)                                      |
| `NombreComponente.svelte`                   | Un bloque se repite dentro del feature, o `+page.svelte` ya no se lee de una pasada |
| `schemas.ts`                                | El cliente necesita el schema zod (validación `preflight` de un formulario)         |
| `constantes.ts`                             | Opciones de select, labels de estados o config fija del feature                     |
| `nombre.remote.ts`                          | `data.remote.ts` supera 300 líneas o 15 funciones exportadas                        |
| `nombre.svelte.ts`                          | Estado que leen 3 o más componentes del feature (clase con campos `$state`, o `createContext`) |
| `nombre.server.ts`                          | Lógica de servidor que no cabe con claridad en `data.remote.ts`                     |
| `*.spec.ts`, `*.svelte.spec.ts`             | Tests unitarios, junto al archivo que prueban                                       |
| `README.md` o `docs/`                       | Hay una decisión o un porqué que el código no explica                               |

Reglas:

- **`src/lib/` es solo para lo que usan 3 o más features.** Con dos consumidores, el segundo importa desde la carpeta del primero. Con el tercero, el código se mueve a `src/lib/`. La infraestructura transversal ya vive ahí: la conexión a la base, los guards de auth y `src/lib/components/Region.svelte`. Se importa con el alias `#lib/...` y con extensión de archivo.
- **Sin `load()` y sin form actions.** No crear `+page.server.ts` ni `+layout.server.ts`: los datos llegan por `query` y las escrituras por `form` o `command`. Un `+page.ts` se admite solo con opciones de página (`prerender`, `ssr`), nunca con `load`. `+server.ts` solo para lo que una remote function no puede servir: webhooks, callbacks de OAuth, binarios, healthcheck, sitemap.
- **Código de servidor que no es remote, con sufijo `.server.ts`.** Dentro de `src/routes/`, una carpeta `server/` organiza pero no protege: SvelteKit 3 solo trata `server/` como exclusiva de servidor fuera de `src/routes`. El sufijo sí hace fallar el build si el cliente importa el archivo.
- **Siempre `.ts`, nunca `.js`.**
- **Sin comentarios en `src/`.** El porqué va en la documentación del feature.

En el layout plano, las únicas subcarpetas son sub-rutas (`new/`, `[id]/`) con sus archivos `+`;
sus datos salen del `data.remote.ts` de la raíz del feature (`../data.remote.ts`).

El INVARIANTE: todo el manejo de datos del feature vive en su archivo remote — debuggear una
query = revisar UN archivo, siempre el mismo path dentro del repo.

Un feature son dos archivos. Cada archivo adicional corresponde a una fila de la tabla de arriba; si no, sobra.

Los types del feature salen del retorno de sus queries. Si un componente necesita nombrar uno, se exporta con `export type` desde `data.remote.ts`; sin archivo de types.

**Protección de páginas.** El guard de página vive en `hooks.server.ts` (compara
`event.route.id`), no en un `load`. Los datos se protegen con el guard dentro de cada remote
function. Detalle: `remote-functions.md`, sección «Autenticación y autorización».

## Reglas de datos (`data.remote.ts`)

- **SQL-first**: PostgreSQL filtra, ordena, pagina, agrupa y calcula, y entrega la forma que la pantalla pinta en el menor número de viajes. JavaScript solo para presentación. La página lee con `{const x = $derived(await get_x({ ...filtros }))}` dentro de una `<Region>`, con los filtros en `$state`. Guía completa (herramientas de PostgreSQL, Drizzle, medición, señales de revisión): `sql-first.md`.
- **Prohibido `event.fetch`**: la remote function llama a Drizzle o a un cliente API directo, NUNCA a otro endpoint propio vía HTTP. Es la misma capa de indirección prohibida al cliente, en su variante server.
- **Remote functions por default**: type-safe, se llaman desde cualquier parte, corren siempre en el servidor (acceso seguro a variables de entorno y a la base) y se consumen con `await` directo en el componente. Cada llamada es un span con el nombre de la función (`regiones-y-telemetria.md`).
- **`load()` no se usa para datos**: la deduplicación de queries por request hace gratis compartir una misma `query` entre componentes y páginas (el caso que antes justificaba `load`). No se crean `+page.server.ts` ni `+layout.server.ts` (un `+page.ts` solo con opciones de página); `+server.ts` solo para consumidores externos (webhooks, callbacks de OAuth, binarios, healthcheck, sitemap) — nunca para datos internos.

## Pantallas con tabla

Toda pantalla con tabla usa `@bnexchile/data-table` por medio del skill `bt1-data-table`, con PostgreSQL o MongoDB. La aplicación no define componentes de tabla. La slice tiene:

| Archivo | Contenido |
| --- | --- |
| `+page.svelte` | bloque `bt1-modo`, `<Region>` y `<DataTable>` |
| `columnas.ts` | tipo de la fila, columnas y zona horaria |
| `data.remote.ts` | guard y validación con `tableSchema` (y `totalsSchema`, `optionsSchema`, `selectionSchema`) de `@bnexchile/data-table/server` |
| `consulta.server.ts` | filtros, orden, página, totales y opciones en la base |
| `<feature>.e2e.ts` | prueba de navegador de la tabla |

La especificación de la slice (la tarea, el issue o el plan) declara el modo de la tabla, `server` o `client`, y su evidencia. El bloque `bt1-modo` de `+page.svelte` la deja escrita (`bt1-data-table/references/modo.md`). Sin evidencia el modo es `server`.

`check-slice.sh` falla si la pantalla define o copia su tabla, si ningún `*.remote.ts` valida con `tableSchema` o si falta el modo.

## Constantes y schemas

- **Constantes estructurales** del feature (opciones de select, labels de estados, config fija) en un `.ts` de la carpeta del feature, tipadas `as const`. Si el negocio quiere editarla sin deploy → base de datos vía remote function; si 3+ features la importan → `#lib`.
- **Schemas (zod, único validador)**: inline en `data.remote.ts` por default. Se extraen a `schemas.ts` cuando un componente cliente también los necesita (validación `preflight`) — son isomórficos a propósito: nunca se exportan desde `data.remote.ts` ni desde un `.server.ts`.

## Frontera entre features

- `data.remote.ts` es la **API pública** del feature: cualquier feature puede importar sus remote functions (traen guard adentro, el cliente recibe stubs, la deduplicación hace gratis el uso compartido).
- Todo lo demás es **privado** mientras lo use un solo feature. Con un segundo consumidor, ese feature importa desde la carpeta del primero; con el tercero, el código se mueve a `src/lib` (regla 3+).

## Lo permitido en `src/lib` (excepciones taxativas)

| Que | Donde | Criterio |
| --- | --- | --- |
| Componentes shadcn-svelte | `src/lib/components/ui/` | Librería compartida, nunca del feature |
| Región aislada | `src/lib/components/Region.svelte` | Boundary con nombre que usa toda pantalla (`regiones-y-telemetria.md`) |
| Estilos globales / tokens | `src/app.css` | Paleta y tokens semánticos |
| Conexión y schema de DB | `src/lib/server/db/` | Infra compartida |
| Auth | `src/lib/server/auth.ts` o `guards.ts` | Infra compartida (`requireUser`/`requirePermission`) |
| Transversales genuinos | `src/lib/server/` o `src/lib/` | logger, format, helpers usados por 3+ features SIN lógica de negocio de ningún feature |

Test rápido: si la función conoce reglas de UN feature, NO es transversal — vive en
la carpeta del feature. Si la usan 3+ features y es genérica (formatear fecha,
loggear, validar sesión), va en `src/lib`.

Prohibiciones que se mantienen siempre:
- Ningún `*.remote.ts` bajo `src/lib/`: vive en la carpeta de ruta de su feature.
- UN archivo remote por feature (`data.remote.ts` en el layout plano); partirlo recién cuando
  el tamaño lo exija de verdad.
- El código server-only que no es remote lleva sufijo `.server.ts` (`pdf.server.ts`,
  `calculos.server.ts`); un import accidental desde un componente hace fallar el build.
- Sin capa service para CRUD simple: remote function consulta Drizzle directo.

## Tolerancia legacy

Proyectos existentes pueden tener features con un layout anterior: bajo
`src/lib/features/<feature>/` o con `<feature>.remote.ts` suelto. Regla:

- **Editar un feature legacy**: OK — seguir el patrón interno que ese feature ya usa.
  No migrar de layout como parte de un fix/feature chico (eso es un issue propio).
- **Crear un feature NUEVO**: SIEMPRE con el layout de arriba. Prohibido crear features
  nuevos bajo `src/lib/features/`.
- Migrar un legacy al layout canónico es una tarea explícita, nunca un efecto colateral.

## Documentación del feature (solo si hay un porqué)

La documentación no es obligatoria. Se escribe cuando hay una decisión o un porqué que el
código no explica (regla de negocio no obvia, atajo deliberado con su techo y camino de mejora,
problema conocido). Va en `README.md` o `docs/` de la carpeta del feature, según el repo. Es el
lugar de lo que en otro proyecto sería un comentario en el código. No repite lo que el código
ya dice (lista de remote functions, tablas). No existe changelog local: git es el changelog
(`git log --follow src/routes/<feature>/`).

Al debuggear un feature, leer su documentación si existe ANTES de grep/exploración. Al modificar
un feature que ya la tiene, actualizarla en el mismo PR si el cambio invalida lo que dice.

## Checklist de conformidad (para review — b6 Area 2)

1. Archivos nuevos del feature dentro de `src/routes/<feature>/`, con el layout del repo (o
   el legacy que ya habitaba, si la tarea edita un legacy). Cada archivo que no es `+page.svelte`
   ni `data.remote.ts` corresponde a una fila de la tabla de «Estructura».
2. Nada nuevo bajo `src/lib/features/`; ningún `*.remote.ts` bajo `src/lib/`.
3. Manejo de datos NUEVO solo en el archivo remote del feature; SQL-first (sin ninguna de las
   «Señales de revisión» de `sql-first.md`); sin `+page.server.ts` ni `+layout.server.ts` nuevos, sin `load` y sin form actions (un `+page.ts` solo con opciones de página se admite).
4. Todo lo agregado a `src/lib` cae en una fila de la tabla de excepciones o lo usan 3+ features
   (si no: mover al feature).
5. Sin duplicados: la función nueva no re-implementa un helper existente.
6. Sin código muerto: exports nuevos tienen consumidor; helpers que quedaron sin
   callers tras el cambio se eliminan.
7. Código server-only que no es remote lleva sufijo `.server.ts`. Archivos nuevos en `.ts`,
   nunca `.js`.
8. Tests dentro del feature, junto al archivo que prueban o en su `tests/` si el repo usa ese layout.
9. Toda carpeta de ruta con `.svelte` o `*.remote.ts` tocados tiene su `*.e2e.ts` (propio o del feature).
10. Todo `await` de datos en un `.svelte` está dentro de `<Region>` o de un `<svelte:boundary>` con `failed`.
11. Toda tabla es `<DataTable>` de `@bnexchile/data-table`, con función remota conforme y modo declarado (ver «Pantallas con tabla»).
