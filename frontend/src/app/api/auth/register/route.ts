import { NextRequest, NextResponse } from "next/server";
import {
  getBackendBaseUrl,
  setAuthCookies,
  verifySameOriginRequest,
} from "@/lib/auth-server";
import type { TokenResponse } from "@/lib/types";

export async function POST(request: NextRequest) {
  if (!verifySameOriginRequest(request)) {
    return NextResponse.json(
      { detail: "Cross-origin request rejected.", code: "csrf_forbidden" },
      { status: 403 }
    );
  }
  try {
    const body = await request.json();
    const backendRes = await fetch(`${getBackendBaseUrl()}/api/v1/auth/register`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(body),
    });

    const data = await backendRes.json();
    if (!backendRes.ok) {
      return NextResponse.json(data, { status: backendRes.status });
    }

    const tokenPayload = data as TokenResponse;
    const response = NextResponse.json({ user: tokenPayload.user }, { status: 201 });
    setAuthCookies(response, {
      access_token: tokenPayload.access_token,
      refresh_token: tokenPayload.refresh_token,
      expires_in: tokenPayload.expires_in,
      role: tokenPayload.user.role,
    });
    return response;
  } catch {
    return NextResponse.json(
      { detail: "Unable to reach registration service.", code: "backend_unavailable" },
      { status: 502 }
    );
  }
}
