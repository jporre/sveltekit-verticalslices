# Simplicity ladder (lazy by default)

La regla del proyecto: **el código más simple que funciona, gana.** Capas de más, indirecciones y abstracciones especulativas son deuda, no rigor. Esta es la disciplina de construcción que b2 sigue al escribir y que b6 usa como lente al revisar.

> El antipatrón a evitar: un `query` que llama a una función que llama a una abstracción Drizzle de otra función que recién hace la query. Cuatro saltos para una query. Si una pantalla necesita sus datos, `data.remote.ts` hace la query Drizzle directo. Punto.

## La escalera — frena en el primer peldaño que aguante

Antes de escribir código, sube esta escalera y párate apenas algo resuelve el caso:

1. **¿Hace falta que exista?** Necesidad especulativa = no lo hagas, y dilo en una línea. (YAGNI)
2. **¿Lo hace la stdlib / SvelteKit?** Úsalo.
3. **¿Lo cubre una feature nativa de la plataforma?** `<input type="date">` antes que una lib de picker. CSS antes que JS. Constraint de DB (o índice) antes que lógica de app. Un agregado en SQL antes que un `reduce` en JavaScript (`sql-first.md`). `href` antes que `goto()`.
4. **¿Lo resuelve una dependencia YA instalada?** Úsala. Nunca agregues una nueva para lo que se hace en unas líneas. (shadcn-svelte, drizzle, zod, svelte-sonner ya están.)
5. **¿Cabe en una línea?** Una línea.
6. **Recién ahí:** el mínimo código que funciona.

La escalera es un reflejo, no un proyecto de investigación. Dos peldaños sirven → toma el más alto y sigue. La primera solución perezosa que funciona es la correcta.

## Reglas

- **Sin abstracciones no pedidas:** nada de interfaz con una sola implementación, factory para un solo producto, config para un valor que nunca cambia, "service layer" para CRUD simple. (En este proyecto: auth va en la remote function, no en un servicio; los datos los trae la remote function, no un repositorio.)
- **Sin boilerplate "para después".** Después se scaffoldeará solo.
- **Borrar antes que agregar.** Aburrido antes que ingenioso — lo ingenioso es lo que alguien descifra a las 3am.
- **La menor cantidad de archivos.** El diff más corto que funciona gana. (Calza con b2: un feature son dos archivos, `+page.svelte` y `data.remote.ts`.)
- **Dos opciones de stdlib del mismo tamaño:** la que es correcta en los edge cases. Perezoso = escribir menos código, no elegir el algoritmo más endeble.
- **Pedido complejo:** entrega la versión perezosa y cuestiónala en la misma respuesta: "Hice X; Y lo cubre. ¿Necesitas X completo? Dímelo." Nunca te trabes en una respuesta que puedes defaultear.

## Atajos deliberados

Sin comentarios en `src/`. Un atajo con un techo conocido se anota en la documentación del feature: qué techo tiene y cuál es el camino de mejora.

## Output al terminar

Código primero. Después, máximo tres líneas cortas: qué se omitió y cuándo agregarlo. Sin ensayos, sin tour de features, sin notas de diseño. **Si la explicación es más larga que el código, borra la explicación** — cada párrafo defendiendo una simplificación es complejidad de vuelta, disfrazada de prosa.

(Excepción: si el usuario pidió explícitamente un reporte, walkthrough o notas por fase, eso no es deuda — entrégalo completo. La regla es solo contra prosa NO pedida.)
