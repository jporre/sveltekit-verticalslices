# Formularios: `form` remoto con campos shadcn

El formulario base (crear, editar, cancelar, errores) es el ejemplo de `../SKILL.md`. Este archivo cubre los campos. Los patrones de este archivo se probaron en un navegador con SvelteKit 3.7.0 y Svelte 5.63.0.

Nunca form actions, `use:enhance` ni `$app/forms`. Nunca un `name` escrito a mano: lo genera `.as(...)`.

## 1. Control nativo primero

Un control nativo no necesita nada más que `.as(...)`: lleva el valor, el `name`, `aria-invalid` y vuelve a su valor inicial con `reset`. `Input` y `Textarea` de shadcn reenvían el spread a un control nativo.

| Dato | Control | Schema |
| --- | --- | --- |
| Texto, email, URL, teléfono | `<Input {...f.fields.nombre.as('text', valor)} />` | `z.string().min(1, 'Nombre requerido').max(120)` |
| Número | `<Input {...f.fields.monto.as('number', valor)} />` | `z.number().min(0)` |
| Fecha | `<Input {...f.fields.vence.as('date', valor)} />` | `z.iso.date('Fecha requerida')` |
| Opción de una lista | `<select {...f.fields.estado.as('select', valor ?? 'abierto')}>` | `z.enum([...])` |
| Sí o no | `<input {...f.fields.activo.as('checkbox', valor)} />` | `z.boolean().default(false)` |
| Una de pocas opciones | `{#each opciones as o (o)}<input {...f.fields.plan.as('radio', o, valor === o)} />{/each}` | `z.enum([...])` |
| Archivo | `<input {...f.fields.adjunto.as('file')} />` y `enctype="multipart/form-data"` en el `<form>` | `z.file()` con tamaño y tipo |

- Un `select` siempre lleva valor inicial, o una primera opción vacía con su mensaje en el schema. Sin eso el envío falla la validación sin aviso claro.
- Un checkbox sin marcar no envía valor: el schema lleva `.default(false)`. Un grupo de casillas (`.as('checkbox', valor)` sobre un campo arreglo) sin marcar tampoco: el mensaje va en `z.array(z.string(), 'Elige al menos uno')`.
- `.as()` ya entrega `aria-invalid`. No se pone a mano en un control nativo.
- Un campo sensible lleva prefijo `_` (`_password`): SvelteKit no lo repuebla.

## 2. Control shadcn que no es nativo: input oculto y `$derived`

`Select`, `Checkbox`, `RadioGroup`, `Switch` y `Calendar` de shadcn pintan `button` y `div`: el formulario no ve su valor. El puente es siempre el mismo y tiene dos piezas: un input oculto que lleva el valor, y un `$derived` que parte del registro en edición.

```svelte
<script lang="ts">
  import * as Select from '#lib/components/ui/select/index.ts'

  let categoria = $derived(editando?.categoria ?? '')
</script>

<input {...formulario.fields.categoria.as('hidden', categoria)} />
<Select.Root type="single" bind:value={categoria}>
  <Select.Trigger aria-invalid={!!formulario.fields.categoria.issues()}>
    {categorias.find(c => c.value === categoria)?.label ?? 'Elige una categoría'}
  </Select.Trigger>
  <Select.Content>
    {#each categorias as c (c.value)}<Select.Item value={c.value}>{c.label}</Select.Item>{/each}
  </Select.Content>
</Select.Root>
```

- `$derived` y no `$state`: al cambiar `editando` (editar otro registro, cancelar) el control vuelve solo al valor que corresponde. Un `$derived` se puede asignar y enlazar con `bind:`.
- Después de un envío correcto en modo crear, `editando` no cambia: el valor se limpia a mano junto con `form.element.reset()` (`categoria = ''`).

| Control | Estado | Input oculto | Schema |
| --- | --- | --- | --- |
| `Select`, `RadioGroup` | `let plan = $derived(editando?.plan ?? '')` | `.as('hidden', plan)` | `z.enum([...], 'Elige un plan')` |
| `Checkbox`, `Switch` | `let activo = $derived(editando?.activo ?? false)` | `.as('hidden', String(activo))` | `z.stringbool()` |
| `Calendar` | `let vence = $derived(editando ? parseDate(editando.vence) : undefined)` | `.as('hidden', vence?.toString() ?? '')` | `z.iso.date('Fecha requerida')` |

`parseDate` y el tipo `DateValue` vienen de `@internationalized/date`; `toString()` entrega `YYYY-MM-DD`.

## 3. Errores

- Todo campo del schema muestra sus errores. Lo más corto: una lista al inicio del formulario.

  ```svelte
  {#each formulario.fields.allIssues() as issue}<p role="alert" class="text-destructive text-sm">{issue.message}</p>{/each}
  ```

  Por campo, debajo del control: `{#each formulario.fields.nombre.issues() as issue}…{/each}`.
- La lista de errores va sin clave en el `{#each}`: dos campos pueden traer el mismo mensaje y una clave repetida lanza.
- `issues()` y `allIssues()` devuelven `undefined` cuando no hay errores. `{#each}` lo acepta; `.issues().length` lanza. Para un booleano: `!!f.fields.x.issues()`.
- Un error de negocio que solo se conoce al ejecutar (`cliente duplicado`) es `invalid(issue.cliente('Ese cliente ya existe'))` dentro del handler: llega como error del campo.
- Un `error(...)` del handler se captura con `try/catch` alrededor de `form.submit()` y se avisa con `toast.error`. Sin `try/catch` la pantalla completa pasa a `+error.svelte`.
- Validación en el navegador antes de enviar, solo si mejora la experiencia: `formulario.preflight(schema)` con el schema en `schemas.ts`. El servidor valida siempre.

## 4. El botón de envío

```svelte
<Button type="submit" disabled={!!formulario.pending}>{formulario.pending ? 'Guardando…' : 'Guardar'}</Button>
```

Se deshabilita SOLO mientras hay un envío en curso. Nunca `disabled={!esValido}`: si el usuario no puede enviar, los errores nunca aparecen.

Varios botones de envío: un campo `accion: z.enum(['guardar', 'publicar'])` y `<button {...formulario.fields.accion.as('submit', 'publicar')}>`.

## 5. Formulario de varios pasos

Un solo `<form>` y un solo `form` remoto. Cada paso es un `<fieldset hidden={paso !== n}>`; los controles ocultos conservan su valor y se envían al final. La validación ocurre al enviar y un envío inválido lleva al primer paso con error. Ejemplo completo: `complex-features.md`.

## Antes de terminar

- [ ] Schema en el `form` del servidor; guard en la primera línea.
- [ ] Control nativo salvo que el diseño pida el componente shadcn.
- [ ] Cada control no nativo tiene su input oculto y su `$derived`.
- [ ] Todos los errores se pintan.
- [ ] El botón solo se deshabilita con `pending`.
- [ ] La prueba de navegador cubre: envío inválido, crear, editar con valores cargados y cancelar.
