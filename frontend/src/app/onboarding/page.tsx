"use client";

import { zodResolver } from "@hookform/resolvers/zod";
import { useMutation, useQuery } from "@tanstack/react-query";
import { Building2, Calendar, CheckCircle2, Sparkles } from "lucide-react";
import { useRouter } from "next/navigation";
import { useEffect } from "react";
import { useForm, useWatch } from "react-hook-form";
import { toast } from "sonner";
import { z } from "zod";
import { Navbar } from "@/components/navbar";
import { useAuth } from "@/components/providers";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { Textarea } from "@/components/ui/textarea";
import { ApiError, apiRequest } from "@/lib/api-client";
import type {
  MemberDetailRead,
  MemberSelfProfileRead,
  PaginatedResponse,
  PublicGymWithPlans,
} from "@/lib/types";
import { cn, formatCurrency } from "@/lib/utils";

const onboardSchema = z.object({
  gym_id: z.string().min(1, "Please select a gym"),
  membership_plan_id: z.string().min(1, "Please select a membership plan"),
  phone: z.string().min(5, "Phone number is required"),
  address: z.string().min(3, "Address is required"),
  payment_method: z.enum(["cash", "bank", "card"]),
});

type OnboardValues = z.infer<typeof onboardSchema>;

export default function OnboardingPage() {
  const router = useRouter();
  const { refreshSession } = useAuth();

  const profileQuery = useQuery({
    queryKey: ["member-me"],
    queryFn: () => apiRequest<MemberSelfProfileRead>("/member/me"),
  });

  const gymsQuery = useQuery({
    queryKey: ["public-gyms-all"],
    queryFn: () =>
      apiRequest<PaginatedResponse<PublicGymWithPlans>>("/public/gyms", {
        params: { page: 1, page_size: 100 },
      }),
  });

  useEffect(() => {
    if (profileQuery.data?.member) {
      router.replace("/member");
    }
  }, [profileQuery.data, router]);

  const {
    register,
    control,
    handleSubmit,
    setValue,
    formState: { errors },
  } = useForm<OnboardValues>({
    resolver: zodResolver(onboardSchema),
    defaultValues: {
      gym_id: "",
      membership_plan_id: "",
      phone: "",
      address: "",
      payment_method: "cash",
    },
  });

  useEffect(() => {
    if (profileQuery.data?.user) {
      if (profileQuery.data.user.phone) setValue("phone", profileQuery.data.user.phone);
      if (profileQuery.data.user.address) setValue("address", profileQuery.data.user.address);
    }
  }, [profileQuery.data, setValue]);

  const selectedGymId = useWatch({ control, name: "gym_id" });
  const selectedPlanId = useWatch({ control, name: "membership_plan_id" });

  const gyms = gymsQuery.data?.items ?? [];
  const selectedGym = gyms.find((g) => String(g.id) === selectedGymId);
  const plans = selectedGym?.plans ?? [];
  const selectedPlan = plans.find((p) => String(p.id) === selectedPlanId);

  const mutation = useMutation({
    mutationFn: (values: OnboardValues) =>
      apiRequest<MemberDetailRead>("/member/me/onboard", {
        method: "POST",
        body: JSON.stringify({
          gym_id: Number(values.gym_id),
          membership_plan_id: Number(values.membership_plan_id),
          phone: values.phone,
          address: values.address,
          payment_method: values.payment_method,
        }),
      }),
    onSuccess: async () => {
      await refreshSession();
      toast.success("Registration completed! Complete payment with your gym admin to activate.");
      router.push("/member");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to complete onboarding");
    },
  });

  return (
    <div className="flex min-h-screen flex-col">
      <Navbar />
      <main className="flex-1 mx-auto w-full max-w-4xl px-4 py-10 sm:px-6 lg:px-8 space-y-6">
        <div className="space-y-2">
          <div className="inline-flex items-center gap-2 text-[11px] font-semibold uppercase tracking-widest text-muted-foreground">
            <Sparkles className="h-3.5 w-3.5 text-pulse" />
            Step 2 of 2 — Choose Gym &amp; Plan
          </div>
          <h1 className="text-3xl font-bold tracking-tight">Complete Your Membership</h1>
          <p className="text-sm text-muted-foreground">
            Select your home gym, choose a membership plan, and provide contact details.
          </p>
        </div>

        <Card>
          <CardHeader>
            <CardTitle className="flex items-center gap-2">
              <Building2 className="h-5 w-5 text-muted-foreground" />
              Gym &amp; Plan Selection
            </CardTitle>
            <CardDescription>
              Your membership starts today and creates an initial fee record.
            </CardDescription>
          </CardHeader>
          <CardContent>
            <form onSubmit={handleSubmit((vals) => mutation.mutate(vals))} className="space-y-5">
              <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
                <div className="space-y-1.5">
                  <Label htmlFor="gym_id">Gym Location</Label>
                  <Select
                    id="gym_id"
                    {...register("gym_id", {
                      onChange: () => setValue("membership_plan_id", ""),
                    })}
                  >
                    <option value="">Select a gym</option>
                    {gyms.map((gym) => (
                      <option key={gym.id} value={gym.id}>
                        {gym.name} — {gym.address}
                      </option>
                    ))}
                  </Select>
                  {errors.gym_id && <p className="text-xs text-red-600">{errors.gym_id.message}</p>}
                </div>

                <div className="space-y-1.5">
                  <Label htmlFor="membership_plan_id">Membership Plan</Label>
                  <Select
                    id="membership_plan_id"
                    disabled={!selectedGym}
                    {...register("membership_plan_id")}
                  >
                    <option value="">
                      {selectedGym ? "Select a plan" : "Select a gym first"}
                    </option>
                    {plans.map((plan) => (
                      <option key={plan.id} value={plan.id}>
                        {plan.name} — {formatCurrency(plan.price, plan.gym_currency)} (
                        {plan.duration_in_days} days)
                      </option>
                    ))}
                  </Select>
                  {errors.membership_plan_id && (
                    <p className="text-xs text-red-600">{errors.membership_plan_id.message}</p>
                  )}
                </div>
              </div>

              {/* Interactive Quick-Select Plan Cards when Gym is selected */}
              {plans.length > 0 && (
                <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
                  {plans.map((plan) => {
                    const isSelected = String(plan.id) === selectedPlanId;
                    return (
                      <button
                        type="button"
                        key={plan.id}
                        onClick={() =>
                          setValue("membership_plan_id", String(plan.id), { shouldValidate: true })
                        }
                        className={cn(
                          "rounded-xl border p-4 text-left transition-all cursor-pointer",
                          isSelected
                            ? "border-foreground bg-muted/60 ring-1 ring-foreground/20"
                            : "border-border hover:border-foreground/40 bg-background/40"
                        )}
                      >
                        <div className="flex items-center justify-between gap-1">
                          <span className="font-bold text-sm">{plan.name}</span>
                          <Badge variant="secondary">
                            <Calendar className="h-3 w-3" />
                            {plan.duration_in_days}d
                          </Badge>
                        </div>
                        <p className="mt-2 text-lg font-extrabold tabular-nums">
                          {formatCurrency(plan.price, plan.gym_currency)}
                        </p>
                        {plan.description && (
                          <p className="mt-1 text-xs text-muted-foreground line-clamp-2">
                            {plan.description}
                          </p>
                        )}
                      </button>
                    );
                  })}
                </div>
              )}

              {selectedPlan && (
                <div className="rounded-xl border border-border bg-muted/40 p-4">
                  <div className="flex items-center gap-2 font-semibold text-sm">
                    <CheckCircle2 className="h-4 w-4 text-emerald-600 dark:text-lime-300" />
                    <span>Selected Plan: {selectedPlan.name}</span>
                  </div>
                  <p className="mt-1 text-xs text-muted-foreground">
                    Duration: {selectedPlan.duration_in_days} days • Amount Due:{" "}
                    <strong className="text-foreground">
                      {formatCurrency(selectedPlan.price, selectedPlan.gym_currency)}
                    </strong>
                  </p>
                </div>
              )}

              <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
                <div className="space-y-1.5">
                  <Label htmlFor="payment_method">Preferred Payment Method</Label>
                  <Select id="payment_method" {...register("payment_method")}>
                    <option value="cash">Cash (Pay at Front Desk)</option>
                    <option value="bank">Bank Transfer</option>
                    <option value="card">Card</option>
                  </Select>
                </div>

                <div className="space-y-1.5">
                  <Label htmlFor="phone">Phone Number</Label>
                  <Input id="phone" placeholder="+1-555-0199" {...register("phone")} />
                  {errors.phone && <p className="text-xs text-red-600">{errors.phone.message}</p>}
                </div>
              </div>

              <div className="space-y-1.5">
                <Label htmlFor="address">Street Address</Label>
                <Textarea id="address" rows={3} placeholder="123 Main St" {...register("address")} />
                {errors.address && <p className="text-xs text-red-600">{errors.address.message}</p>}
              </div>

              <Button type="submit" size="lg" className="w-full" disabled={mutation.isPending}>
                {mutation.isPending ? "Completing Registration..." : "Complete Registration"}
              </Button>
            </form>
          </CardContent>
        </Card>
      </main>
    </div>
  );
}
