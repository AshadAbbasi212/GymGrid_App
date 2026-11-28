"use client";

import { zodResolver } from "@hookform/resolvers/zod";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import {
  AlertCircle,
  ArrowUpRight,
  ClipboardCheck,
  Clock,
  CreditCard,
  DollarSign,
  KeyRound,
  MapPin,
  Pencil,
  Phone,
  Users,
} from "lucide-react";
import Link from "next/link";
import { useState } from "react";
import { useForm, useWatch } from "react-hook-form";
import { toast } from "sonner";
import { z } from "zod";
import { AppShell } from "@/components/app-shell";
import { CurrencyCombobox } from "@/components/currency-combobox";
import { useAuth } from "@/components/providers";
import { Avatar } from "@/components/ui/avatar";
import { Badge } from "@/components/ui/badge";
import { Button, buttonVariants } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Dialog } from "@/components/ui/dialog";
import { EmptyState } from "@/components/ui/empty-state";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Skeleton } from "@/components/ui/skeleton";
import { MetricStrip, StatCard } from "@/components/ui/stat-card";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import { Textarea } from "@/components/ui/textarea";
import { ApiError, apiRequest } from "@/lib/api-client";
import type {
  DashboardStatsRead,
  GymRead,
  MemberRead,
  PaginatedResponse,
  PaymentRead,
} from "@/lib/types";
import { formatCurrency, formatDate } from "@/lib/utils";

const gymEditSchema = z.object({
  name: z.string().min(2, "Gym name is required"),
  address: z.string().min(3, "Address is required"),
  contact_number: z.string().min(5, "Contact number is required"),
  currency: z.string().min(3).max(10),
});

type GymEditValues = z.infer<typeof gymEditSchema>;

export default function GymDashboardPage() {
  const { user } = useAuth();
  const queryClient = useQueryClient();
  const [editGymOpen, setEditGymOpen] = useState(false);

  const statsQuery = useQuery({
    queryKey: ["dashboard-stats", "gym"],
    queryFn: () => apiRequest<DashboardStatsRead>("/dashboard/stats"),
  });

  const gymsQuery = useQuery({
    queryKey: ["my-gym"],
    queryFn: () => apiRequest<PaginatedResponse<GymRead>>("/gyms"),
  });

  const expiringQuery = useQuery({
    queryKey: ["members-expiring-soon"],
    queryFn: () =>
      apiRequest<PaginatedResponse<MemberRead>>("/members", {
        params: { status: "expiring_soon", page: 1, page_size: 5 },
      }),
  });

  const recentPaymentsQuery = useQuery({
    queryKey: ["recent-payments"],
    queryFn: () =>
      apiRequest<PaginatedResponse<PaymentRead>>("/payments", {
        params: { page: 1, page_size: 5 },
      }),
  });

  const gym = gymsQuery.data?.items[0];
  const stats = statsQuery.data;

  const totalLockers = stats?.total_lockers ?? 0;
  const occupiedLockers = stats?.occupied_lockers ?? 0;
  const lockerOccupancyPct =
    totalLockers > 0 ? Math.round((occupiedLockers / totalLockers) * 100) : 0;

  const {
    register,
    handleSubmit,
    reset,
    control,
    setValue,
    formState: { errors },
  } = useForm<GymEditValues>({
    resolver: zodResolver(gymEditSchema),
    defaultValues: { name: "", address: "", contact_number: "", currency: "USD" },
  });
  const editCurrency = useWatch({ control, name: "currency" }) || "USD";

  const openEditGym = () => {
    if (!gym) return;
    reset({
      name: gym.name,
      address: gym.address,
      contact_number: gym.contact_number,
      currency: gym.currency || "USD",
    });
    setEditGymOpen(true);
  };

  const updateGymMutation = useMutation({
    mutationFn: (values: GymEditValues) =>
      apiRequest<GymRead>(`/gyms/${gym?.id}`, {
        method: "PATCH",
        body: JSON.stringify(values),
      }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["my-gym"] });
      setEditGymOpen(false);
      toast.success("Gym details updated.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to update gym");
    },
  });

  return (
    <AppShell
      title={gym ? gym.name : "Club Overview"}
      subtitle={user ? `Signed in as ${user.full_name}` : undefined}
      actions={
        <div className="flex flex-wrap items-center gap-2">
          {gym && (
            <Button variant="outline" size="sm" onClick={openEditGym}>
              <Pencil className="h-3.5 w-3.5" />
              Edit Info
            </Button>
          )}
          <Link href="/gym/attendance" className={buttonVariants({ size: "sm" })}>
            <ClipboardCheck className="h-4 w-4" />
            Check-In
          </Link>
        </div>
      }
    >
      {/* Slim Facility Meta Strip */}
      {gymsQuery.isLoading ? (
        <Skeleton className="h-11 w-full rounded-xl" />
      ) : gym ? (
        <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 border-b border-border pb-4 text-xs">
          <div className="flex flex-wrap items-center gap-x-5 gap-y-1.5 text-muted-foreground">
            <Badge variant={gym.is_active ? "success" : "secondary"} dot>
              {gym.is_active ? "Operational" : "Paused"}
            </Badge>
            <span className="inline-flex items-center gap-1.5">
              <MapPin className="h-3.5 w-3.5" />
              {gym.address}
            </span>
            <span className="inline-flex items-center gap-1.5 font-mono">
              <Phone className="h-3.5 w-3.5" />
              {gym.contact_number}
            </span>
          </div>
          <div className="flex items-center gap-4 text-xs font-medium">
            <Link href="/gym/members" className="text-muted-foreground hover:text-foreground transition-colors">
              Members &rarr;
            </Link>
            <Link href="/gym/payments" className="text-muted-foreground hover:text-foreground transition-colors">
              Payments &rarr;
            </Link>
            <Link href="/gym/reports" className="text-muted-foreground hover:text-foreground transition-colors">
              Reports &rarr;
            </Link>
          </div>
        </div>
      ) : (
        <Card className="border-amber-500/30 bg-amber-50/70 dark:bg-amber-950/25">
          <CardContent className="flex items-start gap-3 py-4 text-sm text-amber-900 dark:text-amber-200">
            <AlertCircle className="h-5 w-5 text-amber-600 dark:text-amber-400 shrink-0 mt-0.5" />
            <div>
              <p className="font-semibold">No gym facility assigned to this account</p>
              <p className="text-xs opacity-90 mt-0.5">
                Ask a Super Admin to assign an active gym under Gym Admin Accounts before managing
                members, plans, or lockers.
              </p>
            </div>
          </CardContent>
        </Card>
      )}

      {/* Pending Self-Registration Banner */}
      {(stats?.pending_activation_count ?? 0) > 0 && (
        <Card className="border-amber-500/30 bg-amber-500/10">
          <CardContent className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 py-3.5 text-sm">
            <div className="flex items-center gap-2.5">
              <Clock className="h-4 w-4 text-amber-600 dark:text-amber-400 shrink-0" />
              <span>
                <strong>{stats?.pending_activation_count}</strong>{" "}
                {stats?.pending_activation_count === 1 ? "member is" : "members are"} awaiting fee
                confirmation and activation.
              </span>
            </div>
            <Link
              href="/gym/members?status=pending_activation"
              className={buttonVariants({ variant: "outline", size: "sm" })}
            >
              Review Queue <ArrowUpRight className="h-3.5 w-3.5" />
            </Link>
          </CardContent>
        </Card>
      )}

      {/* Unified Editorial 4-KPI Strip */}
      <MetricStrip>
        <StatCard
          label="Active Members"
          value={stats?.active_members ?? "—"}
          subtext={`${stats?.total_members ?? 0} total enrolled`}
          icon={<Users className="h-4 w-4" />}
          accent="emerald"
        />
        <StatCard
          label="Revenue This Month"
          value={stats ? formatCurrency(stats.revenue_this_month, stats.currency) : "—"}
          subtext={`${stats?.total_plans ?? 0} active plans`}
          icon={<DollarSign className="h-4 w-4" />}
          accent="indigo"
        />
        <StatCard
          label="Expiring Within 7d"
          value={stats?.expiring_soon ?? "—"}
          subtext={`${stats?.expired_members ?? 0} currently expired`}
          icon={<Clock className="h-4 w-4" />}
          accent="amber"
        />
        <StatCard
          label="Unpaid / Overdue"
          value={stats?.unpaid_or_overdue_count ?? "—"}
          subtext={`${
            stats ? formatCurrency(stats.pending_payments_amount, stats.currency) : "$0.00"
          } across ${stats?.pending_payments_count ?? 0} pending`}
          icon={<AlertCircle className="h-4 w-4" />}
          accent="rose"
        />
      </MetricStrip>

      {/* Slim Locker Capacity Strip */}
      <Card>
        <CardContent className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 py-4">
          <div className="flex items-center gap-3 min-w-0">
            <KeyRound className="h-4 w-4 text-muted-foreground shrink-0" />
            <div>
              <p className="text-sm font-semibold">Locker Inventory</p>
              <p className="text-xs text-muted-foreground tabular-nums">
                {occupiedLockers} occupied · {stats?.available_lockers ?? 0} available ({totalLockers}{" "}
                total)
              </p>
            </div>
          </div>

          <div className="flex items-center gap-4 flex-1 max-w-md">
            <div className="h-2 flex-1 rounded-full bg-muted overflow-hidden">
              <div
                className="h-full rounded-full bg-foreground dark:bg-pulse transition-all duration-500"
                style={{ width: `${lockerOccupancyPct}%` }}
              />
            </div>
            <span className="font-mono text-xs font-semibold tabular-nums w-10 text-right">
              {lockerOccupancyPct}%
            </span>
            <Link
              href="/gym/lockers"
              className={buttonVariants({ variant: "outline", size: "sm" })}
            >
              Manage <ArrowUpRight className="h-3.5 w-3.5" />
            </Link>
          </div>
        </CardContent>
      </Card>

      {/* Expiring Soon & Recent Payments */}
      <div className="grid grid-cols-1 gap-6 lg:grid-cols-2">
        <Card>
          <CardHeader className="flex flex-row items-center justify-between border-b border-border py-4">
            <div>
              <CardTitle className="text-base">Expiring Within 7 Days</CardTitle>
              <CardDescription className="text-xs">
                Upcoming membership renewals
              </CardDescription>
            </div>
            <Link
              href="/gym/members?status=expiring_soon"
              className={buttonVariants({ variant: "ghost", size: "sm" })}
            >
              View All
            </Link>
          </CardHeader>
          <CardContent className="p-0">
            {expiringQuery.isLoading ? (
              <div className="p-4 space-y-2.5">
                {[...Array(3)].map((_, i) => (
                  <Skeleton key={i} className="h-12 w-full rounded-xl" />
                ))}
              </div>
            ) : (expiringQuery.data?.items.length ?? 0) === 0 ? (
              <EmptyState
                className="py-10 border-0 rounded-none bg-transparent"
                icon={<Clock className="h-5 w-5" />}
                title="No upcoming expirations"
                description="All active members have more than 7 days remaining on their plans."
              />
            ) : (
              <Table>
                <TableHeader>
                  <TableRow>
                    <TableHead>Member</TableHead>
                    <TableHead>Plan</TableHead>
                    <TableHead className="text-right">Expires</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {expiringQuery.data?.items.map((m) => (
                    <TableRow key={m.id}>
                      <TableCell>
                        <Link
                          href={`/gym/members/${m.id}`}
                          className="flex items-center gap-2.5 group"
                        >
                          <Avatar name={m.full_name} size="sm" />
                          <span className="font-medium text-foreground group-hover:underline">
                            {m.full_name}
                          </span>
                        </Link>
                      </TableCell>
                      <TableCell className="text-xs text-muted-foreground">
                        {m.membership_plan_name || "—"}
                      </TableCell>
                      <TableCell className="text-right">
                        <Badge variant="warning" dot>
                          {formatDate(m.end_date)} ({m.days_remaining}d)
                        </Badge>
                      </TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
            )}
          </CardContent>
        </Card>

        <Card>
          <CardHeader className="flex flex-row items-center justify-between border-b border-border py-4">
            <div>
              <CardTitle className="text-base">Recent Payments</CardTitle>
              <CardDescription className="text-xs">
                Latest recorded membership fees
              </CardDescription>
            </div>
            <Link
              href="/gym/payments"
              className={buttonVariants({ variant: "ghost", size: "sm" })}
            >
              Ledger
            </Link>
          </CardHeader>
          <CardContent className="p-0">
            {recentPaymentsQuery.isLoading ? (
              <div className="p-4 space-y-2.5">
                {[...Array(3)].map((_, i) => (
                  <Skeleton key={i} className="h-12 w-full rounded-xl" />
                ))}
              </div>
            ) : (recentPaymentsQuery.data?.items.length ?? 0) === 0 ? (
              <EmptyState
                className="py-10 border-0 rounded-none bg-transparent"
                icon={<CreditCard className="h-5 w-5" />}
                title="No payments recorded yet"
                description="Membership fees and manual ledger entries will appear here."
              />
            ) : (
              <Table>
                <TableHeader>
                  <TableRow>
                    <TableHead>Member</TableHead>
                    <TableHead>Amount</TableHead>
                    <TableHead>Method</TableHead>
                    <TableHead className="text-right">Status</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {recentPaymentsQuery.data?.items.map((p) => (
                    <TableRow key={p.id}>
                      <TableCell>
                        <div className="flex items-center gap-2.5">
                          <Avatar name={p.member_name || `Member ${p.member_id}`} size="sm" />
                          <span className="font-medium">
                            {p.member_name || `Member #${p.member_id}`}
                          </span>
                        </div>
                      </TableCell>
                      <TableCell className="font-semibold tabular-nums">
                        {formatCurrency(p.amount, p.gym_currency)}
                      </TableCell>
                      <TableCell className="capitalize text-xs text-muted-foreground">
                        {p.payment_method}
                      </TableCell>
                      <TableCell className="text-right">
                        <Badge
                          dot
                          variant={
                            p.status === "paid"
                              ? "success"
                              : p.status === "pending"
                                ? "warning"
                                : "destructive"
                          }
                        >
                          {p.status}
                        </Badge>
                      </TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
            )}
          </CardContent>
        </Card>
      </div>

      {/* Edit Facility Info Dialog */}
      <Dialog
        open={editGymOpen}
        onClose={() => setEditGymOpen(false)}
        title="Edit Gym Information"
        description="Keep location contact information accurate for members."
      >
        <form onSubmit={handleSubmit((v) => updateGymMutation.mutate(v))} className="space-y-4">
          <div className="space-y-2">
            <Label htmlFor="edit-gym-name">Gym Name</Label>
            <Input id="edit-gym-name" {...register("name")} />
            {errors.name && <p className="text-xs text-rose-500">{errors.name.message}</p>}
          </div>
          <div className="space-y-2">
            <Label htmlFor="edit-gym-address">Address</Label>
            <Textarea id="edit-gym-address" rows={2} {...register("address")} />
            {errors.address && <p className="text-xs text-rose-500">{errors.address.message}</p>}
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-2">
              <Label htmlFor="edit-gym-contact">Contact Number</Label>
              <Input id="edit-gym-contact" {...register("contact_number")} />
              {errors.contact_number && (
                <p className="text-xs text-rose-500">{errors.contact_number.message}</p>
              )}
            </div>
            <div className="space-y-2">
              <Label htmlFor="edit-gym-currency">Currency</Label>
              <CurrencyCombobox
                id="edit-gym-currency"
                value={editCurrency}
                onChange={(code) => setValue("currency", code, { shouldDirty: true })}
              />
            </div>
          </div>
          <div className="flex justify-end gap-2 pt-3 border-t border-border">
            <Button type="button" variant="outline" onClick={() => setEditGymOpen(false)}>
              Cancel
            </Button>
            <Button type="submit" disabled={updateGymMutation.isPending}>
              {updateGymMutation.isPending ? "Saving..." : "Save Changes"}
            </Button>
          </div>
        </form>
      </Dialog>
    </AppShell>
  );
}
