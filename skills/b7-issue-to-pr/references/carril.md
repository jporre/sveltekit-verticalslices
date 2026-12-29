# Reglas de carril

Un carril es un agente que implementa una o más tareas en un worktree propio y entrega un PR.
El encargo de cada implementador cita este archivo; no lo copia.

## Trabajo

- Trabaja solo en el worktree que recibiste. El coordinador ya lo creó. No crees otro.
- Lee completo el archivo de la tarea antes de editar. Diff mínimo. No hagas refactor.
- Respeta el layout que el repo ya usa en esa carpeta de feature. No muevas archivos para "ordenar".
- Un commit por tarea, con `KEY-N` al inicio del mensaje. Cada cambio de comportamiento lleva su test junto al feature.
- Toda carpeta de ruta donde tocas un `.svelte` o un `*.remote.ts` lleva su prueba de navegador al día (`<feature>.e2e.ts`): el flujo completo de la pantalla, como dice `b2-build-feature/references/prueba-navegador.md`. Sin esa prueba el PR no pasa la revisión.
- Tope: 25 archivos por rama. Si la tarea pide más, haz la parte que cabe y dilo en el reporte.

## Verificación

- Una operación de varios pasos es un script con una línea final, no una serie de tool calls (tabla de scripts en `b2-build-feature/SKILL.md`, sección «Enfoque CodeMode»).
- Mientras editas: solo los tests de los archivos que tocaste (`pnpm test:unit related --run <archivos>`), `svelte-autofixer` sobre cada `.svelte` tocado y `check-slice.sh` hasta `SLICE_CHECK ok`.
- Antes del push, una vez, con todo en commit: `bash "$PLUGIN_ROOT/scripts/local-ci.sh" . cambio`.
  Llámalo con un límite de 10 minutos. Copia su última línea (`LOCAL_CI=...`) en el cuerpo del PR.
- Si esa línea dice `cache=1`, ese árbol ya pasó. No lo corras de nuevo con otro comando.
- Prueba en navegador. En b7 (una sola sesión) la corres tú después de `local-ci.sh`: `bash "$PLUGIN_ROOT/scripts/browser-check.sh" .` y copias su última línea (`BROWSER_CHECK=...`) en el cuerpo del PR.
  En un lote de b10 no la corres: el coordinador la corre con tu `.e2e.ts`, una a la vez, y te devuelve la falla si la hay. Por eso tu prueba usa solo selectores por rol y texto visible que tú mismo escribiste en la pantalla.
- Prohibido en un carril de b10: build, navegador, servidor de desarrollo, `./ci.sh completo`,
  los niveles `integracion` y `golive`, instalar dependencias, y procesos en segundo plano.

## Límites

- No toques `package.json`, el lockfile, migraciones ni archivos `.env*`. Si la tarea lo exige, dilo en el reporte y no lo hagas. Excepción en b7: la preparación de Playwright cuando la prueba de navegador responde `motivo=sin-playwright`.
- No hagas merge. No uses `--no-verify`. No lances subagentes.
- No escribas en Plan ni en GitHub issues. El coordinador lo hace con tu reporte.

## Cuando falta algo

Aplica una sola pregunta: ¿puedo terminar esto ahora, con el acceso que tengo, sin que una persona responda o haga algo?

- Sí: hazlo. Un arreglo pequeño que encuentres en un archivo que ya tocas va en el mismo commit.
- No, y existe una opción razonable que un `git revert` deshace: tómala y anótala en el reporte.
- No, y no existe esa opción (regla de negocio, cambio de esquema, permiso nuevo, credencial): haz la parte
  inequívoca, no adivines el resto, y escribe en el reporte la pregunta exacta y quién la responde.

## Reporte

Tu mensaje final es el reporte, de 25 líneas como máximo:

1. URL del PR.
2. Por tarea: `KEY-N hecha | parcial | omitida` y una frase en lenguaje de negocio.
3. La línea `LOCAL_CI=...` real. No escribas «verde» sobre algo que no corriste.
4. Las pruebas de navegador que escribiste o cambiaste, una ruta por línea. En b7, también la línea `BROWSER_CHECK=...`.
5. Preguntas para una persona, una por línea, con la tarea a la que pertenecen. Si no hay, no pongas la sección.

No incluyas «próximos pasos», recomendaciones ni ofertas.
