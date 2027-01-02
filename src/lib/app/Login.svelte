<script lang="ts">
    import { onMount, tick } from 'svelte';
    import { Label } from '$lib/components/ui/label';
    import { Input } from '$lib/components/ui/input';
    import { Button } from '$lib/components/ui/button';
    import { Loader2, LogIn } from 'lucide-svelte';
    import { LOGIN_STATE } from "$lib/app/state.svelte";

    import { TOAST_UPDATES, type ToastMessage, ToastMessageType } from '$lib/utils/stores';

    let username = $state("");
    let password = $state("");

    /**
	 * @type {Input}
	 */
    let usernameInput: Input;
    onMount(() => tick().then(usernameInput.focus));

    function reset() {
        username = ""
        password = ""

        usernameInput.focus();
    }

    let isLoading = $state(false)
    /**
	 * @param {{ preventDefault: () => void; }} evt
	 */
    async function onSubmit(evt: SubmitEvent) {
        evt.preventDefault();

        isLoading = true;
        await new Promise((resolve) => setTimeout(resolve, 100));

        const validCredentials =
            username.trim().toLowerCase() === 'admin' &&
            password.trim().toLowerCase() === 'password';

        if (validCredentials) {
            LOGIN_STATE.isLoggedIn = true;
            isLoading = false;
            return;
        }

        isLoading = false;
        const toastMessage: ToastMessage = {
            title: 'Invalid Login',
            description: 'Please enter correct username and password',
            type: ToastMessageType.WARNING
        };
        TOAST_UPDATES.set(toastMessage);

        await tick();
        reset();
    }
</script>

<div
	class="relative grid min-h-screen place-items-center bg-background px-4 py-8"
>
    <div class="w-full max-w-sm border border-border border-t-2 border-t-primary bg-card p-8 shadow-lg">
        <div class="mb-7 text-center">
            <div class="mb-5 flex items-center justify-center gap-2">
                <img src="/app-icon.svg" alt="Butterfly app icon" class="h-8 w-8" />
                <span class="text-lg font-semibold tracking-tight">Butterfly</span>
            </div>
            <h1 class="text-2xl font-semibold tracking-tight">Welcome back</h1>
            <p class="mt-2 text-sm text-muted-foreground">Sign in to continue to your workspace.</p>
        </div>
        <div class="grid gap-6">
            <form onsubmit={onSubmit}>
                <div class="grid gap-3">
                    <div class="grid gap-1">
                        <Label class="sr-only" for="username">Username</Label>
                        <Input 
                            bind:value={username}
                            bind:this={usernameInput}
                            id="username"
                            placeholder="Enter username"
                            autocapitalize="none"
                            autocomplete="off"
                            autocorrect="off"
                            spellcheck="false"
                            disabled={isLoading}
                        />
                    </div>
                    <div class="grid gap-1">
                        <Label class="sr-only" for="password">Password</Label>
                        <Input
                            bind:value={password}
                            id="password"
                            placeholder="Enter password"
                            type="password"
                            autocapitalize="none"
                            autocorrect="off"
                            disabled={isLoading}
                        />
                    </div>
                </div>
                <div class="mt-6 grid grid-cols-2 gap-3">
                    <Button class="h-10" type="submit" disabled={isLoading}>
                        {#if isLoading}
                            <Loader2 class="mr-3 h-4 w-4 animate-spin"/>
                        {:else}
                            <LogIn class="mr-3 h-4 w-4"/>
                        {/if}
                        Login
                    </Button>
                    <Button class="h-10" variant="secondary" onclick={reset} disabled={isLoading}>Reset</Button>
                </div>
            </form>
        </div>
    </div>
</div>
