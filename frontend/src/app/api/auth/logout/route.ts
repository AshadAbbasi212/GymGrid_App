import { NextRequest, NextResponse } from "next/server";
import {
  ACCESS_COOKIE_NAME,
  clearAuthCookies,
  getBackendBaseUrl,
} from "@/lib/auth-server";

export async function POST(request: NextRequest) {
  const accessToken = request.cookies.get(ACCESS_COOKIE_NAME)?.value;
  if (accessToken) {
    try {
      await fetch(`${getBackendBaseUrl()}/api/v1/auth/logout`, {
        method: "POST",
        headers: { Authorization: `Bearer ${accessToken}` },
      });
    } catch {
      // Best-effort token revocation
    }
  }
  const response = NextResponse.json({ message: "Logged out successfully." });
  clearAuthCookies(response);
  return response;
}
