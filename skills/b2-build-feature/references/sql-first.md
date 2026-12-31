# SQL-first: PostgreSQL procesa, SvelteKit entrega, Svelte reacciona

Fuente única de cómo un feature obtiene y procesa sus datos. b2 la sigue al construir y b6 al revisar.

## El recorrido

1. **La pantalla define la forma.** Antes de escribir SQL, anota qué muestra la pantalla y con qué estructura: indicadores, series, ranking, detalle paginado.
2. **Una consulta arma esa forma.** PostgreSQL filtra, une, agrega, ordena, pagina y entrega el resultado listo para pintar.
3. **Una `query` la entrega.** Guard, validación zod de los filtros, la consulta y el retorno tal cual.
4. **La página la lee con `$derived(await ...)`.** Los filtros son `$state`. Cuando un filtro cambia, Svelte vuelve a pedir.

Son dos archivos: `data.remote.ts` (pasos 2 y 3) y `+page.svelte` (paso 4).

**La meta nunca es una consulta compleja.** La meta es el menor costo total: procesamiento, datos transferidos, viajes entre capas y tiempo que percibe el usuario. Entre dos consultas que cumplen, gana la más simple.

| Responsabilidad | Dónde |
| --- | --- |
| Filtrar, unir, ordenar, paginar, transformar | PostgreSQL |
| Totales, promedios, porcentajes, percentiles, rankings, tendencias | PostgreSQL |
| Búsqueda de texto y similitud | PostgreSQL y sus extensiones |
| Guard, validación de entrada, transacción, refresco | Remote function |
| Caché y deduplicación de lecturas | `query()` de SvelteKit |
| Estado de filtros y reactividad | Runas de Svelte 5 |
| Formato de presentación (fecha, moneda) e interacción | Componente Svelte |

## La página: los filtros son estado

```svelte
<script lang="ts">
  import Region from '#lib/components/Region.svelte'
  import { get_indicadores } from './data.remote.ts'

  let sede = $state<string | null>(null)
  let periodo = $state(2026)
  let especialidad = $state<string | null>(null)
</script>

<Region nombre="indicadores">
  {const indicadores = $derived(await get_indicadores({ sede, periodo, especialidad }))}
  <p>{indicadores.total} solicitudes, {indicadores.variacion_pct ?? '—'}% contra el período anterior</p>
</Region>
```

- La caché es de `query()`: los mismos argumentos dan la misma instancia y una sola petición, aunque la lean varios componentes. `$derived` aporta la reactividad.
- El dato remoto se lee como una variable local. Si a la pantalla le falta un valor, se agrega a la consulta.
- Una query por juego de argumentos: lo que cambia junto, viaja junto. Un detalle con paginación propia es otra `query`, para que cambiar de página no recalcule los indicadores.
- Un campo de texto libre actualiza el filtro al confirmar (`onchange` o Enter) o con una espera corta. Un filtro por tecla es una petición por tecla.
- Estados de espera y error: cada bloque en su `<Region>` (`regiones-y-telemetria.md`).

## La consulta: qué herramienta para qué necesidad

| La pantalla necesita | En SQL |
| --- | --- |
| Varios conteos o sumas con condiciones distintas | `count(*) filter (where ...)`, `sum(x) filter (where ...)` en una pasada |
| Porcentaje, promedio, mínimo, máximo | En el `select`: `round(100.0 * a / nullif(b, 0), 1)` |
| Mediana y percentiles | `percentile_cont(0.9) within group (order by x)` |
| Ranking, acumulado, promedio móvil | Funciones de ventana: `rank() over (...)`, `sum(x) over (order by ...)`, `avg(x) over (... rows between 2 preceding and current row)` |
| Comparar con el período anterior | `lag()` y `lead()` |
| Subtotales y total general | `grouping sets`, `rollup`, `cube` |
| Total de filas junto con la página | Subconsulta escalar con el mismo filtro: `(select count(*) from t where ...)`, en Drizzle `db.$count(tabla, where)`. Medido sobre 666.000 filas filtradas: 20 ms, contra 260 ms de `count(*) over()` |
| Los N más recientes de cada grupo | `lateral join` con `limit` |
| Jerarquías | CTE recursiva |
| Pasos intermedios con nombre | CTE encadenadas: `with a as (...), b as (...)` |
| Un objeto anidado por fila, o todo el tablero en una fila | `jsonb_build_object`, `jsonb_agg` |
| Leer JSONB guardado | Operadores `->`, `->>`, `@>`, JSONPath, `json_table` |
| Búsqueda de texto completo | `tsvector` y `tsquery` con índice GIN |
| Búsqueda tolerante a errores de tipeo | `pg_trgm` con índice GIN |
| Búsqueda semántica | Extensión `pgvector` |
| Regla que siempre debe cumplirse | Constraint, columna generada o índice único |

## Escribirla con Drizzle

- CRUD y listados: el builder tipado (`db.select`, `db.insert`, `db.update`).
- Lo que el builder no expresa: la plantilla `sql` de Drizzle. Como columna dentro del builder (`sql<number>\`count(*) filter (where ...)\``) o como consulta entera con `db.execute(sql\`...\`)`.
- Cada valor del cliente entra interpolado (`${periodo}`): Drizzle lo envía como parámetro. `sql.raw` es solo para texto fijo del código.
- Un filtro opcional es un fragmento condicional: `sede ? sql\`and sede_id = ${sede}\` : sql.empty()`.
- El tipo que retorna la `query` es el tipo de la pantalla. Con `db.execute` se declara ese tipo en `data.remote.ts`; con el builder se infiere.
- La forma del resultado de `db.execute` depende del driver. Con `postgres-js` es un arreglo de filas: `const [fila] = await db.execute(...)`. Con `node-postgres`, Neon o PGlite es un objeto: `const { rows: [fila] } = await db.execute(...)`. El ejemplo de abajo usa `postgres-js`.
- Dentro de `jsonb`, una fecha llega como texto ISO y un `numeric` como número. Formatea la fecha en la página.

## Ejemplo: un tablero sobre dos millones de solicitudes

Una petición devuelve total, mediana, percentil 90, variación contra el año anterior, distribución por estado, tendencia mensual con promedio móvil y las últimas 25 solicitudes. El navegador recibe solo esos resultados, sin importar cuántas filas procesó PostgreSQL.

```ts
import { query } from '$app/server'
import { sql } from 'drizzle-orm'
import { z } from 'zod'
import { db } from '#lib/server/db/index.ts'
import { requirePermission } from '#lib/server/auth.ts'

type Tablero = {
  total: number
  mediana_horas: number | null
  p90_horas: number | null
  variacion_pct: number | null
  por_estado: { estado: string; n: number }[]
  tendencia: { mes: string; n: number; promedio_movil: number }[]
  ultimas: { id: string; estado: string; creada_en: string }[]
}

const filtros = z.object({
  sede: z.uuid().nullable(),
  periodo: z.number().int().min(2000).max(2100),
  especialidad: z.uuid().nullable(),
})

export const get_indicadores = query(filtros, async ({ sede, periodo, especialidad }) => {
  requirePermission('ver:mantenimiento')
  const y_sede = sede ? sql`and sede_id = ${sede}` : sql.empty()
  const y_especialidad = especialidad ? sql`and especialidad_id = ${especialidad}` : sql.empty()

  const [fila] = await db.execute<{ tablero: Tablero }>(sql`
    with base as (
      select id, estado, creada_en,
             extract(epoch from resuelta_en - creada_en) / 3600 as horas
      from solicitudes
      where creada_en >= make_date(${periodo}::int, 1, 1)
        and creada_en <  make_date(${periodo}::int + 1, 1, 1)
        ${y_sede} ${y_especialidad}
    ),
    anterior as (
      select count(*) as n
      from solicitudes
      where creada_en >= make_date(${periodo}::int - 1, 1, 1)
        and creada_en <  make_date(${periodo}::int, 1, 1)
        ${y_sede} ${y_especialidad}
    ),
    resumen as (
      select count(*) as total,
             percentile_cont(0.5) within group (order by horas) as mediana_horas,
             percentile_cont(0.9) within group (order by horas) as p90_horas
      from base
    ),
    por_estado as (
      select estado, count(*) as n from base group by estado
    ),
    meses as (
      select date_trunc('month', creada_en)::date as mes, count(*) as n from base group by 1
    ),
    tendencia as (
      select mes, n,
             round(avg(n) over (order by mes rows between 2 preceding and current row), 1) as promedio_movil
      from meses
    ),
    ultimas as (
      select id, estado, creada_en from base order by creada_en desc limit 25
    )
    select jsonb_build_object(
      'total', r.total,
      'mediana_horas', round(r.mediana_horas::numeric, 1),
      'p90_horas', round(r.p90_horas::numeric, 1),
      'variacion_pct', round(100.0 * (r.total - a.n) / nullif(a.n, 0), 1),
      'por_estado', (select coalesce(jsonb_agg(e order by e.n desc), '[]') from por_estado e),
      'tendencia', (select coalesce(jsonb_agg(t order by t.mes), '[]') from tendencia t),
      'ultimas', (select coalesce(jsonb_agg(u order by u.creada_en desc), '[]') from ultimas u)
    ) as tablero
    from resumen r, anterior a
  `)
  return fila.tablero
})
```

## Rendimiento: se mide

- Una consulta nueva sobre una tabla que crece se verifica con `EXPLAIN (ANALYZE, BUFFERS)` y un volumen representativo. Si la base local tiene pocas filas, genera datos con `generate_series`. El plan y el tiempo van en el cuerpo del PR.
- En el plan, mira: recorrido secuencial de una tabla grande con un filtro selectivo, filas estimadas lejos de las reales, orden en disco y buffers leídos.
- El índice que la consulta necesita va en el schema y la migración del mismo cambio.

| Caso | Índice |
| --- | --- |
| Filtro y orden habituales | B-tree, con las columnas en ese orden |
| Solo una parte de las filas importa (`estado = 'abierta'`) | Parcial |
| El filtro usa una expresión (`lower(email)`) | Funcional |
| La consulta lee pocas columnas | De cobertura (`include`) |
| JSONB, texto completo, trigramas | GIN |
| Rangos, exclusión, geometría, vecinos más cercanos | GiST |
| Tabla enorme en orden de inserción (fechas) | BRIN |

- PostgreSQL 18 agrega skip scan de B-tree (un índice de varias columnas sirve aunque el filtro omita la primera; rinde cuando esa primera columna tiene pocos valores distintos), columnas generadas virtuales, entrada y salida asíncrona, construcción paralela de índices GIN y `uuidv7()`. Confirma la versión con `select version()` antes de depender de una de ellas.
- Vista materializada, preagregación y particionamiento entran cuando la medición los pide. La documentación del feature anota cómo se refrescan.

## Señales de revisión

Cada una es un hallazgo de b6 (Área 2). También sirven de autocontrol antes del commit.

- JavaScript que calcula sobre filas: `.filter`, `.reduce`, `.sort`, sumas, porcentajes o agrupaciones en `data.remote.ts` o en la página.
- Una consulta dentro de un ciclo.
- Varias consultas con los mismos filtros (`Promise.all` de conteos) donde una con `filter` o CTE entrega todo.
- Filas traídas para filtrarlas o paginarlas en el navegador.
- `select` sin columnas explícitas o sin límite sobre una tabla que crece.
- El resultado de una query copiado a `$state`.
- `sql.raw` o concatenación de texto con un valor del cliente: es inyección de SQL, BLOCKER.
- Una consulta nueva sobre una tabla grande sin plan medido en el PR.

Toda pantalla con tabla usa `@bnexchile/data-table` por medio del skill `bt1-data-table`: la consulta vive en `consulta.server.ts`, `data.remote.ts` la valida con `tableSchema`, y con MongoDB rige la misma regla (`bt1-data-table/references/mongodb.md`). Esas pantallas siguen la misma regla: la base resuelve filtros, orden, página y totales; solo un catálogo con ventaja medida se descarga completo (`bt1-data-table/references/modo.md`). La revisión de PR nombra las faltas así: `tabla-orden-en-navegador`, `tabla-suma-en-javascript`, `tabla-descarga-sin-autorizacion` y `tabla-client-sin-evidencia` (`b6-pr-review/references/table-rules.md`). Los indicadores que la pantalla muestre fuera de esa tabla siguen esta guía.
