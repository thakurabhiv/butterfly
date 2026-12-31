<script lang="ts">
	import { onMount } from 'svelte';
	import { invoke } from '@tauri-apps/api/core';

	import Grid, { ColumnType, type Column } from '$lib/app/Grid.svelte';
	import * as Select from '$lib/components/ui/select';
	import * as Sheet from '$lib/components/ui/sheet';
	import KPDFViewer from '$lib/components/custom/KPDFViewer.svelte';
	import { Button } from '$lib/components/ui/button';
	import KField from '$lib/components/custom/KField.svelte';
	import { ScrollArea } from '$lib/components/ui/scroll-area';
	import { formatAmount } from '$lib/utils/common';
	import { TOAST_UPDATES, ToastMessageType } from '$lib/utils/stores';

	type FinancialYear = {
		label: string;
		value: string;
	};

	type SalesRegisterRow = {
		invoice_id: number;
		invoice_number: string;
		invoice_date: string | null;
		financial_year: string;
		vendor_name: string;
		amount: string | number;
		pkg_charges: string | number | null;
		taxable_amount: string | number | null;
		tax1: string | number | null;
		tax2: string | number | null;
		tax3: string | number | null;
		total_amount: string | number | null;
	};

	const columns: Column[] = [
		{ key: 'invoice_number', name: 'Invoice Number' },
		{ key: 'invoice_date', name: 'Invoice Date', type: ColumnType.Date },
		{ key: 'vendor_name', name: 'Vendor' },
		{ key: 'amount', name: 'Amount', type: ColumnType.Amount },
		{ key: 'pkg_charges', name: 'Packaging', type: ColumnType.Amount },
		{ key: 'taxable_amount', name: 'Taxable Amount', type: ColumnType.Amount },
		{ key: 'tax1', name: 'IGST', type: ColumnType.Amount },
		{ key: 'tax2', name: 'CGST', type: ColumnType.Amount },
		{ key: 'tax3', name: 'SGST', type: ColumnType.Amount },
		{ key: 'total_amount', name: 'Total', type: ColumnType.Amount }
	];

	let financialYears: FinancialYear[] = $state([]);
	let financialYear = $state('');
	let rows: SalesRegisterRow[] = $state([]);
	let loading = $state(false);
	let reportPDFBlob: Blob | null = $state(null);
	let reportPDFDialog = $state(false);
	let reportName = $derived(`Sales_Register_${financialYear || 'Report'}.pdf`);

	const selectedYearLabel = $derived(
		financialYears.find((year) => year.value === financialYear)?.label ?? 'Select Year'
	);

	const totalInvoices = $derived(rows.length);
	const totalSales = $derived(
		rows.reduce((total, row) => total + Number(row.total_amount || 0), 0)
	);
	const totalTax = $derived(
		rows.reduce(
			(total, row) => total + Number(row.tax1 || 0) + Number(row.tax2 || 0) + Number(row.tax3 || 0),
			0
		)
	);

	async function loadReport() {
		if (!financialYear) {
			rows = [];
			return;
		}

		loading = true;
		try {
			rows = await invoke<SalesRegisterRow[]>('get_sales_register', {
				financialYear
			});
		} catch (error) {
			rows = [];
			TOAST_UPDATES.set({
				title: 'Error',
				description: `Unable to load sales register: ${error}`,
				type: ToastMessageType.ERROR
			});
		} finally {
			loading = false;
		}
	}

	async function loadFinancialYears() {
		try {
			const years =
				await invoke<{ id: number; financial_year: string }[]>('get_all_financial_year');
			financialYears = years.map(({ financial_year }) => ({
				label: financial_year,
				value: financial_year
			}));
			financialYear = (await invoke<string>('get_current_fy')) || financialYears[0]?.value || '';
			await loadReport();
		} catch (error) {
			TOAST_UPDATES.set({
				title: 'Error',
				description: `Unable to load financial years: ${error}`,
				type: ToastMessageType.ERROR
			});
		}
	}

	async function openReport() {
		if (!financialYear || rows.length === 0) return;

		try {
			const reportData = {
				financial_year: financialYear,
				summary: {
					invoice_count: totalInvoices,
					tax_collected: totalTax,
					total_sales: totalSales
				},
				rows: rows.map((row) => ({
					invoice_number: row.invoice_number,
					invoice_date: row.invoice_date
						? new Date(row.invoice_date).toLocaleDateString('en-GB')
						: '--',
					vendor_name: row.vendor_name,
					amount: Number(row.amount || 0),
					pkg_charges: Number(row.pkg_charges || 0),
					taxable_amount: Number(row.taxable_amount || 0),
					tax1: Number(row.tax1 || 0),
					tax2: Number(row.tax2 || 0),
					tax3: Number(row.tax3 || 0),
					total_amount: Number(row.total_amount || 0)
				}))
			};
			const pdfBuffer = await invoke<ArrayBuffer>('generate_sales_report_pdf', {
				jsonData: JSON.stringify(reportData)
			});
			reportPDFBlob = new Blob([pdfBuffer], { type: 'application/pdf' });
			reportPDFDialog = true;
		} catch (error) {
			TOAST_UPDATES.set({
				title: 'Error',
				description: `Unable to generate sales register: ${error}`,
				type: ToastMessageType.ERROR
			});
		}
	}

	function onReportSave(event: { name: string; filePath: string }) {
		TOAST_UPDATES.set({
			title: 'Success',
			description: `${event.name} saved successfully at ${event.filePath}`,
			type: ToastMessageType.SUCCESS
		});
	}

	function onReportSaveError(error: unknown) {
		TOAST_UPDATES.set({
			title: 'Error',
			description: `Unable to save sales register: ${error}`,
			type: ToastMessageType.ERROR
		});
	}

	function onFinancialYearChange(value: string) {
		financialYear = value;
		loadReport();
	}

	onMount(loadFinancialYears);
</script>

<div class="grid h-full grid-flow-row grid-rows-[auto_1fr]">
	<div class="border-b px-4 py-3">
		<div class="flex flex-wrap items-end gap-3">
			<KField label="Financial Year" class="w-44">
				<Select.Root
					type="single"
					value={financialYear}
					onValueChange={(value) => value && onFinancialYearChange(value)}
				>
					<Select.Trigger class="h-8 px-2">{selectedYearLabel}</Select.Trigger>
					<Select.Content>
						{#each financialYears as year}
							<Select.Item value={year.value} label={year.label}>{year.label}</Select.Item>
						{/each}
					</Select.Content>
				</Select.Root>
			</KField>
			<Button
				variant="secondary"
				size="sm"
				onclick={openReport}
				disabled={loading || rows.length === 0}
			>
				Print / Export
			</Button>
		</div>
		<div class="mt-4 grid gap-3 sm:grid-cols-3">
			<div class="rounded-lg border bg-card px-4 py-3">
				<div class="text-xs font-medium uppercase tracking-wide text-muted-foreground">
					Invoices
				</div>
				<div class="mt-1 text-xl font-semibold">{totalInvoices}</div>
			</div>
			<div class="rounded-lg border bg-card px-4 py-3">
				<div class="text-xs font-medium uppercase tracking-wide text-muted-foreground">
					Tax Collected
				</div>
				<div class="mt-1 text-3xl font-bold tracking-tight text-amber-500">
					{formatAmount(totalTax)}
				</div>
			</div>
			<div class="rounded-lg border bg-card px-4 py-3">
				<div class="text-xs font-medium uppercase tracking-wide text-muted-foreground">
					Total Sales
				</div>
				<div class="mt-1 text-3xl font-bold tracking-tight text-emerald-500">
					{formatAmount(totalSales)}
				</div>
			</div>
		</div>
	</div>

	<ScrollArea>
		<div class="px-2 py-3">
			{#if loading}
				<p class="p-4 text-sm text-muted-foreground">Loading sales register...</p>
			{:else if rows.length === 0}
				<p class="p-4 text-sm text-muted-foreground">
					No sales invoices found for {selectedYearLabel}.
				</p>
			{:else}
				<Grid {columns} data={rows} />
			{/if}
		</div>
	</ScrollArea>

	<Sheet.Root bind:open={reportPDFDialog}>
		<Sheet.Content side="right" class="p-1 sm:max-w-none">
			{#if reportPDFBlob}
				<KPDFViewer
					name={reportName}
					src={reportPDFBlob}
					onPrintEnd={() => (reportPDFDialog = false)}
					onSave={onReportSave}
					onSaveError={onReportSaveError}
				/>
			{:else}
				<div class="p-4">Generating report...</div>
			{/if}
		</Sheet.Content>
	</Sheet.Root>
</div>
