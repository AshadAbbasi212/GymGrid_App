"use client";

import { zodResolver } from "@hookform/resolvers/zod";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import {
  AlertTriangle,
  Banknote,
  CreditCard,
  FileDown,
  Landmark,
  Plus,
  Search,
} from "lucide-react";
import Link from "next/link";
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
import { Pagination } from "@/components/ui/pagination";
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
  MemberRead,
  OverdueFeeRead,
  PaginatedResponse,
  PaymentMethod,
  PaymentRead,
  PaymentStatus,
} from "@/lib/types";
import { useDebouncedValue } from "@/lib/use-debounce";
import { cn, formatCurrency, formatDate } from "@/lib/utils";

const recordPaymentSchema = z.object({
  member_id: z.string().min(1, "Select a member"),
  amount: z.coerce.number().min(0, "Amount must be >= 0"),
  payment_date: z.string(),
  payment_method: z.enum(["cash", "bank", "card"]),
  status: z.enum(["paid", "pending", "failed"]),
  notes: z.string().max(255),
});

type RecordPaymentValues = z.infer<typeof recordPaymentSchema>;

function MethodIcon({ method }: { method: PaymentMethod }) {
  if (method === "card") return <CreditCard className="h-3.5 w-3.5 text-muted-foreground" />;
  if (method === "bank") return <Landmark className="h-3.5 w-3.5 text-muted-foreground" />;
  return <Banknote className="h-3.5 w-3.5 text-muted-foreground" />;
}

export default function GymPaymentsPage() {
  const queryClient = useQueryClient();
  const [tab, setTab] = useState<"all" | "overdue">("all");
  const [search, setSearch] = useState("");
  const debouncedSearch = useDebouncedValue(search, 250);
  const [statusFilter, setStatusFilter] = useState("");
  const [methodFilter, setMethodFilter] = useState("");
  const [page, setPage] = useState(1);
  const [overduePage, setOverduePage] = useState(1);
  const [dialogOpen, setDialogOpen] = useState(false);

  const membersQuery = useQuery({
    queryKey: ["gym-members-dropdown"],
    queryFn: () =>
      apiRequest<PaginatedResponse<MemberRead>>("/members", {
        params: { page: 1, page_size: 100 },
      }),
  });

  const paymentsQuery = useQuery({
    queryKey: ["gym-payments", debouncedSearch, statusFilter, methodFilter, page],
    queryFn: () =>
      apiRequest<PaginatedResponse<PaymentRead>>("/payments", {
        params: {
          search: debouncedSearch,
          status: statusFilter || undefined,
          payment_method: methodFilter || undefined,
          page,
          page_size: 10,
        },
      }),
    enabled: tab === "all",
  });

  const overdueSearch = tab === "overdue" ? debouncedSearch : "";
  const overdueQuery = useQuery({
    queryKey: ["gym-overdue-fees", overdueSearch, overduePage],
    queryFn: () =>
      apiRequest<PaginatedResponse<OverdueFeeRead>>("/payments/overdue", {
        params: { search: overdueSearch, page: overduePage, page_size: 10 },
      }),
  });

  const {
    register,
    handleSubmit,
    reset,
    formState: { errors },
  } = useForm({
    resolver: zodResolver(recordPaymentSchema),
    defaultValues: {
      member_id: "",
      amount: 0,
      payment_date: new Date().toISOString().slice(0, 10),
      payment_method: "cash" as const,
      status: "paid" as const,
      notes: "",
    },
  });

  const openRecordForMember = (memberId = "", amount = 0) => {
    reset({
      member_id: memberId,
      amount,
      payment_date: new Date().toISOString().slice(0, 10),
      payment_method: "cash",
      status: "paid",
      notes: "",
    });
    setDialogOpen(true);
  };

  const createMutation = useMutation({
    mutationFn: (values: RecordPaymentValues) =>
      apiRequest<PaymentRead>("/payments", {
        method: "POST",
        body: JSON.stringify({
          member_id: Number(values.member_id),
          amount: values.amount,
          payment_date: values.payment_date || null,
          payment_method: values.payment_method as PaymentMethod,
          status: values.status as PaymentStatus,
          notes: values.notes || null,
        }),
      }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["gym-payments"] });
      void queryClient.invalidateQueries({ queryKey: ["gym-overdue-fees"] });
      void queryClient.invalidateQueries({ queryKey: ["dashboard-stats"] });
      setDialogOpen(false);
      reset();
      toast.success("Payment recorded.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to record payment");
    },
  });

  const updateStatusMutation = useMutation({
    mutationFn: ({ id, status }: { id: number; status: PaymentStatus }) =>
      apiRequest<PaymentRead>(`/payments/${id}`, {
        method: "PATCH",
        body: JSON.stringify({ status }),
      }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["gym-payments"] });
      void queryClient.invalidateQueries({ queryKey: ["gym-overdue-fees"] });
      void queryClient.invalidateQueries({ queryKey: ["dashboard-stats"] });
      toast.success("Payment status updated.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to update payment");
    },
  });

  const members = membersQuery.data?.items ?? [];
  const overdueCount = overdueQuery.data?.total ?? 0;
  const payments = paymentsQuery.data?.items ?? [];
  const overdueItems = overdueQuery.data?.items ?? [];

  return (
    <AppShell
      title="Payments & Overdue Fees"
      subtitle="Collect fees, inspect overdue balances, and generate branded PDF receipts"
      actions={
        <Button size="sm" onClick={() => openRecordForMember()}>
          <Plus className="h-4 w-4" />
          Record Payment
        </Button>
      }
    >
      {/* View Switcher */}
      <div className="inline-flex rounded-xl bg-muted/80 p-1 border border-border/60 w-fit">
        <button
          type="button"
          onClick={() => setTab("all")}
          className={cn(
            "inline-flex items-center gap-2 px-4 py-2 text-xs font-semibold rounded-lg transition-all",
            tab === "all"
              ? "bg-card text-foreground shadow-sm"
              : "text-muted-foreground hover:text-foreground"
          )}
        >
          <CreditCard className="h-3.5 w-3.5" />
          Payment Ledger
        </button>
        <button
          type="button"
          onClick={() => setTab("overdue")}
          className={cn(
            "inline-flex items-center gap-2 px-4 py-2 text-xs font-semibold rounded-lg transition-all",
            tab === "overdue"
              ? "bg-card text-foreground shadow-sm"
              : "text-muted-foreground hover:text-foreground"
          )}
        >
          <AlertTriangle
            className={cn(
              "h-3.5 w-3.5",
              overdueCount > 0 ? "text-rose-500" : "text-muted-foreground"
            )}
          />
          Overdue Fees
          <span
            className={cn(
              "rounded-full px-1.5 py-0.5 text-[10px] font-bold tabular-nums",
              overdueCount > 0
                ? "bg-rose-500/15 text-rose-600 dark:text-rose-400"
                : "bg-muted text-muted-foreground"
            )}
          >
            {overdueCount}
          </span>
        </button>
      </div>

      {tab === "all" ? (
        <Card>
          <CardHeader className="flex flex-col gap-4 lg:flex-row lg:items-center lg:justify-between border-b border-border/60">
            <div>
              <CardTitle>Transaction Ledger</CardTitle>
              <CardDescription>
                Updating a pending fee to Paid automatically activates the member plan
              </CardDescription>
            </div>
            <div className="flex flex-col sm:flex-row gap-2.5">
              <Select
                id="payments-status-filter"
                name="status_filter"
                aria-label="Filter by payment status"
                value={statusFilter}
                onChange={(e) => {
                  setStatusFilter(e.target.value);
                  setPage(1);
                }}
                className="sm:w-36"
              >
                <option value="">All Statuses</option>
                <option value="paid">Paid</option>
                <option value="pending">Pending</option>
                <option value="failed">Failed</option>
              </Select>
              <Select
                id="payments-method-filter"
                name="method_filter"
                aria-label="Filter by payment method"
                value={methodFilter}
                onChange={(e) => {
                  setMethodFilter(e.target.value);
                  setPage(1);
                }}
                className="sm:w-36"
              >
                <option value="">All Methods</option>
                <option value="cash">Cash</option>
                <option value="bank">Bank Transfer</option>
                <option value="card">Card</option>
              </Select>
              <div className="relative sm:w-60">
                <Search className="absolute left-3 top-3 h-4 w-4 text-muted-foreground" />
                <Input
                  id="payments-search"
                  name="search"
                  aria-label="Search payment ledger"
                  placeholder="Search member or notes..."
                  className="pl-9"
                  value={search}
                  onChange={(e) => {
                    setSearch(e.target.value);
                    setPage(1);
                  }}
                />
              </div>
            </div>
          </CardHeader>
          <CardContent className="p-0">
            {paymentsQuery.isLoading ? (
              <div className="p-6 space-y-3">
                {[...Array(5)].map((_, i) => (
                  <Skeleton key={i} className="h-14 w-full rounded-xl" />
                ))}
              </div>
            ) : payments.length === 0 ? (
              <EmptyState
                icon={<CreditCard className="h-6 w-6" />}
                title="No payments found"
                description={
                  debouncedSearch || statusFilter || methodFilter
                    ? "Try clearing your search or status filters."
                    : "Record a membership payment to populate the transaction ledger."
                }
                action={
                  !debouncedSearch && !statusFilter && !methodFilter ? (
                    <Button size="sm" onClick={() => openRecordForMember()}>
                      <Plus className="h-4 w-4" />
                      Record First Payment
                    </Button>
                  ) : undefined
                }
              />
            ) : (
              <Table>
                <TableHeader>
                  <TableRow>
                    <TableHead>Date / Due</TableHead>
                    <TableHead>Member</TableHead>
                    <TableHead>Amount</TableHead>
                    <TableHead>Method</TableHead>
                    <TableHead>Status</TableHead>
                    <TableHead>Set Status</TableHead>
                    <TableHead className="text-right">Receipt</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {payments.map((payment) => (
                    <TableRow key={payment.id}>
                      <TableCell className="text-sm whitespace-nowrap">
                        <p className="font-medium">{formatDate(payment.payment_date)}</p>
                        {payment.due_date && (
                          <p className="text-xs text-muted-foreground">
                            Due: {formatDate(payment.due_date)}
                          </p>
                        )}
                      </TableCell>
                      <TableCell>
                        <Link
                          href={`/gym/members/${payment.member_id}`}
                          className="flex items-center gap-2.5 group"
                        >
                          <Avatar
                            name={payment.member_name || `Member ${payment.member_id}`}
                            size="sm"
                          />
                          <div className="min-w-0">
                            <p className="font-semibold text-foreground group-hover:underline">
                              {payment.member_name}
                            </p>
                            <p className="text-xs text-muted-foreground truncate">
                              {payment.member_email}
                            </p>
                          </div>
                        </Link>
                      </TableCell>
                      <TableCell className="font-semibold tabular-nums">
                        {formatCurrency(payment.amount)}
                      </TableCell>
                      <TableCell>
                        <span className="inline-flex items-center gap-1.5 capitalize text-sm">
                          <MethodIcon method={payment.payment_method} />
                          {payment.payment_method}
                        </span>
                      </TableCell>
                      <TableCell>
                        <div className="flex flex-wrap items-center gap-1.5">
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
                          {payment.is_overdue && <Badge variant="destructive">Overdue</Badge>}
                        </div>
                      </TableCell>
                      <TableCell>
                        <Select
                          id={`payment-status-${payment.id}`}
                          name={`payment_status_${payment.id}`}
                          aria-label={`Change status for payment ${payment.id}`}
                          value={payment.status}
                          className="w-28 h-8 text-xs"
                          onChange={(e) =>
                            updateStatusMutation.mutate({
                              id: payment.id,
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

            {paymentsQuery.data && payments.length > 0 && (
              <Pagination
                page={paymentsQuery.data.page}
                totalPages={paymentsQuery.data.total_pages}
                total={paymentsQuery.data.total}
                onPageChange={setPage}
              />
            )}
          </CardContent>
        </Card>
      ) : (
        <Card>
          <CardHeader className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 border-b border-border/60">
            <div>
              <CardTitle>Overdue Member Accounts</CardTitle>
              <CardDescription>
                Accounts past plan due date or holding unresolved unpaid balances
              </CardDescription>
            </div>
            <div className="relative sm:w-64">
              <Search className="absolute left-3 top-3 h-4 w-4 text-muted-foreground" />
              <Input
                id="payments-overdue-search"
                name="overdue_search"
                aria-label="Search overdue members"
                placeholder="Search overdue member..."
                className="pl-9"
                value={search}
                onChange={(e) => {
                  setSearch(e.target.value);
                  setOverduePage(1);
                }}
              />
            </div>
          </CardHeader>
          <CardContent className="p-0">
            {overdueQuery.isLoading ? (
              <div className="p-6 space-y-3">
                {[...Array(3)].map((_, i) => (
                  <Skeleton key={i} className="h-14 w-full rounded-xl" />
                ))}
              </div>
            ) : overdueItems.length === 0 ? (
              <EmptyState
                icon={<AlertTriangle className="h-6 w-6" />}
                title="Zero overdue accounts"
                description="Every member is up to date on their scheduled membership fees."
              />
            ) : (
              <Table>
                <TableHeader>
                  <TableRow>
                    <TableHead>Member</TableHead>
                    <TableHead>Plan</TableHead>
                    <TableHead>Due Date</TableHead>
                    <TableHead>Overdue Age</TableHead>
                    <TableHead>Amount Due</TableHead>
                    <TableHead className="text-right">Action</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {overdueItems.map((item) => (
                    <TableRow key={item.member_id}>
                      <TableCell>
                        <Link
                          href={`/gym/members/${item.member_id}`}
                          className="flex items-center gap-2.5 group"
                        >
                          <Avatar name={item.member_name} size="sm" />
                          <div>
                            <p className="font-semibold text-foreground group-hover:underline">
                              {item.member_name}
                            </p>
                            <p className="text-xs text-muted-foreground">
                              {item.member_email} {item.phone ? `• ${item.phone}` : ""}
                            </p>
                          </div>
                        </Link>
                      </TableCell>
                      <TableCell>{item.plan_name || "—"}</TableCell>
                      <TableCell className="text-sm">{formatDate(item.due_date)}</TableCell>
                      <TableCell>
                        <Badge variant="destructive" dot>
                          {item.days_overdue} days overdue
                        </Badge>
                      </TableCell>
                      <TableCell className="font-semibold tabular-nums text-rose-600 dark:text-rose-400">
                        {formatCurrency(item.amount_due)}
                      </TableCell>
                      <TableCell className="text-right">
                        <Button
                          size="sm"
                          onClick={() =>
                            openRecordForMember(String(item.member_id), Number(item.amount_due))
                          }
                        >
                          Collect Fee
                        </Button>
                      </TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
            )}

            {overdueQuery.data && overdueItems.length > 0 && (
              <Pagination
                page={overdueQuery.data.page}
                totalPages={overdueQuery.data.total_pages}
                total={overdueQuery.data.total}
                onPageChange={setOverduePage}
              />
            )}
          </CardContent>
        </Card>
      )}

      <Dialog
        open={dialogOpen}
        onClose={() => setDialogOpen(false)}
        title="Record Fee Payment"
        description="Log cash, bank transfer, or card collection and optionally issue a receipt."
      >
        <form onSubmit={handleSubmit((vals) => createMutation.mutate(vals))} className="space-y-4">
          <div className="space-y-1.5">
            <Label htmlFor="pay-member">Member</Label>
            <Select id="pay-member" {...register("member_id")}>
              <option value="">Select member</option>
              {members.map((m) => (
                <option key={m.id} value={m.id}>
                  {m.full_name} ({m.membership_plan_name || "No plan"})
                </option>
              ))}
            </Select>
            {errors.member_id && (
              <p className="text-xs text-rose-500">{errors.member_id.message}</p>
            )}
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="pay-amount">Amount ($)</Label>
              <Input id="pay-amount" type="number" step="0.01" {...register("amount")} />
              {errors.amount && <p className="text-xs text-rose-500">{errors.amount.message}</p>}
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="pay-date">Payment Date</Label>
              <Input id="pay-date" type="date" {...register("payment_date")} />
            </div>
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="pay-method">Method</Label>
              <Select id="pay-method" {...register("payment_method")}>
                <option value="cash">Cash</option>
                <option value="bank">Bank Transfer</option>
                <option value="card">Card</option>
              </Select>
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="pay-status">Status</Label>
              <Select id="pay-status" {...register("status")}>
                <option value="paid">Paid</option>
                <option value="pending">Pending</option>
                <option value="failed">Failed</option>
              </Select>
            </div>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="pay-notes">Notes (optional)</Label>
            <Input
              id="pay-notes"
              placeholder="Renewal fee, cash receipt..."
              {...register("notes")}
            />
          </div>
          <div className="flex justify-end gap-2 pt-3 border-t border-border/60">
            <Button type="button" variant="outline" onClick={() => setDialogOpen(false)}>
              Cancel
            </Button>
            <Button type="submit" disabled={createMutation.isPending}>
              {createMutation.isPending ? "Saving..." : "Record Payment"}
            </Button>
          </div>
        </form>
      </Dialog>
    </AppShell>
  );
}
