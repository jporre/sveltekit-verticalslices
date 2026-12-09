# Verificación de una pantalla

La Fase 3 del `SKILL.md` es la fuente. En resumen:

1. Mientras editas: los tests de los archivos tocados.
2. `check-slice.sh` termina en `SLICE_CHECK ok`.
3. Con todo en commit: `bash "$PLUGIN_ROOT/scripts/local-ci.sh" . cambio`, una vez. Su última línea
   (`LOCAL_CI=...`) va en el cuerpo del PR.
4. Navegador: solo si el cambio es de interfaz y la sesión tiene servidor de desarrollo. Un
   subagente de un lote no lo hace.

Este documento es el cómo de la prueba en navegador con `agent-browser`. Usa el CLI, no las tools
MCP de Chrome: el CLI deja los PNG en disco; un screenshot vía MCP entra al contexto y se relee en
cada request de la sesión.

## Prueba en navegador

### Servidor de desarrollo de ESTE checkout

En un worktree, usa su `./dev.sh` (puerto propio), no `pnpm dev` (puerto del repo principal).
Un servidor viejo en el puerto puede servir otra rama. Comprueba que el proceso que escucha
corre en este checkout:

```bash
nohup ./dev.sh > dev-server.log 2>&1 &
lsof -a -p "$(lsof -tiTCP:<port> -sTCP:LISTEN | head -1)" -d cwd -Fn | grep '^n'   # debe ser $(pwd)
```

### Navigate to the page

```bash
agent-browser open http://localhost:<port>/[country]/<feature>
```

### Check for errors

```bash
# Get a snapshot of the page state
agent-browser snapshot -i
```

Look for:

- Page loads without blank screen
- No JavaScript errors in browser console
- No server errors in the dev server log (dev-server.log)

### Test operations

**List/Read:**

```bash
agent-browser snapshot
# Verify data appears in the table/list
```

**Create:**

```bash
# Fill form fields
agent-browser fill @e<ref> "Test Item"
agent-browser fill @e<ref> "100"
# Submit
agent-browser click @e<ref>  # the submit button
# Verify new item appears
agent-browser snapshot
```

**Edit:**

```bash
# Click edit button on an item
agent-browser click @e<ref>
# Verify form pre-populates
agent-browser snapshot
# Modify and save
agent-browser fill @e<ref> "Updated Name"
agent-browser click @e<ref>  # submit
agent-browser snapshot
```

**Delete:**

```bash
agent-browser click @e<ref>  # delete button
# Handle confirm dialog if present
agent-browser click @e<ref>  # confirm
agent-browser snapshot
# Verify item removed
```

### Check server terminal

Look at the dev server log (dev-server.log) for:

- Unhandled promise rejections
- Database connection errors
- Permission/auth errors
- 500 responses

## Corregir y repetir

Si algo falla: corrige, corre de nuevo los tests de los archivos tocados y repite la prueba.

## Common Issues and Quick Fixes

| Symptom                                        | Likely Cause                        | Fix                                                |
| ---------------------------------------------- | ----------------------------------- | -------------------------------------------------- |
| Blank page                                     | Missing route file                  | Create `+page.svelte` in the feature route folder  |
| 401 error                                      | Auth check in remote fn             | Ensure user is logged in, or check `requireUser()` |
| Type error in template                         | Wrong property name                 | Check `InferSelectModel` types match DB columns    |
| Form doesn't submit                            | Missing `enhance()` or wrong spread | Use `{...form.enhance(...)}` pattern               |
| Form submits but list doesn't update           | Missing server refresh              | `get_items(<args>).refresh()` inside the `form`    |
| Select doesn't work                            | Using `Select.Value`                | Use `<Select.Trigger placeholder="..." />` instead |
| `on:click` warning                             | Svelte 4 syntax                     | Change to `onclick`                                |
| Import error for shadcn                        | Named import                        | Use `import * as X from '...'`                     |
| Data not refreshing after delete               | Missing server refresh              | `get_items(<args>).refresh()` inside the `command` |
| Console: "Cannot read properties of undefined" | Query returned null                 | Add null check or `?? []` fallback                 |
| Infinite loop in $effect                       | Using $effect for derived state     | Replace with `$derived()`                          |

## Antes de reportar

- [ ] Tests de los archivos tocados en verde.
- [ ] `SLICE_CHECK ok`.
- [ ] `LOCAL_CI=pass` con `sha=` igual al último commit, copiada en el cuerpo del PR.
- [ ] Documentación del feature escrita o actualizada solo si hay un porqué que el código no explica.
- [ ] Si hubo prueba en navegador: la página carga sin errores de consola ni del servidor, cada operación funciona y un formulario se probó en modo crear y editar.
- [ ] SK3 (`SK_MAJOR=3`): puntos aplicables de "Criterios de revisión" en `sveltekit-3-remote-functions.md` comprobados (sin sesión, id de otro usuario, cambio de slug/filtro sin recarga, refresco tras mutación).
- [ ] El reporte dice qué se probó y qué no.
