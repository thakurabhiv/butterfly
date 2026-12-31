<script lang="ts">
	import { onMount } from 'svelte';
	import { invoke } from '@tauri-apps/api/core';
	import * as Select from '$lib/components/ui/select';
	import * as Table from '$lib/components/ui/table';
	import KField from '$lib/components/custom/KField.svelte';
	import InvoicePdfViewer from '$lib/components/custom/InvoicePdfViewer.svelte';
	import { buildInvoiceData, formatAmount, formatDate } from '$lib/utils/common';
	import { generateInvoicePdf } from '$lib/utils/invoice-pdf';
	import type {
		BranchOwnerDetailsType,
		ProductDetailsType,
		StateListType,
		TaxDetailsType,
		VendorDetailsType,
		InvoiceSummaryType
	} from '$lib/utils/schemas';
	import { TOAST_UPDATES, ToastMessageType } from '$lib/utils/stores';

	type SalesRow = {
		invoice_id: number;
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
	type InvoiceProduct = {
		id?: number;
		invoice_id: number | string;
		product_id: number;
		quantity: number;
		unit: string | null;
		price_per_unit: number | string;
		no_of_bags: number | null;
		amount: number | string;
		tax1: number | string | null;
		tax2: number | string | null;
		tax3: number | string | null;
		total_amount: number | string | null;
	};
	type InvoiceLookupResult = [
		InvoiceSummaryType,
		VendorDetailsType,
		TaxDetailsType,
		InvoiceProduct[]
	];

	let financialYear = $state('');
	let financialYears: FinancialYear[] = $state([]);
	let rows: SalesRow[] = $state([]);
	let loading = $state(true);
	let invoicePDFBlob: Blob | null = $state(null);
	let invoicePDFDialog = $state(false);
	let invoiceName = $state('');
	let loadRequest = 0;
	let invoiceRequest = 0;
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
		const request = ++loadRequest;
		try {
			const result = await invoke<SalesRow[]>('get_sales_register', { financialYear: year });
			if (request === loadRequest) rows = result;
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

	async function openInvoice(row: SalesRow) {
		const request = ++invoiceRequest;
		invoiceName = `Invoice_${row.invoice_number}.pdf`;
		invoicePDFBlob = null;
		invoicePDFDialog = true;

		try {
			const [summary, vendor, taxDetails, productList] = await invoke<InvoiceLookupResult>(
				'get_invoice_with_details_by_id',
				{ invoiceId: row.invoice_id }
			);
			const branchOwners = await invoke<BranchOwnerDetailsType[]>('find_all_branch_owner_details');
			const branchOwner = branchOwners[0];
			if (!branchOwner) throw new Error('Branch owner details are missing');

			const details = productList.map((item) => ({
				id: item.id,
				invoice_id: String(item.invoice_id),
				product_id: item.product_id,
				quantity: item.quantity,
				unit: item.unit || 'KG',
				price_per_unit: Number(item.price_per_unit),
				no_of_bags: Number(item.no_of_bags || 0),
				amount: Number(item.amount),
				tax1: Number(item.tax1 || 0),
				tax2: Number(item.tax2 || 0),
				tax3: Number(item.tax3 || 0),
				total_amount: Number(item.total_amount || 0),
				is_deleted: false
			}));
			const productIds = details.map((item) => item.product_id);
			const products = await invoke<ProductDetailsType[]>('get_multiple_products', { productIds });
			const productMap = products.reduce<Record<string, ProductDetailsType>>((result, product) => {
				if (product.product_id !== undefined) {
					result[String(product.product_id)] = product;
				}
				return result;
			}, {});
			const vendorState = await invoke<StateListType>('get_state', { stateId: vendor.state_id });
			const invoicePayload = await buildInvoiceData(
				branchOwner,
				summary,
				vendor,
				vendorState,
				details,
				productMap,
				taxDetails
			);
			if (request === invoiceRequest) {
				invoicePDFBlob = await generateInvoicePdf(invoicePayload);
			}
		} catch (error) {
			if (request === invoiceRequest) {
				invoicePDFDialog = false;
				TOAST_UPDATES.set({
					title: 'Unable to open invoice',
					description: String(error),
					type: ToastMessageType.ERROR
				});
			}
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
								<Table.Row
									class="cursor-pointer hover:bg-muted/50"
									onclick={() => void openInvoice(row)}
								>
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
				<InvoicePdfViewer bind:open={invoicePDFDialog} name={invoiceName} src={invoicePDFBlob} />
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
