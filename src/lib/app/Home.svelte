<script lang="ts">
    import * as Sidebar from "$lib/components/ui/sidebar/index";
    import AppSidebar from "$lib/components/app-sidebar.svelte";
    import Separator from "$lib/components/ui/separator/separator.svelte";
    import * as Breadcrumb from "$lib/components/ui/breadcrumb/index";
	  import type { Component } from "svelte";
    import Updater from "$lib/app/Updater.svelte";
    import * as AlertDialog from "$lib/components/ui/alert-dialog";
    import { Button } from "$lib/components/ui/button";
    import CircleHelp from "lucide-svelte/icons/circle-help";
    import Sun from "lucide-svelte/icons/sun";
    import Moon from "lucide-svelte/icons/moon";
    import QuickJump from "$lib/components/QuickJump.svelte";
    import { APP_UI_STATE } from "$lib/app/state.svelte";
    import { listen } from "@tauri-apps/api/event";
	  import { TOAST_UPDATES, ToastMessageType } from "$lib/utils/stores";
    import { invoke } from '@tauri-apps/api/core';
  
    let breadcrumbElements: string[] = $state([]);
    let FormComponent: any | Component = $state();
    let shortcutsOpen = $state(false);
    const toggleTheme = () => {
      APP_UI_STATE.mode = APP_UI_STATE.mode === "dark" ? "light" : "dark";
    };
    const handleShortcutsKeydown = (event: KeyboardEvent) => {
      const target = event.target as HTMLElement | null;
      if ((event.ctrlKey || event.metaKey) && event.key.toLowerCase() === 'k') {
        event.preventDefault();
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
      <Sidebar.Inset class="h-screen min-h-0 overflow-hidden">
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
              <QuickJump />
              <Button
                variant="ghost"
                size="icon"
                class="h-9 w-9"
                aria-label="Toggle theme"
                title={`Switch to ${APP_UI_STATE.mode === "dark" ? "light" : "dark"} theme`}
                onclick={toggleTheme}
              >
                {#if APP_UI_STATE.mode === "dark"}
                  <Sun class="size-4" />
                {:else}
                  <Moon class="size-4" />
                {/if}
              </Button>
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
            </div>
          </header>
          <div class="h-full min-h-0 w-full overflow-hidden pt-10">
            <FormComponent />
          </div>
        </Sidebar.Inset>
  </Sidebar.Provider>