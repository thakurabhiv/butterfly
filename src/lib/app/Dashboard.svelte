<script lang="ts">
	import { onMount } from 'svelte';
	import { invoke } from '@tauri-apps/api/core';
	import * as Select from '$lib/components/ui/select';
	import * as Table from '$lib/components/ui/table';
	import KField from '$lib/components/custom/KField.svelte';
	import { formatAmount, formatDate } from '$lib/utils/common';
	import { TOAST_UPDATES, ToastMessageType } from '$lib/utils/stores';

	type SalesRow = {
		invoice_number: string;
		invoice_date: string | null;
		vendor_name: string;
		taxable_amount: string | number | null;
		tax1: string | number | null;
		tax2: string | number | null;
		tax3: string | number | null;
		total_amount: string | number | null;
	};
	type FinancialYear = { label: string; value: string };

	let financialYear = $state('');
	let financialYears: FinancialYear[] = $state([]);
	let rows: SalesRow[] = $state([]);
	let loading = $state(true);
	const selectedYearLabel = $derived(
		financialYears.find((year) => year.value === financialYear)?.label ?? 'Select Year'
	);

	const invoiceCount = $derived(rows.length);
	const totalSales = $derived(rows.reduce((sum, row) => sum + Number(row.total_amount || 0), 0));
	const taxableAmount = $derived(
		rows.reduce((sum, row) => sum + Number(row.taxable_amount || 0), 0)
	);
	const totalTax = $derived(
		rows.reduce(
			(sum, row) => sum + Number(row.tax1 || 0) + Number(row.tax2 || 0) + Number(row.tax3 || 0),
			0
		)
	);
	const recentInvoices = $derived(
		[...rows]
			.sort((a, b) => {
				const left = a.invoice_date ? new Date(a.invoice_date).getTime() : 0;
				const right = b.invoice_date ? new Date(b.invoice_date).getTime() : 0;
				return right - left;
			})
			.slice(0, 8)
	);
	const topVendors = $derived.by(() => {
		const totals = new Map<string, number>();
		for (const row of rows) {
			totals.set(
				row.vendor_name,
				(totals.get(row.vendor_name) ?? 0) + Number(row.total_amount || 0)
			);
		}
		return Array.from(totals, ([name, amount]) => ({ name, amount }))
			.sort((a, b) => b.amount - a.amount)
			.slice(0, 5);
	});

	async function load(year = financialYear) {
		if (!year) return;
		loading = true;
		try {
			rows = await invoke<SalesRow[]>('get_sales_register', { financialYear: year });
		} catch (error) {
			TOAST_UPDATES.set({
				title: 'Unable to load dashboard',
				description: String(error),
				type: ToastMessageType.ERROR
			});
		} finally {
			loading = false;
		}
	}

	async function setup() {
		try {
			const data = await invoke<{ financial_year: string }[]>('get_all_financial_year');
			financialYears = data.map(({ financial_year }) => ({
				label: financial_year,
				value: financial_year
			}));
			financialYear = await invoke<string>('get_current_fy');
			await load();
		} catch (error) {
			TOAST_UPDATES.set({
				title: 'Unable to load dashboard',
				description: String(error),
				type: ToastMessageType.ERROR
			});
			loading = false;
		}
	}

	onMount(setup);
</script>

<div class="h-full overflow-auto p-4">
	<div class="mb-5 flex flex-wrap items-end justify-between gap-4">
		<div>
			<h1 class="text-2xl font-semibold tracking-tight">Dashboard</h1>
			<p class="text-sm text-muted-foreground">
				Sales overview for financial year {financialYear || '...'}
			</p>
		</div>
		<KField label="Financial Year" class="w-44">
			<Select.Root
				type="single"
				value={financialYear}
				onValueChange={(value) => {
					if (value && value !== financialYear) {
						financialYear = value;
						void load(value);
					}
				}}
			>
				<Select.Trigger class="h-8 px-2">{selectedYearLabel}</Select.Trigger>
				<Select.Content>
					{#each financialYears as year}
						<Select.Item value={year.value} label={year.label}>{year.label}</Select.Item>
					{/each}
				</Select.Content>
			</Select.Root>
		</KField>
	</div>

	{#if loading}
		<div class="rounded-lg border p-6 text-sm text-muted-foreground">Loading dashboard...</div>
	{:else}
		<div class="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
			<div class="rounded-lg border bg-card p-4">
				<div class="text-xs uppercase tracking-wide text-muted-foreground">Total Sales</div>
				<div class="mt-2 text-2xl font-bold text-emerald-500">{formatAmount(totalSales)}</div>
				<div class="mt-1 text-xs text-muted-foreground">{invoiceCount} invoices</div>
			</div>
			<div class="rounded-lg border bg-card p-4">
				<div class="text-xs uppercase tracking-wide text-muted-foreground">Tax Collected</div>
				<div class="mt-2 text-2xl font-bold text-amber-500">{formatAmount(totalTax)}</div>
				<div class="mt-1 text-xs text-muted-foreground">IGST, CGST and SGST</div>
			</div>
			<div class="rounded-lg border bg-card p-4">
				<div class="text-xs uppercase tracking-wide text-muted-foreground">Taxable Sales</div>
				<div class="mt-2 text-2xl font-bold">{formatAmount(taxableAmount)}</div>
				<div class="mt-1 text-xs text-muted-foreground">Before tax</div>
			</div>
			<div class="rounded-lg border bg-card p-4">
				<div class="text-xs uppercase tracking-wide text-muted-foreground">Invoices</div>
				<div class="mt-2 text-2xl font-bold">{invoiceCount}</div>
				<div class="mt-1 text-xs text-muted-foreground">Current financial year</div>
			</div>
		</div>

		<div class="mt-6 grid gap-4 xl:grid-cols-[minmax(0,2fr)_minmax(280px,1fr)]">
			<div class="rounded-lg border bg-card">
				<div class="border-b p-4">
					<h2 class="font-semibold">Recent invoices</h2>
					<p class="text-sm text-muted-foreground">Latest sales recorded in this financial year</p>
				</div>
				{#if recentInvoices.length}
					<Table.Root>
						<Table.Header>
							<Table.Row>
								<Table.Head>Invoice</Table.Head>
								<Table.Head>Date</Table.Head>
								<Table.Head>Vendor</Table.Head>
								<Table.Head class="text-right">Total</Table.Head>
							</Table.Row>
						</Table.Header>
						<Table.Body>
							{#each recentInvoices as row}
								<Table.Row>
									<Table.Cell class="font-medium">{row.invoice_number}</Table.Cell>
									<Table.Cell
										>{row.invoice_date ? formatDate(new Date(row.invoice_date)) : '--'}</Table.Cell
									>
									<Table.Cell>{row.vendor_name}</Table.Cell>
									<Table.Cell class="text-right font-semibold">
										{formatAmount(Number(row.total_amount || 0))}
									</Table.Cell>
								</Table.Row>
							{/each}
						</Table.Body>
					</Table.Root>
				{:else}
					<div class="p-6 text-sm text-muted-foreground">No sales recorded yet.</div>
				{/if}
			</div>

			<div class="rounded-lg border bg-card">
				<div class="border-b p-4">
					<h2 class="font-semibold">Top vendors</h2>
					<p class="text-sm text-muted-foreground">By total sales value</p>
				</div>
				{#if topVendors.length}
					<div class="divide-y">
						{#each topVendors as vendor, index}
							<div class="flex items-center justify-between gap-3 p-4">
								<div class="flex min-w-0 items-center gap-3">
									<span class="text-sm text-muted-foreground">{index + 1}</span>
									<span class="truncate text-sm font-medium">{vendor.name}</span>
								</div>
								<span class="shrink-0 text-sm font-semibold">{formatAmount(vendor.amount)}</span>
							</div>
						{/each}
					</div>
				{:else}
					<div class="p-6 text-sm text-muted-foreground">No vendor sales available.</div>
				{/if}
			</div>
		</div>
	{/if}
</div>
