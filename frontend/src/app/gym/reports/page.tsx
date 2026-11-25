"use client";

import { useQuery } from "@tanstack/react-query";
import {
  BarChart3,
  CheckCircle2,
  Clock,
  DollarSign,
  FileDown,
  TrendingUp,
  Users,
} from "lucide-react";
import { useState } from "react";
import { AppShell } from "@/components/app-shell";
import { Badge } from "@/components/ui/badge";
import { buttonVariants } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { EmptyState } from "@/components/ui/empty-state";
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
import { apiRequest } from "@/lib/api-client";
import type { MonthlyReportRead } from "@/lib/types";
import { formatCurrency } from "@/lib/utils";

type MonthlyReportRow = NonNullable<MonthlyReportRead["months"]>[number];

function RevenueChart({ rows }: { rows: MonthlyReportRow[] }) {
  const [hoveredMonth, setHoveredMonth] = useState<string | null>(null);

  if (rows.length === 0) {
    return null;
  }

  const parsed = rows.map((row) => ({
    month: row.month,
    paid: Number.parseFloat(String(row.revenue_paid)) || 0,
    pending: Number.parseFloat(String(row.pending_amount)) || 0,
    checkIns: row.attendance_check_ins,
    newMembers: row.new_members,
  }));

  const maxValue = Math.max(10, ...parsed.flatMap((d) => [d.paid, d.pending]));
  const width = 760;
  const height = 240;
  const padLeft = 56;
  const padRight = 20;
  const padTop = 20;
  const padBottom = 36;
  const chartW = width - padLeft - padRight;
  const chartH = height - padTop - padBottom;
  const groupW = chartW / parsed.length;
  const barW = Math.min(26, Math.max(10, groupW * 0.28));

  const ticks = [0, 0.25, 0.5, 0.75, 1];

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-3 text-xs">
        <div className="flex items-center gap-4">
          <span className="inline-flex items-center gap-1.5 font-medium">
            <span className="h-2.5 w-2.5 rounded-sm bg-foreground dark:bg-pulse" />
            Revenue Paid
          </span>
          <span className="inline-flex items-center gap-1.5 font-medium text-muted-foreground">
            <span className="h-2.5 w-2.5 rounded-sm bg-amber-500" />
            Pending Balance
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
          className="w-full min-w-[480px] h-56 select-none"
          role="img"
          aria-label="Monthly Revenue vs Pending Dues Bar Chart"
        >
          <defs>
            <linearGradient id="paidBarGrad" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stopColor="#6366f1" />
              <stop offset="100%" stopColor="#4f46e5" />
            </linearGradient>
            <linearGradient id="pendingBarGrad" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stopColor="#fbbf24" />
              <stop offset="100%" stopColor="#f59e0b" />
            </linearGradient>
          </defs>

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
                  ${labelVal}
                </text>
              </g>
            );
          })}

          {parsed.map((d, idx) => {
            const cx = padLeft + groupW * idx + groupW / 2;
            const paidH = d.paid > 0 ? Math.max(4, (d.paid / maxValue) * chartH) : 0;
            const pendingH = d.pending > 0 ? Math.max(4, (d.pending / maxValue) * chartH) : 0;
            const paidY = padTop + chartH - paidH;
            const pendingY = padTop + chartH - pendingH;
            const isHovered = hoveredMonth === d.month;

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
                  x={cx - barW - 2}
                  y={paidY}
                  width={barW}
                  height={paidH}
                  rx={4}
                  className="fill-foreground dark:fill-[#d9f99d]"
                  opacity={isHovered || !hoveredMonth ? 1 : 0.65}
                >
                  <title>{`${d.month} Paid: ${formatCurrency(d.paid)}`}</title>
                </rect>
                <rect
                  x={cx + 2}
                  y={pendingY}
                  width={barW}
                  height={pendingH}
                  rx={4}
                  fill="url(#pendingBarGrad)"
                  opacity={isHovered || !hoveredMonth ? 0.95 : 0.6}
                >
                  <title>{`${d.month} Pending: ${formatCurrency(d.pending)}`}</title>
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
  const [months, setMonths] = useState("6");

  const reportQuery = useQuery({
    queryKey: ["gym-monthly-report", months],
    queryFn: () =>
      apiRequest<MonthlyReportRead>("/reports/monthly", {
        params: { months: Number(months) },
      }),
  });

  const report = reportQuery.data;
  const maxEnrolled = Math.max(1, ...(report?.plans.map((p) => p.member_count) ?? [1]));

  return (
    <AppShell
      title="Analytics & Exports"
      subtitle="Monthly revenue collections, pending receivables, plan adoption, and CSV exports"
      actions={
        <div className="flex flex-wrap gap-2">
          <a
            href={`/api/proxy/v1/reports/export/revenue.csv?months=${months}`}
            target="_blank"
            rel="noopener noreferrer"
            className={buttonVariants({ variant: "outline", size: "sm" })}
          >
            <FileDown className="h-4 w-4" />
            Export Revenue CSV
          </a>
          <a
            href="/api/proxy/v1/reports/export/members.csv"
            target="_blank"
            rel="noopener noreferrer"
            className={buttonVariants({ size: "sm" })}
          >
            <FileDown className="h-4 w-4" />
            Export Members CSV
          </a>
        </div>
      }
    >
      <MetricStrip>
        <StatCard
          label="Total Paid Revenue"
          value={report ? formatCurrency(report.total_revenue) : "—"}
          subtext={`Rolling ${months}-month ledger`}
          icon={<DollarSign className="h-4 w-4" />}
          accent="indigo"
        />
        <StatCard
          label="Pending Dues"
          value={report ? formatCurrency(report.total_pending) : "—"}
          subtext="Open unpaid receivables"
          icon={<Clock className="h-4 w-4" />}
          accent="rose"
        />
        <StatCard
          label="Total Members"
          value={report?.total_members ?? "—"}
          subtext="Enrolled facility roster"
          icon={<Users className="h-4 w-4" />}
          accent="sky"
        />
        <StatCard
          label="Active Members"
          value={report?.active_members ?? "—"}
          subtext="Currently active subscriptions"
          icon={<CheckCircle2 className="h-4 w-4" />}
          accent="emerald"
        />
      </MetricStrip>

      {/* Monthly Breakdown + Chart */}
      <Card>
        <CardHeader className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 border-b border-border">
          <div>
            <CardTitle className="flex items-center gap-2 text-base">
              <BarChart3 className="h-4 w-4 text-muted-foreground" />
              Monthly Financial & Visit Performance
            </CardTitle>
            <CardDescription>
              Paid collections vs. pending dues alongside member signups and check-ins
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
              <RevenueChart rows={report.months} />
              <div className="rounded-xl border border-border overflow-hidden">
                <Table>
                  <TableHeader>
                    <TableRow>
                      <TableHead>Month</TableHead>
                      <TableHead>Revenue Paid</TableHead>
                      <TableHead>Pending</TableHead>
                      <TableHead>Transactions</TableHead>
                      <TableHead>New Members</TableHead>
                      <TableHead className="text-right">Check-Ins</TableHead>
                    </TableRow>
                  </TableHeader>
                  <TableBody>
                    {report.months.map((row) => (
                      <TableRow key={row.month}>
                        <TableCell className="font-mono font-medium">{row.month}</TableCell>
                        <TableCell className="font-semibold text-emerald-600 dark:text-emerald-400 tabular-nums">
                          {formatCurrency(row.revenue_paid)}
                        </TableCell>
                        <TableCell className="tabular-nums text-muted-foreground">
                          {formatCurrency(row.pending_amount)}
                        </TableCell>
                        <TableCell className="tabular-nums">{row.payments_count}</TableCell>
                        <TableCell className="tabular-nums">{row.new_members}</TableCell>
                        <TableCell className="text-right tabular-nums">
                          {row.attendance_check_ins}
                        </TableCell>
                      </TableRow>
                    ))}
                  </TableBody>
                </Table>
              </div>
            </>
          ) : (
            <EmptyState
              icon={<BarChart3 className="h-6 w-6" />}
              title="No reporting data yet"
              description="Record payments or enroll members to populate monthly analytics."
            />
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
                      <TableCell className="tabular-nums">{formatCurrency(p.price)}</TableCell>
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
    </AppShell>
  );
}
