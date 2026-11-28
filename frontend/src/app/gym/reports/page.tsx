"use client";

import { zodResolver } from "@hookform/resolvers/zod";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import {
  BarChart3,
  Clock,
  DollarSign,
  FileDown,
  Pencil,
  Plus,
  Receipt,
  Search,
  Trash2,
  TrendingDown,
  TrendingUp,
} from "lucide-react";
import { useState } from "react";
import { useForm } from "react-hook-form";
import { toast } from "sonner";
import { z } from "zod";
import { AppShell } from "@/components/app-shell";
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
import { MetricStrip, StatCard } from "@/components/ui/stat-card";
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
  ExpenseCategory,
  GymExpenseRead,
  MonthlyReportRead,
  PaginatedResponse,
} from "@/lib/types";
import { useDebouncedValue } from "@/lib/use-debounce";
import { formatCurrency, formatDate } from "@/lib/utils";

type MonthlyReportRow = MonthlyReportRead["months"][number];

const EXPENSE_CATEGORIES: { value: ExpenseCategory; label: string }[] = [
  { value: "rent", label: "Rent / Lease" },
  { value: "utilities", label: "Utilities & Power" },
  { value: "salaries", label: "Staff Salaries" },
  { value: "equipment", label: "Equipment" },
  { value: "supplies", label: "Club & Bar Supplies" },
  { value: "maintenance", label: "Maintenance & Repairs" },
  { value: "marketing", label: "Marketing" },
  { value: "other", label: "Other" },
];

const expenseSchema = z.object({
  title: z.string().min(2, "Title is required").max(150),
  category: z.enum([
    "rent",
    "utilities",
    "equipment",
    "salaries",
    "supplies",
    "maintenance",
    "marketing",
    "other",
  ]),
  amount: z.number().min(0, "Amount must be >= 0"),
  expense_date: z.string().min(1, "Expense date is required"),
  notes: z.string().max(255),
});

type ExpenseFormValues = z.infer<typeof expenseSchema>;

function formatCompactTick(val: number, currency: string): string {
  try {
    return new Intl.NumberFormat("en-US", {
      style: "currency",
      currency: currency || "USD",
      maximumFractionDigits: 0,
    }).format(val);
  } catch {
    return `${currency || "USD"} ${Math.round(val)}`;
  }
}

function RevenueExpenseChart({
  rows,
  currency = "USD",
}: {
  rows: MonthlyReportRow[];
  currency?: string;
}) {
  const [hoveredMonth, setHoveredMonth] = useState<string | null>(null);

  if (rows.length === 0) {
    return null;
  }

  const parsed = rows.map((row) => ({
    month: row.month,
    paid: Number.parseFloat(String(row.revenue_paid)) || 0,
    expenses: Number.parseFloat(String(row.expenses_total)) || 0,
    pending: Number.parseFloat(String(row.pending_amount)) || 0,
  }));

  const maxValue = Math.max(10, ...parsed.flatMap((d) => [d.paid, d.expenses, d.pending]));
  const width = 760;
  const height = 244;
  const padLeft = 72;
  const padRight = 20;
  const padTop = 20;
  const padBottom = 36;
  const chartW = width - padLeft - padRight;
  const chartH = height - padTop - padBottom;
  const groupW = chartW / parsed.length;
  const barW = Math.min(20, Math.max(8, groupW * 0.22));

  const ticks = [0, 0.25, 0.5, 0.75, 1];

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-3 text-xs">
        <div className="flex flex-wrap items-center gap-4">
          <span className="inline-flex items-center gap-1.5 font-medium">
            <span className="h-2.5 w-2.5 rounded-sm bg-foreground dark:bg-pulse" />
            Total Revenue (Memberships + Store)
          </span>
          <span className="inline-flex items-center gap-1.5 font-medium text-muted-foreground">
            <span className="h-2.5 w-2.5 rounded-sm bg-rose-500" />
            Gym Expenses
          </span>
          <span className="inline-flex items-center gap-1.5 font-medium text-muted-foreground">
            <span className="h-2.5 w-2.5 rounded-sm bg-amber-500" />
            Pending Dues
          </span>
        </div>
        {hoveredMonth && (
          <span className="font-mono text-xs text-muted-foreground">
            Inspecting {hoveredMonth}
          </span>
        )}
      </div>

      <div className="w-full overflow-x-auto">
        <svg
          viewBox={`0 0 ${width} ${height}`}
          className="w-full min-w-[520px] h-56 select-none"
          role="img"
          aria-label="Monthly Revenue vs Gym Expenses vs Pending Dues Bar Chart"
        >
          {ticks.map((t) => {
            const y = padTop + chartH - chartH * t;
            const labelVal = Math.round(maxValue * t);
            return (
              <g key={t}>
                <line
                  x1={padLeft}
                  y1={y}
                  x2={width - padRight}
                  y2={y}
                  className="stroke-border"
                  strokeDasharray={t === 0 ? undefined : "4 4"}
                  strokeWidth={1}
                />
                <text
                  x={padLeft - 8}
                  y={y + 4}
                  textAnchor="end"
                  className="fill-muted-foreground text-[10px] font-mono"
                >
                  {formatCompactTick(labelVal, currency)}
                </text>
              </g>
            );
          })}

          {parsed.map((d, idx) => {
            const cx = padLeft + groupW * idx + groupW / 2;
            const paidH = d.paid > 0 ? Math.max(4, (d.paid / maxValue) * chartH) : 0;
            const expH = d.expenses > 0 ? Math.max(4, (d.expenses / maxValue) * chartH) : 0;
            const pendingH = d.pending > 0 ? Math.max(4, (d.pending / maxValue) * chartH) : 0;

            const isHovered = hoveredMonth === d.month;
            const startX = cx - (barW * 3 + 6) / 2;

            return (
              <g
                key={d.month}
                onMouseEnter={() => setHoveredMonth(d.month)}
                onMouseLeave={() => setHoveredMonth(null)}
                className="cursor-pointer"
              >
                {isHovered && (
                  <rect
                    x={cx - groupW / 2 + 4}
                    y={padTop}
                    width={Math.max(10, groupW - 8)}
                    height={chartH}
                    rx={8}
                    className="fill-muted/60"
                  />
                )}
                <rect
                  x={startX}
                  y={padTop + chartH - paidH}
                  width={barW}
                  height={paidH}
                  rx={4}
                  className="fill-foreground dark:fill-[#d9f99d]"
                  opacity={isHovered || !hoveredMonth ? 1 : 0.65}
                >
                  <title>{`${d.month} Revenue: ${formatCurrency(d.paid, currency)}`}</title>
                </rect>
                <rect
                  x={startX + barW + 3}
                  y={padTop + chartH - expH}
                  width={barW}
                  height={expH}
                  rx={4}
                  className="fill-rose-500"
                  opacity={isHovered || !hoveredMonth ? 0.95 : 0.6}
                >
                  <title>{`${d.month} Expenses: ${formatCurrency(d.expenses, currency)}`}</title>
                </rect>
                <rect
                  x={startX + (barW + 3) * 2}
                  y={padTop + chartH - pendingH}
                  width={barW}
                  height={pendingH}
                  rx={4}
                  className="fill-amber-500"
                  opacity={isHovered || !hoveredMonth ? 0.95 : 0.6}
                >
                  <title>{`${d.month} Pending: ${formatCurrency(d.pending, currency)}`}</title>
                </rect>
                <text
                  x={cx}
                  y={height - 12}
                  textAnchor="middle"
                  className="fill-muted-foreground text-[11px] font-mono"
                >
                  {d.month}
                </text>
              </g>
            );
          })}
        </svg>
      </div>
    </div>
  );
}

export default function GymReportsPage() {
  const queryClient = useQueryClient();
  const [months, setMonths] = useState("6");
  const [expSearch, setExpSearch] = useState("");
  const debouncedExpSearch = useDebouncedValue(expSearch, 250);
  const [expCategory, setExpCategory] = useState("");
  const [expPage, setExpPage] = useState(1);
  const [expenseDialogOpen, setExpenseDialogOpen] = useState(false);
  const [editingExpense, setEditingExpense] = useState<GymExpenseRead | null>(null);

  const reportQuery = useQuery({
    queryKey: ["gym-monthly-report", months],
    queryFn: () =>
      apiRequest<MonthlyReportRead>("/reports/monthly", {
        params: { months: Number(months) },
      }),
  });

  const expensesQuery = useQuery({
    queryKey: ["gym-expenses", debouncedExpSearch, expCategory, expPage],
    queryFn: () =>
      apiRequest<PaginatedResponse<GymExpenseRead>>("/reports/expenses", {
        params: {
          search: debouncedExpSearch || undefined,
          category: expCategory || undefined,
          page: expPage,
          page_size: 10,
        },
      }),
  });

  const {
    register,
    handleSubmit,
    reset,
    formState: { errors },
  } = useForm<ExpenseFormValues>({
    resolver: zodResolver(expenseSchema),
    defaultValues: {
      title: "",
      category: "other",
      amount: 0,
      expense_date: new Date().toISOString().slice(0, 10),
      notes: "",
    },
  });

  const openCreateExpense = () => {
    setEditingExpense(null);
    reset({
      title: "",
      category: "other",
      amount: 0,
      expense_date: new Date().toISOString().slice(0, 10),
      notes: "",
    });
    setExpenseDialogOpen(true);
  };

  const openEditExpense = (exp: GymExpenseRead) => {
    setEditingExpense(exp);
    reset({
      title: exp.title,
      category: exp.category,
      amount: Number.parseFloat(exp.amount) || 0,
      expense_date: exp.expense_date,
      notes: exp.notes || "",
    });
    setExpenseDialogOpen(true);
  };

  const saveExpenseMutation = useMutation({
    mutationFn: (values: ExpenseFormValues) =>
      editingExpense
        ? apiRequest<GymExpenseRead>(`/reports/expenses/${editingExpense.id}`, {
            method: "PATCH",
            body: JSON.stringify(values),
          })
        : apiRequest<GymExpenseRead>("/reports/expenses", {
            method: "POST",
            body: JSON.stringify(values),
          }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["gym-expenses"] });
      void queryClient.invalidateQueries({ queryKey: ["gym-monthly-report"] });
      setExpenseDialogOpen(false);
      toast.success(editingExpense ? "Expense updated." : "Expense recorded.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to save expense");
    },
  });

  const deleteExpenseMutation = useMutation({
    mutationFn: (id: number) => apiRequest(`/reports/expenses/${id}`, { method: "DELETE" }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["gym-expenses"] });
      void queryClient.invalidateQueries({ queryKey: ["gym-monthly-report"] });
      toast.success("Expense deleted.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to delete expense");
    },
  });

  const report = reportQuery.data;
  const maxEnrolled = Math.max(1, ...(report?.plans.map((p) => p.member_count) ?? [1]));
  const netProfitNum = report ? Number.parseFloat(report.net_profit) || 0 : 0;

  return (
    <AppShell
      title="Analytics, Expenses & Exports"
      subtitle="All club revenue (memberships + supplements/snacks), operating expenses, net profit, and CSV exports"
      actions={
        <div className="flex flex-wrap gap-2">
          <Button size="sm" onClick={openCreateExpense}>
            <Plus className="h-4 w-4" />
            Add Expense
          </Button>
          <a
            href={`/api/proxy/v1/reports/export/revenue.csv?months=${months}`}
            target="_blank"
            rel="noopener noreferrer"
            className={buttonVariants({ variant: "outline", size: "sm" })}
          >
            <FileDown className="h-4 w-4" />
            Revenue CSV
          </a>
          <a
            href="/api/proxy/v1/reports/export/expenses.csv"
            target="_blank"
            rel="noopener noreferrer"
            className={buttonVariants({ variant: "outline", size: "sm" })}
          >
            <FileDown className="h-4 w-4" />
            Expenses CSV
          </a>
          <a
            href="/api/proxy/v1/reports/export/members.csv"
            target="_blank"
            rel="noopener noreferrer"
            className={buttonVariants({ variant: "outline", size: "sm" })}
          >
            <FileDown className="h-4 w-4" />
            Members CSV
          </a>
        </div>
      }
    >
      <MetricStrip>
        <StatCard
          label="Total Revenue"
          value={report ? formatCurrency(report.total_revenue, report.currency) : "—"}
          subtext={
            report
              ? `Plans ${formatCurrency(report.membership_revenue, report.currency)} · Store ${formatCurrency(report.store_revenue, report.currency)}`
              : "Memberships + Supplements/Snacks"
          }
          icon={<DollarSign className="h-4 w-4" />}
          accent="indigo"
        />
        <StatCard
          label="Gym Expenses"
          value={report ? formatCurrency(report.total_expenses, report.currency) : "—"}
          subtext="Logged operating costs"
          icon={<TrendingDown className="h-4 w-4" />}
          accent="rose"
        />
        <StatCard
          label="Net Profit"
          value={report ? formatCurrency(report.net_profit, report.currency) : "—"}
          subtext={
            netProfitNum >= 0 ? "Revenue minus gym expenses" : "Operating deficit (Expenses > Revenue)"
          }
          icon={<TrendingUp className="h-4 w-4" />}
          accent={netProfitNum >= 0 ? "emerald" : "rose"}
        />
        <StatCard
          label="Pending & Active"
          value={report ? formatCurrency(report.total_pending, report.currency) : "—"}
          subtext={
            report
              ? `${report.active_members} active of ${report.total_members} members`
              : "Open unpaid receivables"
          }
          icon={<Clock className="h-4 w-4" />}
          accent="amber"
        />
      </MetricStrip>

      {/* Monthly Breakdown + Chart */}
      <Card>
        <CardHeader className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 border-b border-border">
          <div>
            <CardTitle className="flex items-center gap-2 text-base">
              <BarChart3 className="h-4 w-4 text-muted-foreground" />
              Monthly Revenue, Expenses & Profit
            </CardTitle>
            <CardDescription>
              Combined membership + store collections compared directly against facility expenses
            </CardDescription>
          </div>
          <Select
            id="reports-months-select"
            name="months"
            aria-label="Select reporting window"
            value={months}
            onChange={(e) => setMonths(e.target.value)}
            className="w-40"
          >
            <option value="3">Last 3 Months</option>
            <option value="6">Last 6 Months</option>
            <option value="12">Last 12 Months</option>
          </Select>
        </CardHeader>
        <CardContent className="space-y-6 pt-6">
          {reportQuery.isLoading ? (
            <Skeleton className="h-56 w-full rounded-xl" />
          ) : report && report.months.length > 0 ? (
            <>
              <RevenueExpenseChart rows={report.months} currency={report.currency} />
              <div className="rounded-xl border border-border overflow-x-auto">
                <Table>
                  <TableHeader>
                    <TableRow>
                      <TableHead>Month</TableHead>
                      <TableHead>Memberships</TableHead>
                      <TableHead>Store Sales</TableHead>
                      <TableHead>Total Revenue</TableHead>
                      <TableHead>Expenses</TableHead>
                      <TableHead>Net Profit</TableHead>
                      <TableHead>Pending</TableHead>
                      <TableHead className="text-right">Check-Ins</TableHead>
                    </TableRow>
                  </TableHeader>
                  <TableBody>
                    {report.months.map((row) => {
                      const rowNet = Number.parseFloat(row.net_profit) || 0;
                      return (
                        <TableRow key={row.month}>
                          <TableCell className="font-mono font-medium">{row.month}</TableCell>
                          <TableCell className="tabular-nums text-muted-foreground">
                            {formatCurrency(row.membership_revenue, report.currency)}
                          </TableCell>
                          <TableCell className="tabular-nums text-muted-foreground">
                            {formatCurrency(row.store_revenue, report.currency)}
                          </TableCell>
                          <TableCell className="font-semibold text-emerald-600 dark:text-emerald-400 tabular-nums">
                            {formatCurrency(row.revenue_paid, report.currency)}
                          </TableCell>
                          <TableCell className="font-medium text-rose-600 dark:text-rose-400 tabular-nums">
                            {formatCurrency(row.expenses_total, report.currency)}
                          </TableCell>
                          <TableCell
                            className={`font-semibold tabular-nums ${
                              rowNet >= 0
                                ? "text-foreground"
                                : "text-rose-600 dark:text-rose-400"
                            }`}
                          >
                            {formatCurrency(row.net_profit, report.currency)}
                          </TableCell>
                          <TableCell className="tabular-nums text-muted-foreground">
                            {formatCurrency(row.pending_amount, report.currency)}
                          </TableCell>
                          <TableCell className="text-right tabular-nums">
                            {row.attendance_check_ins}
                          </TableCell>
                        </TableRow>
                      );
                    })}
                  </TableBody>
                </Table>
              </div>
            </>
          ) : (
            <EmptyState
              icon={<BarChart3 className="h-6 w-6" />}
              title="No reporting data yet"
              description="Record payments, store sales, or expenses to populate monthly analytics."
            />
          )}
        </CardContent>
      </Card>

      {/* Gym Expenses Ledger */}
      <Card>
        <CardHeader className="flex flex-col lg:flex-row lg:items-center justify-between gap-4 border-b border-border">
          <div>
            <CardTitle className="flex items-center gap-2 text-base">
              <Receipt className="h-4 w-4 text-muted-foreground" />
              Gym Expenses Ledger
            </CardTitle>
            <CardDescription>
              Log rent, utilities, equipment, staff payroll, and restock costs directly in reports
            </CardDescription>
          </div>
          <div className="flex flex-wrap items-center gap-2.5">
            <Select
              aria-label="Filter expense category"
              value={expCategory}
              onChange={(e) => {
                setExpCategory(e.target.value);
                setExpPage(1);
              }}
              className="w-44"
            >
              <option value="">All Categories</option>
              {EXPENSE_CATEGORIES.map((c) => (
                <option key={c.value} value={c.value}>
                  {c.label}
                </option>
              ))}
            </Select>
            <div className="relative w-56">
              <Search className="absolute left-3 top-3 h-4 w-4 text-muted-foreground" />
              <Input
                placeholder="Search expenses..."
                className="pl-9"
                value={expSearch}
                onChange={(e) => {
                  setExpSearch(e.target.value);
                  setExpPage(1);
                }}
              />
            </div>
            <Button size="sm" onClick={openCreateExpense}>
              <Plus className="h-4 w-4" />
              Add Expense
            </Button>
          </div>
        </CardHeader>
        <CardContent className="p-0">
          {expensesQuery.isLoading ? (
            <div className="p-6 space-y-3">
              {[...Array(3)].map((_, i) => (
                <Skeleton key={i} className="h-12 w-full rounded-xl" />
              ))}
            </div>
          ) : (expensesQuery.data?.items.length ?? 0) === 0 ? (
            <EmptyState
              icon={<Receipt className="h-6 w-6" />}
              title="No expenses logged yet"
              description="Add gym rent, utilities, or supply costs right here to track true net profit."
              action={
                <Button size="sm" onClick={openCreateExpense}>
                  <Plus className="h-4 w-4" />
                  Add First Expense
                </Button>
              }
            />
          ) : (
            <>
              <Table>
                <TableHeader>
                  <TableRow>
                    <TableHead>Date</TableHead>
                    <TableHead>Expense</TableHead>
                    <TableHead>Category</TableHead>
                    <TableHead>Amount</TableHead>
                    <TableHead>Notes</TableHead>
                    <TableHead className="text-right">Actions</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {expensesQuery.data?.items.map((exp) => (
                    <TableRow key={exp.id}>
                      <TableCell className="tabular-nums whitespace-nowrap">
                        {formatDate(exp.expense_date)}
                      </TableCell>
                      <TableCell>
                        <p className="font-semibold text-foreground">{exp.title}</p>
                        {exp.recorded_by_name && (
                          <p className="text-xs text-muted-foreground">
                            Logged by {exp.recorded_by_name}
                          </p>
                        )}
                      </TableCell>
                      <TableCell>
                        <Badge variant="secondary" className="capitalize">
                          {exp.category}
                        </Badge>
                      </TableCell>
                      <TableCell className="font-semibold text-rose-600 dark:text-rose-400 tabular-nums">
                        {formatCurrency(exp.amount, exp.gym_currency)}
                      </TableCell>
                      <TableCell className="text-xs text-muted-foreground max-w-xs truncate">
                        {exp.notes || "—"}
                      </TableCell>
                      <TableCell className="text-right space-x-1 whitespace-nowrap">
                        <Button
                          variant="ghost"
                          size="icon"
                          aria-label={`Edit ${exp.title}`}
                          onClick={() => openEditExpense(exp)}
                        >
                          <Pencil className="h-4 w-4" />
                        </Button>
                        <Button
                          variant="ghost"
                          size="icon"
                          aria-label={`Delete ${exp.title}`}
                          onClick={() => {
                            if (window.confirm(`Delete expense "${exp.title}"?`)) {
                              deleteExpenseMutation.mutate(exp.id);
                            }
                          }}
                        >
                          <Trash2 className="h-4 w-4 text-rose-500" />
                        </Button>
                      </TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
              {expensesQuery.data && (
                <Pagination
                  page={expensesQuery.data.page}
                  totalPages={expensesQuery.data.total_pages}
                  total={expensesQuery.data.total}
                  onPageChange={setExpPage}
                />
              )}
            </>
          )}
        </CardContent>
      </Card>

      {/* Plan Adoption */}
      <Card>
        <CardHeader className="border-b border-border">
          <CardTitle className="flex items-center gap-2 text-base">
            <TrendingUp className="h-4 w-4 text-muted-foreground" />
            Membership Plan Adoption
          </CardTitle>
          <CardDescription>Share of members enrolled across active facility tiers</CardDescription>
        </CardHeader>
        <CardContent className="p-0">
          {reportQuery.isLoading ? (
            <div className="p-6 space-y-3">
              {[...Array(3)].map((_, i) => (
                <Skeleton key={i} className="h-12 w-full rounded-xl" />
              ))}
            </div>
          ) : !report || report.plans.length === 0 ? (
            <EmptyState
              icon={<TrendingUp className="h-6 w-6" />}
              title="No plans configured yet"
              description="Create membership tiers in the Plans tab to view adoption metrics."
            />
          ) : (
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Plan</TableHead>
                  <TableHead>Price</TableHead>
                  <TableHead>Adoption Share</TableHead>
                  <TableHead>Enrolled</TableHead>
                  <TableHead className="text-right">Active</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {report.plans.map((p) => {
                  const pct = Math.round((p.member_count / maxEnrolled) * 100);
                  return (
                    <TableRow key={p.plan_id}>
                      <TableCell className="font-semibold">{p.plan_name}</TableCell>
                      <TableCell className="tabular-nums">
                        {formatCurrency(p.price, report.currency)}
                      </TableCell>
                      <TableCell className="w-56">
                        <div className="flex items-center gap-2.5">
                          <div className="h-2 flex-1 rounded-full bg-muted overflow-hidden">
                            <div
                              className="h-full rounded-full bg-foreground dark:bg-pulse"
                              style={{ width: `${pct}%` }}
                            />
                          </div>
                        </div>
                      </TableCell>
                      <TableCell className="tabular-nums font-medium">{p.member_count}</TableCell>
                      <TableCell className="text-right">
                        <Badge variant="success" dot>
                          {p.active_count} active
                        </Badge>
                      </TableCell>
                    </TableRow>
                  );
                })}
              </TableBody>
            </Table>
          )}
        </CardContent>
      </Card>

      {/* Add / Edit Expense Dialog */}
      <Dialog
        open={expenseDialogOpen}
        onClose={() => setExpenseDialogOpen(false)}
        title={editingExpense ? "Edit Gym Expense" : "Add Gym Expense"}
        description="Track operational costs directly inside your monthly financial reports."
      >
        <form
          onSubmit={handleSubmit((v) => saveExpenseMutation.mutate(v))}
          className="space-y-4"
        >
          <div className="space-y-1.5">
            <Label htmlFor="exp-title">Expense Title</Label>
            <Input
              id="exp-title"
              placeholder="e.g. Studio Rent, HVAC Maintenance, Whey Stock Restock"
              {...register("title")}
            />
            {errors.title && <p className="text-xs text-rose-500">{errors.title.message}</p>}
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="exp-category">Category</Label>
              <Select id="exp-category" {...register("category")}>
                {EXPENSE_CATEGORIES.map((c) => (
                  <option key={c.value} value={c.value}>
                    {c.label}
                  </option>
                ))}
              </Select>
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="exp-amount">
                Amount ({report?.currency || "USD"})
              </Label>
              <Input
                id="exp-amount"
                type="number"
                step="0.01"
                min="0"
                {...register("amount", { valueAsNumber: true })}
              />
              {errors.amount && <p className="text-xs text-rose-500">{errors.amount.message}</p>}
            </div>
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="exp-date">Expense Date</Label>
            <Input id="exp-date" type="date" {...register("expense_date")} />
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="exp-notes">Notes (optional)</Label>
            <Input
              id="exp-notes"
              placeholder="Invoice reference or supplier name"
              {...register("notes")}
            />
          </div>

          <div className="flex justify-end gap-2 pt-3 border-t border-border">
            <Button type="button" variant="outline" onClick={() => setExpenseDialogOpen(false)}>
              Cancel
            </Button>
            <Button type="submit" disabled={saveExpenseMutation.isPending}>
              {saveExpenseMutation.isPending
                ? "Saving..."
                : editingExpense
                  ? "Save Changes"
                  : "Record Expense"}
            </Button>
          </div>
        </form>
      </Dialog>
    </AppShell>
  );
}
