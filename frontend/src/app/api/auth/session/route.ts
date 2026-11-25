import { NextRequest, NextResponse } from "next/server";
import {
  ACCESS_COOKIE_NAME,
  clearAuthCookies,
  getBackendBaseUrl,
  REFRESH_COOKIE_NAME,
  setAuthCookies,
} from "@/lib/auth-server";
import type { TokenResponse, UserRead } from "@/lib/types";

export async function GET(request: NextRequest) {
  const accessToken = request.cookies.get(ACCESS_COOKIE_NAME)?.value;
  const refreshToken = request.cookies.get(REFRESH_COOKIE_NAME)?.value;
  const baseUrl = getBackendBaseUrl();

  if (accessToken) {
    try {
      const meRes = await fetch(`${baseUrl}/api/v1/auth/me`, {
        headers: { Authorization: `Bearer ${accessToken}` },
        cache: "no-store",
      });
      if (meRes.ok) {
        const user = (await meRes.json()) as UserRead;
        return NextResponse.json({ user });
      }
    } catch {
      return NextResponse.json({ user: null }, { status: 502 });
    }
  }

  if (refreshToken) {
    try {
      const refreshRes = await fetch(`${baseUrl}/api/v1/auth/refresh`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ refresh_token: refreshToken }),
        cache: "no-store",
      });
      if (refreshRes.ok) {
        const tokenPayload = (await refreshRes.json()) as TokenResponse;
        const response = NextResponse.json({ user: tokenPayload.user });
        setAuthCookies(response, {
          access_token: tokenPayload.access_token,
          refresh_token: tokenPayload.refresh_token,
          expires_in: tokenPayload.expires_in,
          role: tokenPayload.user.role,
        });
        return response;
      }
    } catch {
      return NextResponse.json({ user: null }, { status: 502 });
    }
  }

  const response = NextResponse.json({ user: null }, { status: 200 });
  clearAuthCookies(response);
  return response;
}
