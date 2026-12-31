<script lang="ts">
	import { invoke } from '@tauri-apps/api/core';
	import * as Sheet from '$lib/components/ui/sheet';
	import KPDFViewer from '$lib/components/custom/KPDFViewer.svelte';
	import { Button } from '$lib/components/ui/button';
	import { TOAST_UPDATES, ToastMessageType } from '$lib/utils/stores';

	export type ReportSummary = { label: string; value: string | number };
	export type ReportActionsProps = {
		title: string;
		financialYear: string;
		filters?: string;
		columns: string[];
		rows: (string | number)[][];
		summary?: ReportSummary[];
	};

	let {
		title,
		financialYear,
		filters = '',
		columns,
		rows,
		summary = []
	}: ReportActionsProps = $props();

	let reportPDFBlob: Blob | null = $state(null);
	let reportPDFDialog = $state(false);
	let reportName = $derived(
		`${title.replaceAll(/[^a-zA-Z0-9]+/g, '_')}_${financialYear || 'Report'}.pdf`
	);

	const csvValue = (value: unknown) => `"${String(value ?? '').replaceAll('"', '""')}"`;

	async function openPDF() {
		if (!rows.length) return;
		try {
			const pdfBuffer = await invoke<ArrayBuffer>('generate_report_pdf', {
				jsonData: JSON.stringify({
					title,
					financial_year: financialYear,
					filters: filters || `FY ${financialYear}`,
					generated_at: new Date().toLocaleString('en-GB'),
					summary,
					columns,
					rows
				})
			});
			reportPDFBlob = new Blob([pdfBuffer], { type: 'application/pdf' });
			reportPDFDialog = true;
		} catch (error) {
			TOAST_UPDATES.set({
				title: 'Error',
				description: `Unable to generate ${title}: ${error}`,
				type: ToastMessageType.ERROR
			});
		}
	}

	async function exportCsv() {
		if (!rows.length) return;
		try {
			const content = [columns, ...rows].map((line) => line.map(csvValue).join(',')).join('\n');
			const filePath = await invoke<any>('open_dialog_for_file_save', {
				fileName: reportName.replace(/\.pdf$/, '.csv'),
				title: `Export ${title}`,
				filterName: 'CSV',
				extensions: ['csv']
			});
			await invoke('write_file_content', {
				filePath,
				fileContent: Array.from(new TextEncoder().encode(content))
			});
			TOAST_UPDATES.set({
				title: 'Success',
				description: `${title} exported to ${filePath}`,
				type: ToastMessageType.SUCCESS
			});
		} catch (error) {
			TOAST_UPDATES.set({
				title: 'Error',
				description: `Unable to export ${title}: ${error}`,
				type: ToastMessageType.ERROR
			});
		}
	}

	function onSave(event: { name: string; filePath: string }) {
		TOAST_UPDATES.set({
			title: 'Success',
			description: `${event.name} saved successfully at ${event.filePath}`,
			type: ToastMessageType.SUCCESS
		});
	}

	function onSaveError(error: unknown) {
		TOAST_UPDATES.set({
			title: 'Error',
			description: `Unable to save ${title}: ${error}`,
			type: ToastMessageType.ERROR
		});
	}
</script>

<div class="mt-3 flex flex-wrap gap-2">
	<Button variant="secondary" size="sm" onclick={openPDF} disabled={!rows.length}>
		Print / Export PDF
	</Button>
	<Button variant="outline" size="sm" onclick={exportCsv} disabled={!rows.length}>Export CSV</Button
	>
</div>

<Sheet.Root bind:open={reportPDFDialog}>
	<Sheet.Content side="right" class="p-1 sm:max-w-none">
		{#if reportPDFBlob}
			<KPDFViewer
				name={reportName}
				src={reportPDFBlob}
				onPrintEnd={() => (reportPDFDialog = false)}
				{onSave}
				{onSaveError}
			/>
		{:else}
			<div class="p-4">Generating report...</div>
		{/if}
	</Sheet.Content>
</Sheet.Root>
