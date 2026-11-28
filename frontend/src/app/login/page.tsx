"use client";

import { zodResolver } from "@hookform/resolvers/zod";
import { CheckCircle2, Dumbbell, Eye, EyeOff, ShieldCheck, UserCheck, Users } from "lucide-react";
import Link from "next/link";
import { useRouter, useSearchParams } from "next/navigation";
import { Suspense, useState } from "react";
import { useForm } from "react-hook-form";
import { toast } from "sonner";
import { z } from "zod";
import { Navbar } from "@/components/navbar";
import { useAuth } from "@/components/providers";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { ApiError, authRequest } from "@/lib/api-client";
import type { UserRead } from "@/lib/types";

const loginSchema = z.object({
  username: z.string().min(1, "Username or email is required"),
  password: z.string().min(1, "Password is required"),
});

type LoginValues = z.infer<typeof loginSchema>;

function LoginFormContent() {
  const router = useRouter();
  const searchParams = useSearchParams();
  const { setUser } = useAuth();
  const [serverError, setServerError] = useState<string | null>(null);
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [showPassword, setShowPassword] = useState(false);

  const {
    register,
    handleSubmit,
    setValue,
    formState: { errors },
  } = useForm<LoginValues>({
    resolver: zodResolver(loginSchema),
  });

  const onSubmit = async (values: LoginValues) => {
    setServerError(null);
    setIsSubmitting(true);
    try {
      const data = await authRequest<{ user: UserRead }>("/login", {
        method: "POST",
        body: JSON.stringify(values),
      });
      setUser(data.user);
      toast.success(`Welcome back, ${data.user.full_name}!`);

      const nextPath = searchParams.get("next");
      const safeNext =
        nextPath &&
        nextPath.startsWith("/") &&
        !nextPath.startsWith("//") &&
        !nextPath.startsWith("/\\")
          ? nextPath
          : null;
      if (safeNext) {
        router.push(safeNext);
      } else if (data.user.role === "super_admin") {
        router.push("/admin");
      } else if (data.user.role === "gym_admin") {
        router.push("/gym");
      } else if (data.user.role === "trainer") {
        router.push("/trainer");
      } else if (!data.user.member_id) {
        router.push("/onboarding");
      } else {
        router.push("/member");
      }
      router.refresh();
    } catch (err) {
      const msg = err instanceof ApiError ? err.message : "Failed to sign in.";
      setServerError(msg);
    } finally {
      setIsSubmitting(false);
    }
  };

  const fillDemo = (username: string, password: string) => {
    setValue("username", username);
    setValue("password", password);
  };

  const showDemoQuickFill =
    process.env.NEXT_PUBLIC_SHOW_DEMO_CREDENTIALS === "true" ||
    process.env.NODE_ENV !== "production";

  return (
    <div className="flex flex-1 items-center justify-center px-4 py-10 sm:px-6 lg:px-8">
      <div className="grid w-full max-w-5xl overflow-hidden rounded-3xl border border-border bg-card lg:grid-cols-12">
        {/* Left Editorial Brand Panel */}
        <div className="hidden lg:flex lg:col-span-5 flex-col justify-between bg-[#101113] p-9 text-[#f5f5f2] border-r border-border">
          <div className="space-y-6">
            <div className="inline-flex items-center gap-2 rounded-full border border-white/15 bg-white/5 px-3 py-1 text-[11px] font-medium uppercase tracking-wider text-[#d9f99d]">
              <span className="h-1.5 w-1.5 rounded-full bg-[#d9f99d]" />
              GymGrid Studio OS
            </div>
            <h2 className="font-display text-3xl font-bold leading-[1.12] tracking-tight">
              Quiet precision for your fitness club.
            </h2>
            <p className="text-sm text-[#9c9b94] leading-relaxed">
              Manage multi-gym operations, track revenue &amp; overdue dues, allocate lockers, and
              deliver digital member passes from one unified platform.
            </p>
          </div>

          <div className="space-y-3 border-t border-white/10 pt-6 text-xs text-[#d6d5ce]">
            <div className="flex items-center gap-2.5">
              <CheckCircle2 className="h-4 w-4 text-[#d9f99d] shrink-0" />
              <span>Role-protected Super Admin, Gym Admin, Trainer &amp; Member portals</span>
            </div>
            <div className="flex items-center gap-2.5">
              <CheckCircle2 className="h-4 w-4 text-[#d9f99d] shrink-0" />
              <span>httpOnly cookie sessions &amp; Argon2 password hashing</span>
            </div>
            <div className="flex items-center gap-2.5">
              <CheckCircle2 className="h-4 w-4 text-[#d9f99d] shrink-0" />
              <span>Automated PDF receipts, floor check-ins &amp; reminders</span>
            </div>
          </div>
        </div>

        {/* Right Form Panel */}
        <div className="p-6 sm:p-10 lg:col-span-7 flex flex-col justify-center space-y-6">
          <div>
            <h1 className="text-2xl sm:text-3xl font-extrabold tracking-tight">Sign in</h1>
            <p className="mt-1 text-sm text-muted-foreground">
              Enter your username or email to access your role dashboard
            </p>
          </div>

          {serverError && (
            <div className="rounded-xl border border-red-200 bg-red-50 px-4 py-3 text-sm text-red-700 dark:border-red-900 dark:bg-red-950/50 dark:text-red-300">
              {serverError}
            </div>
          )}

          <form onSubmit={handleSubmit(onSubmit)} className="space-y-4">
            <div className="space-y-1.5">
              <Label htmlFor="username">Username or Email</Label>
              <Input
                id="username"
                autoComplete="username"
                placeholder="admin_ironpeak or email@example.com"
                {...register("username")}
              />
              {errors.username && (
                <p className="text-xs text-red-600">{errors.username.message}</p>
              )}
            </div>

            <div className="space-y-1.5">
              <div className="flex items-center justify-between">
                <Label htmlFor="password">Password</Label>
                <Link
                  href="/forgot-password"
                  className="text-xs font-medium text-muted-foreground hover:text-foreground underline-offset-4 hover:underline"
                >
                  Forgot password?
                </Link>
              </div>
              <div className="relative">
                <Input
                  id="password"
                  type={showPassword ? "text" : "password"}
                  autoComplete="current-password"
                  placeholder="Enter your password"
                  className="pr-10"
                  {...register("password")}
                />
                <button
                  type="button"
                  onClick={() => setShowPassword((prev) => !prev)}
                  className="absolute right-3 top-1/2 -translate-y-1/2 text-muted-foreground hover:text-foreground cursor-pointer"
                  aria-label={showPassword ? "Hide password" : "Show password"}
                >
                  {showPassword ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                </button>
              </div>
              {errors.password && (
                <p className="text-xs text-red-600">{errors.password.message}</p>
              )}
            </div>

            <Button type="submit" size="lg" className="w-full" disabled={isSubmitting}>
              {isSubmitting ? "Signing in..." : "Sign In to GymGrid"}
            </Button>
          </form>

          {/* Seeded Demo Quick-Fill (development/demo only) */}
          {showDemoQuickFill && (
            <Card className="bg-muted/35 border-dashed">
              <CardHeader className="pb-2.5 pt-4 px-4">
                <div className="flex items-center justify-between">
                  <CardTitle className="text-xs font-bold uppercase tracking-wider text-muted-foreground">
                    Quick-Fill Demo Accounts
                  </CardTitle>
                  <Badge variant="secondary" className="text-[10px]">
                    Seeded Data
                  </Badge>
                </div>
                <CardDescription className="text-xs">
                  Click any role to populate credentials for instant exploration
                </CardDescription>
              </CardHeader>
              <CardContent className="grid grid-cols-1 sm:grid-cols-2 gap-2 px-4 pb-4">
                <Button
                  type="button"
                  size="sm"
                  variant="outline"
                  className="justify-start"
                  onClick={() => fillDemo("superadmin", "SuperAdmin123!")}
                >
                  <ShieldCheck className="h-3.5 w-3.5 text-muted-foreground" />
                  Super Admin
                </Button>
                <Button
                  type="button"
                  size="sm"
                  variant="outline"
                  className="justify-start"
                  onClick={() => fillDemo("admin_ironpeak", "GymAdmin123!")}
                >
                  <Users className="h-3.5 w-3.5 text-muted-foreground" />
                  Gym Admin
                </Button>
                <Button
                  type="button"
                  size="sm"
                  variant="outline"
                  className="justify-start"
                  onClick={() => fillDemo("coach_marcus", "Trainer123!")}
                >
                  <Dumbbell className="h-3.5 w-3.5 text-muted-foreground" />
                  Trainer
                </Button>
                <Button
                  type="button"
                  size="sm"
                  variant="outline"
                  className="justify-start"
                  onClick={() => fillDemo("alex_member", "Member123!")}
                >
                  <UserCheck className="h-3.5 w-3.5 text-muted-foreground" />
                  Member
                </Button>
              </CardContent>
            </Card>
          )}

          <div className="flex flex-col sm:flex-row items-center justify-between gap-2 text-xs text-muted-foreground border-t border-border pt-4">
            <p>
              New member?{" "}
              <Link href="/register" className="font-semibold text-foreground underline underline-offset-4 hover:opacity-80">
                Create an account
              </Link>
            </p>
            <p>
              Gym owner?{" "}
              <Link href="/request-gym" className="font-semibold text-foreground underline underline-offset-4 hover:opacity-80">
                Request gym registration
              </Link>
            </p>
          </div>
        </div>
      </div>
    </div>
  );
}

export default function LoginPage() {
  return (
    <div className="flex min-h-screen flex-col">
      <Navbar />
      <Suspense fallback={<div className="flex-1 flex items-center justify-center">Loading...</div>}>
        <LoginFormContent />
      </Suspense>
    </div>
  );
}
