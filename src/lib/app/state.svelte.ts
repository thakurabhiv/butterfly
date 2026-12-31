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

export {
    LOGIN_STATE,
    APP_UI_STATE
}