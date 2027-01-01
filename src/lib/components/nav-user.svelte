<script lang="ts">
	import * as Avatar from "$lib/components/ui/avatar/index.js";
	import * as DropdownMenu from "$lib/components/ui/dropdown-menu/index.js";
	import * as Sidebar from "$lib/components/ui/sidebar/index.js";
	import { useSidebar } from "$lib/components/ui/sidebar/index.js";
	import ChevronsUpDown from "lucide-svelte/icons/chevrons-up-down";
	import Theme from "lucide-svelte/icons/palette";
	import LogOut from "lucide-svelte/icons/log-out";
	import Exit from "lucide-svelte/icons/square-x";
	import Restart from "lucide-svelte/icons/refresh-ccw";
	import ShieldCheck from 'lucide-svelte/icons/shield-check';
	import { LOGIN_STATE, APP_UI_STATE } from "$lib/app/state.svelte";

	import { TOAST_UPDATES, type ToastMessage, ToastMessageType } from '$lib/utils/stores';

    import { invoke } from '@tauri-apps/api/core';
	import { getVersion } from '@tauri-apps/api/app';
	import { onMount } from 'svelte';

	import { exit, relaunch } from "@tauri-apps/plugin-process";
	import { log } from "$lib/utils/common";

	let { user }: { user: { name: string; email: string; avatar: string } } = $props();
	const sidebar = useSidebar();
	let nextBackupTime = $state('Loading schedule...');
	let appVersion = $state('');

	const refreshNextBackupTime = async () => {
		try {
			const nextRun = await invoke<string>('get_next_backup_time');
			const date = new Intl.DateTimeFormat('en-GB', {
				day: '2-digit',
				month: 'long',
				year: 'numeric'
			}).format(new Date(nextRun));
			const time = new Intl.DateTimeFormat('en-US', {
				hour: '2-digit',
				minute: '2-digit',
				hour12: true
			}).format(new Date(nextRun));
			nextBackupTime = `${date} ${time}`;
		} catch {
			nextBackupTime = 'Schedule unavailable';
		}
	};

	onMount(() => {
		void refreshNextBackupTime();
		void getVersion().then((version) => {
			appVersion = version;
		}).catch(() => {
			appVersion = '';
		});
		const interval = setInterval(refreshNextBackupTime, 60_000);
		return () => clearInterval(interval);
	});

	const logout = () => {
		LOGIN_STATE.isLoggedIn = false;
	};

	const exitApp = async () => {
		await exit(0);
	};

	const restartApp = async () => {
		await relaunch();
	};

	const authGoogleAccount = async () => {
        invoke("authenticate_google_account_for_backup", {})
            .then(() => {
                let toastData = {
                    title: 'Success',
					description: `Google account authenticated successfully. You can now backup your database.`,
                    type: ToastMessageType.SUCCESS
				};

                TOAST_UPDATES.set(toastData);
            })
            .catch((err) => {
				log(`Error authenticating Google account: ${err}`, "error");
                let toastData = {
					title: 'Error',
					description: `Failed to authenticate Google account. Please try again.`,
					type: ToastMessageType.ERROR
				};

                TOAST_UPDATES.set(toastData);
            });
    }

	const backupDatabase = async () => {
		invoke("trigger_database_backup", {})
			.then(() => {
				log("Backup started successfully");
			})
			.catch((err) => {
				let toastData = {
					title: 'Error',
					description: err,
					type: ToastMessageType.ERROR
				};

				TOAST_UPDATES.set(toastData);
			});
	}

	const storageStatus = $derived(
		nextBackupTime === 'Schedule unavailable' ? 'Local storage ready' : 'Backup status available'
	);
</script>

<Sidebar.Menu>
	<div class="px-2 pb-2 text-[0.7rem] text-sidebar-foreground/70">
		<span class="inline-block h-1.5 w-1.5 rounded-full bg-emerald-500"></span>
		{storageStatus}
	</div>
	<Sidebar.MenuItem>
		<DropdownMenu.Root>
			<DropdownMenu.Trigger>
				{#snippet child({ props })}
					<Sidebar.MenuButton
						size="lg"
						class="data-[state=open]:bg-sidebar-accent data-[state=open]:text-sidebar-accent-foreground"
						{...props}
					>
						<Avatar.Root class="h-8 w-8 rounded-lg">
							<Avatar.Image src={user.avatar} alt={user.name} />
							<Avatar.Fallback class="rounded-lg">CN</Avatar.Fallback>
						</Avatar.Root>
						<div class="grid flex-1 text-left text-sm leading-tight">
							<span class="truncate font-semibold">{user.name}</span>
							<span class="truncate text-xs">{user.email}</span>
						</div>
						<ChevronsUpDown class="ml-auto size-4" />
					</Sidebar.MenuButton>
				{/snippet}
			</DropdownMenu.Trigger>
			<DropdownMenu.Content
				class="w-[--bits-dropdown-menu-anchor-width] min-w-56 rounded-lg"
				side={sidebar.isMobile ? "bottom" : "right"}
				align="end"
				sideOffset={4}
			>
				{#if appVersion}
					<div class="px-2 py-1.5 text-xs text-muted-foreground">Version v{appVersion}</div>
					<DropdownMenu.Separator />
				{/if}
				<!-- <DropdownMenu.Label class="p-0 font-normal">
					<div class="flex items-center gap-2 px-1 py-1.5 text-left text-sm">
						<Avatar.Root class="h-8 w-8 rounded-lg">
							<Avatar.Image src={user.avatar} alt={user.name} />
							<Avatar.Fallback class="rounded-lg">CN</Avatar.Fallback>
						</Avatar.Root>
						<div class="grid flex-1 text-left text-sm leading-tight">
							<span class="truncate font-semibold">{user.name}</span>
							<span class="truncate text-xs">{user.email}</span>
						</div>
					</div>
				</DropdownMenu.Label>
				<DropdownMenu.Separator /> -->
				<!-- <DropdownMenu.Group>
					<DropdownMenu.Item>
						<Sparkles />
						Upgrade to Pro
					</DropdownMenu.Item>
				</DropdownMenu.Group>
				<DropdownMenu.Separator /> -->
				<!-- <DropdownMenu.Group>
					<DropdownMenu.Item>
						<BadgeCheck />
						Account
					</DropdownMenu.Item>
					<DropdownMenu.Item>
						<CreditCard />
						Billing
					</DropdownMenu.Item>
					<DropdownMenu.Item>
						<Bell />
						Notifications
					</DropdownMenu.Item>
				</DropdownMenu.Group>
				<DropdownMenu.Separator /> -->
				<DropdownMenu.Group>
					<DropdownMenu.Sub>
						<DropdownMenu.SubTrigger>
							<Theme />
							Theme
						</DropdownMenu.SubTrigger>
						<DropdownMenu.SubContent>
							<DropdownMenu.RadioGroup bind:value={APP_UI_STATE.mode}>
								<DropdownMenu.RadioItem value="dark">Dark</DropdownMenu.RadioItem >
								<DropdownMenu.RadioItem value="light">Light</DropdownMenu.RadioItem >
								<DropdownMenu.RadioItem value="system">System</DropdownMenu.RadioItem >
							</DropdownMenu.RadioGroup>
						</DropdownMenu.SubContent>
					</DropdownMenu.Sub>
				</DropdownMenu.Group>
				<DropdownMenu.Separator />
				<DropdownMenu.Item onSelect={authGoogleAccount}>
					<ShieldCheck />
					Authenticate Google Account
				</DropdownMenu.Item>
				<DropdownMenu.Item onSelect={backupDatabase}>
					<ShieldCheck />
					<div class="flex flex-col">
						<span>Backup Database</span>
						<span class="text-xs text-muted-foreground">Next: {nextBackupTime}</span>
					</div>
				</DropdownMenu.Item>
				<DropdownMenu.Separator />
				<DropdownMenu.Item onSelect={exitApp}>
					<Exit/>
					Exit
				</DropdownMenu.Item>
				<DropdownMenu.Item onSelect={restartApp}>
					<Restart/>
					Restart
				</DropdownMenu.Item>
				<DropdownMenu.Separator />
				<DropdownMenu.Item onSelect={logout}>
					<LogOut />
					Log out
				</DropdownMenu.Item>
			</DropdownMenu.Content>
		</DropdownMenu.Root>
	</Sidebar.MenuItem>
</Sidebar.Menu>
