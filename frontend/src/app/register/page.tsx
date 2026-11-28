"use client";

import { zodResolver } from "@hookform/resolvers/zod";
import { CheckCircle2, Eye, EyeOff, UserPlus } from "lucide-react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState } from "react";
import { useForm } from "react-hook-form";
import { toast } from "sonner";
import { z } from "zod";
import { Navbar } from "@/components/navbar";
import { useAuth } from "@/components/providers";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { ApiError, authRequest } from "@/lib/api-client";
import type { UserRead } from "@/lib/types";

const registerSchema = z
  .object({
    username: z
      .string()
      .min(3, "Username must be at least 3 characters")
      .regex(/^[a-zA-Z0-9_.-]+$/, "Letters, numbers, underscores, dots, or hyphens only"),
    first_name: z.string().min(1, "First name is required"),
    last_name: z.string().min(1, "Last name is required"),
    email: z.string().email("Please enter a valid email address"),
    password: z
      .string()
      .min(8, "Password must be at least 8 characters")
      .regex(/^(?=.*[a-z])(?=.*[A-Z])(?=.*\d).+$/, "Include uppercase, lowercase, and a number"),
    confirm_password: z.string().min(1, "Please confirm your password"),
  })
  .refine((data) => data.password === data.confirm_password, {
    message: "Passwords do not match",
    path: ["confirm_password"],
  });

type RegisterValues = z.infer<typeof registerSchema>;

export default function RegisterPage() {
  const router = useRouter();
  const { setUser } = useAuth();
  const [serverError, setServerError] = useState<string | null>(null);
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [showPassword, setShowPassword] = useState(false);

  const {
    register,
    handleSubmit,
    formState: { errors },
  } = useForm<RegisterValues>({
    resolver: zodResolver(registerSchema),
  });

  const onSubmit = async (values: RegisterValues) => {
    setServerError(null);
    setIsSubmitting(true);
    try {
      const payload = {
        username: values.username,
        email: values.email,
        password: values.password,
        first_name: values.first_name,
        last_name: values.last_name,
      };
      const data = await authRequest<{ user: UserRead }>("/register", {
        method: "POST",
        body: JSON.stringify(payload),
      });
      setUser(data.user);
      toast.success("Account created! Select a gym and membership plan to continue.");
      router.push("/onboarding");
      router.refresh();
    } catch (err) {
      setServerError(err instanceof ApiError ? err.message : "Registration failed.");
    } finally {
      setIsSubmitting(false);
    }
  };

  return (
    <div className="flex min-h-screen flex-col">
      <Navbar />
      <main className="flex-1 flex items-center justify-center px-4 py-10 sm:px-6 lg:px-8">
        <div className="grid w-full max-w-5xl overflow-hidden rounded-3xl border border-border bg-card lg:grid-cols-12">
          {/* Left Form Panel */}
          <div className="p-6 sm:p-10 lg:col-span-7 space-y-6">
            <div>
              <div className="inline-flex items-center gap-2 text-[11px] font-semibold uppercase tracking-widest text-muted-foreground mb-1.5">
                <UserPlus className="h-3.5 w-3.5" />
                Step 1 of 2 — Member Account
              </div>
              <h1 className="text-2xl sm:text-3xl font-extrabold tracking-tight">
                Create your member pass
              </h1>
              <p className="mt-1 text-sm text-muted-foreground">
                Sign up in seconds, then pick your preferred gym and membership tier
              </p>
            </div>

            {serverError && (
              <div className="rounded-xl border border-red-200 bg-red-50 px-4 py-3 text-sm text-red-700 dark:border-red-900 dark:bg-red-950/50 dark:text-red-300">
                {serverError}
              </div>
            )}

            <form onSubmit={handleSubmit(onSubmit)} className="space-y-4">
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                <div className="space-y-1.5">
                  <Label htmlFor="first_name">First Name</Label>
                  <Input
                    id="first_name"
                    autoComplete="given-name"
                    placeholder="Alex"
                    {...register("first_name")}
                  />
                  {errors.first_name && (
                    <p className="text-xs text-red-600">{errors.first_name.message}</p>
                  )}
                </div>
                <div className="space-y-1.5">
                  <Label htmlFor="last_name">Last Name</Label>
                  <Input
                    id="last_name"
                    autoComplete="family-name"
                    placeholder="Rivera"
                    {...register("last_name")}
                  />
                  {errors.last_name && (
                    <p className="text-xs text-red-600">{errors.last_name.message}</p>
                  )}
                </div>
              </div>

              <div className="space-y-1.5">
                <Label htmlFor="username">Username</Label>
                <Input
                  id="username"
                  autoComplete="username"
                  placeholder="alex_rivera"
                  {...register("username")}
                />
                {errors.username && (
                  <p className="text-xs text-red-600">{errors.username.message}</p>
                )}
              </div>

              <div className="space-y-1.5">
                <Label htmlFor="email">Email</Label>
                <Input
                  id="email"
                  type="email"
                  autoComplete="email"
                  placeholder="alex@example.com"
                  {...register("email")}
                />
                {errors.email && <p className="text-xs text-red-600">{errors.email.message}</p>}
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                <div className="space-y-1.5">
                  <Label htmlFor="password">Password</Label>
                  <div className="relative">
                    <Input
                      id="password"
                      type={showPassword ? "text" : "password"}
                      autoComplete="new-password"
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

                <div className="space-y-1.5">
                  <Label htmlFor="confirm_password">Confirm Password</Label>
                  <div className="relative">
                    <Input
                      id="confirm_password"
                      type={showPassword ? "text" : "password"}
                      autoComplete="new-password"
                      className="pr-10"
                      {...register("confirm_password")}
                    />
                    <button
                      type="button"
                      onClick={() => setShowPassword((prev) => !prev)}
                      className="absolute right-3 top-1/2 -translate-y-1/2 text-muted-foreground hover:text-foreground cursor-pointer"
                      aria-label={showPassword ? "Hide confirm password" : "Show confirm password"}
                    >
                      {showPassword ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                    </button>
                  </div>
                  {errors.confirm_password && (
                    <p className="text-xs text-red-600">{errors.confirm_password.message}</p>
                  )}
                </div>
              </div>

              <Button type="submit" size="lg" className="w-full" disabled={isSubmitting}>
                {isSubmitting ? "Creating account..." : "Continue to Gym Selection"}
              </Button>
            </form>

            <p className="text-center text-xs text-muted-foreground border-t border-border pt-4">
              Already registered?{" "}
              <Link href="/login" className="font-semibold text-foreground underline underline-offset-4 hover:opacity-80">
                Sign in instead
              </Link>
            </p>
          </div>

          {/* Right Brand Panel */}
          <div className="hidden lg:flex lg:col-span-5 flex-col justify-between bg-[#101113] p-9 text-[#f5f5f2] border-l border-border">
            <div className="space-y-4">
              <p className="text-[11px] font-semibold uppercase tracking-widest text-[#d9f99d]">
                What Happens Next
              </p>
              <h2 className="font-display text-2xl font-bold leading-snug tracking-tight">
                Two steps to full club access
              </h2>
              <p className="text-sm text-[#9c9b94]">
                After creating your account, pick any participating GymGrid studio and membership tier.
              </p>
            </div>

            <div className="space-y-4 text-sm">
              {[
                "Compare plans across registered gyms",
                "Track start/expiry dates in real time",
                "Download official PDF fee receipts",
                "View assigned locker & floor visits",
              ].map((benefit) => (
                <div key={benefit} className="flex items-start gap-2.5">
                  <CheckCircle2 className="mt-0.5 h-4 w-4 text-[#d9f99d] shrink-0" />
                  <span className="text-[#e4e3dc]">{benefit}</span>
                </div>
              ))}
            </div>
          </div>
        </div>
      </main>
    </div>
  );
}
