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
		pdfCommand?: string;
		pdfData?: unknown;
		disabled?: boolean;
	};

	let {
		title,
		financialYear,
		filters = '',
		columns,
		rows,
		summary = [],
		pdfCommand = 'generate_report_pdf',
		pdfData,
		disabled = false
	}: ReportActionsProps = $props();

	let reportPDFBlob: Blob | null = $state(null);
	let reportPDFDialog = $state(false);
	let reportName = $derived(
		`${title.replaceAll(/[^a-zA-Z0-9]+/g, '_')}_${financialYear || 'Report'}.pdf`
	);

	async function openPDF() {
		if (!rows.length || disabled) return;
		try {
			const reportData = pdfData ?? {
				title,
				financial_year: financialYear,
				filters: filters || `FY ${financialYear}`,
				generated_at: new Date().toLocaleString('en-GB'),
				summary,
				columns,
				rows
			};
			const pdfBuffer = await invoke<ArrayBuffer>(pdfCommand, {
				jsonData: JSON.stringify(reportData)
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
	<Button variant="secondary" size="sm" onclick={openPDF} disabled={!rows.length || disabled}>
		Print / Export PDF
	</Button>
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
