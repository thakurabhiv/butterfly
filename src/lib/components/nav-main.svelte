<script lang="ts">
	import * as Collapsible from '$lib/components/ui/collapsible/index.js';
	import * as Sidebar from '$lib/components/ui/sidebar/index.js';
	import ChevronRight from 'lucide-svelte/icons/chevron-right';
	import { onMount } from 'svelte';
	import { type Component } from 'svelte';

	type SubMenuItem = {
		key: string;
		title: string;
		component: Component;
		isActive?: boolean;
	};
	type MainMenuItem = {
		key: string;
		title: string;
		url: string;
		icon?: any;
		component?: Component;
		isActive?: boolean;
		shortcut?: string;
		items?: SubMenuItem[];
	};

	let {
		items,
		component = $bindable(),
		breadcrumbElements = $bindable()
	}: {
		items: MainMenuItem[];
		component: Component;
		breadcrumbElements: string[];
	} = $props();

	let selectedMenu = $state('');
	let selectedIdx = $state(-1);
	const onSubMenuClick = (menuItem: SubMenuItem, menuName: string, idx: number) => {
		component = menuItem.component;

		selectedMenu = menuName;
		selectedIdx = idx;

		breadcrumbElements = [menuName, menuItem.title];
	};

	onMount(() => {
		const firstMenu = items.find((item) => item.component || item.items?.length);
		const firstSubMenu = firstMenu?.items?.[0];
		if (firstMenu?.component && !component) {
			onMainMenuClick(firstMenu);
		} else if (firstMenu && firstSubMenu && !component) {
			onSubMenuClick(firstSubMenu, firstMenu.title, 0);
		}
	});

	const onMainMenuClick = (menuItem: MainMenuItem) => {
		if (!menuItem.component) return;

		component = menuItem.component;
		selectedMenu = menuItem.title;
		selectedIdx = -1;
		breadcrumbElements = [menuItem.title];
	};

	const isTextField = (target: EventTarget | null) => {
		return (
			target instanceof HTMLInputElement ||
			target instanceof HTMLTextAreaElement ||
			target instanceof HTMLSelectElement ||
			(target instanceof HTMLElement && target.isContentEditable)
		);
	};

	const handleShortcut = (event: KeyboardEvent) => {
		if (!event.altKey || event.ctrlKey || event.metaKey || event.shiftKey || isTextField(event.target)) {
			return;
		}

		const shortcut = `Alt+${event.key.toUpperCase()}`;
		const menuItem = items.find((item) => item.shortcut === shortcut);
		if (!menuItem) return;

		event.preventDefault();
		if (menuItem.component) {
			onMainMenuClick(menuItem);
		} else if (menuItem.items?.[0]) {
			onSubMenuClick(menuItem.items[0], menuItem.title, 0);
		}
	};
</script>

<svelte:window onkeydown={handleShortcut} />

<Sidebar.Group>
	<Sidebar.GroupLabel>Butterfly</Sidebar.GroupLabel>
	<Sidebar.Menu>
		{#each items as mainItem (mainItem.title)}
			{#if mainItem.component && !mainItem.items}
				<Sidebar.MenuItem>
					<Sidebar.MenuButton
						isActive={selectedMenu === mainItem.title}
						onclick={() => onMainMenuClick(mainItem)}
					>
						{#snippet tooltipContent()}
							{mainItem.title}
						{/snippet}
						{#if mainItem.icon}
							<mainItem.icon />
						{/if}
						<span>{mainItem.title}</span>
					</Sidebar.MenuButton>
				</Sidebar.MenuItem>
			{:else}
				<Collapsible.Root open={mainItem.isActive} class="group/collapsible">
					{#snippet child({ props })}
						<Sidebar.MenuItem {...props}>
							<Collapsible.Trigger>
								{#snippet child({ props })}
									<Sidebar.MenuButton {...props}>
										{#snippet tooltipContent()}
											{mainItem.title}
										{/snippet}
										{#if mainItem.icon}
											<mainItem.icon />
										{/if}
										<span>{mainItem.title}</span>
										{#if mainItem.shortcut}
											<kbd class="ml-auto text-[0.65rem] font-normal text-sidebar-foreground/60 group-data-[collapsible=icon]:hidden">
												{mainItem.shortcut}
											</kbd>
										{/if}
										<ChevronRight
											class="ml-auto transition-transform duration-200 group-data-[state=open]/collapsible:rotate-90"
										/>
									</Sidebar.MenuButton>
								{/snippet}
							</Collapsible.Trigger>
							<Collapsible.Content>
								{#if mainItem.items}
									<Sidebar.MenuSub>
										{#each mainItem.items as subItem, idx}
											<Sidebar.MenuSubItem>
												<Sidebar.MenuSubButton
													isActive={selectedMenu == mainItem.title && selectedIdx == idx}
												>
													{#snippet child({ props })}
														<button
															type="button"
															onclick={() => {
																onSubMenuClick(subItem, mainItem.title, idx);
															}}
															{...props}
														>
															<span>{subItem.title}</span>
														</button>
													{/snippet}
												</Sidebar.MenuSubButton>
											</Sidebar.MenuSubItem>
										{/each}
									</Sidebar.MenuSub>
								{/if}
							</Collapsible.Content>
						</Sidebar.MenuItem>
					{/snippet}
				</Collapsible.Root>
			{/if}
		{/each}
	</Sidebar.Menu>
</Sidebar.Group>
