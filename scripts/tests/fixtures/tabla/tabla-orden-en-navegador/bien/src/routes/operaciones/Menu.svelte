<script lang="ts">
	import { page } from '$app/state';
	const permisos = page.data.permisos.filter((p: string) => p.startsWith('ver:'));
	const items = [{ href: '/operaciones', permiso: 'ver:operaciones' }];
	const visibles = items.filter((i) => permisos.includes(i.permiso));
</script>

{#each visibles as item (item.href)}<a href={item.href}>{item.href}</a>{/each}
