import { NextRequest, NextResponse } from "next/server";
import {
  ACCESS_COOKIE_NAME,
  clearAuthCookies,
  getBackendBaseUrl,
  REFRESH_COOKIE_NAME,
  setAuthCookies,
  verifySameOriginRequest,
} from "@/lib/auth-server";
import type { TokenResponse } from "@/lib/types";

const SAFE_SEGMENT_RE = /^[a-zA-Z0-9._-]+$/;

function isValidProxyPath(segments: string[]): boolean {
  if (!segments || segments.length < 2 || segments[0] !== "v1") {
    return false;
  }
  return segments.every(
    (seg) => seg !== "." && seg !== ".." && SAFE_SEGMENT_RE.test(seg)
  );
}

async function tryRefresh(refreshToken: string): Promise<TokenResponse | null> {
  try {
    const res = await fetch(`${getBackendBaseUrl()}/api/v1/auth/refresh`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ refresh_token: refreshToken }),
      cache: "no-store",
    });
    if (!res.ok) return null;
    return (await res.json()) as TokenResponse;
  } catch {
    return null;
  }
}

async function handleProxy(
  request: NextRequest,
  context: { params: Promise<{ path: string[] }> }
) {
  if (!verifySameOriginRequest(request)) {
    return NextResponse.json(
      { detail: "Cross-origin state-changing request rejected.", code: "csrf_forbidden" },
      { status: 403 }
    );
  }

  const { path } = await context.params;
  if (!isValidProxyPath(path)) {
    return NextResponse.json(
      { detail: "Invalid API proxy path.", code: "invalid_proxy_path" },
      { status: 400 }
    );
  }

  const search = request.nextUrl.search;
  const targetUrl = `${getBackendBaseUrl()}/api/${path.join("/")}${search}`;

  const accessToken = request.cookies.get(ACCESS_COOKIE_NAME)?.value;
  const refreshToken = request.cookies.get(REFRESH_COOKIE_NAME)?.value;

  const hasBody = !["GET", "HEAD"].includes(request.method);
  const rawBody = hasBody ? await request.arrayBuffer() : undefined;
  const contentType = request.headers.get("content-type");

  const buildHeaders = (token?: string): HeadersInit => {
    const headers: Record<string, string> = {};
    if (contentType) headers["Content-Type"] = contentType;
    if (token) headers["Authorization"] = `Bearer ${token}`;
    return headers;
  };

  try {
    let backendRes = await fetch(targetUrl, {
      method: request.method,
      headers: buildHeaders(accessToken),
      body: rawBody,
      cache: "no-store",
    });

    let refreshedTokens: TokenResponse | null = null;
    let shouldClear = false;

    if (backendRes.status === 401 && refreshToken) {
      refreshedTokens = await tryRefresh(refreshToken);
      if (refreshedTokens) {
        backendRes = await fetch(targetUrl, {
          method: request.method,
          headers: buildHeaders(refreshedTokens.access_token),
          body: rawBody,
          cache: "no-store",
        });
      } else {
        shouldClear = true;
      }
    }

    const resBuffer = await backendRes.arrayBuffer();
    const responseHeaders = new Headers();
    const backendContentType = backendRes.headers.get("content-type");
    const backendDisposition = backendRes.headers.get("content-disposition");
    if (backendContentType) responseHeaders.set("Content-Type", backendContentType);
    if (backendDisposition) responseHeaders.set("Content-Disposition", backendDisposition);

    const nextRes = new NextResponse(resBuffer, {
      status: backendRes.status,
      headers: responseHeaders,
    });

    if (refreshedTokens) {
      setAuthCookies(nextRes, {
        access_token: refreshedTokens.access_token,
        refresh_token: refreshedTokens.refresh_token,
        expires_in: refreshedTokens.expires_in,
        role: refreshedTokens.user.role,
      });
    } else if (shouldClear) {
      clearAuthCookies(nextRes);
    }

    return nextRes;
  } catch {
    return NextResponse.json(
      { detail: "Failed to communicate with backend API.", code: "proxy_error" },
      { status: 502 }
    );
  }
}

export const GET = handleProxy;
export const POST = handleProxy;
export const PUT = handleProxy;
export const PATCH = handleProxy;
export const DELETE = handleProxy;
