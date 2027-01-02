<script lang="ts">
	import { onMount } from 'svelte';
	import { invoke } from '@tauri-apps/api/core';
	import * as Select from '$lib/components/ui/select';
	import * as Table from '$lib/components/ui/table';
	import { Button } from '$lib/components/ui/button';
	import InvoicePdfViewer from '$lib/components/custom/InvoicePdfViewer.svelte';
	import Banknote from 'lucide-svelte/icons/banknote';
	import Calculator from 'lucide-svelte/icons/calculator';
	import FileText from 'lucide-svelte/icons/file-text';
	import Package from 'lucide-svelte/icons/package';
	import CircleCheck from 'lucide-svelte/icons/circle-check';
	import CircleDot from 'lucide-svelte/icons/circle-dot';
	import Check from 'lucide-svelte/icons/check';
	import Plus from 'lucide-svelte/icons/plus';
	import Printer from 'lucide-svelte/icons/printer';
	import LoaderCircle from 'lucide-svelte/icons/loader-circle';
	import ReceiptText from 'lucide-svelte/icons/receipt-text';
	import Users from 'lucide-svelte/icons/users';
	import { buildInvoiceData, formatAmount, formatDate } from '$lib/utils/common';
	import { generateInvoicePdf, printInvoicePdf } from '$lib/utils/invoice-pdf';
	import type {
		BranchOwnerDetailsType,
		ProductDetailsType,
		StateListType,
		TaxDetailsType,
		VendorDetailsType,
		InvoiceSummaryType
	} from '$lib/utils/schemas';
	import { TOAST_UPDATES, ToastMessageType } from '$lib/utils/stores';
	import { APP_NAVIGATION_STATE } from '$lib/app/state.svelte';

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
	let printingInvoiceNumber = $state<string | null>(null);
	let businessDetailsComplete = $state(false);
	let customerCount = $state(0);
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
	const totalIgst = $derived(rows.reduce((sum, row) => sum + Number(row.tax1 || 0), 0));
	const totalCgst = $derived(rows.reduce((sum, row) => sum + Number(row.tax2 || 0), 0));
	const totalSgst = $derived(rows.reduce((sum, row) => sum + Number(row.tax3 || 0), 0));
	const taxBreakdown = $derived(
		totalTax > 0
			? `IGST ${formatAmount(totalIgst)} · CGST ${formatAmount(totalCgst)} · SGST ${formatAmount(totalSgst)}`
			: 'IGST, CGST and SGST'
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
	const topCustomers = $derived.by(() => {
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

	const navigate = (target: string, context?: Record<string, unknown>) => {
		APP_NAVIGATION_STATE.goTo?.(target, context);
	};

	const isTyping = (target: EventTarget | null) => {
		return (
			target instanceof HTMLInputElement ||
			target instanceof HTMLTextAreaElement ||
			target instanceof HTMLSelectElement ||
			(target instanceof HTMLElement && target.isContentEditable)
		);
	};

	const handleDashboardShortcut = (event: KeyboardEvent) => {
		if (event.key === 'F2' && !isTyping(event.target) && !invoicePDFDialog) {
			event.preventDefault();
			navigate('sales-invoice');
		}
	};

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
			const [data, currentYear, branchOwners, customers] = await Promise.all([
				invoke<{ financial_year: string }[]>('get_all_financial_year'),
				invoke<string>('get_current_fy'),
				invoke<BranchOwnerDetailsType[]>('find_all_branch_owner_details'),
				invoke<VendorDetailsType[]>('find_all_vendors')
			]);
			financialYears = data.map(({ financial_year }) => ({
				label: financial_year,
				value: financial_year
			}));
			businessDetailsComplete = branchOwners.length > 0;
			customerCount = customers.length;
			financialYear = currentYear;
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

	async function buildInvoicePdf(row: SalesRow): Promise<Blob> {
		const request = ++invoiceRequest;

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
				return await generateInvoicePdf(invoicePayload);
			}
			throw new Error('Invoice request was superseded');
		} catch (error) {
			throw error;
		}
	}

	async function openInvoice(row: SalesRow) {
		invoiceName = `Invoice_${row.invoice_number}.pdf`;
		invoicePDFBlob = null;
		invoicePDFDialog = true;

		try {
			invoicePDFBlob = await buildInvoicePdf(row);
		} catch (error) {
			invoicePDFDialog = false;
			TOAST_UPDATES.set({
				title: 'Unable to open invoice',
				description: String(error),
				type: ToastMessageType.ERROR
			});
		}
	}

	async function printInvoice(row: SalesRow) {
		const name = `Invoice_${row.invoice_number}.pdf`;
		if (printingInvoiceNumber) return;
		printingInvoiceNumber = row.invoice_number;
		try {
			const pdf = await buildInvoicePdf(row);
			await printInvoicePdf(pdf, name);
		} catch (error) {
			TOAST_UPDATES.set({
				title: 'Unable to print invoice',
				description: String(error),
				type: ToastMessageType.ERROR
			});
		} finally {
			printingInvoiceNumber = null;
		}
	}

	onMount(setup);
</script>

<svelte:window onkeydown={handleDashboardShortcut} />

<div class="h-full overflow-auto">
	<div class="mx-auto max-w-[1600px] space-y-6 p-4 pb-8 sm:p-6">
		<div
			class="flex flex-col gap-5 rounded-xl border bg-gradient-to-br from-card via-card to-primary/[0.04] p-5 sm:flex-row sm:items-end sm:justify-between sm:p-6"
		>
			<div>
				<div
					class="mb-2 flex items-center gap-2 text-xs font-medium uppercase tracking-[0.18em] text-primary"
				>
					<span class="h-1.5 w-1.5 rounded-full bg-primary"></span>
					Overview
				</div>
				<h1 class="text-2xl font-semibold tracking-tight sm:text-3xl">Good to see you</h1>
				<p class="mt-1 text-sm text-muted-foreground">
					Track your sales, tax collection and invoices at a glance.
				</p>
			</div>
			<div class="flex w-full flex-col gap-3 sm:w-auto sm:flex-row sm:items-end">
				<div class="w-full sm:w-44">
					<label for="financial-year" class="mb-2 block text-xs font-medium text-muted-foreground">
						Financial year
					</label>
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
						<Select.Trigger id="financial-year" class="h-9 bg-background px-3"
							>{selectedYearLabel}</Select.Trigger
						>
						<Select.Content>
							{#each financialYears as year}
								<Select.Item value={year.value} label={year.label}>{year.label}</Select.Item>
							{/each}
						</Select.Content>
					</Select.Root>
				</div>
				<Button class="h-9 gap-1.5 whitespace-nowrap" onclick={() => navigate('sales-invoice')}>
					<Plus class="h-4 w-4" />
					New Invoice
					<kbd class="ml-1 border border-primary-foreground/30 px-1.5 py-0.5 text-[0.65rem] font-medium">
						F2
					</kbd>
				</Button>
			</div>
		</div>

		{#if loading}
			<div class="rounded-xl border bg-card p-6 text-sm text-muted-foreground">
				Loading dashboard...
			</div>
		{:else}
			<div class="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
				<div
					class="group rounded-xl border bg-card p-5 transition-colors hover:border-sky-500/40"
				>
					<div class="flex items-start justify-between">
						<div
							class="flex h-9 w-9 items-center justify-center rounded-lg bg-sky-500/10 text-sky-500"
						>
							<Package class="h-4 w-4" />
						</div>
						<span class="text-xs text-muted-foreground">Net value</span>
					</div>
					<div class="mt-5 text-xs font-medium uppercase tracking-wide text-muted-foreground">
						Taxable sales
					</div>
					<div class="mt-1 text-2xl font-bold tracking-tight tabular-nums">{formatAmount(taxableAmount)}</div>
					<div class="mt-1 text-xs text-muted-foreground">Before tax</div>
				</div>
				<div
					class="group rounded-xl border bg-card p-5 transition-colors hover:border-amber-500/40"
				>
					<div class="flex items-start justify-between">
						<div
							class="flex h-9 w-9 items-center justify-center rounded-lg bg-amber-500/10 text-amber-500"
						>
							<Calculator class="h-4 w-4" />
						</div>
						<span class="text-xs text-muted-foreground">GST</span>
					</div>
					<div class="mt-5 text-xs font-medium uppercase tracking-wide text-muted-foreground">
						Tax collected
					</div>
					<div class="mt-1 text-2xl font-bold tracking-tight text-amber-500 tabular-nums">
						{formatAmount(totalTax)}
					</div>
					<div class="mt-1 truncate text-xs text-muted-foreground" title={taxBreakdown}>{taxBreakdown}</div>
				</div>
				<div
					class="group rounded-xl border bg-card p-5 transition-colors hover:border-emerald-500/40"
				>
					<div class="flex items-start justify-between">
						<div
							class="flex h-9 w-9 items-center justify-center rounded-lg bg-emerald-500/10 text-emerald-500"
						>
							<Banknote class="h-4 w-4" />
						</div>
						<span class="text-xs text-muted-foreground">FY {financialYear || '--'}</span>
					</div>
					<div class="mt-5 text-xs font-medium uppercase tracking-wide text-muted-foreground">
						Total sales
					</div>
					<div class="mt-1 text-2xl font-bold tracking-tight text-emerald-500 tabular-nums">
						{formatAmount(totalSales)}
					</div>
					<div class="mt-1 text-xs text-muted-foreground">{invoiceCount} invoices recorded</div>
				</div>
				<div class="group rounded-xl border bg-card p-5 transition-colors hover:border-primary/40">
					<div class="flex items-start justify-between">
						<div
							class="flex h-9 w-9 items-center justify-center rounded-lg bg-primary/10 text-primary"
						>
							<FileText class="h-4 w-4" />
						</div>
						<span class="text-xs text-muted-foreground">Current year</span>
					</div>
					<div class="mt-5 text-xs font-medium uppercase tracking-wide text-muted-foreground">
						Invoices
					</div>
					<div class="mt-1 text-2xl font-bold tracking-tight tabular-nums">{invoiceCount}</div>
					<div class="mt-1 text-xs text-muted-foreground">Sales invoices issued</div>
				</div>
			</div>

			<div class="grid gap-4 xl:grid-cols-[minmax(0,2fr)_minmax(280px,1fr)]">
				<div class="overflow-hidden rounded-xl border bg-card">
					<div class="flex items-center justify-between border-b p-5">
						<div>
							<h2 class="font-semibold">Recent invoices</h2>
							<p class="mt-1 text-sm text-muted-foreground">
								Latest sales recorded in this financial year
							</p>
						</div>
						<Button
							variant="link"
							class="h-auto p-0 text-xs"
							onclick={() => navigate('sales-report', { financialYear })}
						>
							View all
						</Button>
					</div>
					{#if recentInvoices.length}
						<Table.Root class="text-sm">
							<Table.Header>
								<Table.Row>
									<Table.Head>Invoice #</Table.Head>
									<Table.Head>Date</Table.Head>
									<Table.Head>Customer</Table.Head>
									<Table.Head class="text-right">Taxable</Table.Head>
									<Table.Head class="text-right">GST</Table.Head>
									<Table.Head class="text-right">Total</Table.Head>
									<Table.Head class="text-right">Action</Table.Head>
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
											>{row.invoice_date
												? formatDate(new Date(row.invoice_date))
												: '--'}</Table.Cell
										>
										<Table.Cell>{row.vendor_name}</Table.Cell>
										<Table.Cell class="text-right tabular-nums">
											{formatAmount(Number(row.taxable_amount || 0))}
										</Table.Cell>
										<Table.Cell class="text-right tabular-nums">
											{formatAmount(
												Number(row.tax1 || 0) + Number(row.tax2 || 0) + Number(row.tax3 || 0)
											)}
										</Table.Cell>
										<Table.Cell class="text-right font-semibold tabular-nums">
											{formatAmount(Number(row.total_amount || 0))}
										</Table.Cell>
										<Table.Cell class="text-right">
											<Button
												variant="ghost"
												size="icon"
												class="h-8 w-8"
												disabled={printingInvoiceNumber === row.invoice_number}
												aria-label={`Print invoice ${row.invoice_number}`}
												title={printingInvoiceNumber === row.invoice_number ? 'Sending to printer...' : 'Print / PDF'}
												onclick={(event) => {
													event.stopPropagation();
													void printInvoice(row);
												}}
											>
												{#if printingInvoiceNumber === row.invoice_number}
													<LoaderCircle class="h-4 w-4 animate-spin" aria-label="Printing" />
												{:else}
													<Printer class="h-4 w-4" />
												{/if}
											</Button>
										</Table.Cell>
									</Table.Row>
								{/each}
							</Table.Body>
						</Table.Root>
					{:else}
						<div class="flex min-h-56 flex-col items-center justify-center px-6 py-10 text-center">
							<div
								class="flex h-12 w-12 items-center justify-center rounded-full bg-primary/10 text-primary"
							>
								<ReceiptText class="h-5 w-5" />
							</div>
							<h3 class="mt-4 font-medium">Your sales activity will appear here</h3>
							<p class="mt-1 max-w-sm text-sm text-muted-foreground">
								Create your first sales invoice to start tracking revenue and tax collection for
								this year.
							</p>
							<Button variant="secondary" class="mt-4" onclick={() => navigate('sales-invoice')}>
								Create invoice
							</Button>
						</div>
					{/if}
					<InvoicePdfViewer bind:open={invoicePDFDialog} name={invoiceName} src={invoicePDFBlob} />
				</div>

				<div class="overflow-hidden rounded-xl border bg-card">
					<div class="flex items-center justify-between border-b p-5">
						<div>
							<h2 class="font-semibold">Top customers</h2>
							<p class="mt-1 text-sm text-muted-foreground">By total sales value</p>
						</div>
						<Banknote class="h-5 w-5 text-muted-foreground/60" />
					</div>
					{#if topCustomers.length}
						<div class="divide-y">
							{#each topCustomers as customer, index}
								<div class="flex items-center justify-between gap-3 p-4">
									<div class="flex min-w-0 items-center gap-3">
										<span class="text-sm text-muted-foreground">{index + 1}</span>
										<span class="truncate text-sm font-medium">{customer.name}</span>
									</div>
									<span class="shrink-0 text-sm font-semibold tabular-nums">{formatAmount(customer.amount)}</span>
								</div>
							{/each}
						</div>
					{:else}
						<div class="flex min-h-56 flex-col items-center justify-center px-6 py-10 text-center">
							<div
								class="flex h-12 w-12 items-center justify-center rounded-full bg-muted text-muted-foreground"
							>
								<CircleDot class="h-5 w-5" />
							</div>
							<h3 class="mt-4 font-medium">No customer data yet</h3>
							<p class="mt-1 max-w-xs text-sm text-muted-foreground">
								Customers will be ranked automatically as you record invoices.
							</p>
							<Button variant="secondary" class="mt-4" onclick={() => navigate('customer-master')}>
								Add customer
							</Button>
						</div>
					{/if}
				</div>
			</div>

			{#if !invoiceCount}
				<div class="rounded-xl border bg-card p-5 sm:p-6">
					<div class="flex flex-col gap-5 sm:flex-row sm:items-center sm:justify-between">
						<div>
							<div class="flex items-center gap-2 text-sm font-semibold">
								<CircleCheck class="h-4 w-4 text-primary" />
								Getting started
							</div>
							<p class="mt-1 text-sm text-muted-foreground">
								Complete these steps to make your first invoice.
							</p>
						</div>
						<div class="grid gap-3 text-sm sm:grid-cols-3">
							<button
								type="button"
								class="flex items-center gap-2 text-left text-muted-foreground hover:text-foreground"
								onclick={() => navigate('branch-owner')}
							>
								<span class="flex h-6 w-6 shrink-0 items-center justify-center rounded-full border text-xs">
									{#if businessDetailsComplete}<Check class="h-3.5 w-3.5" />{:else}1{/if}
								</span>
								Add business details
							</button>
							<button
								type="button"
								class="flex items-center gap-2 text-left text-muted-foreground hover:text-foreground"
								onclick={() => navigate('customer-master')}
							>
								<span class="flex h-6 w-6 shrink-0 items-center justify-center rounded-full border text-xs">
									{#if customerCount > 0}<Check class="h-3.5 w-3.5" />{:else}2{/if}
								</span>
								Add a customer
							</button>
							<button
								type="button"
								class="flex items-center gap-2 text-left text-muted-foreground hover:text-foreground"
								onclick={() => navigate('sales-invoice')}
							>
								<span class="flex h-6 w-6 shrink-0 items-center justify-center rounded-full border text-xs">
									{#if invoiceCount > 0}<Check class="h-3.5 w-3.5" />{:else}3{/if}
								</span>
								Create an invoice
							</button>
						</div>
					</div>
				</div>
			{/if}
		{/if}
	</div>
</div>
