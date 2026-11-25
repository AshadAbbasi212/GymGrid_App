export class ApiError extends Error {
  status: number;
  code: string;
  errors?: Array<{ field: string; message: string; type: string }>;

  constructor(
    message: string,
    status: number,
    code = "error",
    errors?: Array<{ field: string; message: string; type: string }>
  ) {
    super(message);
    this.name = "ApiError";
    this.status = status;
    this.code = code;
    this.errors = errors;
  }
}

async function parseErrorResponse(res: Response): Promise<ApiError> {
  try {
    const data = await res.json();
    const detail =
      typeof data?.detail === "string"
        ? data.detail
        : `Request failed with status ${res.status}`;
    const code = typeof data?.code === "string" ? data.code : `http_${res.status}`;
    const errors = Array.isArray(data?.errors) ? data.errors : undefined;
    return new ApiError(detail, res.status, code, errors);
  } catch {
    return new ApiError(`Request failed with status ${res.status}`, res.status);
  }
}

export async function apiRequest<T>(
  path: string,
  options: RequestInit & { params?: Record<string, string | number | boolean | undefined | null> } = {}
): Promise<T> {
  const { params, headers, ...rest } = options;
  let url = path.startsWith("/api/") ? path : `/api/proxy/v1${path.startsWith("/") ? path : `/${path}`}`;

  if (params) {
    const search = new URLSearchParams();
    for (const [key, val] of Object.entries(params)) {
      if (val !== undefined && val !== null && val !== "") {
        search.set(key, String(val));
      }
    }
    const qs = search.toString();
    if (qs) url += (url.includes("?") ? "&" : "?") + qs;
  }

  const res = await fetch(url, {
    ...rest,
    headers: {
      ...(rest.body && !(rest.body instanceof FormData)
        ? { "Content-Type": "application/json" }
        : {}),
      ...headers,
    },
    credentials: "include",
  });

  if (!res.ok) {
    throw await parseErrorResponse(res);
  }

  if (res.status === 204) {
    return undefined as T;
  }
  return (await res.json()) as T;
}

export async function authRequest<T>(path: string, options: RequestInit = {}): Promise<T> {
  return apiRequest<T>(`/api/auth${path.startsWith("/") ? path : `/${path}`}`, options);
}
