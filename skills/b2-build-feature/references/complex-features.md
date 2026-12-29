# Features de 4 o más pantallas

El riesgo de un feature grande es terminar con todas las tareas marcadas y nada probado. La regla que lo evita: se construye **pantalla por pantalla**, y cada pantalla pasa su prueba de navegador antes de empezar la siguiente.

## Por pantalla, no por capa

Mal: todos los schemas, después todas las remote functions, después toda la interfaz. Cada capa compila sola y se rompe en la unión con la siguiente.

Bien:

```
Pantalla 1: lista
  → get_envios en data.remote.ts
  → +page.svelte con su región
  → envios.e2e.ts
  → browser-check.sh en verde
Pantalla 2: crear y editar
  → upsert_envio en el mismo data.remote.ts
  → formulario en la página o en EnvioForm.svelte
  → la prueba crece: crear, editar, cancelar
  → browser-check.sh en verde
```

1. Lista las pantallas que verá el usuario.
2. Ordénalas por dependencia: primero la entidad que no depende de otra.
3. Por cada pantalla: forma de los datos → remote functions de ESA pantalla → interfaz → prueba → verde.

En un lote de b10, cada pantalla es una tarea y un carril. Dos tareas que tocan el mismo `data.remote.ts` van en serie.

## Dónde va cada cosa

Todo queda dentro de la carpeta de ruta del feature.

| Situación | Dónde |
| --- | --- |
| Varias pantallas del feature | sub-rutas (`nuevo/`, `[id]/`) que importan `../data.remote.ts` |
| Tipos compartidos | `export type` desde `data.remote.ts`, o el retorno de la query |
| Schema que el cliente también usa (`preflight`) | `schemas.ts` |
| `data.remote.ts` pasa de 300 líneas o de 15 funciones | segundo archivo en la misma carpeta (`detalle.remote.ts`) |
| Lógica que no es SQL (un cliente HTTP, un generador de archivos) | `<nombre>.server.ts` junto al remote |
| Componente usado por dos pantallas del feature | `<Componente>.svelte` en la carpeta del feature |

Una interfaz o un patrón adaptador se extrae después de tener dos implementaciones que funcionan, no antes.

## Formulario de varios pasos

Un solo `<form>` y un solo `form` remoto. Cada paso es un `<fieldset hidden>`: los controles de los pasos ocultos siguen en el formulario, conservan su valor y se envían al final. «Siguiente» solo cambia de paso. La validación ocurre al enviar, y un envío inválido lleva al primer paso que tiene un error. Probado en un navegador con SvelteKit 3.7.0.

```svelte
<script lang="ts">
  import { create_envio } from './data.remote.ts'

  const pasos = [['nombre'], ['destino', 'campos']] as const
  let paso = $state(0)
</script>

<form
  {...create_envio.enhance(async form => {
    try {
      if (await form.submit()) {
        form.element.reset()
        paso = 0
      } else {
        paso = Math.max(0, pasos.findIndex(campos => campos.some(campo => create_envio.fields[campo].issues())))
      }
    } catch (e) {
      avisar(e)
    }
  })}
>
  {#each create_envio.fields.allIssues() as issue}<p role="alert">{issue.message}</p>{/each}

  <fieldset hidden={paso !== 0}>
    <label>Nombre <input {...create_envio.fields.nombre.as('text')} /></label>
  </fieldset>

  <fieldset hidden={paso !== 1}>
    <label>Destino <input {...create_envio.fields.destino.as('text')} /></label>
    {#each ['rut', 'monto'] as campo (campo)}
      <label><input {...create_envio.fields.campos.as('checkbox', campo)} /> {campo}</label>
    {/each}
  </fieldset>

  {#if paso > 0}<button type="button" onclick={() => paso--}>Atrás</button>{/if}
  {#if paso < pasos.length - 1}
    <button type="button" onclick={() => paso++}>Siguiente</button>
  {:else}
    <button disabled={!!create_envio.pending}>Crear</button>
  {/if}
</form>
```

- Los errores se pintan una vez, sobre los pasos, con `allIssues()`: así se ve también un error que no pertenece a un campo. `avisar` es el del ejemplo base de `../SKILL.md`.
- Un grupo de casillas sin marcar no envía el campo: el mensaje va en el arreglo, `z.array(z.string(), 'Elige al menos un campo')`.
- `validate({ all: true })` valida sin enviar, pero marca también los campos de los pasos siguientes. No se usa para avanzar.
- Edición: `create_envio.for(id)` y valores con `.as(tipo, valor)`, igual que en el formulario base.
- Un `command` con un objeto `$state` queda solo para datos que no se ingresan con controles de formulario, por ejemplo un editor de mapeo con arrastre.

## Antes de dar el feature por terminado

- [ ] Cada pantalla tiene su prueba de navegador y está en verde.
- [ ] Una prueba recorre el flujo completo: crear → listar → editar → ejecutar → ver el resultado.
- [ ] `svelte-autofixer` sin observaciones en cada `.svelte`.
- [ ] `SLICE_CHECK ok`, `LOCAL_CI=pass` y `BROWSER_CHECK=pass` sobre el último commit.
