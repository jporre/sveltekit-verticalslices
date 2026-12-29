---
schema_version: 1
document_type: "agent-instructions"
title: "Remote functions: prácticas"
updated_at: "2026-12-29"
language: "es"
---

# Remote functions: prácticas

Reglas de seguridad, caché, formularios, SSR y producción para SvelteKit 3.7+ y Svelte 5.63+. El patrón de una pantalla y su ejemplo comprobado están en `../SKILL.md`. Este documento es la referencia que se consulta ante una duda concreta.

> **Uso dentro del plugin.** La tabla de sintaxis vieja contra vigente vive en `sintaxis-vigente.md`. El layout del feature es el de `slice-spec.md`: `+page.svelte` y `data.remote.ts`. Las regiones aisladas y la telemetría están en `regiones-y-telemetria.md`. No se crean `+page.server.ts`, `+layout.server.ts` ni form actions, y un `+page.ts` lleva solo opciones de página: el guard de página vive en `hooks.server.ts` y el de datos dentro de cada remote function.

## Antes de cambiar código

1. Leer `package.json`, lockfile, configuración Vite y convenciones existentes. Confirmar versiones instaladas, adaptador y entorno de ejecución.
2. Consultar [índice para LLMs](https://svelte.dev/docs/llms) y [documentación completa de Kit](https://svelte.dev/docs/kit/llms.txt) cuando se toque una API experimental o una migración. Leer la sección completa y sus advertencias. El texto comprimido puede omitir restricciones.
3. Aplicar reglas de la versión instalada. Si el proyecto sigue en v2, separar la migración de la funcionalidad solicitada. No mezclar recetas v2 y v3.
4. Usar remote functions para datos de interfaz. No introducir `load`, form actions tradicionales ni endpoints HTTP que dupliquen una remote function. Reservar `+server.ts` para contratos HTTP reales, como webhooks, integraciones externas o descargas que requieren control de respuesta.

Las APIs experimentales pueden cambiar incluso entre versiones menores. Conservar lockfile y revisar cambios antes de actualizar. Las reglas de seguridad de esta guía son obligatorias. Las optimizaciones requieren un caso concreto y medición.

## Base de v3

Fuente: [migración a SvelteKit 3](https://svelte.dev/docs/kit/migrating-to-sveltekit-3).

- La guía v3 consultada exige Node 22.17, TypeScript 6, Svelte 5.57.1, Vite 8.0.12 y `@sveltejs/vite-plugin-svelte` 7 como mínimos. Verificar requisitos al actualizar.
- Configurar en `vite.config.ts`, pasando opciones a `sveltekit`. `svelte.config.js` deja de admitirse. Opciones antes bajo `kit` pasan al nivel principal del plugin.
- Habilitar `experimental.remoteFunctions` y `compilerOptions.experimental.async`. Remote functions y expresiones `await` siguen siendo experimentales.
- Declarar alias `#lib` mediante `package.json#imports`. Usar extensiones de archivo en esos imports. `$lib` deja de generarse automáticamente.
- Usar `$app/state` en lugar de `$app/stores`, eliminado en v3. Usar `$app/env` en lugar de `$app/environment`.
- Definir variables en `src/env.ts` con `defineEnvVars` de `@sveltejs/kit/env`. Importar mediante `$app/env/private` o `$app/env/public`. Exponer únicamente variables declaradas con `public: true`.
- Extender `$app/tsconfig` y declarar `include` y `exclude`. No copiar la configuración generada de v2.
- Importar tipos de hooks desde `@sveltejs/kit/hooks` y tipos remotos desde `$app/server`.

Configuración mínima ilustrativa. Integrar con adaptador y opciones del proyecto:

```ts
import { sveltekit } from '@sveltejs/kit/vite';
import { defineConfig } from 'vite';

export default defineConfig({
  plugins: [
    sveltekit({
      experimental: { remoteFunctions: true },
      compilerOptions: { experimental: { async: true } }
    })
  ]
});
```

## Autenticación y autorización

Fuentes: [auth](https://svelte.dev/docs/kit/auth), [autenticación en remote functions](https://svelte.dev/docs/kit/remote-functions#Implications-for-authentication), [contexto de petición](https://svelte.dev/docs/kit/remote-functions#Using-getRequestEvent).

- Resolver sesión en `handle` y guardar identidad verificada en `event.locals`. Cada remote function privada debe invocar un guard dentro de su callback, antes de leer o modificar datos. Compartir el helper, no omitir su llamada.
- Autorizar cada recurso y operación, además de autenticar. Derivar identidad y permisos de sesión validada. Tratar `id`, `userId`, `tenantId`, roles y campos ocultos enviados por cliente como entrada no confiable. Incluir restricciones de acceso en consultas y escrituras de base de datos.
- Para proteger páginas en hooks, comparar `event.route.id`, que identifica la ruta resuelta. `pathname.startsWith('/admin')` puede admitir `/%61dmin`. Incluir grupos y parámetros reales del identificador al definir rutas públicas. Tratar `route.id === null` de forma explícita.
- Un guard de rutas no protege por sí solo remote functions. Tampoco protegen datos ocultar botones, redirigir desde componentes o comprobar sesión en un layout.
- Dentro de `query`, `query.batch` y `query.live`, acceder a `event.url`, `event.params` o `event.route` lanza un error. Pasar slug, filtros y demás dependencias de navegación como argumentos validados.
- Dentro de `form` y `command`, esos campos describen la página llamante y son manipulables. Nunca usarlos para decidir permisos. En peticiones de queries, `handle` ve la URL del endpoint remoto, no la página.
- Obtener `getRequestEvent()` antes del primer `await` para compatibilidad con entornos sin `AsyncLocalStorage`. Conservar los datos necesarios en variables locales de la petición.
- Un helper compartido con `command` debe producir `error(401, 'Sesión requerida')`, no `redirect`. Los comandos no admiten `redirect`. `query` y `form` sí pueden redirigir cuando corresponde.
- Páginas prerenderizadas y archivos estáticos no pasan por `handle`. Mantener datos privados fuera de ambas salidas.
- Usar cookies de sesión con `httpOnly`, `secure` en producción y `sameSite` apropiado. Mantener alcance de dominio y ruta mínimo compatible con la aplicación. Para borrarlas, usar el mismo alcance con que se crearon.
- Al cerrar sesión o cambiar cuenta, organización o permisos, descartar o actualizar datos privados ya mostrados. La caché del cliente no representa una nueva autorización del servidor. Probar navegación atrás y queries todavía activas.

## Elegir la remote function

Fuente: [remote functions](https://svelte.dev/docs/kit/remote-functions).

| Necesidad | API | Restricción |
| --- | --- | --- |
| Lectura dinámica | `query` | Sin escrituras ni efectos secundarios de negocio. |
| Lecturas simultáneas por clave | `query.batch` | Agrupar también trabajo de base de datos. |
| Formulario | `form` | Preferir por su funcionamiento sin JavaScript. |
| Mutación fuera de formulario | `command` | Invocar desde interacción, nunca durante renderizado. |
| Datos públicos estables entre despliegues | `prerender` | Resultado publicado como archivo estático. |
| Datos en tiempo real | `query.live` | Comprobar soporte operativo para conexiones persistentes. |

- Colocar módulos `*.remote.ts` en `src`, fuera de directorios `server`. El navegador importa wrappers generados y el callback corre en servidor. Colocar clientes de base de datos, credenciales y helpers privados en módulos `server`.
- Toda remote function exportada genera una vía HTTP invocable por un atacante. TypeScript no valida peticiones.
- Validar argumentos con Standard Schema, usando biblioteca ya instalada. Validar también límites de longitud, tamaño de listas, paginación y valores permitidos. Reservar `'unchecked'` para casos documentados con validación equivalente dentro del callback.
- Devolver campos explícitos que necesita la interfaz. La ejecución en servidor no vuelve privados los valores devueltos, ni los datos incluidos en HTML de SSR.
- Mantener exports de módulos remotos limitados a APIs admitidas por Kit. Si un esquema se comparte con cliente para validación previa, exportarlo desde un módulo común, no desde `.remote.ts`.
- La serialización usa `devalue`, no solo JSON. Admite tipos como `Date` y `Map`. Para tipos personalizados, consultar `transport`; no convertir todo a JSON por costumbre.
- Remote functions no permiten establecer headers de respuesta. Solo `form` y `command` permiten escribir cookies. Usar hooks o endpoints específicos cuando el contrato requiera control HTTP.

## Caché, concurrencia y actualizaciones

Fuentes: [deduplicación](https://svelte.dev/docs/kit/remote-functions#query-Deduplication), [batch](https://svelte.dev/docs/kit/remote-functions#query.batch), [single-flight mutations](https://svelte.dev/docs/kit/remote-functions#Single-flight-mutations), [estado en servidor](https://svelte.dev/docs/kit/state-management#Avoid-shared-state-on-the-server).

- La caché de `query` se identifica por argumentos serializados. En servidor se limita a la petición. En cliente, consumidores con los mismos argumentos comparten instancia mientras esté en uso. No equivale a una caché persistente ni a sincronización entre usuarios.
- Pasar todas las dependencias de navegación como argumentos. Si cambia filtro o slug, derivar la nueva query de esos valores. Evitar capturar el valor inicial en un `const` que queda obsoleto al navegar.
- Objetos, `Map` y `Set` usados como argumentos de `query` y `prerender` se ordenan para calcular clave de caché. Si el orden cambia el significado, usar un array.
- Aprovechar deduplicación antes de agregar stores o una segunda biblioteca de caché. No copiar resultados a `$state` si basta con leer la query. Una query se puede esperar con `await` en cualquier contexto (componente, event handler, callback asíncrono) y comparte instancia con los demás consumidores: un handler que hace `await getItems()` no produce otra petición.
- Usar `query.batch` para listas con consultas por fila. El callback recibe entradas agrupadas y devuelve una función que resuelve cada entrada. Una consulta por entrada dentro del batch conserva el problema N+1. Mantener autorización para cada recurso.
- Lanzar operaciones independientes antes de esperarlas. Medir solicitudes y consultas SQL. Dos `$derived(await ...)` consecutivos pueden producir un waterfall en su primera ejecución, aunque sus actualizaciones posteriores sean independientes.
- Después de una mutación, actualizar queries afectadas desde el callback servidor mediante `.refresh()` o `.set(resultadoValidado)`. Kit incorpora actualizaciones en la misma respuesta. Hacerlo después de confirmar la transacción.
- `form` refresca todo por defecto. `command` no refresca automáticamente. Al llamar `.refresh()`, `.set()` o `.reconnect()` dentro de un `form`, se reemplaza el refresco global. Incluir todas las listas, detalles y contadores afectados.
- Refrescar la instancia con argumentos exactos. Actualizar `getItems()` no actualiza `getItems({ filter: 'active' })`. Si el servidor no conoce los argumentos (filtros de la pantalla), el cliente pide las instancias: `miCommand(args).updates(getItems)` en un `command`, `form.submit().updates(getItems)` dentro de `.enhance` en un `form`. `.updates` acepta la función (todas sus instancias activas), una instancia `getItems(args)` o una instancia con `.withOverride(...)`. El servidor responde con `await requested(getItems, N).refreshAll()`.
- Toda instancia pedida con `.updates` debe quedar atendida en el servidor: `refresh()`, `set(...)`, `reconnect()` en una live query, o `ignore()`. Una instancia sin atender queda en estado de error en el cliente, igual que las que superan el límite `N`. Para decidir por instancia, recorrer `for (const { arg, query, ignore } of requested(getItems, N))`: `arg` es el argumento ya validado y `query` está ligada a la clave de caché del cliente. `ignoreAll()` descarta todas las que caben en el límite. `N` es obligatorio porque la lista la controla el cliente: elegir el peor caso real de la pantalla, no `Infinity`.
- Usar `.withOverride(...)` para actualización optimista cuando mejore interacción y exista recuperación ante fallo. El servidor sigue decidiendo resultado y permisos. Deshabilitar botones no evita duplicados externos, usar transacción o idempotencia cuando el negocio lo requiera.
- Reservar `refreshAll()` para cambios globales, por ejemplo sesión. En v3 reemplaza `invalidateAll()` y conserva `page.state`.
- Compartir pool de base de datos es válido. Compartir usuario actual, sesión, permisos o resultados privados en variables de módulo causa fugas entre peticiones. Usar `locals` o contexto por componente.

## Formularios

Fuente: [form](https://svelte.dev/docs/kit/remote-functions#form).

- Usar `<form {...miFormulario}>` y atributos generados con `miFormulario.fields.campo.as('text')`. En v3, un campo con `name` escrito manualmente provoca rechazo de la entrega.
- Usar API `.enhance(...)` de la instancia remota. No mezclarla con `use:enhance` de `$app/forms`, destinado a form actions tradicionales.
- En `.enhance`, invocar `form.submit()` dentro de `try/catch` y tratar su resultado booleano. Restablecer con `form.element.reset()` solo tras éxito. El formulario personalizado no se limpia automáticamente. Sin `try/catch`, un error del handler reemplaza la pantalla completa por `+error.svelte`; con `try/catch`, la pantalla sigue viva y el handler avisa con `toast.error`.
- Usar `.for(id)` para una instancia por registro: en un formulario por fila y en el modo edición de un formulario compartido (`const f = $derived(editando ? upsert_x.for(editando.id) : upsert_x)`). Cada instancia conserva sus valores, errores y estado pendiente. `for(id)` envía ese valor como campo `id` al handler cuando el formulario no lo trae: no hace falta un input oculto, y no se usa `for` para crear. El valor de cada control se pasa como segundo argumento: `f.fields.descripcion.as('text', item.descripcion)`.
- `.as(tipo, valor)` fija el valor que se pinta y el valor al que vuelve el control con `reset`. Es obligatorio en `radio`, `submit` y `hidden`, y en un `checkbox` que es una opción de un campo array. En `radio` y en ese `checkbox` el segundo argumento identifica la opción, y el estado marcado va en un tercero: `.as('radio', opcion, actual === opcion)`, `.as('checkbox', tag, tags.includes(tag))`. `file` no se puede poblar así. Un `select` sin ese valor inicial queda sin opción elegida en el estado del formulario y el envío falla la validación: `.as('select', valorInicial)`, o una primera opción vacía con su mensaje en el esquema.
- `fields.campo.value()` no refleja el valor pasado a `.as(tipo, valor)` hasta que el usuario edita o envía. `fields.set({...})` escribe en el estado del formulario desde código; sirve para un valor calculado, no para cargar un registro a editar: un botón `type="reset"` no borra lo que `set` cargó (comprobado en el navegador). Para editar: `.for(id)` y `.as(tipo, valor)`.
- Varios botones de envío en un formulario: agregar un campo al esquema, por ejemplo `accion: z.enum(['guardar', 'publicar'])`, y enlazar cada botón con `{...f.fields.accion.as('submit', 'guardar')}`. El handler lee `accion`.
- Prefijar campos sensibles con `_`, por ejemplo `_password`, para impedir que Kit los repueble en respuestas de validación sin JavaScript. Esto no los cifra ni sustituye HTTPS. Excluirlos también de resultados y logs.
- Los checkboxes sin marcar no envían valor. El esquema debe dar el valor por defecto, no solo marcar el campo como opcional: `z.boolean().default(false)`. Selecciones múltiples vacías llegan como `undefined`: normalizar según contrato, por ejemplo `z.array(...).default([])`. Un checkbox que debe estar marcado (aceptar términos) usa `z.literal(true)`.
- Usar `invalid(...)` de `@sveltejs/kit` para errores de validación de negocio que solo se conocen al ejecutar la operación. Lanza igual que `error` y `redirect`. El handler recibe un segundo parámetro para crear el issue de un campo con tipos: `async (data, issue) => { ... invalid(issue.cantidad('Sin stock')) }`. Un string suelto es un error del formulario completo y solo aparece en `fields.allIssues()`. La validación cliente mejora interacción, el servidor siempre vuelve a validar.
- Para validación cliente, usar `.preflight(esquema)` y mostrar `fields.campo.issues()` o `fields.allIssues()`. Ambos devuelven `undefined` cuando no hay errores o todavía no se validó: `{#each}` lo acepta, `.issues().length` lanza. `.as(...)` ya entrega `aria-invalid`. `.validate()` valida antes de enviar, por ejemplo en `oninput` u `onchange`, e ignora los controles que el usuario todavía no tocó; `.validate({ all: true })` los incluye. Todo campo del esquema debe mostrar sus errores: por campo, o una vez con `{#each f.fields.allIssues() as issue}` al inicio del formulario. Un error que no se pinta deja el envío sin efecto visible.
- En archivos, usar `multipart/form-data` y validar tamaño, tipo permitido y contenido en servidor. Acotar tamaño total de petición en infraestructura y adaptador.
- El retorno del handler queda en `miFormulario.result` y es efímero: se pierde al reenviar, navegar o recargar. Un error no controlado durante el envío renderiza el `+error.svelte` más cercano.
- Probar éxito, errores y redirect con JavaScript deshabilitado. Un `command` no ofrece esa degradación.

## SSR, reactividad y estados de espera

Fuentes: [await](https://svelte.dev/docs/svelte/await-expressions), [buenas prácticas Svelte](https://svelte.dev/docs/svelte/best-practices), [estado preservado](https://svelte.dev/docs/kit/state-management#Component-and-page-state-is-preserved).

- Leer con `await` directo en el componente, dentro de una región (`regiones-y-telemetria.md`). No mover la lectura a `onMount` o `$effect`: pierde deduplicación, estados de espera y el orden coordinado de las actualizaciones.
- Elegir límites de espera conscientemente. Una `<svelte:boundary>` con snippet `pending`, como `Region`, muestra ese snippet durante SSR y omite su contenido: los datos llegan por una llamada remota desde el navegador. Para contenido que debe estar en el HTML inicial (página pública), usar un boundary solo con `failed`.
- `pending` cubre espera inicial. Para actualizaciones posteriores, usar estado de la query o `$effect.pending()` según contexto. Tratar también fallos, resultado vacío y reintento.
- Boundaries no capturan fallos de event handlers. Manejar errores de comandos y de envíos en el handler correspondiente. Los errores que sí captura un boundary pasan por `handleError`, en servidor y en navegador, y llegan al snippet `failed` como `App.Error`.
- Usar `$derived` para valores calculados y `$state` para estado editable. Evitar efectos que copian un estado en otro. `$effect` no corre durante SSR.
- SvelteKit reutiliza páginas y layouts entre navegaciones. Usar `$derived` para valores dependientes de props o parámetros. Probar pasar entre dos registros de la misma ruta dinámica sin recargar.
- Para arrays grandes que solo se reemplazan, considerar `$state.raw`; evita proxies profundos. Reasignar array u objeto al cambiarlo. No agregar `$state` a datos que no necesitan reactividad.
- Usar claves estables de entidad en `{#each}`, nunca índice para listas editables. Reservar `{#key}` para reinicio deliberado, porque destruye y recrea su contenido.
- Filtro, pestaña, página y selección son `$state` de la página y viajan como argumentos de la query. No se sincronizan con la URL. Los datos de negocio viven en el servidor.

## Seguridad de entrega y producción

Fuentes: [migración v3](https://svelte.dev/docs/kit/migrating-to-sveltekit-3), [configuración](https://svelte.dev/docs/kit/@sveltejs-kit-vite), [módulos privados](https://svelte.dev/docs/kit/server-only-modules), [adapter-node](https://svelte.dev/docs/kit/adapter-node).

- Mantener CSRF activo. V3 elimina `csrf.checkOrigin`; excepciones se declaran con orígenes completos en `csrf.trustedOrigins`. No usar `'*'`. CSRF no sustituye autorización, límites de abuso ni verificación de firma en webhooks.
- Detrás de proxy, configurar origen público real con `paths.origin` cuando no pueda deducirse de headers confiables. En `adapter-node`, tiene precedencia sobre `ORIGIN`. No confiar en headers de IP o protocolo que clientes puedan insertar directamente.
- No servir respuestas privadas desde una caché pública o service worker. Revisar reglas de CDN para HTML autenticado y endpoints remotos. Excluir respuestas `no-store`, especialmente streams de `query.live`.
- Usar `prerender` solo para datos públicos que pueden permanecer hasta siguiente despliegue. Su caché del navegador persiste entre recargas. Declarar `inputs` para argumentos que crawler no descubre. `dynamic: true` habilita casos no prerenderizados, sin convertir los resultados estáticos en privados.
- Una página completamente prerenderizada no admite `query` dinámica. Separar catálogo público prerenderizado de aplicación privada servida por adaptador con servidor.
- Mantener secretos en módulos privados. Revisar también retornos, HTML, errores y logs, porque protección de imports no filtra valores devueltos. Sanitizar contenido no confiable antes de `{@html}`.
- Configurar CSP según recursos de la aplicación. Evitar permitir scripts arbitrarios para resolver errores de integración.
- Usar `error(status, mensaje, datosOpcionales)` en v3. `error` y `redirect` lanzan excepciones de control; no tragarlas en un `catch` genérico.
- `handleError` recibe también errores esperados en v3. Clasificar antes de alertar. Validación remota llega con `kind: 'validation'`; devolver mensaje seguro, registrar solo metadatos necesarios y redactados. `handleValidationError` fue eliminado. Hook completo con identificador de error: `regiones-y-telemetria.md`.
- Para redirects externos, permitir solo orígenes necesarios mediante opción `external`. Validar destinos de retorno; preferir rutas internas generadas con `resolve` de `$app/paths`.
- Probar límites de cuerpo, concurrencia, tiempos de espera y apagado con adaptador real. Incluir rate limiting para autenticación y operaciones costosas. Kit no resuelve límites de negocio mediante tipos.

## Optimizaciones según caso

Fuentes: [rendimiento](https://svelte.dev/docs/kit/performance), [enlaces](https://svelte.dev/docs/kit/link-options), [imágenes](https://svelte.dev/docs/kit/images), [live queries](https://svelte.dev/docs/kit/remote-functions#query.live).

- Medir build de producción, tamaño de JavaScript, latencia de datos y número de consultas SQL antes y después. Paginar en servidor y devolver columnas necesarias antes de agregar capas de caché.
- Cargar librerías grandes solo donde se usan. Optimizar imágenes con dimensiones explícitas y formatos adecuados. Reservar carga prioritaria para contenido visible inicial y diferir imágenes fuera de pantalla.
- Usar enlaces nativos y `resolve` para rutas con base o parámetros. Usar `asset` para archivos estáticos. V3 elimina `base`, `assets` y `resolveRoute` de `$app/paths`.
- Precargar según intención real. `preload-data` no garantiza ejecutar queries del componente. Verificar comportamiento con remote functions y configuración de `forkPreloads`, experimental, antes de atribuirle mejora. Usar precarga de código cuando baste. Desactivar atributos con `"false"`, no `"off"` en v3.
- En `query.live`, SSR consume primer valor y cierra iterador; cliente comparte conexión mientras exista uso activo. Implementar limpieza de suscripciones al cerrarse y validar capacidad del adaptador y proxy para mantener streams.
- `query.live` usa `.reconnect()`, no `.refresh()`. No tratarlo como registro durable de eventos, porque consumidores lentos pueden recibir solo último valor pendiente. Para permisos revocables, comprobar cómo se corta o reautoriza una conexión ya abierta. La instancia expone `connected`; Kit reconecta solo con espera exponencial y al volver la red. Para consumir el stream desde código, `for await (const valor of getX())` comparte la misma conexión y entrega primero el último valor recibido.
- Tras despliegue, contemplar cliente antiguo con esquema remoto anterior. V3 actualiza `updated.current` también con llamadas remotas y otros eventos. Ofrecer recarga que preserve trabajo pendiente.

## Criterios de revisión

Antes de dar por terminado un cambio, verificar los puntos aplicables y reportar qué se comprobó:

- Invocar remote function sin sesión, con sesión vencida y con identificador de otro usuario u organización. Servidor debe rechazar acceso sin devolver datos ni escribir.
- Manipular argumentos y contexto de página. Autorización debe depender de sesión y recurso. Para guards de página, probar pathname codificado y rutas dinámicas.
- Cambiar slug, filtro y organización sin recarga completa. Datos deben corresponder a selección actual. Cerrar sesión y probar volver atrás.
- Confirmar actualización de lista, detalle y contadores tras mutación. Verificar solicitudes de red para no introducir un segundo viaje innecesario o refrescos globales.
- Probar formulario sin JavaScript, validación fallida, checkbox vacío, campos sensibles y envíos repetidos según riesgo de operación.
- Ejecutar `local-ci.sh . cambio` (tipos, lint y tests del cambio) y `browser-check.sh .` (navegador real). Agregar pruebas de seguridad y comportamiento proporcionales al cambio, no pruebas que solo repitan código.
- Probar CSRF contra build de producción, donde Kit aplica esa comprobación. Inspeccionar caché y origen detrás del proxy de despliegue.
- Reportar mediciones de rendimiento si se afirma una mejora. Indicar verificaciones que no pudieron ejecutarse.
