"use client";

import { zodResolver } from "@hookform/resolvers/zod";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { AlertTriangle, ArrowLeft, Calendar, CheckCircle2 } from "lucide-react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useEffect } from "react";
import { useForm, useWatch } from "react-hook-form";
import { toast } from "sonner";
import { z } from "zod";
import { AppShell } from "@/components/app-shell";
import { Badge } from "@/components/ui/badge";
import { Button, buttonVariants } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { ApiError, apiRequest } from "@/lib/api-client";
import type {
  MemberDetailRead,
  MemberSelfProfileRead,
  PaginatedResponse,
  PublicGymWithPlans,
} from "@/lib/types";
import { cn, formatCurrency } from "@/lib/utils";

const changePlanSchema = z.object({
  gym_id: z.string().min(1, "Please select a gym"),
  membership_plan_id: z.string().min(1, "Please select a membership plan"),
  payment_method: z.enum(["cash", "bank", "card"]),
});

type ChangePlanValues = z.infer<typeof changePlanSchema>;

export default function ChangePlanPage() {
  const router = useRouter();
  const queryClient = useQueryClient();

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

  const {
    register,
    control,
    handleSubmit,
    setValue,
    formState: { errors },
  } = useForm<ChangePlanValues>({
    resolver: zodResolver(changePlanSchema),
    defaultValues: {
      gym_id: "",
      membership_plan_id: "",
      payment_method: "cash",
    },
  });

  useEffect(() => {
    if (profileQuery.data?.member) {
      setValue("gym_id", String(profileQuery.data.member.gym_id));
    }
  }, [profileQuery.data, setValue]);

  const gyms = gymsQuery.data?.items ?? [];
  const selectedGymId = useWatch({ control, name: "gym_id" });
  const selectedPlanId = useWatch({ control, name: "membership_plan_id" });
  const selectedGym = gyms.find((g) => String(g.id) === selectedGymId);
  const plans = selectedGym?.plans ?? [];
  const selectedPlan = plans.find((p) => String(p.id) === selectedPlanId);

  const currentMember = profileQuery.data?.member;
  const switchingGymWithLocker =
    Boolean(currentMember?.locker) &&
    Boolean(selectedGymId) &&
    Number(selectedGymId) !== currentMember?.gym_id;

  const mutation = useMutation({
    mutationFn: (values: ChangePlanValues) =>
      apiRequest<MemberDetailRead>("/member/me/change-plan", {
        method: "POST",
        body: JSON.stringify({
          gym_id: Number(values.gym_id),
          membership_plan_id: Number(values.membership_plan_id),
          payment_method: values.payment_method,
        }),
      }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["member-me"] });
      void queryClient.invalidateQueries({ queryKey: ["member-my-payments"] });
      toast.success("Plan updated! Complete the pending payment to activate your membership.");
      router.push("/member");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to update membership plan");
    },
  });

  return (
    <AppShell
      title="Update or Renew Plan"
      subtitle="Switch plans or transfer to another participating GymGrid facility"
      actions={
        <Link href="/member" className={buttonVariants({ variant: "outline", size: "sm" })}>
          <ArrowLeft className="h-4 w-4" />
          Back to Portal
        </Link>
      }
    >
      <Card className="mx-auto max-w-3xl">
        <CardHeader>
          <CardTitle>Choose Gym &amp; Membership Plan</CardTitle>
          <CardDescription>
            Updating your plan generates a pending fee payment and resets your billing start date
            to today.
          </CardDescription>
        </CardHeader>
        <CardContent>
          <form onSubmit={handleSubmit((vals) => mutation.mutate(vals))} className="space-y-5">
            <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
              <div className="space-y-1.5">
                <Label htmlFor="gym_id">Gym</Label>
                <Select
                  id="gym_id"
                  {...register("gym_id", {
                    onChange: () => setValue("membership_plan_id", ""),
                  })}
                >
                  <option value="">Select a gym</option>
                  {gyms.map((g) => (
                    <option key={g.id} value={g.id}>
                      {g.name}
                    </option>
                  ))}
                </Select>
                {errors.gym_id && <p className="text-xs text-red-600">{errors.gym_id.message}</p>}
              </div>

              <div className="space-y-1.5">
                <Label htmlFor="membership_plan_id">Membership Plan</Label>
                <Select id="membership_plan_id" {...register("membership_plan_id")}>
                  <option value="">Select a plan</option>
                  {plans.map((p) => (
                    <option key={p.id} value={p.id}>
                      {p.name} — {formatCurrency(p.price, p.gym_currency)} ({p.duration_in_days} days)
                    </option>
                  ))}
                </Select>
                {errors.membership_plan_id && (
                  <p className="text-xs text-red-600">{errors.membership_plan_id.message}</p>
                )}
              </div>
            </div>

            {switchingGymWithLocker && (
              <div className="flex items-start gap-2.5 rounded-xl border border-amber-200 bg-amber-50 p-3.5 text-sm text-amber-800 dark:border-amber-900 dark:bg-amber-950/40 dark:text-amber-200">
                <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0" />
                <span>
                  Switching gyms will automatically unassign your current locker (#
                  {currentMember?.locker?.locker_number}) at {currentMember?.gym_name}.
                </span>
              </div>
            )}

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
                    </button>
                  );
                })}
              </div>
            )}

            {selectedPlan && (
              <div className="rounded-xl border border-border bg-muted/40 p-4 text-sm space-y-1">
                <div className="flex items-center gap-2 font-semibold">
                  <CheckCircle2 className="h-4 w-4 text-emerald-700 dark:text-[#d9f99d]" />
                  <span>{selectedPlan.name}</span>
                </div>
                <p className="text-muted-foreground">
                  {selectedPlan.duration_in_days} days •{" "}
                  {formatCurrency(selectedPlan.price, selectedPlan.gym_currency)}
                </p>
                {selectedPlan.description && (
                  <p className="text-xs text-muted-foreground">{selectedPlan.description}</p>
                )}
              </div>
            )}

            <div className="space-y-1.5">
              <Label htmlFor="payment_method">Payment Method</Label>
              <Select id="payment_method" {...register("payment_method")}>
                <option value="cash">Cash</option>
                <option value="bank">Bank Transfer</option>
                <option value="card">Card</option>
              </Select>
            </div>

            <Button type="submit" size="lg" className="w-full" disabled={mutation.isPending}>
              {mutation.isPending ? "Updating Plan..." : "Confirm Plan Change"}
            </Button>
          </form>
        </CardContent>
      </Card>
    </AppShell>
  );
}
