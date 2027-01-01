<script lang="ts">
    import * as Sidebar from "$lib/components/ui/sidebar/index";
    import AppSidebar from "$lib/components/app-sidebar.svelte";
    import Separator from "$lib/components/ui/separator/separator.svelte";
    import * as Breadcrumb from "$lib/components/ui/breadcrumb/index";
	  import type { Component } from "svelte";
    import Updater from "$lib/app/Updater.svelte";
    import * as AlertDialog from "$lib/components/ui/alert-dialog";
    import { Button } from "$lib/components/ui/button";
    import { Input } from "$lib/components/ui/input";
    import CircleHelp from "lucide-svelte/icons/circle-help";
    import Search from "lucide-svelte/icons/search";
    import { APP_NAVIGATION_STATE } from "$lib/app/state.svelte";

    import { listen } from "@tauri-apps/api/event";
	  import { TOAST_UPDATES, ToastMessageType } from "$lib/utils/stores";
    import { invoke } from '@tauri-apps/api/core';
  
    let breadcrumbElements: string[] = $state([]);
    let FormComponent: any | Component = $state();
    let shortcutsOpen = $state(false);
    let quickJumpOpen = $state(false);
    let quickJumpQuery = $state('');
    let quickJumpResults: { label: string; detail: string; target: string }[] = $state([]);
    let quickJumpRequest = 0;

    const navigate = (target: string) => {
      APP_NAVIGATION_STATE.goTo?.(target);
    };

    const searchQuickJump = async (query: string) => {
      quickJumpQuery = query;
      const request = ++quickJumpRequest;
      if (!query.trim()) {
        quickJumpResults = [];
        return;
      }

      try {
        const [customers, products, financialYear] = await Promise.all([
          invoke<any[]>('find_vendors', { name: query }),
          invoke<any[]>('find_products', { query }),
          invoke<string>('get_current_fy')
        ]);
        const invoices = await invoke<any[]>('get_sales_register', { financialYear });
        if (request !== quickJumpRequest) return;

        const normalized = query.toLowerCase();
        quickJumpResults = [
          ...customers
            .filter((item) => String(item.vendor_name ?? '').toLowerCase().includes(normalized))
            .slice(0, 4)
            .map((item) => ({
              label: item.vendor_name,
              detail: 'Customer',
              target: 'customer-master'
            })),
          ...products
            .filter((item) => String(item.short_name ?? '').toLowerCase().includes(normalized))
            .slice(0, 4)
            .map((item) => ({
              label: item.short_name,
              detail: 'Product',
              target: 'product-master'
            })),
          ...invoices
            .filter((item) => String(item.invoice_number ?? '').toLowerCase().includes(normalized))
            .slice(0, 4)
            .map((item) => ({
              label: item.invoice_number,
              detail: `Invoice · ${item.vendor_name ?? 'Customer'}`,
              target: 'sales-invoice'
            }))
        ].slice(0, 10);
      } catch {
        if (request === quickJumpRequest) quickJumpResults = [];
      }
    };

    const selectQuickJumpResult = (target: string) => {
      navigate(target);
      quickJumpOpen = false;
      quickJumpQuery = '';
      quickJumpResults = [];
    };

    const handleShortcutsKeydown = (event: KeyboardEvent) => {
      const target = event.target as HTMLElement | null;
      if ((event.ctrlKey || event.metaKey) && event.key.toLowerCase() === 'k') {
        event.preventDefault();
        quickJumpOpen = true;
        return;
      }
      if (
        event.key === '?' &&
        !event.ctrlKey &&
        !event.metaKey &&
        !event.altKey &&
        !target?.matches('input, textarea, select, [contenteditable="true"]')
      ) {
        event.preventDefault();
        shortcutsOpen = true;
      }
    };

    listen("backup-started", (_event) => {
      let toastData = {
        type: ToastMessageType.PROMISE,
        title: "Database backup started",
        description: "Database backup completed successfully",
        failureMessage: "Database backup failed",
        promise: invoke('backup_database')
      };

      TOAST_UPDATES.set(toastData);
    });
  </script>

  <svelte:window onkeydown={handleShortcutsKeydown} />
  
  <Updater />
  <Sidebar.Provider>
      <AppSidebar bind:component={FormComponent} bind:breadcrumbElements />
      <Sidebar.Inset class="h-screen">
          <header
            class="absolute inset-x-0 top-0 z-10 flex h-10 w-full items-center justify-between gap-2 bg-background transition-[width,height] ease-linear group-has-[[data-collapsible=icon]]/sidebar-wrapper:h-12"
          >
            <div class="flex items-center gap-2 px-4">
              <Sidebar.Trigger class="-ml-1" />
              <Separator orientation="vertical" class="mr-2 h-4" />
              <Breadcrumb.Root>
                <Breadcrumb.List>
                  {#each breadcrumbElements as element, idx}
                    {#if idx != breadcrumbElements.length-1}
                      <Breadcrumb.Item class="hidden md:block">
                        <Breadcrumb.Link href="#">{element}</Breadcrumb.Link>
                      </Breadcrumb.Item>
                      <Breadcrumb.Separator class="items-center h-3 hidden md:block" />
                    {:else}
                      <Breadcrumb.Item>
                        <Breadcrumb.Page>{element}</Breadcrumb.Page>
                      </Breadcrumb.Item>
                    {/if}
                  {/each}
                </Breadcrumb.List>
              </Breadcrumb.Root>
            </div>
            <div class="mr-2 flex items-center gap-1">
              <AlertDialog.Root bind:open={quickJumpOpen}>
                <AlertDialog.Trigger>
                  <Button
                    variant="ghost"
                    size="icon"
                    class="h-9 w-9"
                    aria-label="Quick jump"
                    title="Quick jump (Ctrl/Cmd+K)"
                  >
                    <Search class="size-4" />
                  </Button>
                </AlertDialog.Trigger>
                <AlertDialog.Content class="max-w-lg">
                  <AlertDialog.Header>
                    <AlertDialog.Title>Quick jump</AlertDialog.Title>
                    <AlertDialog.Description>
                      Search customers, products, invoices, or jump to a workspace.
                    </AlertDialog.Description>
                  </AlertDialog.Header>
                  <Input
                    autofocus
                    value={quickJumpQuery}
                    placeholder="Search customers, products, invoices..."
                    oninput={(event) =>
                      void searchQuickJump((event.currentTarget as HTMLInputElement).value)}
                  />
                  <div class="max-h-64 overflow-auto border" aria-live="polite">
                    {#if quickJumpResults.length}
                      {#each quickJumpResults as result}
                        <button
                          type="button"
                          class="flex w-full items-center justify-between gap-4 px-3 py-2 text-left text-sm hover:bg-accent"
                          onclick={() => selectQuickJumpResult(result.target)}
                        >
                          <span class="truncate">{result.label}</span>
                          <span class="shrink-0 text-xs text-muted-foreground">{result.detail}</span>
                        </button>
                      {/each}
                    {:else if quickJumpQuery}
                      <p class="px-3 py-4 text-sm text-muted-foreground">No matching records.</p>
                    {:else}
                      <div class="divide-y text-sm">
                        <button class="block w-full px-3 py-2 text-left hover:bg-accent" onclick={() => selectQuickJumpResult('dashboard')}>Dashboard</button>
                        <button class="block w-full px-3 py-2 text-left hover:bg-accent" onclick={() => selectQuickJumpResult('sales-invoice')}>New sales invoice</button>
                        <button class="block w-full px-3 py-2 text-left hover:bg-accent" onclick={() => selectQuickJumpResult('customer-master')}>Customer master</button>
                      </div>
                    {/if}
                  </div>
                  <AlertDialog.Footer>
                    <AlertDialog.Cancel>Close</AlertDialog.Cancel>
                  </AlertDialog.Footer>
                </AlertDialog.Content>
              </AlertDialog.Root>
            </div>
            <AlertDialog.Root bind:open={shortcutsOpen}>
              <AlertDialog.Trigger>
                <Button
                  variant="ghost"
                  size="icon"
                  class="mr-4 h-9 w-9"
                  aria-label="View keyboard shortcuts"
                  title="Keyboard shortcuts (?)"
                >
                  <CircleHelp class="size-5" />
                </Button>
              </AlertDialog.Trigger>
              <AlertDialog.Content class="max-w-md">
                <AlertDialog.Header>
                  <AlertDialog.Title>Keyboard shortcuts</AlertDialog.Title>
                  <AlertDialog.Description>
                    Use these shortcuts to move through common tasks faster.
                  </AlertDialog.Description>
                </AlertDialog.Header>
                <div class="divide-y border-y text-sm">
                  <div class="flex items-center justify-between gap-6 py-3">
                    <span>Show this help</span>
                    <kbd class="border bg-muted px-2 py-1 text-xs font-medium">?</kbd>
                  </div>
                  <div class="flex items-center justify-between gap-6 py-3">
                    <span>Save or update an invoice</span>
                    <kbd class="border bg-muted px-2 py-1 text-xs font-medium">Ctrl / Cmd + S</kbd>
                  </div>
                  <div class="flex items-center justify-between gap-6 py-3">
                    <span>Move through suggestions</span>
                    <kbd class="border bg-muted px-2 py-1 text-xs font-medium">↑ / ↓</kbd>
                  </div>
                  <div class="flex items-center justify-between gap-6 py-3">
                    <span>Select a suggestion</span>
                    <kbd class="border bg-muted px-2 py-1 text-xs font-medium">Enter</kbd>
                  </div>
                  <div class="flex items-center justify-between gap-6 py-3">
                    <span>Close suggestions or dialogs</span>
                    <kbd class="border bg-muted px-2 py-1 text-xs font-medium">Esc</kbd>
                  </div>
                </div>
                <AlertDialog.Footer>
                  <AlertDialog.Cancel>Close</AlertDialog.Cancel>
                </AlertDialog.Footer>
              </AlertDialog.Content>
            </AlertDialog.Root>
          </header>
          <div class="w-full h-full pt-10">
            <FormComponent />
          </div>
        </Sidebar.Inset>
  </Sidebar.Provider>