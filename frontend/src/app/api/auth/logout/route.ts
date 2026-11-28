import { NextRequest, NextResponse } from "next/server";
import {
  ACCESS_COOKIE_NAME,
  clearAuthCookies,
  getBackendBaseUrl,
  verifySameOriginRequest,
} from "@/lib/auth-server";

export async function POST(request: NextRequest) {
  if (!verifySameOriginRequest(request)) {
    return NextResponse.json(
      { detail: "Cross-origin request rejected.", code: "csrf_forbidden" },
      { status: 403 }
    );
  }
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
