import type { NextRequest } from "next/server";
import { NextResponse } from "next/server";
import {
  ACCESS_COOKIE_NAME,
  getRoleHomePath,
  REFRESH_COOKIE_NAME,
  ROLE_COOKIE_NAME,
  verifyJwtToken,
} from "@/lib/auth-server";
import type { UserRole } from "@/lib/types";

const ROLE_ROUTE_RULES: Array<{ prefix: string; roles: UserRole[] }> = [
  { prefix: "/admin", roles: ["super_admin"] },
  { prefix: "/gym", roles: ["gym_admin"] },
  { prefix: "/trainer", roles: ["trainer"] },
  { prefix: "/member", roles: ["member"] },
  { prefix: "/onboarding", roles: ["member"] },
  { prefix: "/settings", roles: ["super_admin", "gym_admin", "trainer", "member"] },
];

const AUTH_PAGES = ["/login", "/register"];

export async function proxy(request: NextRequest) {
  const { pathname } = request.nextUrl;

  if (
    pathname.startsWith("/_next") ||
    pathname.startsWith("/api") ||
    pathname === "/favicon.ico"
  ) {
    return NextResponse.next();
  }

  const accessToken = request.cookies.get(ACCESS_COOKIE_NAME)?.value;
  const refreshToken = request.cookies.get(REFRESH_COOKIE_NAME)?.value;
  const roleCookie = request.cookies.get(ROLE_COOKIE_NAME)?.value as UserRole | undefined;

  let activeRole: UserRole | undefined;
  let isAuthenticated = false;

  if (accessToken) {
    const verified = await verifyJwtToken(accessToken, "access");
    if (verified) {
      isAuthenticated = true;
      activeRole = verified.role;
    }
  }

  if (!isAuthenticated && refreshToken) {
    const verifiedRefresh = await verifyJwtToken(refreshToken, "refresh");
    if (verifiedRefresh) {
      isAuthenticated = true;
      activeRole = verifiedRefresh.role ?? roleCookie;
    }
  }

  if (AUTH_PAGES.some((page) => pathname === page || pathname.startsWith(`${page}/`))) {
    if (isAuthenticated && activeRole) {
      return NextResponse.redirect(new URL(getRoleHomePath(activeRole), request.url));
    }
    return NextResponse.next();
  }

  const matchedRule = ROLE_ROUTE_RULES.find(
    (rule) => pathname === rule.prefix || pathname.startsWith(`${rule.prefix}/`)
  );

  if (matchedRule) {
    if (!isAuthenticated) {
      const loginUrl = new URL("/login", request.url);
      loginUrl.searchParams.set("next", pathname);
      return NextResponse.redirect(loginUrl);
    }
    if (activeRole && !matchedRule.roles.includes(activeRole)) {
      return NextResponse.redirect(new URL(getRoleHomePath(activeRole), request.url));
    }
  }

  return NextResponse.next();
}

export const config = {
  matcher: ["/((?!_next/static|_next/image|favicon.ico).*)"],
};
