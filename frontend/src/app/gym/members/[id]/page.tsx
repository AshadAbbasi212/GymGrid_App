"use client";

import { zodResolver } from "@hookform/resolvers/zod";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import {
  ArrowLeft,
  Banknote,
  Building2,
  Calendar,
  CreditCard,
  FileDown,
  KeyRound,
  Landmark,
  Mail,
  MapPin,
  Phone,
  Plus,
} from "lucide-react";
import Link from "next/link";
import { useParams } from "next/navigation";
import { useState } from "react";
import { useForm } from "react-hook-form";
import { toast } from "sonner";
import { z } from "zod";
import { AppShell } from "@/components/app-shell";
import { Avatar } from "@/components/ui/avatar";
import { Badge } from "@/components/ui/badge";
import { Button, buttonVariants } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Dialog } from "@/components/ui/dialog";
import { EmptyState } from "@/components/ui/empty-state";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { Skeleton } from "@/components/ui/skeleton";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import { ApiError, apiRequest } from "@/lib/api-client";
import type {
  MemberDetailRead,
  PaginatedResponse,
  PaymentMethod,
  PaymentRead,
  PaymentStatus,
  TrainerRead,
} from "@/lib/types";
import { formatCurrency, formatDate } from "@/lib/utils";

const paymentSchema = z.object({
  amount: z.string().min(1, "Amount is required"),
  payment_method: z.enum(["cash", "bank", "card"]),
  status: z.enum(["paid", "pending", "failed"]),
  payment_date: z.string(),
  notes: z.string().max(255),
});

type PaymentValues = z.infer<typeof paymentSchema>;

function MethodIcon({ method }: { method: PaymentMethod }) {
  if (method === "card") return <CreditCard className="h-3.5 w-3.5 text-muted-foreground" />;
  if (method === "bank") return <Landmark className="h-3.5 w-3.5 text-muted-foreground" />;
  return <Banknote className="h-3.5 w-3.5 text-muted-foreground" />;
}

export default function MemberDetailPage() {
  const params = useParams<{ id: string }>();
  const memberId = Number(params.id);
  const queryClient = useQueryClient();
  const [paymentModalOpen, setPaymentModalOpen] = useState(false);

  const memberQuery = useQuery({
    queryKey: ["member-detail", memberId],
    queryFn: () => apiRequest<MemberDetailRead>(`/members/${memberId}`),
    enabled: Number.isFinite(memberId),
  });

  const trainersQuery = useQuery({
    queryKey: ["gym-trainers-list"],
    queryFn: () =>
      apiRequest<PaginatedResponse<TrainerRead>>("/trainers", {
        params: { page: 1, page_size: 100 },
      }),
  });

  const assignTrainerMutation = useMutation({
    mutationFn: (trainerId: string) =>
      apiRequest<MemberDetailRead>(`/members/${memberId}/assign-trainer`, {
        method: "POST",
        body: JSON.stringify({ trainer_id: trainerId ? Number(trainerId) : null }),
      }),
    onSuccess: (updated) => {
      void queryClient.invalidateQueries({ queryKey: ["member-detail", memberId] });
      void queryClient.invalidateQueries({ queryKey: ["gym-members"] });
      void queryClient.invalidateQueries({ queryKey: ["gym-trainers"] });
      toast.success(
        updated.assigned_trainer_name
          ? `Assigned trainer ${updated.assigned_trainer_name}.`
          : "Trainer unassigned."
      );
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to update trainer assignment");
    },
  });

  const { register, handleSubmit, reset } = useForm<PaymentValues>({
    resolver: zodResolver(paymentSchema),
    defaultValues: {
      amount: "",
      payment_method: "cash",
      status: "paid",
      payment_date: new Date().toISOString().slice(0, 10),
      notes: "",
    },
  });

  const createPaymentMutation = useMutation({
    mutationFn: (values: PaymentValues) =>
      apiRequest<PaymentRead>("/payments", {
        method: "POST",
        body: JSON.stringify({
          member_id: memberId,
          amount: Number(values.amount),
          payment_method: values.payment_method as PaymentMethod,
          status: values.status as PaymentStatus,
          payment_date: values.payment_date || null,
          notes: values.notes || null,
        }),
      }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["member-detail", memberId] });
      void queryClient.invalidateQueries({ queryKey: ["dashboard-stats"] });
      setPaymentModalOpen(false);
      toast.success("Payment recorded.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to record payment");
    },
  });

  const updatePaymentStatusMutation = useMutation({
    mutationFn: ({ paymentId, status }: { paymentId: number; status: PaymentStatus }) =>
      apiRequest<PaymentRead>(`/payments/${paymentId}`, {
        method: "PATCH",
        body: JSON.stringify({ status }),
      }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["member-detail", memberId] });
      void queryClient.invalidateQueries({ queryKey: ["dashboard-stats"] });
      toast.success("Payment status updated.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to update payment status");
    },
  });

  const member = memberQuery.data;
  const durationDays = member?.membership_plan_duration_days ?? member?.plan?.duration_in_days ?? 0;
  const remainingPct =
    member?.days_remaining !== null && member?.days_remaining !== undefined && durationDays > 0
      ? Math.max(0, Math.min(100, Math.round((member.days_remaining / durationDays) * 100)))
      : 0;

  return (
    <AppShell
      title={member ? member.full_name : "Member Profile"}
      subtitle={member ? `${member.gym_name} • @${member.username}` : undefined}
      actions={
        <div className="flex items-center gap-2">
          <Link
            href="/gym/members"
            className={buttonVariants({ variant: "outline", size: "sm" })}
          >
            <ArrowLeft className="h-4 w-4" />
            Back to Roster
          </Link>
          {member && (
            <Button
              size="sm"
              onClick={() => {
                reset({
                  amount: member.membership_plan_price || "0.00",
                  payment_method: "cash",
                  status: "paid",
                  payment_date: new Date().toISOString().slice(0, 10),
                  notes: "",
                });
                setPaymentModalOpen(true);
              }}
            >
              <Plus className="h-4 w-4" />
              Record Payment
            </Button>
          )}
        </div>
      }
    >
      {memberQuery.isLoading || !member ? (
        <div className="space-y-6">
          <Skeleton className="h-32 w-full rounded-2xl" />
          <div className="grid grid-cols-1 gap-6 md:grid-cols-2">
            <Skeleton className="h-52 w-full rounded-2xl" />
            <Skeleton className="h-52 w-full rounded-2xl" />
          </div>
        </div>
      ) : (
        <>
          {/* Hero Banner */}
          <Card className="border-border bg-[#101113] text-[#f5f5f2]">
            <CardContent className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 py-6">
              <div className="flex items-center gap-4">
                <Avatar name={member.full_name} size="lg" className="border-white/20 bg-white/10 text-white" />
                <div>
                  <div className="flex flex-wrap items-center gap-2">
                    <h2 className="font-display text-xl font-bold">{member.full_name}</h2>
                    <Badge
                      dot
                      variant={
                        member.is_expired
                          ? "destructive"
                          : member.is_active
                            ? "success"
                            : "secondary"
                      }
                    >
                      {member.is_expired
                        ? "Expired"
                        : member.is_active
                          ? "Active Member"
                          : "Inactive"}
                    </Badge>
                    {member.is_overdue && <Badge variant="destructive">Overdue Fee</Badge>}
                  </div>
                  <p className="text-xs text-[#9c9b94] mt-1 flex flex-wrap items-center gap-x-3 gap-y-1">
                    <span>@{member.username}</span>
                    <span>•</span>
                    <span>{member.email}</span>
                    <span>•</span>
                    <span className="inline-flex items-center gap-1">
                      <Building2 className="h-3.5 w-3.5" />
                      {member.gym_name}
                    </span>
                  </p>
                </div>
              </div>
              <div className="rounded-xl bg-white/5 border border-white/10 px-4 py-2.5 text-right shrink-0">
                <p className="text-[11px] uppercase tracking-wider text-[#9c9b94] font-semibold">
                  Active Tier
                </p>
                <p className="font-display font-bold text-base text-[#d9f99d]">
                  {member.membership_plan_name || "Unassigned"}
                </p>
              </div>
            </CardContent>
          </Card>

          <div className="grid grid-cols-1 gap-6 md:grid-cols-2">
            <Card>
              <CardHeader className="border-b border-border/60">
                <CardTitle className="text-base">Contact & Identity</CardTitle>
                <CardDescription>Verified profile metadata</CardDescription>
              </CardHeader>
              <CardContent className="grid grid-cols-1 sm:grid-cols-2 gap-4 pt-5 text-sm">
                <div className="space-y-1">
                  <span className="text-xs text-muted-foreground inline-flex items-center gap-1">
                    <Mail className="h-3.5 w-3.5" /> Email Address
                  </span>
                  <p className="font-medium break-all">{member.email}</p>
                </div>
                <div className="space-y-1">
                  <span className="text-xs text-muted-foreground inline-flex items-center gap-1">
                    <Phone className="h-3.5 w-3.5" /> Phone Number
                  </span>
                  <p className="font-medium">{member.phone || "Not provided"}</p>
                </div>
                <div className="sm:col-span-2 space-y-1">
                  <span className="text-xs text-muted-foreground inline-flex items-center gap-1">
                    <MapPin className="h-3.5 w-3.5" /> Street Address
                  </span>
                  <p className="font-medium">{member.address || "Not provided"}</p>
                </div>
              </CardContent>
            </Card>

            <Card>
              <CardHeader className="border-b border-border/60">
                <CardTitle className="text-base">Membership Term & Locker</CardTitle>
                <CardDescription>{member.gym_name}</CardDescription>
              </CardHeader>
              <CardContent className="space-y-4 pt-5 text-sm">
                <div className="grid grid-cols-2 gap-3">
                  <div>
                    <span className="text-muted-foreground text-xs">Plan Price</span>
                    <p className="font-display font-bold text-lg tabular-nums">
                      {member.membership_plan_price
                        ? formatCurrency(member.membership_plan_price, member.gym_currency)
                        : "—"}
                    </p>
                  </div>
                  <div>
                    <span className="text-muted-foreground text-xs">Locker Slot</span>
                    <p className="font-semibold flex items-center gap-1.5 mt-0.5">
                      <KeyRound className="h-4 w-4 text-muted-foreground" />
                      {member.locker ? `#${member.locker.locker_number}` : "Unassigned"}
                    </p>
                  </div>
                  <div>
                    <span className="text-muted-foreground text-xs inline-flex items-center gap-1">
                      <Calendar className="h-3 w-3" /> Start Date
                    </span>
                    <p className="font-medium">{formatDate(member.start_date)}</p>
                  </div>
                  <div>
                    <span className="text-muted-foreground text-xs inline-flex items-center gap-1">
                      <Calendar className="h-3 w-3" /> Expiry Date
                    </span>
                    <p className="font-medium">{formatDate(member.end_date)}</p>
                  </div>
                </div>

                <div className="space-y-1.5 pt-2 border-t border-border/60">
                  <Label htmlFor="detail-assign-trainer" className="text-xs text-muted-foreground">
                    Assigned Personal Trainer
                  </Label>
                  <Select
                    id="detail-assign-trainer"
                    value={member.assigned_trainer_id ? String(member.assigned_trainer_id) : ""}
                    disabled={assignTrainerMutation.isPending}
                    onChange={(e) => assignTrainerMutation.mutate(e.target.value)}
                  >
                    <option value="">No trainer assigned</option>
                    {(trainersQuery.data?.items ?? []).map((t) => (
                      <option key={t.id} value={t.id}>
                        {t.full_name} — {t.specialty}
                      </option>
                    ))}
                  </Select>
                </div>

                {durationDays > 0 && (
                  <div className="space-y-1.5 pt-2 border-t border-border/60">
                    <div className="flex items-center justify-between text-xs">
                      <span className="text-muted-foreground">Term Remaining</span>
                      <span className="font-semibold tabular-nums">
                        {member.days_remaining !== null && member.days_remaining !== undefined
                          ? `${Math.max(0, member.days_remaining)} / ${durationDays} days`
                          : `${durationDays} days`}
                      </span>
                    </div>
                    <div className="h-2 w-full rounded-full bg-muted overflow-hidden">
                      <div
                        className="h-full rounded-full bg-foreground dark:bg-pulse transition-all"
                        style={{ width: `${remainingPct}%` }}
                      />
                    </div>
                  </div>
                )}
              </CardContent>
            </Card>
          </div>

          <Card>
            <CardHeader className="border-b border-border/60">
              <CardTitle>Payment Ledger</CardTitle>
              <CardDescription>
                Updating any fee to Paid automatically activates this membership
              </CardDescription>
            </CardHeader>
            <CardContent className="p-0">
              {(member.payments ?? []).length === 0 ? (
                <EmptyState
                  icon={<CreditCard className="h-6 w-6" />}
                  title="No transactions recorded"
                  description="Record a fee payment to establish billing history for this member."
                  action={
                    <Button
                      size="sm"
                      onClick={() => {
                        reset({
                          amount: member.membership_plan_price || "0.00",
                          payment_method: "cash",
                          status: "paid",
                          payment_date: new Date().toISOString().slice(0, 10),
                          notes: "",
                        });
                        setPaymentModalOpen(true);
                      }}
                    >
                      <Plus className="h-4 w-4" />
                      Record Payment
                    </Button>
                  }
                />
              ) : (
                <Table>
                  <TableHeader>
                    <TableRow>
                      <TableHead>Date</TableHead>
                      <TableHead>Amount</TableHead>
                      <TableHead>Method</TableHead>
                      <TableHead>Notes</TableHead>
                      <TableHead>Status</TableHead>
                      <TableHead>Update Status</TableHead>
                      <TableHead className="text-right">Receipt</TableHead>
                    </TableRow>
                  </TableHeader>
                  <TableBody>
                    {(member.payments ?? []).map((payment) => (
                      <TableRow key={payment.id}>
                        <TableCell className="text-sm">{formatDate(payment.payment_date)}</TableCell>
                        <TableCell className="font-semibold tabular-nums">
                          {formatCurrency(payment.amount, payment.gym_currency)}
                        </TableCell>
                        <TableCell>
                          <span className="inline-flex items-center gap-1.5 capitalize text-sm">
                            <MethodIcon method={payment.payment_method} />
                            {payment.payment_method}
                          </span>
                        </TableCell>
                        <TableCell className="text-muted-foreground text-sm">
                          {payment.notes || "—"}
                        </TableCell>
                        <TableCell>
                          <Badge
                            dot
                            variant={
                              payment.status === "paid"
                                ? "success"
                                : payment.status === "pending"
                                  ? "warning"
                                  : "destructive"
                            }
                          >
                            {payment.status}
                          </Badge>
                        </TableCell>
                        <TableCell>
                          <Select
                            id={`member-payment-status-${payment.id}`}
                            name={`payment_status_${payment.id}`}
                            aria-label={`Payment status for transaction ${payment.id}`}
                            value={payment.status}
                            className="w-32 h-8 text-xs"
                            onChange={(e) =>
                              updatePaymentStatusMutation.mutate({
                                paymentId: payment.id,
                                status: e.target.value as PaymentStatus,
                              })
                            }
                          >
                            <option value="paid">Paid</option>
                            <option value="pending">Pending</option>
                            <option value="failed">Failed</option>
                          </Select>
                        </TableCell>
                        <TableCell className="text-right">
                          <a
                            href={`/api/proxy/v1/payments/${payment.id}/receipt`}
                            target="_blank"
                            rel="noopener noreferrer"
                            className={buttonVariants({ variant: "outline", size: "sm" })}
                          >
                            <FileDown className="h-3.5 w-3.5" />
                            PDF
                          </a>
                        </TableCell>
                      </TableRow>
                    ))}
                  </TableBody>
                </Table>
              )}
            </CardContent>
          </Card>

          <Dialog
            open={paymentModalOpen}
            onClose={() => setPaymentModalOpen(false)}
            title="Record Member Payment"
            description={`Log a fee transaction for ${member.full_name}.`}
          >
            <form
              onSubmit={handleSubmit((vals) => createPaymentMutation.mutate(vals))}
              className="space-y-4"
            >
              <div className="space-y-1.5">
                <Label htmlFor="detail-pay-amount">Amount</Label>
                <Input
                  id="detail-pay-amount"
                  type="number"
                  step="0.01"
                  {...register("amount")}
                />
              </div>
              <div className="grid grid-cols-2 gap-3">
                <div className="space-y-1.5">
                  <Label htmlFor="detail-pay-method">Method</Label>
                  <Select id="detail-pay-method" {...register("payment_method")}>
                    <option value="cash">Cash</option>
                    <option value="bank">Bank Transfer</option>
                    <option value="card">Card</option>
                  </Select>
                </div>
                <div className="space-y-1.5">
                  <Label htmlFor="detail-pay-status">Status</Label>
                  <Select id="detail-pay-status" {...register("status")}>
                    <option value="paid">Paid</option>
                    <option value="pending">Pending</option>
                    <option value="failed">Failed</option>
                  </Select>
                </div>
              </div>
              <div className="space-y-1.5">
                <Label htmlFor="detail-pay-date">Payment Date</Label>
                <Input id="detail-pay-date" type="date" {...register("payment_date")} />
              </div>
              <div className="space-y-1.5">
                <Label htmlFor="detail-pay-notes">Notes</Label>
                <Input
                  id="detail-pay-notes"
                  placeholder="Optional receipt note..."
                  {...register("notes")}
                />
              </div>
              <div className="flex justify-end gap-2 pt-3 border-t border-border/60">
                <Button
                  type="button"
                  variant="outline"
                  onClick={() => setPaymentModalOpen(false)}
                >
                  Cancel
                </Button>
                <Button type="submit" disabled={createPaymentMutation.isPending}>
                  {createPaymentMutation.isPending ? "Saving..." : "Save Payment"}
                </Button>
              </div>
            </form>
          </Dialog>
        </>
      )}
    </AppShell>
  );
}
