"use client";

import { zodResolver } from "@hookform/resolvers/zod";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import {
  Activity,
  AlertTriangle,
  Building2,
  Calendar,
  CalendarCheck,
  Clock,
  CreditCard,
  FileDown,
  KeyRound,
  MapPin,
  Pencil,
  Phone,
  RefreshCw,
  ShoppingBag,
  User,
  UserCog,
} from "lucide-react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useEffect, useState } from "react";
import { useForm } from "react-hook-form";
import { toast } from "sonner";
import { z } from "zod";
import { MemberQrCode } from "@/components/member-qr-code";
import { AppShell } from "@/components/app-shell";
import { useAuth } from "@/components/providers";
import { Avatar } from "@/components/ui/avatar";
import { Badge } from "@/components/ui/badge";
import { Button, buttonVariants } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Dialog } from "@/components/ui/dialog";
import { EmptyState } from "@/components/ui/empty-state";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Pagination } from "@/components/ui/pagination";
import { Skeleton } from "@/components/ui/skeleton";
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from "@/components/ui/table";
import { Textarea } from "@/components/ui/textarea";
import { ApiError, apiRequest } from "@/lib/api-client";
import type {
  AttendanceRead,
  InAppNotificationsResponse,
  MemberSelfProfileRead,
  PaginatedResponse,
  PaymentRead,
  UserRead,
} from "@/lib/types";
import { formatCurrency, formatDate } from "@/lib/utils";

const profileEditSchema = z.object({
  phone: z.string().min(5, "Phone number must be at least 5 characters").max(20),
  address: z.string().min(3, "Address must be at least 3 characters").max(500),
});

type ProfileEditValues = z.infer<typeof profileEditSchema>;

export default function MemberPortalPage() {
  const router = useRouter();
  const queryClient = useQueryClient();
  const { setUser } = useAuth();
  const [editOpen, setEditOpen] = useState(false);
  const [paymentPage, setPaymentPage] = useState(1);

  const profileQuery = useQuery({
    queryKey: ["member-me"],
    queryFn: () => apiRequest<MemberSelfProfileRead>("/member/me"),
  });

  const paymentsQuery = useQuery({
    queryKey: ["member-my-payments", paymentPage],
    queryFn: () =>
      apiRequest<PaginatedResponse<PaymentRead>>("/member/me/payments", {
        params: { page: paymentPage, page_size: 8 },
      }),
    enabled: Boolean(profileQuery.data?.member),
  });

  const attendanceQuery = useQuery({
    queryKey: ["member-my-attendance"],
    queryFn: () =>
      apiRequest<PaginatedResponse<AttendanceRead>>("/member/me/attendance", {
        params: { page: 1, page_size: 5 },
      }),
    enabled: Boolean(profileQuery.data?.member),
  });

  const notificationsQuery = useQuery({
    queryKey: ["member-my-notifications"],
    queryFn: () =>
      apiRequest<InAppNotificationsResponse>("/member/me/notifications", {
        params: { limit: 10 },
      }),
    enabled: Boolean(profileQuery.data?.member),
  });

  const dismissNotificationMutation = useMutation({
    mutationFn: (notificationId: number) =>
      apiRequest("/member/me/notifications/read", {
        method: "POST",
        body: JSON.stringify({ notification_id: notificationId }),
      }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["member-my-notifications"] });
      void queryClient.invalidateQueries({ queryKey: ["notifications"] });
    },
  });

  useEffect(() => {
    if (profileQuery.data && !profileQuery.data.member) {
      router.replace("/onboarding");
    }
  }, [profileQuery.data, router]);

  const {
    register,
    handleSubmit,
    reset,
    formState: { errors },
  } = useForm<ProfileEditValues>({
    resolver: zodResolver(profileEditSchema),
  });

  useEffect(() => {
    if (profileQuery.data?.user) {
      reset({
        phone: profileQuery.data.user.phone,
        address: profileQuery.data.user.address,
      });
    }
  }, [profileQuery.data, reset]);

  const updateProfileMutation = useMutation({
    mutationFn: (values: ProfileEditValues) =>
      apiRequest<UserRead>("/auth/me", {
        method: "PATCH",
        body: JSON.stringify(values),
      }),
    onSuccess: (updated) => {
      setUser(updated);
      void queryClient.invalidateQueries({ queryKey: ["member-me"] });
      setEditOpen(false);
      toast.success("Contact profile updated.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to update profile");
    },
  });

  const profile = profileQuery.data;
  const member = profile?.member;
  const unreadReminders = (notificationsQuery.data?.items ?? []).filter((n) => !n.is_read);
  const needsUrgentRenewal = Boolean(
    member &&
      (member.is_expired ||
        member.is_overdue ||
        !member.is_active ||
        (member.days_remaining !== null &&
          member.days_remaining !== undefined &&
          member.days_remaining <= 7))
  );

  const totalDays = member?.membership_plan_duration_days || 30;
  const remaining = member?.days_remaining ?? 0;
  const progressPct =
    member && !member.is_expired
      ? Math.max(4, Math.min(100, Math.round((remaining / totalDays) * 100)))
      : 0;

  return (
    <AppShell
      title="Member Portal"
      subtitle="Your digital pass, billing ledger, locker assignment, and recent visits"
      actions={
        <div className="flex flex-wrap gap-2">
          <Link href="/member/workouts" className={buttonVariants({ variant: "outline", size: "sm" })}>
            <Activity className="h-4 w-4" />
            AI &amp; Workout Log
          </Link>
          <Link href="/member/trainers" className={buttonVariants({ variant: "outline", size: "sm" })}>
            <UserCog className="h-4 w-4" />
            Book Trainer
          </Link>
          <Link href="/member/shop" className={buttonVariants({ variant: "outline", size: "sm" })}>
            <ShoppingBag className="h-4 w-4" />
            Supplements &amp; Snacks
          </Link>
          <Link href="/member/change-plan" className={buttonVariants({ size: "sm" })}>
            <RefreshCw className="h-4 w-4" />
            Update / Renew Plan
          </Link>
        </div>
      }
    >
      {profileQuery.isLoading || !member ? (
        <div className="grid gap-6 md:grid-cols-3">
          {[1, 2, 3].map((i) => (
            <Skeleton key={i} className="h-48 rounded-2xl" />
          ))}
        </div>
      ) : (
        <div className="space-y-6">
          {(needsUrgentRenewal || unreadReminders.length > 0) && (
            <Card
              className={
                member.is_expired || member.is_overdue
                  ? "border-rose-500/40 bg-rose-500/10"
                  : "border-amber-500/40 bg-amber-500/10"
              }
            >
              <CardContent className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 py-4">
                <div className="flex items-start gap-3">
                  {member.is_expired || member.is_overdue ? (
                    <AlertTriangle className="h-5 w-5 text-rose-600 dark:text-rose-400 shrink-0 mt-0.5" />
                  ) : (
                    <Clock className="h-5 w-5 text-amber-600 dark:text-amber-400 shrink-0 mt-0.5" />
                  )}
                  <div className="space-y-1 text-sm">
                    <p className="font-semibold">
                      {!member.is_active
                        ? "Membership Pending Activation"
                        : member.is_expired
                          ? "Membership Expired"
                          : member.is_overdue
                            ? "Unpaid / Overdue Fee Notice"
                            : `Membership Expires in ${member.days_remaining ?? 0} Day(s)`}
                    </p>
                    <p className="text-xs text-muted-foreground">
                      {unreadReminders[0]?.message ??
                        (!member.is_active
                          ? "Complete payment at the front desk to activate your membership access."
                          : "Renew or settle your balance to continue uninterrupted gym access.")}
                    </p>
                  </div>
                </div>
                <div className="flex items-center gap-2 shrink-0">
                  {unreadReminders[0] && (
                    <Button
                      type="button"
                      variant="ghost"
                      size="sm"
                      onClick={() => dismissNotificationMutation.mutate(unreadReminders[0].id)}
                      disabled={dismissNotificationMutation.isPending}
                    >
                      Dismiss
                    </Button>
                  )}
                  <Link href="/member/change-plan" className={buttonVariants({ size: "sm" })}>
                    Renew / Change Plan
                  </Link>
                </div>
              </CardContent>
            </Card>
          )}
        <div className="grid grid-cols-1 gap-6 lg:grid-cols-3">
          {/* Left Column: Digital Pass + Profile + Locker */}
          <div className="space-y-6">
            {/* Digital Gym Pass */}
            <div className="relative overflow-hidden rounded-2xl border border-border bg-[#101113] p-6 text-[#f5f5f2]">
              <div className="flex items-start justify-between gap-2">
                <div>
                  <p className="font-mono text-[10px] font-semibold uppercase tracking-widest text-[#d9f99d]">
                    Digital Membership Pass
                  </p>
                  <h2 className="mt-1 font-display text-xl font-bold">{member.gym_name}</h2>
                </div>
                {member.is_expired ? (
                  <Badge variant="destructive" dot>
                    Expired
                  </Badge>
                ) : member.is_active ? (
                  <Badge variant="success" dot>
                    Active
                  </Badge>
                ) : (
                  <Badge variant="warning" dot>
                    Pending Activation
                  </Badge>
                )}
              </div>

              <div className="mt-6 flex items-center gap-3">
                <Avatar name={profile.user.full_name} size="md" className="border-white/20 bg-white/10 text-white" />
                <div>
                  <p className="font-semibold">{profile.user.full_name}</p>
                  <p className="text-xs text-[#9c9b94]">
                    {member.membership_plan_name || "No Plan"} •{" "}
                    {formatCurrency(member.membership_plan_price, member.gym_currency)}
                  </p>
                </div>
              </div>

              <div className="mt-6 space-y-2">
                <div className="flex items-center justify-between text-xs text-[#9c9b94]">
                  <span>Membership Term</span>
                  <span className="font-mono text-[#f5f5f2]">
                    {member.days_remaining === null
                      ? "—"
                      : member.days_remaining < 0
                        ? `${Math.abs(member.days_remaining)}d overdue`
                        : `${member.days_remaining}d left`}
                  </span>
                </div>
                <div className="h-1.5 w-full rounded-full bg-white/15 overflow-hidden">
                  <div
                    className="h-full rounded-full bg-[#d9f99d] transition-all"
                    style={{ width: `${progressPct}%` }}
                  />
                </div>
                <div className="flex items-center justify-between text-[11px] text-[#9c9b94] pt-1">
                  <span>Start: {formatDate(member.start_date)}</span>
                  <span>Expires: {formatDate(member.end_date)}</span>
                </div>
              </div>

              <div className="mt-5">
                <MemberQrCode memberId={member.id} gymId={member.gym_id} />
              </div>
            </div>

            {/* Contact Profile */}
            <Card>
              <CardHeader className="flex flex-row items-center justify-between space-y-0">
                <div className="flex items-center gap-3">
                  <Avatar name={profile.user.full_name} size="md" />
                  <div className="min-w-0">
                    <CardTitle className="text-base truncate">{profile.user.full_name}</CardTitle>
                    <CardDescription className="truncate">{profile.user.email}</CardDescription>
                  </div>
                </div>
                <Button
                  variant="ghost"
                  size="icon"
                  onClick={() => setEditOpen(true)}
                  aria-label="Edit profile"
                >
                  <Pencil className="h-4 w-4" />
                </Button>
              </CardHeader>
              <CardContent className="space-y-3 text-sm border-t border-border/80 pt-4">
                <div className="flex items-center gap-2 text-muted-foreground">
                  <User className="h-4 w-4 shrink-0" />
                  <span className="font-mono text-xs">@{profile.user.username}</span>
                </div>
                <div className="flex items-center gap-2">
                  <Phone className="h-4 w-4 shrink-0 text-muted-foreground" />
                  <span>{profile.user.phone || "Not provided"}</span>
                </div>
                <div className="flex items-start gap-2">
                  <MapPin className="h-4 w-4 shrink-0 text-muted-foreground mt-0.5" />
                  <span>{profile.user.address || "Not provided"}</span>
                </div>
              </CardContent>
            </Card>

            {/* Locker Details */}
            <Card>
              <CardHeader className="flex flex-row items-center gap-2 space-y-0 pb-3">
                <KeyRound className="h-4 w-4 text-muted-foreground" />
                <CardTitle className="text-base">Locker Assignment</CardTitle>
              </CardHeader>
              <CardContent>
                {member.locker ? (
                  <div className="flex items-center justify-between rounded-xl border border-border bg-muted/40 p-4">
                    <div>
                      <p className="text-lg font-extrabold font-mono">
                        Locker #{member.locker.locker_number}
                      </p>
                      <p className="text-xs text-muted-foreground flex items-center gap-1 mt-0.5">
                        <Building2 className="h-3 w-3" />
                        {member.gym_name}
                      </p>
                    </div>
                    <Badge variant="success" dot>
                      Assigned
                    </Badge>
                  </div>
                ) : (
                  <p className="text-sm text-muted-foreground">
                    No locker assigned yet. Ask your gym administrator to allocate one.
                  </p>
                )}
              </CardContent>
            </Card>

            {/* Assigned Coach */}
            <Card>
              <CardHeader className="flex flex-row items-center justify-between space-y-0 pb-3">
                <div className="flex items-center gap-2">
                  <UserCog className="h-4 w-4 text-muted-foreground" />
                  <CardTitle className="text-base">Personal Trainer</CardTitle>
                </div>
                <Link
                  href="/member/trainers"
                  className={buttonVariants({ variant: "ghost", size: "sm" })}
                >
                  Book
                </Link>
              </CardHeader>
              <CardContent>
                {member.assigned_trainer_name ? (
                  <div className="flex items-center justify-between rounded-xl border border-border bg-muted/40 p-3.5">
                    <div>
                      <p className="text-sm font-bold">{member.assigned_trainer_name}</p>
                      <p className="text-xs text-muted-foreground">
                        {member.assigned_trainer_specialty || "Assigned Coach"}
                      </p>
                    </div>
                    <Badge variant="success" dot>
                      Assigned
                    </Badge>
                  </div>
                ) : (
                  <p className="text-sm text-muted-foreground">
                    No trainer assigned yet — browse &amp; book club coaches anytime.
                  </p>
                )}
              </CardContent>
            </Card>
          </div>

          {/* Right Column: Payment History + Recent Attendance */}
          <div className="space-y-6 lg:col-span-2">
            <Card>
              <CardHeader className="flex flex-row items-center justify-between gap-4 border-b border-border/70">
                <div className="flex items-center gap-2.5">
                  <div className="flex h-9 w-9 items-center justify-center rounded-full border border-border bg-muted text-foreground">
                    <CreditCard className="h-4 w-4" />
                  </div>
                  <div>
                    <CardTitle className="text-base">Payment History</CardTitle>
                    <CardDescription>Fee transactions and downloadable PDF receipts</CardDescription>
                  </div>
                </div>
              </CardHeader>
              <CardContent className="p-0">
                {paymentsQuery.data && paymentsQuery.data.items.length === 0 ? (
                  <div className="p-6">
                    <EmptyState
                      icon={CreditCard}
                      title="No payments recorded yet"
                      description="Your membership fee transactions will appear here."
                    />
                  </div>
                ) : (
                  <>
                    <Table>
                      <TableHeader>
                        <TableRow>
                          <TableHead>Date</TableHead>
                          <TableHead>Gym</TableHead>
                          <TableHead>Amount</TableHead>
                          <TableHead>Method</TableHead>
                          <TableHead>Status</TableHead>
                          <TableHead className="text-right">Receipt</TableHead>
                        </TableRow>
                      </TableHeader>
                      <TableBody>
                        {paymentsQuery.data?.items.map((payment) => (
                          <TableRow key={payment.id}>
                            <TableCell className="tabular-nums">
                              {formatDate(payment.payment_date)}
                            </TableCell>
                            <TableCell>{payment.gym_name || member.gym_name}</TableCell>
                            <TableCell className="font-semibold tabular-nums">
                              {formatCurrency(payment.amount, payment.gym_currency)}
                            </TableCell>
                            <TableCell className="capitalize">{payment.payment_method}</TableCell>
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
                            <TableCell className="text-right">
                              <a
                                href={`/api/proxy/v1/payments/${payment.id}/receipt`}
                                target="_blank"
                                rel="noopener noreferrer"
                                className={buttonVariants({ variant: "ghost", size: "sm" })}
                              >
                                <FileDown className="h-4 w-4" />
                                PDF
                              </a>
                            </TableCell>
                          </TableRow>
                        ))}
                      </TableBody>
                    </Table>
                    {paymentsQuery.data && paymentsQuery.data.total_pages > 1 && (
                      <Pagination
                        page={paymentsQuery.data.page}
                        totalPages={paymentsQuery.data.total_pages}
                        total={paymentsQuery.data.total}
                        onPageChange={setPaymentPage}
                      />
                    )}
                  </>
                )}
              </CardContent>
            </Card>

            {/* Recent Floor Visits */}
            <Card>
              <CardHeader className="flex flex-row items-center gap-2.5 border-b border-border/70">
                <div className="flex h-9 w-9 items-center justify-center rounded-full border border-border bg-muted text-foreground">
                  <CalendarCheck className="h-4 w-4" />
                </div>
                <div>
                  <CardTitle className="text-base">Recent Gym Visits</CardTitle>
                  <CardDescription>Your latest front-desk check-in activity</CardDescription>
                </div>
              </CardHeader>
              <CardContent className="p-0">
                {attendanceQuery.data && attendanceQuery.data.items.length === 0 ? (
                  <p className="p-6 text-sm text-muted-foreground">
                    No gym visits logged yet. Check in at your gym&apos;s front desk!
                  </p>
                ) : (
                  <Table>
                    <TableHeader>
                      <TableRow>
                        <TableHead>Date</TableHead>
                        <TableHead>Check In</TableHead>
                        <TableHead>Check Out</TableHead>
                        <TableHead>Notes</TableHead>
                      </TableRow>
                    </TableHeader>
                    <TableBody>
                      {attendanceQuery.data?.items.map((visit) => (
                        <TableRow key={visit.id}>
                          <TableCell className="tabular-nums flex items-center gap-1.5">
                            <Calendar className="h-3.5 w-3.5 text-muted-foreground" />
                            {formatDate(visit.attendance_date)}
                          </TableCell>
                          <TableCell className="tabular-nums">
                            {new Date(visit.check_in_at).toLocaleTimeString()}
                          </TableCell>
                          <TableCell className="tabular-nums">
                            {visit.check_out_at ? (
                              new Date(visit.check_out_at).toLocaleTimeString()
                            ) : (
                              <Badge variant="success" dot>
                                Active Visit
                              </Badge>
                            )}
                          </TableCell>
                          <TableCell className="text-muted-foreground">
                            {visit.notes || "—"}
                          </TableCell>
                        </TableRow>
                      ))}
                    </TableBody>
                  </Table>
                )}
              </CardContent>
            </Card>
          </div>
        </div>
        </div>
      )}

      <Dialog
        open={editOpen}
        onClose={() => setEditOpen(false)}
        title="Update Contact Information"
      >
        <form
          onSubmit={handleSubmit((vals) => updateProfileMutation.mutate(vals))}
          className="space-y-4"
        >
          <div className="space-y-1.5">
            <Label htmlFor="edit_phone">Phone Number</Label>
            <Input id="edit_phone" {...register("phone")} />
            {errors.phone && <p className="text-xs text-red-600">{errors.phone.message}</p>}
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="edit_address">Address</Label>
            <Textarea id="edit_address" rows={3} {...register("address")} />
            {errors.address && <p className="text-xs text-red-600">{errors.address.message}</p>}
          </div>
          <div className="flex justify-end gap-2">
            <Button type="button" variant="outline" onClick={() => setEditOpen(false)}>
              Cancel
            </Button>
            <Button type="submit" disabled={updateProfileMutation.isPending}>
              {updateProfileMutation.isPending ? "Saving..." : "Save Changes"}
            </Button>
          </div>
        </form>
      </Dialog>
    </AppShell>
  );
}
