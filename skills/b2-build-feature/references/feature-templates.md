# Feature Templates

Copy-paste templates for common feature types. Replace `<feature>`, `<Feature>`, `<entity>`, `<Entity>` with your actual names.

A feature is two files in its route folder under `src/routes/`: `+page.svelte` and `data.remote.ts`.
The types of the screen are the return types of its queries, so there is no types file.
No `src/lib/features/` split, no thin wrappers.
Canonical layout spec (`$lib` exceptions, legacy tolerance): `slice-spec.md`. How the data is queried: `sql-first.md`.

## Template 1: Simple CRUD (List + Create + Edit + Delete)

The most common feature. One entity, one screen, two files.

### `src/routes/<feature>/data.remote.ts`

```typescript
import { query, form, command } from '$app/server'
import { z } from 'zod'
import { db } from '$lib/server/db'
import { ta<Entity> } from '$lib/server/db/schema'
import { desc, eq } from 'drizzle-orm'

import { requireUser } from '$lib/server/auth'  // guard transversal del repo

// List: only the columns the screen shows. A catalog that grows uses Template 2.
export const get_<entities> = query(async () => {
  requireUser()
  return db
    .select({ id: ta<Entity>.id, name: ta<Entity>.name })
    .from(ta<Entity>)
    .orderBy(desc(ta<Entity>.createdAt))
    .limit(200)
})

// Upsert (create + edit in ONE form)
const upsertSchema = z.object({
  id: z.string().optional(),
  // TODO: add your fields here
  name: z.string().min(1, 'Requerido'),
})

export const upsert_<entity> = form(upsertSchema, async (data) => {
  requireUser()
  if (data.id) {
    const [updated] = await db
      .update(ta<Entity>)
      .set(data)
      .where(eq(ta<Entity>.id, data.id))
      .returning()
    get_<entities>().refresh()
    return updated
  }
  const [created] = await db.insert(ta<Entity>).values(data).returning()
  get_<entities>().refresh()
  return created
})

// Delete
export const delete_<entity> = command(
  z.object({ id: z.string() }),
  async ({ id }) => {
    requireUser()
    await db.delete(ta<Entity>).where(eq(ta<Entity>.id, id))
    get_<entities>().refresh()
  },
)
```

### `src/routes/<feature>/+page.svelte`

The UI lives directly in `+page.svelte` and imports the colocated remote file:

```svelte
<script lang="ts">
  import { get_<entities>, upsert_<entity>, delete_<entity> } from './data.remote'
  import * as AlertDialog from '$lib/components/ui/alert-dialog'
  import * as Card from '$lib/components/ui/card'
  import * as Table from '$lib/components/ui/table'
  import { Button } from '$lib/components/ui/button'
  import { Input } from '$lib/components/ui/input'
  import { Label } from '$lib/components/ui/label'
  import { toast } from 'svelte-sonner'
  import Pencil from '@lucide/svelte/icons/pencil'
  import Trash from '@lucide/svelte/icons/trash-2'

  const items = $derived(await get_<entities>())
  let editingId = $state<string | null>(null)
  let deleteId = $state<string | null>(null)

  function startEdit(item: (typeof items)[number]) {
    editingId = item.id
    upsert_<entity>.fields.set({
      id: item.id,
      name: item.name,
      // TODO: set all fields
    })
  }

  async function confirmDelete() {
    if (!deleteId) return
    await delete_<entity>({ id: deleteId })
    deleteId = null
    toast.success('Deleted')
  }
</script>

<div class="space-y-6">
  <!-- Table -->
  <Card.Root>
    <Card.Header class="flex flex-row items-center justify-between">
      <Card.Title><Feature></Card.Title>
    </Card.Header>
    <Card.Content>
      {#if items.length === 0}
        <p class="text-muted-foreground py-8 text-center">No items yet</p>
      {:else}
        <Table.Root>
          <Table.Header>
            <Table.Row>
              <Table.Head>Name</Table.Head>
              <!-- TODO: add columns -->
              <Table.Head class="w-24"></Table.Head>
            </Table.Row>
          </Table.Header>
          <Table.Body>
            {#each items as item (item.id)}
              <Table.Row>
                <Table.Cell>{item.name}</Table.Cell>
                <!-- TODO: add cells -->
                <Table.Cell class="text-right">
                  <Button size="icon" variant="ghost" onclick={() => startEdit(item)}>
                    <Pencil class="h-4 w-4" />
                  </Button>
                  <Button size="icon" variant="ghost" onclick={() => (deleteId = item.id)}>
                    <Trash class="h-4 w-4" />
                  </Button>
                </Table.Cell>
              </Table.Row>
            {/each}
          </Table.Body>
        </Table.Root>
      {/if}
    </Card.Content>
  </Card.Root>

  <!-- Upsert Form -->
  <Card.Root>
    <Card.Header>
      <Card.Title>{editingId ? 'Edit' : 'Create'}</Card.Title>
    </Card.Header>
    <Card.Content>
      <form
        class="flex flex-col gap-4"
        {...upsert_<entity>.enhance(async (form) => {
          try {
            if (await form.submit()) {
              form.element.reset()
              toast.success(editingId ? 'Updated' : 'Created')
              editingId = null
            }
          } catch {
            toast.error('Error saving')
          }
        })}
      >
        <!-- The id travels only if an input carries it: without this, an edit creates a new row -->
        {#if editingId}
          <input {...upsert_<entity>.fields.id.as('hidden', editingId)} />
        {/if}
        <div class="grid gap-2">
          <Label for="name">Name</Label>
          <Input {...upsert_<entity>.fields.name.as('text')} id="name" placeholder="Name" />
        </div>
        <!-- TODO: add more fields -->

        <div class="flex gap-2">
          <Button type="submit">{editingId ? 'Update' : 'Create'}</Button>
          {#if editingId}
            <!-- type="reset" clears the values that startEdit loaded with fields.set -->
            <Button type="reset" variant="outline" onclick={() => (editingId = null)}>Cancel</Button>
          {/if}
        </div>
      </form>
    </Card.Content>
  </Card.Root>
</div>

<!-- Destructive confirmation: AlertDialog, never native confirm() (shadcn-ui.md) -->
<AlertDialog.Root open={!!deleteId} onOpenChange={(open) => { if (!open) deleteId = null }}>
  <AlertDialog.Content>
    <AlertDialog.Header>
      <AlertDialog.Title>Delete this item?</AlertDialog.Title>
    </AlertDialog.Header>
    <AlertDialog.Footer>
      <AlertDialog.Cancel>Cancel</AlertDialog.Cancel>
      <AlertDialog.Action onclick={confirmDelete}>Delete</AlertDialog.Action>
    </AlertDialog.Footer>
  </AlertDialog.Content>
</AlertDialog.Root>
```

That's the whole feature: one folder, `+page.svelte` + `data.remote.ts`. Copy the folder to reuse it elsewhere.

---

## Template 2: List with Filters + Detail Modal

For viewing items with search/filter and opening a detail view. PostgreSQL filters, orders,
pages and counts in one statement; the page only holds the filter state.

### Additional in `data.remote.ts`

```typescript
import { and, desc, eq, ilike } from 'drizzle-orm'
import { error } from '@sveltejs/kit'

const filterSchema = z.object({
  search: z.string().max(100).nullable(),
  status: z.enum(['active', 'inactive']).nullable(),
  page: z.number().int().min(1),
})
const PAGE_SIZE = 50

// One statement: the page of rows, and the total of the filtered set as a scalar
// subquery (db.$count). `and()` skips the filters that are undefined.
export const get_<entities> = query(filterSchema, async ({ search, status, page }) => {
  requireUser()
  const where = and(
    search ? ilike(ta<Entity>.name, `%${search}%`) : undefined,
    status ? eq(ta<Entity>.status, status) : undefined,
  )
  const rows = await db
    .select({
      id: ta<Entity>.id,
      name: ta<Entity>.name,
      status: ta<Entity>.status,
      total: db.$count(ta<Entity>, where),
    })
    .from(ta<Entity>)
    .where(where)
    .orderBy(desc(ta<Entity>.createdAt))
    .limit(PAGE_SIZE)
    .offset((page - 1) * PAGE_SIZE)

  return { items: rows, total: rows[0]?.total ?? 0, page_size: PAGE_SIZE }
})

// Single item detail
export const get_<entity> = query(
  z.object({ id: z.string() }),
  async ({ id }) => {
    requireUser()
    const item = await db.query.ta<Entity>.findFirst({
      columns: { id: true, name: true, status: true },
      where: (t, { eq }) => eq(t.id, id),
    })
    if (!item) error(404, { message: 'No encontrado', code: 'NOT_FOUND' })
    return item
  },
)
```

`ilike '%texto%'` over a table that grows needs a trigram GIN index, or full text search: see `sql-first.md`.

### Component pattern for filtered list

```svelte
<script lang="ts">
  import { get_<entities>, get_<entity> } from './data.remote'

  let search = $state<string | null>(null)
  let status = $state<'active' | 'inactive' | null>(null)
  let page = $state(1)

  // The filters are state; the remote data reads like a local variable.
  // When search, status or page changes, the query runs again.
  const result = $derived(await get_<entities>({ search, status, page }))

  let selectedId = $state<string | null>(null)
</script>

<div class="mb-4 flex gap-4">
  <!-- onchange, not bind:value: one request when the user confirms, not one per keystroke -->
  <Input
    value={search ?? ''}
    onchange={(e) => { search = e.currentTarget.value || null; page = 1 }}
    placeholder="Search..."
    class="max-w-sm"
  />
  <select
    class="rounded border px-3"
    onchange={(e) => { status = (e.currentTarget.value || null) as typeof status; page = 1 }}
  >
    <option value="">All</option>
    <option value="active">Active</option>
    <option value="inactive">Inactive</option>
  </select>
</div>

<!-- Table with pagination -->
{#each result.items as item (item.id)}
  <Table.Row onclick={() => (selectedId = item.id)} class="cursor-pointer">
    <!-- ... -->
  </Table.Row>
{/each}

<div class="mt-4 flex justify-between">
  <span>{result.total} total</span>
  <div class="flex gap-2">
    <Button disabled={page <= 1} onclick={() => page--}>Previous</Button>
    <Button disabled={page * result.page_size >= result.total} onclick={() => page++}>Next</Button>
  </div>
</div>

<!-- Detail Dialog -->
{#if selectedId}
  <Dialog.Root open onOpenChange={() => (selectedId = null)}>
    <Dialog.Content>
      {#await get_<entity>({id: selectedId})}
        <p>Loading...</p>
      {:then detail}
        <Dialog.Header>
          <Dialog.Title>{detail.name}</Dialog.Title>
        </Dialog.Header>
        <!-- detail content -->
      {/await}
    </Dialog.Content>
  </Dialog.Root>
{/if}
```

---

## Template 3: Dashboard with Metrics

PostgreSQL computes every indicator in one pass over the table, the percentage included.
The page shows numbers; it does no arithmetic.

### Additional in `data.remote.ts`

```typescript
import { count, eq, sql } from 'drizzle-orm'

export const get_dashboard_stats = query(
  z.object({ category: z.string().nullable() }),
  async ({ category }) => {
    requireUser()
    const [stats] = await db
      .select({
        total: count(),
        active: sql<number>`count(*) filter (where ${ta<Entity>.status} = 'active')`.mapWith(Number),
        active_pct: sql<number | null>`round(100.0 * count(*) filter (where ${ta<Entity>.status} = 'active') / nullif(count(*), 0), 1)`.mapWith(Number),
      })
      .from(ta<Entity>)
      .where(category ? eq(ta<Entity>.category, category) : undefined)
    return stats
  },
)
```

### Dashboard page

```svelte
<script lang="ts">
  import { get_dashboard_stats } from './data.remote'
  import * as Card from '$lib/components/ui/card'

  let category = $state<string | null>(null)
  const stats = $derived(await get_dashboard_stats({ category }))
</script>

<select class="mb-4 rounded border px-3" onchange={(e) => (category = e.currentTarget.value || null)}>
  <option value="">All</option>
  <!-- TODO: one option per category -->
</select>

<div class="grid gap-4 md:grid-cols-3">
  <Card.Root>
    <Card.Header class="pb-2">
      <Card.Description>Total</Card.Description>
    </Card.Header>
    <Card.Content>
      <p class="text-2xl font-bold">{stats.total}</p>
    </Card.Content>
  </Card.Root>

  <Card.Root>
    <Card.Header class="pb-2">
      <Card.Description>Active</Card.Description>
    </Card.Header>
    <Card.Content>
      <p class="text-2xl font-bold">{stats.active}</p>
    </Card.Content>
  </Card.Root>

  <Card.Root>
    <Card.Header class="pb-2">
      <Card.Description>Rate</Card.Description>
    </Card.Header>
    <Card.Content>
      <p class="text-2xl font-bold">{stats.active_pct ?? 0}%</p>
    </Card.Content>
  </Card.Root>
</div>
```

A board with percentiles, ranking, a monthly trend, a comparison against the previous period and
a detail list, all in ONE request: the worked example in `sql-first.md`.

---

## Template 4: Tab-Based Multi-View

Multiple views of the same data (e.g., overview + settings + history).

```svelte
<script lang="ts">
import * as Tabs from '$lib/components/ui/tabs'
import OverviewTab from './OverviewTab.svelte'
import SettingsTab from './SettingsTab.svelte'
import HistoryTab from './HistoryTab.svelte'
</script>

<Tabs.Root value="overview">
  <Tabs.List>
    <Tabs.Trigger value="overview">Overview</Tabs.Trigger>
    <Tabs.Trigger value="settings">Settings</Tabs.Trigger>
    <Tabs.Trigger value="history">History</Tabs.Trigger>
  </Tabs.List>

  <Tabs.Content value="overview">
    <OverviewTab />
  </Tabs.Content>
  <Tabs.Content value="settings">
    <SettingsTab />
  </Tabs.Content>
  <Tabs.Content value="history">
    <HistoryTab />
  </Tabs.Content>
</Tabs.Root>
```

Start with the tabs inline in `+page.svelte`. Move a tab to its own component (PascalCase, in the
route folder, as above) only when the page no longer reads in one pass. Each tab component imports
its remote functions from `./data.remote` and manages its own data.

## Template 5: Escritura multi-tabla (padre + hijos en una operación)

Cuando la operación toca 2+ tablas, la atomicidad vive DENTRO de la remote function con
`db.transaction` — nunca dos remote functions encadenadas desde el cliente, ni service
layer, ni dos queries sin transacción (el hueco donde la doctrina de "sin indirección"
se rompe sola):

```typescript
// data.remote.ts — crear pedido con sus líneas: UNA remote function, UNA transacción
export const create_pedido = command(pedidoSchema, async (data) => {
  requireUser()
  const pedido = await db.transaction(async (tx) => {
    const [p] = await tx.insert(pedidos).values({
      cliente_id: data.cliente_id,
      total: data.total,
    }).returning();
    await tx.insert(pedido_lines).values(
      data.lines.map((l) => ({ ...l, pedido_id: p.id })),
    );
    return p;
  });
  get_pedidos().refresh();
  return { id: pedido.id };
});
```

Reglas: todo dentro de la transacción usa `tx` (nunca `db` mezclado — la parte con `db`
queda fuera de la atomicidad); el refresco va después de confirmar la transacción; la remote
function es la ÚNICA vía del cliente; reusa `onConflictDoUpdate` para upserts idempotentes en
vez de select-then-insert.

```svelte
<!-- el cliente llama UNA vez; el servidor ya refrescó get_pedidos -->
await create_pedido({ cliente_id, total, lines })
```
