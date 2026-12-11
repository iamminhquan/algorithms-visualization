import { getSessionCookie } from "better-auth/cookies";
import type { NextRequest } from "next/server";
import { NextResponse } from "next/server";
import {
  getSafeCallbackUrl,
  LOGIN_PATH,
  REGISTER_PATH,
} from "@/features/auth/routes";

export function proxy(request: NextRequest) {
  const { pathname } = request.nextUrl;
  const sessionCookie = getSessionCookie(request);

  if (pathname.startsWith("/admin")) {
    if (!sessionCookie) {
      const loginUrl = new URL(LOGIN_PATH, request.url);
      loginUrl.searchParams.set("callbackUrl", pathname);
      return NextResponse.redirect(loginUrl);
    }

    return NextResponse.next();
  }

  if (pathname === LOGIN_PATH || pathname === REGISTER_PATH) {
    if (sessionCookie) {
      const callbackUrl =
        request.nextUrl.searchParams.get("callbackUrl") ??
        request.nextUrl.searchParams.get("next") ??
        undefined;
      const destination = getSafeCallbackUrl(callbackUrl);
      return NextResponse.redirect(new URL(destination, request.url));
    }

    return NextResponse.next();
  }

  return NextResponse.next();
}

export const config = {
  matcher: ["/admin/:path*", "/login", "/register"],
};
