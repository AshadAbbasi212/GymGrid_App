"use client";

import { QueryClient, QueryClientProvider, useQuery, useQueryClient } from "@tanstack/react-query";
import { usePathname, useRouter } from "next/navigation";
import { ThemeProvider } from "next-themes";
import { createContext, useCallback, useContext, useState } from "react";
import { Toaster } from "sonner";
import { ApiError, authRequest } from "@/lib/api-client";
import type { UserRead } from "@/lib/types";

interface AuthContextValue {
  user: UserRead | null;
  isLoading: boolean;
  setUser: (user: UserRead | null) => void;
  refreshSession: () => Promise<UserRead | null>;
  logout: () => Promise<void>;
}

const AuthContext = createContext<AuthContextValue | undefined>(undefined);

const PUBLIC_PATHS = new Set([
  "/",
  "/about",
  "/gyms",
  "/request-gym",
  "/login",
  "/register",
  "/forgot-password",
  "/reset-password",
]);

export function useAuth() {
  const ctx = useContext(AuthContext);
  if (!ctx) {
    throw new Error("useAuth must be used inside Providers");
  }
  return ctx;
}

function AuthProvider({ children }: { children: React.ReactNode }) {
  const router = useRouter();
  const pathname = usePathname();
  const queryClient = useQueryClient();
  const [isLoggingOut, setIsLoggingOut] = useState(false);

  const { data: user = null, isLoading, refetch } = useQuery({
    queryKey: ["auth-session"],
    queryFn: async () => {
      try {
        const res = await authRequest<{ user: UserRead | null }>("/session", {
          cache: "no-store",
        });
        return res.user;
      } catch {
        return null;
      }
    },
    staleTime: 60 * 1000,
    retry: false,
  });

  const setUser = useCallback(
    (nextUser: UserRead | null) => {
      if (nextUser) {
        setIsLoggingOut(false);
      }
      queryClient.setQueryData(["auth-session"], nextUser);
    },
    [queryClient]
  );

  const refreshSession = useCallback(async (): Promise<UserRead | null> => {
    setIsLoggingOut(false);
    const result = await refetch();
    return result.data ?? null;
  }, [refetch]);

  const logout = useCallback(async () => {
    setIsLoggingOut(true);
    await queryClient.cancelQueries();
    try {
      await authRequest("/logout", { method: "POST" });
    } finally {
      queryClient.removeQueries({
        predicate: (query) => query.queryKey[0] !== "auth-session",
      });
      queryClient.setQueryData(["auth-session"], null);
      router.replace("/login");
      router.refresh();
    }
  }, [queryClient, router]);

  const hideProtectedTree = isLoggingOut && !PUBLIC_PATHS.has(pathname);

  return (
    <AuthContext.Provider value={{ user, isLoading, setUser, refreshSession, logout }}>
      {hideProtectedTree ? (
        <div className="flex min-h-screen items-center justify-center bg-background text-sm text-muted-foreground">
          Signing out...
        </div>
      ) : (
        children
      )}
    </AuthContext.Provider>
  );
}

export function Providers({ children }: { children: React.ReactNode }) {
  const [queryClient] = useState(
    () =>
      new QueryClient({
        defaultOptions: {
          queries: {
            staleTime: 30 * 1000,
            retry: (failureCount, error) => {
              if (error instanceof ApiError && [401, 403, 404].includes(error.status)) {
                return false;
              }
              return failureCount < 1;
            },
          },
        },
      })
  );

  return (
    <ThemeProvider attribute="class" defaultTheme="system" enableSystem disableTransitionOnChange>
      <QueryClientProvider client={queryClient}>
        <AuthProvider>
          {children}
          <Toaster richColors position="top-right" />
        </AuthProvider>
      </QueryClientProvider>
    </ThemeProvider>
  );
}
