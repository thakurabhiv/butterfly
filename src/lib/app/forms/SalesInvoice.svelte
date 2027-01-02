<script lang="ts">
    import { invoke } from '@tauri-apps/api/core';
    import { onMount, tick } from 'svelte';

    import { Button } from '$lib/components/ui/button';
    import { Input } from '$lib/components/ui/input';
    import { ScrollArea } from '$lib/components/ui/scroll-area';
    import * as Select from '$lib/components/ui/select';

    import type { z } from 'zod';

    import Grid, { ColumnType, type Column } from '$lib/app/Grid.svelte';
    import KAutoComplete from '$lib/components/custom/KAutoComplete.svelte';
    import KField from '$lib/components/custom/KField.svelte';
    import InvoicePdfViewer from '$lib/components/custom/InvoicePdfViewer.svelte';

    import {
    	Mode,
    	dateToISOString,
    	debounceWrapper,
    	formatAmount,
    	getFormattedDateString,
    	log,
    	removeEmptyFields,
        buildInvoiceData,
		time
    } from '$lib/utils/common';
    import { generateInvoicePdf } from '$lib/utils/invoice-pdf';
    import type {
    	BranchOwnerDetailsType,
    	InvoiceProductType,
    	InvoiceSummaryType,
    	ProductDetailsType,
    	TaxDetailsType,
    	VendorDetailsType,
        StateListType
    } from '$lib/utils/schemas';
    import {
    	InvoiceDetailsSchema,
    	InvoiceProductSchema,
    	InvoiceSummarySchema,
    	ProductDetailsSchema,
    	VendorDetailsSchema,
    	getInitialObject
    } from '$lib/utils/schemas';
    import { TOAST_UPDATES, type ToastMessage, ToastMessageType } from '$lib/utils/stores';
    import { APP_NAVIGATION_STATE } from '$lib/app/state.svelte';
    import { calculateGstSplit, calculateInvoiceTotals } from '$lib/gst';

    let financialYears: { label: string, value: string }[] = $state([]);
    let financialYearPlaceHolder = "Financial Year";
    let financialYear = $state("");
	const financialYearTriggerContent = $derived(
		financialYears.find((f) => f.value == financialYear)?.label ?? financialYearPlaceHolder
	);
    let productNameInput: KAutoComplete | undefined;
    let vendorNameInput: KAutoComplete | undefined;
    let productQuantityInput: Input | undefined;
    let productBagsInput: Input | undefined;

    let restrictInvoiceEntry = $state(false);
    let showInvoice = $state(false);
    let openInvoiceDialog = $state(false);

    // based on this flag, we either save invoice data or update it
    let invoiceMode = $state(Mode.ADD);

    // branch owner details
    let branchOwnerDetails = {} as BranchOwnerDetailsType;
    let taxDetails = $state({} as TaxDetailsType);

    let vendorFormData: VendorDetailsType = $state(getInitialObject(VendorDetailsSchema));
    const onVendorEmpty = () => {
        vendorFormData = {} as VendorDetailsType;
        taxDetails = {} as TaxDetailsType;
    }

    let productFormData: ProductDetailsType = $state(getInitialObject(ProductDetailsSchema));
    const onProductEmpty = () => {
        productFormData = {} as ProductDetailsType;
        invoiceProductData = {} as InvoiceProductType;
    }

    let invoiceSummaryFormData: InvoiceSummaryType = $state(getInitialObject(InvoiceSummarySchema));
    let invoiceSummaryValidationMessages = $state({} as InvoiceSummaryType);
    let invoiceProductData: InvoiceProductType = $state(getInitialObject(InvoiceProductSchema));
    let invoiceProductValidationMessages = $state({} as InvoiceProductType);
    let invoiceProductDataMode: Mode = $state(Mode.ADD);

    let prodUpdateIdx = -1;

    const vendorNameAutoCompleteData = {
        src: async (query: string) => {
            return await invoke("find_vendors", { name: query })
        },
        key: "vendor_name"
    };

    const productNameAutoCompleteData = {
        src: async (query: string) => {
            return await invoke("find_products", { query })
        },
        key: "short_name"
    }

    const invoiceAutoCompleteData = {
        src: async (query: string) => {
            return await invoke("find_sales_invoice_number", { query })
        },
        key: "invoice_number"
    }

    const onInvoiceNumberSelection = (event: any) => {
        const invoiceSummary = event.data as InvoiceSummaryType;
        
        invoke("get_invoice_with_details", { invoiceSummary })
        .then((allDetails: any) => {
                invoiceMode = Mode.UPDATE;
                let [ summary, vendor, __taxDetails, productList ] = allDetails;
                financialYear = summary.financial_year;

                summary.invoice_date = getFormattedDateString(new Date(summary.invoice_date));
                vendorFormData = vendor;
                productData = productList;
                taxDetails = __taxDetails;
                if (branchOwnerDetails.state_id == vendorFormData.state_id) {
                    taxDetails.tax_rate1 = "0";
                } else {
                    taxDetails.tax_rate2 = "0";
                    taxDetails.tax_rate3 = "0";
                }

                taxDetails.tax_name1 += ` (${taxDetails.tax_rate1}%)`;
                taxDetails.tax_name2 += ` (${taxDetails.tax_rate2}%)`;
                taxDetails.tax_name3 += ` (${taxDetails.tax_rate3}%)`;

                invoiceSummaryFormData = summary;
                invoiceName = `Invoice_${invoiceSummaryFormData.invoice_number}.pdf`;                
                
                tick().then(onProductDataChanged);
                tick().then(() => {
                    calculateAllAmounts(false);
                })

                restrictInvoiceEntry = true;
                showInvoice = true;
            })
            .catch((err) => {
                const toastMessage: ToastMessage = {
                    title: `Error`,
                    description: `Error while fetching sales invoice: ${err}`,
                    type: ToastMessageType.ERROR
                }
                TOAST_UPDATES.set(toastMessage);

                invoiceMode = Mode.ADD;
            });
    }

    const onFinancialYearSelection = async (value: any) => {
        // first need to check whether tax details entered for particular financial year
        // otherwise invoice should not go through
        const taxDetailsFound = await invoke('has_tax_details_for', { fy: value });
        if (!taxDetailsFound) {
            const toastMessage: ToastMessage = {
                title: `No tax details for ${value.value}`,
                description: `Please add tax details for financial year ${value.value} before creating invoice`,
                type: ToastMessageType.WARNING
            }
            TOAST_UPDATES.set(toastMessage);
            resetAll();

            return;
        }

        invoiceSummaryFormData.financial_year = value as string;
        const financialYear = invoiceSummaryFormData.financial_year.replace("-", "")

        invoke('next_invoice_id', { fy: financialYear })
            .then((id) => {
                invoiceSummaryFormData.invoice_number = id as string;
                invoiceName = `Invoice_${invoiceSummaryFormData.invoice_number}.pdf`;
                loadTaxDetails();
            })
            .catch(console.error);
    }

    const onVendorSelection = (event: any) => {
        vendorFormData = event.data as VendorDetailsType;
        invoiceSummaryFormData.vendor_id = vendorFormData.vendor_id as string;

        loadTaxDetails();
    }

    const onProductSelection = (event: any) => {
        productFormData = event.data as ProductDetailsType;

        log(JSON.stringify(productFormData) + "\n");
        invoiceProductData.product_id = productFormData.product_id;
        invoiceProductData.short_name = productFormData.short_name;
        invoiceProductData.hsn_sac = productFormData.hsn_sac;
        invoiceProductData.price = String(productFormData.price ?? '');
        productFormData.price = String(productFormData.price ?? '');
        calculateProductAmount();
        void tick().then(() => productQuantityInput?.focus());
    }

    const handleLineKeydown = (event: KeyboardEvent, lastCell = false) => {
        if (event.key !== 'Enter' && event.key !== 'Tab') return;
        event.preventDefault();
        if (lastCell && event.key === 'Enter') {
            void onProductAdd().then(() => productNameInput?.focus());
        } else if ((event.currentTarget as HTMLInputElement).id === 'product-quantity') {
            productBagsInput?.focus();
        }
    };

    const loadTaxDetails = () => {
        if (invoiceSummaryFormData.financial_year && vendorFormData.vendor_id) {
            invoke<TaxDetailsType>("find_latest_tax_details", { financialYear: invoiceSummaryFormData.financial_year })
                .then((value: TaxDetailsType) => {
                    invoiceSummaryFormData.tax_id = `${value.tax_id}`;
                    if (branchOwnerDetails.state_id == vendorFormData.state_id) {
                        value.tax_rate1 = "0";
                    } else {
                        value.tax_rate2 = "0";
                        value.tax_rate3 = "0";
                    }

                    value.tax_name1 += ` (${value.tax_rate1}%)`;
                    value.tax_name2 += ` (${value.tax_rate2}%)`;
                    value.tax_name3 += ` (${value.tax_rate3}%)`;

                    taxDetails = value;
                })
                .catch(console.error);
        }
    }

    const calculateProductAmount = () => {
        invoiceProductData.amount = (parseFloat(invoiceProductData.price) * parseFloat(invoiceProductData.quantity)).toFixed(2);
    }

    const onProductAdd = async () => {
        // validate entered product schema
        invoiceProductValidationMessages = {} as InvoiceProductType;
        invoiceProductData.id = invoiceProductData.id || (0 as unknown as string);

        const zResult = InvoiceProductSchema.safeParse(invoiceProductData);
        if (!zResult.success) {
            let issues = zResult.error.issues;
            invoiceProductValidationMessages = issues.reduce((result: any, item) => {
                result[item.path[0]] = item.message;
                return result;
            }, {});

            return;
        }

        const data = zResult.data;
        switch (invoiceProductDataMode) {
            case Mode.ADD:
                productData = [...productData, data]
                break;
            case Mode.UPDATE:
                productData[prodUpdateIdx] = data;
                productData = [...productData];

                invoiceProductDataMode = Mode.ADD;
                prodUpdateIdx = -1;
                break;
        }
        onProductDataChanged();

        invoiceProductData = {} as InvoiceProductType;
        productFormData = {} as ProductDetailsType;
        tick().then(() => productNameInput?.focus());

        calculateAllAmounts();
    }

    const onProductEdit = async (event: any) => {
        invoiceProductData = event.data as InvoiceProductType;
        prodUpdateIdx = event.index;

        productFormData = {} as ProductDetailsType;
        productFormData.short_name = invoiceProductData.short_name;
        productFormData.hsn_sac = invoiceProductData.hsn_sac;
        productFormData.price = invoiceProductData.price;

        invoiceProductDataMode = Mode.UPDATE;
        await tick()
        productQuantityInput?.focus();
        await tick();
        (productQuantityInput?.element() as HTMLInputElement | undefined)?.select();
    }

    const onProductDelete = async (event: any) => {
        let data = event.data as InvoiceProductType;
        let filteredData = productData.filter((value) => data.product_id != value.product_id);

        productData = filteredData;
        onProductDataChanged();
        await tick();
        calculateAllAmounts();
        
        if (invoiceProductDataMode == Mode.UPDATE && invoiceProductData.product_id == data.product_id) {
            invoiceProductDataMode = Mode.ADD;

            productFormData = {} as ProductDetailsType;
            tick().then(() => productNameInput?.focus());
        }
    }

    const resetAll = async () => {
        financialYear = "";
        invoiceSummaryFormData = {} as InvoiceSummaryType;
        setupInvoiceDate();

        vendorFormData = {} as VendorDetailsType;
        invoiceProductValidationMessages = {} as InvoiceProductType;
        invoiceSummaryValidationMessages = {} as InvoiceSummaryType;
        productFormData = {} as ProductDetailsType;
        invoiceProductData = {} as InvoiceProductType;
        productData = [];
        invoiceProductDataMode = Mode.ADD;
        totalAmount = 0;
        restrictInvoiceEntry = false;
        showInvoice = false;
        invoiceMode = Mode.ADD;
    }

    const setupFY = async () => {
        let allFY = await invoke("get_all_financial_year") as any[];
		financialYears = allFY.map(({financial_year}) => {
			return { label: financial_year, value: financial_year }
		})
    }

    const setupInvoiceDate = () => {
        invoiceSummaryFormData.invoice_date = getFormattedDateString(new Date())
    }

    const loadBranchOwnerDetails = () => {
        invoke<BranchOwnerDetailsType[]>("find_all_branch_owner_details")
            .then((value) => {
                if (!value || value.length == 0) {
                    const toastMessage: ToastMessage = {
                        title: "Missing Details",
                        description: "Please enter branch owner details before generating any invoice",
                        type: ToastMessageType.ERROR
                    }
                    TOAST_UPDATES.set(toastMessage);

                    restrictInvoiceEntry = true;

                    return;
                }

                branchOwnerDetails = value.at(0) as BranchOwnerDetailsType;
            })
            .catch(console.error)
    }

    const initSetup = async () => {
        setupFY();
        setupInvoiceDate();
        loadBranchOwnerDetails();
        const invoice = APP_NAVIGATION_STATE.context?.invoice as InvoiceSummaryType | undefined;
        if (invoice && APP_NAVIGATION_STATE.activeKey === 'sales-invoice') {
            APP_NAVIGATION_STATE.context = null;
            onInvoiceNumberSelection({ data: invoice });
        }
    }

    const calculateTaxableAmount = () => {
        invoiceSummaryFormData.taxable_amount = (totalAmount +  Number.parseFloat(invoiceSummaryFormData.pkg_charges || '0')).toFixed(2);
    }

    const calculateTax = () => {
        invoiceSummaryFormData.tax1 = (
            Number.parseFloat(invoiceSummaryFormData.taxable_amount) / 100 * Number.parseFloat(taxDetails.tax_rate1 || "0")
        ).toFixed(2);
        invoiceSummaryFormData.tax2 = (
            Number.parseFloat(invoiceSummaryFormData.taxable_amount) / 100 * Number.parseFloat(taxDetails.tax_rate2 || "0")
        ).toFixed(2);
        invoiceSummaryFormData.tax3 = (
            Number.parseFloat(invoiceSummaryFormData.taxable_amount) / 100 * Number.parseFloat(taxDetails.tax_rate3 || "0")
        ).toFixed(2);
    }

    const calculateTotal = () => {
        const totalTax = Number.parseFloat(invoiceSummaryFormData.tax1) +
            Number.parseFloat(invoiceSummaryFormData.tax2) +
            Number.parseFloat(invoiceSummaryFormData.tax3);

        invoiceSummaryFormData.total_amount = (Number.parseFloat(invoiceSummaryFormData.taxable_amount) + totalTax).toFixed(2);
    }

    const calculateAllAmounts = async (needTaxCalc: boolean = true) => {
        await tick();
        const interstate = branchOwnerDetails.state_id !== vendorFormData.state_id;
        const taxRate = Number.parseFloat(
            interstate ? taxDetails.tax_rate1 || '0' : taxDetails.tax_rate2 || taxDetails.tax_rate3 || '0'
        );
        const totals = calculateInvoiceTotals(
            productData.map((item) => ({
                amount: Number(item.amount || 0),
                taxRate
            })),
            Number(invoiceSummaryFormData.pkg_charges || 0),
            interstate
        );
        invoiceSummaryFormData.taxable_amount = totals.taxable.toFixed(2);
        invoiceSummaryFormData.tax1 = totals.igst.toFixed(2);
        invoiceSummaryFormData.tax2 = totals.cgst.toFixed(2);
        invoiceSummaryFormData.tax3 = totals.sgst.toFixed(2);
        invoiceSummaryFormData.total_amount = totals.grandTotal.toFixed(2);
        invoiceSummaryFormData.amount = totalAmount.toFixed(2);
    }

    const onPackagingChargesInput = debounceWrapper(calculateAllAmounts, 300);

    const save = async (openPrint = false) => {
        const summaryData = removeEmptyFields(invoiceSummaryFormData);
        const invoiceSummaryZResult = InvoiceSummarySchema.safeParse(summaryData);
        
        if (invoiceSummaryZResult.success) {
            let invoiceSummaryData = invoiceSummaryZResult.data;
            const invoiceDetailsList = buildInvoiceDetail();
  
            dateToISOString(invoiceSummaryData);

            const fy = invoiceSummaryFormData.financial_year.replace("-", "")
            const commandName = invoiceMode == Mode.ADD ? "save_invoice_data" : "update_invoice_data";
            const commandArgs = invoiceMode == Mode.ADD ? {
                newInvoiceSummary: invoiceSummaryData,
                newInvoiceDetails: invoiceDetailsList,
                fy
            } : {
                invoiceSummary: invoiceSummaryData,
                invoiceDetails: invoiceDetailsList,
            };

            try {
                await invoke(commandName, commandArgs);
                const toastMessage: ToastMessage = {
                    title: "Success",
                    description: `Invoice ${invoiceMode == Mode.ADD ? 'saved' : 'updated'} successfully`,
                    type: ToastMessageType.SUCCESS
                }
                TOAST_UPDATES.set(toastMessage);

                if (openPrint) {
                    await openInvoice();
                }
                resetAll();
            } catch (err) {
                const toastMessage: ToastMessage = {
                    title: "Error",
                    description: `Error: ${err}`,
                    type: ToastMessageType.ERROR
                }
                TOAST_UPDATES.set(toastMessage);
                log("Error while saving/updating invoice: " + err, "error");
            }
        }
    }

    const handleKeydown = (event: KeyboardEvent) => {
        if ((event.ctrlKey || event.metaKey) && event.key.toLowerCase() === 's') {
            event.preventDefault();
            void save();
        } else if ((event.ctrlKey || event.metaKey) && event.key.toLowerCase() === 'p') {
            event.preventDefault();
            void save(true);
        } else if (event.altKey && (event.key === 'Delete' || event.key === 'Backspace')) {
            event.preventDefault();
            if (productData.length > 1 || invoiceProductDataMode === Mode.UPDATE) {
                onProductDelete({ data: invoiceProductData, index: prodUpdateIdx });
            }
        } else if (event.key === 'Escape' && (productData.length || vendorFormData.vendor_id)) {
            event.preventDefault();
            if (confirm('Discard the current invoice changes?')) resetAll();
        }
    };

    const buildInvoiceDetail = (): z.infer<typeof InvoiceDetailsSchema>[] => {
        const invoiceDetailArr = productData.map((data: z.infer<typeof InvoiceProductSchema>) => {
            const invoiceDetails = {} as z.infer<typeof InvoiceDetailsSchema>;
            invoiceDetails.id = data.id;
            invoiceDetails.invoice_id = (data.invoice_id || 0) as unknown as string;
            invoiceDetails.product_id = data.product_id as number;
            invoiceDetails.quantity = data.quantity;
            invoiceDetails.unit = "KG";
            invoiceDetails.price_per_unit = Number.parseFloat(data.price as unknown as string);
            invoiceDetails.no_of_bags = data.no_of_bags as number;
            invoiceDetails.amount = Number.parseFloat(data.amount as unknown as string);
                const split = calculateGstSplit(
                    invoiceDetails.amount,
                    Number.parseFloat(taxDetails.tax_rate1 || "0"),
                    branchOwnerDetails.state_id !== vendorFormData.state_id
                );
                invoiceDetails.tax1 = split.igst;
                invoiceDetails.tax2 = split.cgst;
                invoiceDetails.tax3 = split.sgst;
            invoiceDetails.total_amount = invoiceDetails.amount + invoiceDetails.tax1 + invoiceDetails.tax2 + invoiceDetails.tax3;

            return invoiceDetails;
        })

        return invoiceDetailArr;
    }

    let productColumns: Column[] = [
        { key: "short_name", name: "Product" },
        { key: "hsn_sac", name: "HSN" },
        { key: "price", name: "Price", type: ColumnType.Amount },
        { key: "quantity", name: "Quantity (KG)" },
        { key: "amount", name: "Amount", type: ColumnType.Amount },
        { key: "no_of_bags", name: "No. Of Bags" },
    ];
    let productData: z.infer<typeof InvoiceProductSchema>[] = $state([]);
    let totalAmount = $state(0);
    const gstBreakup = $derived.by(() => {
        const interstate = branchOwnerDetails.state_id !== vendorFormData.state_id;
        const taxRate = Number.parseFloat(
            interstate ? taxDetails.tax_rate1 || '0' : taxDetails.tax_rate2 || taxDetails.tax_rate3 || '0'
        );
        return productData.map((item) => {
            const split = calculateGstSplit(Number(item.amount || 0), taxRate, interstate);
            return {
                hsn: item.hsn_sac || '--',
                taxable: Number(item.amount || 0),
                ...split,
                totalTax: split.igst + split.cgst + split.sgst
            };
        });
    });

    const onProductDataChanged = () => {
        if (productData.length > 0) {
            let total = 0;
            productData.forEach((data) => {
                total += +data.amount;
            })

            totalAmount = total;
            invoiceSummaryFormData.amount = `${total}`;
        }
    }

    let invoiceName = $state("");
    let invoicePDFBlob: Blob = $state(null as unknown as Blob);
    const openInvoice = async () => {
        const invoicePayload = await buildInvoicePayload();

        generateInvoicePdf(invoicePayload)
            .then((blob) => {
                openInvoiceDialog = true;
                // wait for 200ms, for smooth animation of sheet 
                time(250).then(() => invoicePDFBlob = blob);
            })
            .catch((reason: any) => {
                const errMsg = reason && Object.hasOwn(reason, "error") ? reason.error : reason;
                console.log(errMsg);

                const toastMessage: ToastMessage = {
                    title: 'Error',
                    description: `Unable to generate invoice, error: ${errMsg}`,
                    type: ToastMessageType.ERROR,
                };
                TOAST_UPDATES.set(toastMessage);
            });
    };

    const buildInvoicePayload = async () => {
        type InvoiceDetailInferType = z.infer<typeof InvoiceDetailsSchema>;
        let vendorState = await invoke("get_state", { stateId: vendorFormData.state_id }) as StateListType;
        let invoiceDetails = buildInvoiceDetail() as InvoiceDetailInferType[];
        
        let productIds = invoiceDetails.map((invoiceDetail: InvoiceDetailInferType) => invoiceDetail.product_id)
        let products = (await invoke("get_multiple_products", { productIds })) as ProductDetailsType[]
        let productMap = products.reduce((acc: any, product: ProductDetailsType) => {
            acc[product.product_id as string] = product;
            return acc;
        }, {})

        return buildInvoiceData(
            branchOwnerDetails, invoiceSummaryFormData,
            vendorFormData, vendorState,
            invoiceDetails, productMap,
            taxDetails
        )
    }
    
    onMount(async () => {
    await initSetup();
    await tick();
    vendorNameInput?.focus();
    })
</script>

<svelte:window onkeydown={handleKeydown} />

<div class="h-full min-h-0 overflow-hidden bg-muted/20">
    <ScrollArea class="h-full min-h-0">
        <div class="mx-auto w-full max-w-[1600px] space-y-3 px-4 pb-6 pt-3">
            <div class="flex flex-wrap items-end justify-between gap-3">
                <div>
                    <p class="text-lg font-semibold tracking-tight">Sales invoice</p>
                    <p class="text-sm text-muted-foreground">Create and manage GST invoices</p>
                </div>
                <div class="rounded-md border bg-background px-3 py-2 text-xs text-muted-foreground">
                    <span class="font-medium text-foreground">{invoiceMode == Mode.ADD ? 'New invoice' : 'Editing invoice'}</span>
                    {#if financialYear}<span class="mx-1.5">·</span>FY {financialYear}{/if}
                </div>
            </div>

            <section class="rounded-lg border bg-background p-3 shadow-sm">
                <div class="mb-2 flex items-center justify-between">
                    <div>
                        <h2 class="text-sm font-semibold">Invoice details</h2>
                        <p class="text-xs text-muted-foreground">Set the invoice period, number and date.</p>
                    </div>
                </div>
                <div class="grid grid-cols-1 gap-3 md:grid-cols-3 [&>*]:min-w-0">
                <KField
                    label="Financial Year"
                    mandatory={true}
                    validationMsg={invoiceSummaryValidationMessages.financial_year}
                    forId="invoice-financial-year"
                    class="w-full"
                >
                    <Select.Root
                        type="single"
                        onValueChange={onFinancialYearSelection}
                        bind:value={financialYear}
                        disabled={restrictInvoiceEntry}
                    >
                        <Select.Trigger
                            id="invoice-financial-year"
                            class="h-8 px-2"
                            aria-describedby="invoice-financial-year-error"
                            aria-invalid={Boolean(invoiceSummaryValidationMessages.financial_year)}
                            data-validate
                        >
                            {financialYearTriggerContent}
                        </Select.Trigger>
                        <Select.Content>
                            {#each financialYears as { label, value }}
								<Select.Item {value} {label}>{label}</Select.Item>
							{/each}
                        </Select.Content>
                    </Select.Root>
                </KField>
                <KField
                    label="Invoice Number"
                    mandatory={true}
                    validationMsg={invoiceSummaryValidationMessages.invoice_number}
                    forId="invoice-number"
                    class="w-full"
                >
                    <KAutoComplete
                        bind:value={invoiceSummaryFormData.invoice_number}
                        data={invoiceAutoCompleteData}
                        threshold={3}
                        debounce={700}
                        onSelection={onInvoiceNumberSelection}
                        onEmpty={resetAll}
                        id="invoice-number"
                        class="h-8 px-2"
                        aria-describedby="invoice-number-error"
                        aria-invalid={Boolean(invoiceSummaryValidationMessages.invoice_number)}
                        data-validate
                    />
                </KField>
                <KField
                    label="Invoice Date"
                    mandatory={true}
                    validationMsg={invoiceSummaryValidationMessages.invoice_date}
                    forId="invoice-date"
                    class="w-full"
                >
                    <Input
                        bind:value={invoiceSummaryFormData.invoice_date}
                        type="date"
                        id="invoice-date"
                        class="h-8 px-2 flow-root"
                        aria-describedby="invoice-date-error"
                        aria-invalid={Boolean(invoiceSummaryValidationMessages.invoice_date)}
                        data-validate
                    />
                </KField>
                </div>
            </section>

            <section class="rounded-lg border bg-background p-3 shadow-sm">
                <div class="mb-2">
                    <h2 class="text-sm font-semibold">Customer details</h2>
                    <p class="text-xs text-muted-foreground">Select a customer to populate their billing information.</p>
                </div>
                <div class="grid grid-cols-1 gap-3 md:grid-cols-2 xl:grid-cols-5 [&>*]:min-w-0">
                <KField
                    label="Vendor Name"
                    mandatory={true}
                    validationMsg={invoiceSummaryValidationMessages.vendor_id}
                    forId="vendor-name"
                    class="w-full"
                >
                    <KAutoComplete
                        bind:this={vendorNameInput}
                        bind:value={vendorFormData.vendor_name}
                        data={vendorNameAutoCompleteData}
                        threshold={2}
                        debounce={700}
                        onSelection={onVendorSelection}
                        onEmpty={onVendorEmpty}
                        onCreate={() => APP_NAVIGATION_STATE.goTo?.('customer-master')}
                        createLabel="Create customer"
                        id="vendor-name"
                        disabled={restrictInvoiceEntry}
                        class="h-8 px-2"
                        aria-describedby="vendor-name-error"
                        aria-invalid={Boolean(invoiceSummaryValidationMessages.vendor_id)}
                        data-validate
                    />
                </KField>
                <KField
                    label="Address 1"
                    class="w-full"
                >
                    <Input
                        bind:value={vendorFormData.address1}
                        class="h-8 px-2"
                        readonly
                        tabindex={-1}
                    />
                </KField>
                <KField
                    label="Address 2"
                    class="w-full"
                >
                    <Input
                        bind:value={vendorFormData.address2}
                        class="h-8 px-2"
                        readonly
                        tabindex={-1}
                    />
                </KField>
                <KField
                    label="State"
                    class="w-full"
                >
                    <Input
                        bind:value={vendorFormData.address4}
                        class="h-8 px-2"
                        readonly
                        tabindex={-1}
                    />
                </KField>
                <KField
                    label="Vendor TIN"
                    class="w-full"
                >
                    <Input
                        bind:value={vendorFormData.vgstin}
                        class="h-8 px-2"
                        readonly
                        tabindex={-1}
                    />
                </KField>
                </div>
            </section>

            <section class="rounded-lg border bg-background p-3 shadow-sm">
                <div class="mb-2 flex flex-wrap items-end justify-between gap-2">
                    <div>
                        <h2 class="text-sm font-semibold">Line items</h2>
                        <p class="text-xs text-muted-foreground">Add products, quantities and pricing to this invoice.</p>
                    </div>
                    <div class="rounded-md bg-muted px-3 py-1.5 text-sm tabular-nums">
                        Items total <span class="ml-1 font-semibold">{formatAmount(totalAmount)}</span>
                    </div>
                </div>
                <div class="grid grid-cols-1 gap-4 xl:grid-cols-[minmax(0,1fr)_minmax(26rem,1.15fr)]">
                <div class="rounded-md border bg-muted/20 p-3">
                    <div class="grid grid-cols-1 gap-3 sm:grid-cols-3 [&>*]:min-w-0">
                        <KField
                            label="Product Name"
                            mandatory={true}
                            forId="product-name"
                            class="content-baseline w-full"
                            validationMsg={invoiceProductValidationMessages.short_name}
                        >
                            <KAutoComplete
                                bind:value={productFormData.short_name}
                                bind:this={productNameInput}
                                data={productNameAutoCompleteData}
                                threshold={2}
                                debounce={700}
                                onSelection={onProductSelection}
                                onEmpty={onProductEmpty}
                                id="product-name"
                                class="h-8 px-2"
                                aria-describedby="product-name-error"
                                aria-invalid={Boolean(invoiceProductValidationMessages.short_name)}
                                data-validate
                            />
                        </KField>
                        <KField
                            label="HSN"
                            class="content-baseline w-full"
                        >
                            <Input
                                bind:value={productFormData.hsn_sac}
                                class="h-8 px-2"
                                readonly
                                tabindex={-1}
                            />
                        </KField>
                        <KField
                            label="Rate / KG"
                            class="content-baseline w-full"
                        >
                            <Input
                                bind:value={productFormData.price}
                                type="number"
                                class="h-8 px-2 text-right text-blue-500 font-bold"
                                tabindex={-1}
                                readonly
                            />
                        </KField>
                    </div>
                    <div class="mt-3 grid grid-cols-1 gap-3 sm:grid-cols-3 [&>*]:min-w-0">
                        <KField
                            label="Quantity (KG)"
                            mandatory={true}
                            forId="product-quantity"
                            class="content-baseline w-full"
                            validationMsg={invoiceProductValidationMessages.quantity}
                        >
                            <Input
                                type="number"
                                bind:this={productQuantityInput}
                                bind:value={invoiceProductData.quantity}
                                id="product-quantity"
                                class="h-8 px-2 text-right"
                                aria-describedby="product-quantity-error"
                                aria-invalid={Boolean(invoiceProductValidationMessages.quantity)}
                                oninput={calculateProductAmount}
                                onkeydown={(event) => handleLineKeydown(event)}
                                data-validate
                            />
                        </KField>
                        <KField
                            label="Amount (₹)"
                            class="content-baseline w-full"
                        >
                            <Input
                                type="number"
                                bind:value={invoiceProductData.amount}
                                class="h-8 px-2 text-right text-green-500 font-bold"
                                readonly
                                tabindex={-1}
                            />
                        </KField>
                        <KField
                            label="No. Of Bags"
                            class="content-baseline w-full"
                            validationMsg={invoiceProductValidationMessages.no_of_bags}
                        >
                            <Input
                                type="number"
                                bind:this={productBagsInput}
                                bind:value={invoiceProductData.no_of_bags}
                                class="h-8 px-2 text-right"
                                onkeydown={(event) => handleLineKeydown(event, true)}
                            />
                        </KField>
                    </div>
                    <div class="mt-3 flex flex-wrap items-center gap-2">
                        <div id="actionButtons" class="flex gap-2">
                            <Button onclick={onProductAdd}>
                                { invoiceProductDataMode == Mode.ADD ? "Add" : "Update" }
                            </Button>
                            <Button variant="destructive" class="bg-red-600">Reset</Button>
                        </div>
                    </div>
                </div>
                <div class="min-w-0 rounded-md border">
                <ScrollArea orientation="vertical" class="max-h-72">
                    <Grid
                        columns={productColumns}
                        data={productData}
                        allowDelete={true}
                        allowEdit={true}
                        onEdit={onProductEdit}
                        onDelete={onProductDelete}
                    />
                </ScrollArea>
                </div>
            </div>
            </section>

            <section class="rounded-lg border bg-background p-3 shadow-sm">
                <div class="mb-2">
                    <h2 class="text-sm font-semibold">Charges and taxes</h2>
                    <p class="text-xs text-muted-foreground">Review taxable value and applicable GST before saving.</p>
                </div>
            <div class="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <KField
                    label="Packaging Charges"
                    class="w-full"
                    validationMsg={invoiceSummaryValidationMessages.pkg_charges}
                >
                    <Input
                        bind:value={invoiceSummaryFormData.pkg_charges}
                        oninput={onPackagingChargesInput}
                        type="number"
                        class="h-8 px-2 text-right"
                        data-validate
                    />
                </KField>
                <KField
                    label="Taxable Amount"
                    class="w-full"
                    validationMsg={invoiceSummaryValidationMessages.taxable_amount}
                >
                    <Input
                        value={invoiceSummaryFormData.taxable_amount}
                        type="number"
                        class="h-8 px-2 text-right"
                        readonly
                        tabindex={-1}
                        data-validate
                    />
                </KField>
            </div>
            <div class="mt-3 grid grid-cols-1 gap-2 sm:grid-cols-3">
                <KField
                    label={taxDetails.tax_name1 || '&nbsp;'}
                    class="w-full"
                >
                    <Input
                        value={invoiceSummaryFormData.tax1}
                        class="h-8 px-2 text-right"
                        readonly
                        tabindex={-1}
                    />
                </KField>
                <KField
                    label={taxDetails.tax_name2 || '&nbsp;'}
                    class="w-full"
                >
                    <Input
                        value={invoiceSummaryFormData.tax2}
                        class="h-8 px-2 text-right"
                        readonly
                        tabindex={-1}
                    />
                </KField>
                <KField
                    label={taxDetails.tax_name3 || '&nbsp;'}
                    class="w-full"
                >
                    <Input
                        value={invoiceSummaryFormData.tax3}
                        class="h-8 px-2 text-right"
                        readonly
                        tabindex={-1}
                    />
                </KField>
            </div>
            {#if gstBreakup.length}
                <details class="mt-3 rounded-md border">
                    <summary class="cursor-pointer px-3 py-2 text-sm font-medium">
                        GST rate-wise breakup
                        <span class="ml-1 text-xs font-normal text-muted-foreground">
                            ({gstBreakup.length} {gstBreakup.length === 1 ? 'item' : 'items'})
                        </span>
                    </summary>
                <div class="overflow-x-auto border-t">
                    <table class="w-full text-xs tabular-nums">
                        <thead class="bg-muted/50 text-left text-muted-foreground">
                            <tr>
                                <th class="px-2 py-1.5">HSN/SAC</th>
                                <th class="px-2 py-1.5 text-right">Taxable</th>
                                <th class="px-2 py-1.5 text-right">CGST</th>
                                <th class="px-2 py-1.5 text-right">SGST</th>
                                <th class="px-2 py-1.5 text-right">IGST</th>
                                <th class="px-2 py-1.5 text-right">Total tax</th>
                            </tr>
                        </thead>
                        <tbody>
                            {#each gstBreakup as row}
                                <tr class="border-t">
                                    <td class="px-2 py-1.5">{row.hsn}</td>
                                    <td class="px-2 py-1.5 text-right">{formatAmount(row.taxable)}</td>
                                    <td class="px-2 py-1.5 text-right">{formatAmount(row.cgst)}</td>
                                    <td class="px-2 py-1.5 text-right">{formatAmount(row.sgst)}</td>
                                    <td class="px-2 py-1.5 text-right">{formatAmount(row.igst)}</td>
                                    <td class="px-2 py-1.5 text-right font-medium">{formatAmount(row.totalTax)}</td>
                                </tr>
                            {/each}
                        </tbody>
                    </table>
                </div>
                </details>
            {/if}
            </section>

            <div class="sticky bottom-0 z-10 flex flex-wrap items-center justify-between gap-4 rounded-lg border bg-background/95 px-4 py-2.5 shadow-lg backdrop-blur">
                <div class="flex items-center gap-4">
                    <div>
                        <div class="text-xs text-muted-foreground">Total Amount (Incl Charges + Tax)</div>
                        <div class="text-2xl font-bold tabular-nums text-green-600">
                            {formatAmount(Number(invoiceSummaryFormData.total_amount || 0))}
                        </div>
                    </div>
                    <div class="hidden flex-wrap gap-2.5 text-xs tabular-nums md:flex">
                    <span>Taxable <strong>{formatAmount(Number(invoiceSummaryFormData.taxable_amount || 0))}</strong></span>
                    <span>CGST <strong>{formatAmount(Number(invoiceSummaryFormData.tax2 || 0))}</strong></span>
                    <span>SGST <strong>{formatAmount(Number(invoiceSummaryFormData.tax3 || 0))}</strong></span>
                    <span>IGST <strong>{formatAmount(Number(invoiceSummaryFormData.tax1 || 0))}</strong></span>
                    <span>Grand total <strong>{formatAmount(Number(invoiceSummaryFormData.total_amount || 0))}</strong></span>
                    </div>
                </div>
                <div class="text-[0.65rem] text-muted-foreground">
                    Ctrl/Cmd+S Save · Ctrl/Cmd+P Save & Print · Alt+Delete Remove · Esc Reset
                </div>
                <div id="actionButtons" class="flex flex-wrap items-center gap-2">
                    <Button size="sm" onclick={() => void save()}>{invoiceMode == Mode.ADD ? "Save" : "Update"}</Button>
                    <Button size="sm" variant="destructive" class="bg-red-600" onclick={resetAll}>Reset</Button>
                    {#if showInvoice}
                        <Button size="sm" onclick={openInvoice}>Show Invoice</Button>
                    {/if}
                </div>
            </div>
        </div>
    </ScrollArea>
    <InvoicePdfViewer bind:open={openInvoiceDialog} name={invoiceName} src={invoicePDFBlob} />
</div>
