import { jwtVerify } from "jose";
import type { NextResponse } from "next/server";
import type { UserRole } from "@/lib/types";

export const ACCESS_COOKIE_NAME = "gymgrid_access_token";
export const REFRESH_COOKIE_NAME = "gymgrid_refresh_token";
export const ROLE_COOKIE_NAME = "gymgrid_role";

export function getBackendBaseUrl(): string {
  return (
    process.env.BACKEND_INTERNAL_URL ||
    process.env.NEXT_PUBLIC_API_URL ||
    "http://127.0.0.1:8000"
  ).replace(/\/$/, "");
}

export function verifySameOriginRequest(request: Request): boolean {
  const method = request.method.toUpperCase();
  if (method === "GET" || method === "HEAD" || method === "OPTIONS") {
    return true;
  }
  const fetchSite = request.headers.get("sec-fetch-site");
  if (fetchSite && fetchSite.toLowerCase() === "cross-site") {
    return false;
  }
  const origin = request.headers.get("origin");
  if (!origin) {
    return true;
  }
  try {
    const originHost = new URL(origin).host.toLowerCase();
    const requestHost = (
      request.headers.get("x-forwarded-host") ||
      request.headers.get("host") ||
      ""
    )
      .split(",")[0]
      .trim()
      .toLowerCase();
    return Boolean(requestHost) && originHost === requestHost;
  } catch {
    return false;
  }
}

function getJwtSecretBytes(): Uint8Array {
  const secret =
    process.env.JWT_SECRET_KEY ||
    (process.env.NODE_ENV !== "production"
      ? "dev-only-gymgrid-secret-key-replace-in-production"
      : "");
  return new TextEncoder().encode(secret);
}

export interface VerifiedTokenPayload {
  sub: string;
  role?: UserRole;
  gym_id?: number;
  type: "access" | "refresh";
  exp?: number;
}

export async function verifyJwtToken(
  token: string,
  expectedType: "access" | "refresh"
): Promise<VerifiedTokenPayload | null> {
  try {
    const secretBytes = getJwtSecretBytes();
    if (secretBytes.length === 0) return null;
    const { payload } = await jwtVerify(token, secretBytes, {
      algorithms: ["HS256"],
    });
    if (payload.type !== expectedType || typeof payload.sub !== "string") {
      return null;
    }
    return {
      sub: payload.sub,
      role: typeof payload.role === "string" ? (payload.role as UserRole) : undefined,
      gym_id: typeof payload.gym_id === "number" ? payload.gym_id : undefined,
      type: expectedType,
      exp: payload.exp,
    };
  } catch {
    return null;
  }
}

export function getRoleHomePath(role: UserRole | undefined): string {
  switch (role) {
    case "super_admin":
      return "/admin";
    case "gym_admin":
      return "/gym";
    case "trainer":
      return "/trainer";
    case "member":
      return "/member";
    default:
      return "/login";
  }
}

export function setAuthCookies(
  response: NextResponse,
  tokens: {
    access_token: string;
    refresh_token: string;
    expires_in?: number;
    role?: UserRole;
  }
): void {
  const isSecure =
    process.env.COOKIE_SECURE === "true" ||
    (process.env.NODE_ENV === "production" && process.env.COOKIE_SECURE !== "false");

  response.cookies.set(ACCESS_COOKIE_NAME, tokens.access_token, {
    httpOnly: true,
    sameSite: "lax",
    secure: isSecure,
    path: "/",
    maxAge: tokens.expires_in ?? 60 * 30,
  });

  response.cookies.set(REFRESH_COOKIE_NAME, tokens.refresh_token, {
    httpOnly: true,
    sameSite: "lax",
    secure: isSecure,
    path: "/",
    maxAge: 60 * 60 * 24 * 7,
  });

  if (tokens.role) {
    response.cookies.set(ROLE_COOKIE_NAME, tokens.role, {
      httpOnly: true,
      sameSite: "lax",
      secure: isSecure,
      path: "/",
      maxAge: 60 * 60 * 24 * 7,
    });
  }
}

export function clearAuthCookies(response: NextResponse): void {
  response.cookies.delete(ACCESS_COOKIE_NAME);
  response.cookies.delete(REFRESH_COOKIE_NAME);
  response.cookies.delete(ROLE_COOKIE_NAME);
}
