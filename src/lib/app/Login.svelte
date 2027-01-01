<script lang="ts">
	import { onMount, tick } from 'svelte';
	import { Label } from '$lib/components/ui/label';
	import { Input } from '$lib/components/ui/input';
	import { Button } from '$lib/components/ui/button';
	import { Loader2, LogIn } from 'lucide-svelte';
	import { LOGIN_STATE } from '$lib/app/state.svelte';

	import { TOAST_UPDATES, type ToastMessage, ToastMessageType } from '$lib/utils/stores';

	let username = $state('');
	let password = $state('');

	/**
	 * @type {Input}
	 */
	let usernameInput: Input;
	onMount(() => tick().then(usernameInput.focus));

	function reset() {
		username = '';
		password = '';

		usernameInput.focus();
	}

	let isLoading = $state(false);
	/**
	 * @param {{ preventDefault: () => void; }} evt
	 */
	function onSubmit(evt: SubmitEvent) {
		evt.preventDefault();

		isLoading = true;
		setTimeout(() => {
			isLoading = false;
			if (username?.toLowerCase() == 'admin' && password?.toLowerCase() == 'password') {
				LOGIN_STATE.isLoggedIn = true;
			} else {
				let toastMessage: ToastMessage = {
					title: 'Invalid Login',
					description: 'Please enter correct username and password',
					type: ToastMessageType.WARNING
				};
				TOAST_UPDATES.set(toastMessage);

				tick().then(() => {
					reset();
					usernameInput.focus();
				});
			}
		}, 100);
	}
</script>

<div class="relative grid min-h-screen place-items-center overflow-hidden bg-muted/30 px-4">
	<div
		class="pointer-events-none absolute -left-24 -top-24 h-72 w-72 rounded-full bg-primary/10 blur-3xl"
	></div>
	<div
		class="pointer-events-none absolute -bottom-32 -right-24 h-80 w-80 rounded-full bg-primary/10 blur-3xl"
	></div>
	<div
		class="relative w-full max-w-sm rounded-2xl border bg-card p-6 shadow-xl shadow-black/5 sm:p-8"
	>
		<div class="mb-8 text-center">
			<div
				class="mx-auto mb-4 flex h-12 w-12 items-center justify-center rounded-xl bg-primary text-primary-foreground shadow-sm"
			>
				<LogIn class="h-5 w-5" />
			</div>
			<h1 class="text-2xl font-semibold tracking-tight">Welcome back</h1>
			<p class="mt-2 text-sm text-muted-foreground">Sign in to manage your business invoices.</p>
		</div>
		<form class="grid gap-5" onsubmit={onSubmit}>
			<div class="grid gap-2">
				<Label for="username">Username</Label>
				<Input
					bind:value={username}
					bind:this={usernameInput}
					id="username"
					placeholder="Enter username"
					autocapitalize="none"
					autocomplete="username"
					autocorrect="off"
					spellcheck="false"
					disabled={isLoading}
				/>
			</div>
			<div class="grid gap-2">
				<Label for="password">Password</Label>
				<Input
					bind:value={password}
					id="password"
					placeholder="Enter password"
					type="password"
					autocapitalize="none"
					autocomplete="current-password"
					autocorrect="off"
					disabled={isLoading}
				/>
			</div>
			<div class="grid grid-cols-2 gap-2 pt-1">
				<Button type="submit" disabled={isLoading}>
					{#if isLoading}
						<Loader2 class="h-4 w-4 animate-spin" />
					{:else}
						<LogIn class="h-4 w-4" />
					{/if}
					Login
				</Button>
				<Button variant="outline" onclick={reset} disabled={isLoading}>Reset</Button>
			</div>
		</form>
		<p class="mt-6 text-center text-xs text-muted-foreground">
			Use your business account credentials to continue.
		</p>
	</div>
</div>
