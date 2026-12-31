<script lang="ts">
	import * as Sheet from '$lib/components/ui/sheet';
	import KPDFViewer from '$lib/components/custom/KPDFViewer.svelte';
	import { TOAST_UPDATES, ToastMessageType } from '$lib/utils/stores';

	let {
		name,
		src,
		open = $bindable(false)
	}: {
		name: string;
		src: Blob | null;
		open?: boolean;
	} = $props();

	function onSave(event: { name: string; filePath: string }) {
		open = false;
		TOAST_UPDATES.set({
			title: 'Success',
			description: `${event.name} saved successfully at path ${event.filePath}`,
			type: ToastMessageType.SUCCESS
		});
	}

	function onSaveError(error: unknown) {
		TOAST_UPDATES.set({
			title: 'Error',
			description: `Error while saving invoice: ${error}`,
			type: ToastMessageType.ERROR
		});
	}
</script>

<Sheet.Root bind:open>
	<Sheet.Content side="right" class="p-1 sm:max-w-none">
		{#if src}
			<KPDFViewer {name} {src} onPrintEnd={() => (open = false)} {onSave} {onSaveError} />
		{:else}
			<div class="p-4">Generating invoice...</div>
		{/if}
	</Sheet.Content>
</Sheet.Root>
