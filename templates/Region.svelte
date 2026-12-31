<script lang="ts">
  import type { Snippet } from 'svelte'
  import { refreshAll } from '$app/navigation'

  let { nombre, children }: { nombre: string; children: Snippet } = $props()
</script>

<svelte:boundary>
  <div data-region={nombre}>{@render children()}</div>

  {#snippet pending()}
    <div data-region-pending={nombre} aria-busy="true" class="bg-muted h-10 animate-pulse rounded-md"></div>
  {/snippet}

  {#snippet failed(error, reset)}
    {const e = $derived(error as App.Error & { errorId?: string })}
    <p data-region-error={nombre} data-error-id={e.errorId} role="alert" class="text-destructive text-sm">
      {e.message}
      {#if e.errorId}<small>({e.errorId})</small>{/if}
      <button type="button" class="underline" onclick={() => refreshAll().finally(reset)}>Reintentar</button>
    </p>
  {/snippet}
</svelte:boundary>
