const LOGIN_STATE = $state({
    isLoggedIn: false
});

type AppUi = {
    mode: "light" | "dark" | "system",
    dateFormat: string,
    toastRichColors: boolean,
}

const APP_UI_STATE: AppUi = $state({
    mode: "dark",
    dateFormat: "DD-MM-YYYY",
    toastRichColors: true,
});

type AppNavigation = {
    goTo: ((target: string, context?: Record<string, unknown>) => void) | null;
    activeKey: string;
    context: Record<string, unknown> | null;
};

const APP_NAVIGATION_STATE: AppNavigation = $state({
    goTo: null,
    activeKey: '',
    context: null
});

export {
    LOGIN_STATE,
    APP_UI_STATE,
    APP_NAVIGATION_STATE
}