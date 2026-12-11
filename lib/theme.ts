export type Theme = "light" | "dark";

export const THEME_STORAGE_KEY = "theme";

export const THEME_SCRIPT = `(function(){try{var r=document.documentElement,m=matchMedia("(prefers-color-scheme: dark)");function a(){var t=localStorage.getItem("${THEME_STORAGE_KEY}");r.dataset.theme=t==="light"||t==="dark"?t:m.matches?"dark":"light"}a();m.addEventListener("change",a)}catch(e){}})()`;
