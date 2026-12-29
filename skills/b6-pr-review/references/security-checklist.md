# Checklist de Seguridad para PR Review

Las reglas canónicas viven inline en SKILL.md (Area 3: tabla por clasificación + lista "Para TODO el diff"). Este archivo trae los ejemplos de código y los detalles que la tabla no repite (formato de permisos, mapeo operación → permiso, apéndice).

## 1. Archivos +page.server.ts y +layout.server.ts

Un archivo NUEVO de este tipo es BLOCKER por sí mismo: los datos llegan por remote functions y el guard de página vive en `hooks.server.ts`. En un archivo antiguo que el PR edita, el `load` verifica la sesión antes de devolver datos:

```typescript
export async function load({ locals }) {
  if (!locals.user) error(401, 'No autenticado', { code: 'AUTH_REQUIRED' })
  // ...
}
```

## 2. Remote Functions (`data.remote.ts`)

Ejemplos de `requireUser()` / `requirePermission()` como primera operación (regla: tabla del Area 3):

```typescript
// CORRECTO — con permiso unitario
export const get_informes = query(async () => {
  requirePermission('leer:informe')
  return listInformes()
})

// CORRECTO — solo autenticación (datos propios del usuario)
export const get_mi_perfil = query(async () => {
  const user = requireUser()
  return getPerfil(user.id)
})

// INCORRECTO — sin verificación
export const get_datos = query(async () => {
  return listDatos() // cualquier visitante puede llamar esto
})
```

Además del guard: autorizar el recurso contra la sesión (`id`, `userId`, `tenantId` y campos ocultos del cliente son entrada no confiable; la restricción de acceso va en el `WHERE`), validar argumentos con schema y devolver solo los campos que usa la interfaz. Reglas completas y pruebas a ejecutar: secciones "Autenticación y autorización" y "Criterios de revisión" de `../../b2-build-feature/references/remote-functions.md`.

### Formato de permisos

- Formato: `verbo:sustantivo` (ej: `leer:documento`, `crear:post`, `editar:tarea`)
- El verbo describe la acción: leer, crear, editar, eliminar, aprobar, exportar
- El sustantivo describe la entidad

### Mapeo operación → permiso

| Operación | Tipo remote function | Permiso esperado   |
| --------- | -------------------- | ------------------ |
| Listar    | query                | leer:[entidad]     |
| Ver       | query                | leer:[entidad]     |
| Crear     | form / command       | crear:[entidad]    |
| Editar    | form / command       | editar:[entidad]   |
| Eliminar  | command              | eliminar:[entidad] |
| Acciones  | command              | [accion]:[entidad] |

## 3. API Endpoints (+server.ts)

Ejemplos de auth vía `locals.user` o API key (regla: tabla del Area 3):

```typescript
// Con sesión
export async function GET({locals}) {
  if (!locals.user) error(401, 'No autenticado', { code: 'AUTH_REQUIRED' })
}

// Con API key
export async function POST({request}) {
  const apiKey = request.headers.get('x-api-key')
  if (apiKey !== env.API_KEY) error(401, 'API key inválida', { code: 'INVALID_API_KEY' })
}
```

## 4. Errores estructurados

Mensaje para el usuario y código estable (regla: lista "Para TODO el diff"):

```typescript
error(401, 'No autenticado', { code: 'AUTH_REQUIRED' })
error(403, 'Sin permiso', { code: 'FORBIDDEN' })
error(404, 'No encontrado', { code: 'NOT_FOUND' })
```

## 5. Datos sensibles

- No registrar tokens, passwords ni API keys, ni el cuerpo de una petición.
- `handleError` devuelve un mensaje genérico y un `errorId`; nunca `error.message` ni el stack de un error inesperado (`../../b2-build-feature/references/regiones-y-telemetria.md`).
- Secretos desde `$app/env/private`, nunca en el código ni en un archivo que el cliente importa.

## 6. Estado compartido en servidor

Ejemplo del data leak (regla: lista "Para TODO el diff"):

```typescript
// MAL: este array se comparte entre TODOS los requests de todos los usuarios
let cache: Item[] = []

export const get_items = query(async () => {
  requireUser()
  if (cache.length === 0) cache = await fetchItems()
  return cache // filas de un usuario servidas a otro
})
```

Si necesitas caché, usar un mecanismo explícito y seguro.

## Apéndice: Patrones de referencia

Variante de `requirePermission` cuando la operación acepta cualquiera de varios permisos:

```typescript
function requireAnyPermission(...permisos: string[]) {
  const {locals} = getRequestEvent()
  if (!locals.user) {
    error(401, 'No autenticado', { code: 'AUTH_REQUIRED' })
  }

  const userPermisos = locals.permissions?.profilePermissions ?? []
  if (!permisos.some(p => userPermisos.some(up => up.permiso === p))) {
    error(403, `Requiere uno de: ${permisos.join(', ')}`, { code: 'FORBIDDEN' })
  }
  return locals.user
}
```
