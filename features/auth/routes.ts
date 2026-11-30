export const LOGIN_PATH = "/login";
export const REGISTER_PATH = "/register";
export const VERIFY_EMAIL_PATH = "/verify-email";
export const FORGOT_PASSWORD_PATH = "/forgot-password";
export const RESET_PASSWORD_PATH = "/reset-password";
export const PROFILE_PATH = "/profile";
export const AFTER_SIGN_IN_PATH = "/";
export const ADMIN_PATH = "/admin";

const STAFF_ROLES: ReadonlySet<string> = new Set(["admin", "teacher"]);

export function isSafeCallbackUrl(value: string | undefined): value is string {
  return (
    value?.startsWith("/") === true &&
    !value.startsWith("//") &&
    !value.startsWith("/\\")
  );
}

export function getSafeCallbackUrl(value: string | undefined): string {
  return isSafeCallbackUrl(value) ? value : AFTER_SIGN_IN_PATH;
}

export function getHomePathForRole(role: string | undefined): string {
  return role !== undefined && STAFF_ROLES.has(role)
    ? ADMIN_PATH
    : AFTER_SIGN_IN_PATH;
}

export function getPostLoginPath(
  callbackUrl: string | undefined,
  role: string | undefined,
): string {
  return isSafeCallbackUrl(callbackUrl)
    ? callbackUrl
    : getHomePathForRole(role);
}

export function getLoginHref(callbackUrl: string): string {
  return `${LOGIN_PATH}?${new URLSearchParams({ callbackUrl })}`;
}

export function getVerifyEmailHref(email: string): string {
  return `${VERIFY_EMAIL_PATH}?${new URLSearchParams({ email })}`;
}

export function getResetPasswordHref(email: string): string {
  return `${RESET_PASSWORD_PATH}?${new URLSearchParams({ email })}`;
}
