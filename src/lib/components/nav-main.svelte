<script lang="ts">
	import * as Collapsible from '$lib/components/ui/collapsible/index.js';
	import * as Sidebar from '$lib/components/ui/sidebar/index.js';
	import ChevronRight from 'lucide-svelte/icons/chevron-right';
	import { onMount } from 'svelte';
	import { type Component } from 'svelte';
	import { APP_NAVIGATION_STATE } from '$lib/app/state.svelte';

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
	let openMenus = $state<Record<string, boolean>>({});

	const onSubMenuClick = (
		menuItem: SubMenuItem,
		menuName: string,
		menuKey: string,
		idx: number
	) => {
		component = menuItem.component;

		selectedMenu = menuName;
		selectedIdx = idx;
		APP_NAVIGATION_STATE.activeKey = menuItem.key;
		APP_NAVIGATION_STATE.context = null;
		openMenus[menuKey] = true;

		breadcrumbElements = [menuName, menuItem.title];
	};

	onMount(() => {
		for (const item of items) {
			if (item.items) openMenus[item.key] = item.isActive ?? false;
		}

		const firstMenu = items.find((item) => item.component || item.items?.length);
		const firstSubMenu = firstMenu?.items?.[0];
		if (firstMenu?.component && !component) {
			onMainMenuClick(firstMenu);
		} else if (firstMenu && firstSubMenu && !component) {
			onSubMenuClick(firstSubMenu, firstMenu.title, firstMenu.key, 0);
		}
	});

	const onMainMenuClick = (menuItem: MainMenuItem) => {
		if (!menuItem.component) return;

		component = menuItem.component;
		selectedMenu = menuItem.title;
		selectedIdx = -1;
		APP_NAVIGATION_STATE.activeKey = menuItem.key;
		APP_NAVIGATION_STATE.context = null;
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
			onSubMenuClick(menuItem.items[0], menuItem.title, menuItem.key, 0);
		}
	};

	const isMainMenuActive = (menuItem: MainMenuItem) => {
		return (
			APP_NAVIGATION_STATE.activeKey === menuItem.key ||
			Boolean(menuItem.items?.some((item) => item.key === APP_NAVIGATION_STATE.activeKey))
		);
	};

	$effect(() => {
		const activeKey = APP_NAVIGATION_STATE.activeKey;
		const activeParent = items.find((item) => item.items?.some((subItem) => subItem.key === activeKey));
		if (activeParent) openMenus[activeParent.key] = true;
	});
</script>

<svelte:window onkeydown={handleShortcut} />

<Sidebar.Group>
	<Sidebar.GroupLabel>Butterfly</Sidebar.GroupLabel>
	<Sidebar.Menu>
		{#each items as mainItem (mainItem.title)}
			{#if mainItem.component && !mainItem.items}
				<Sidebar.MenuItem>
					<Sidebar.MenuButton
						isActive={isMainMenuActive(mainItem)}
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
				<Collapsible.Root
					open={openMenus[mainItem.key] ?? mainItem.isActive ?? false}
					onOpenChange={(open) => (openMenus[mainItem.key] = open)}
					class="group/collapsible"
				>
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
												isActive={APP_NAVIGATION_STATE.activeKey === subItem.key}
												>
													{#snippet child({ props })}
														<button
															type="button"
															onclick={() => {
																onSubMenuClick(subItem, mainItem.title, mainItem.key, idx);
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
