"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import {
  Activity,
  AlertTriangle,
  Calendar,
  Camera,
  CheckCircle2,
  ClipboardCheck,
  LogIn,
  LogOut,
  QrCode,
  Search,
  UserCheck,
} from "lucide-react";
import Link from "next/link";
import { useSearchParams } from "next/navigation";
import { Suspense, useCallback, useState } from "react";
import { toast } from "sonner";
import { AppShell } from "@/components/app-shell";
import { MemberCombobox } from "@/components/member-combobox";
import { parseMemberPassCode } from "@/components/member-qr-code";
import { QrCameraScanner } from "@/components/qr-camera-scanner";
import { Avatar } from "@/components/ui/avatar";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { EmptyState } from "@/components/ui/empty-state";
import { Input } from "@/components/ui/input";
import { Pagination } from "@/components/ui/pagination";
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
  AttendanceRead,
  AttendanceSummaryRead,
  MemberRead,
  PaginatedResponse,
} from "@/lib/types";
import { useDebouncedValue } from "@/lib/use-debounce";
import { cn } from "@/lib/utils";

const STATUS_TABS: { label: string; value: string }[] = [
  { label: "All Visits", value: "" },
  { label: "On Floor", value: "checked_in" },
  { label: "Checked Out", value: "checked_out" },
];

function GymAttendanceContent() {
  const queryClient = useQueryClient();
  const searchParams = useSearchParams();
  const [selectedDate, setSelectedDate] = useState(() => new Date().toISOString().slice(0, 10));
  const [statusFilter, setStatusFilter] = useState("");
  const [search, setSearch] = useState("");
  const debouncedSearch = useDebouncedValue(search, 250);
  const [page, setPage] = useState(1);
  const [checkInMemberId, setCheckInMemberId] = useState("");
  const [selectedMember, setSelectedMember] = useState<MemberRead | null>(null);
  const [passCode, setPassCode] = useState(() => searchParams.get("scan") ?? "");
  const [cameraOpen, setCameraOpen] = useState(false);
  const [notes, setNotes] = useState("");

  const summaryQuery = useQuery({
    queryKey: ["gym-attendance-summary", selectedDate],
    queryFn: () =>
      apiRequest<AttendanceSummaryRead>("/attendance/summary", {
        params: { attendance_date: selectedDate },
      }),
  });

  const attendanceQuery = useQuery({
    queryKey: ["gym-attendance", selectedDate, statusFilter, debouncedSearch, page],
    queryFn: () =>
      apiRequest<PaginatedResponse<AttendanceRead>>("/attendance", {
        params: {
          attendance_date: selectedDate,
          status: statusFilter || undefined,
          search: debouncedSearch,
          page,
          page_size: 15,
        },
      }),
  });

  const checkInMutation = useMutation({
    mutationFn: (memberIdOverride?: number) =>
      apiRequest<AttendanceRead>("/attendance/check-in", {
        method: "POST",
        body: JSON.stringify({
          member_id: memberIdOverride ?? Number(checkInMemberId),
          notes: notes || null,
        }),
      }),
    onSuccess: (rec) => {
      void queryClient.invalidateQueries({ queryKey: ["gym-attendance"] });
      void queryClient.invalidateQueries({ queryKey: ["gym-attendance-summary"] });
      void queryClient.invalidateQueries({ queryKey: ["notifications"] });
      setCheckInMemberId("");
      setSelectedMember(null);
      setPassCode("");
      setNotes("");
      toast.success(`${rec.member_name} checked in.`);
      if (rec.warnings && rec.warnings.length > 0) {
        toast.warning(`Front-Desk Notice (${rec.member_name}): ${rec.warnings.join(" ")}`, {
          duration: 8000,
        });
      }
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to check in member");
    },
  });

  const checkOutMutation = useMutation({
    mutationFn: (recordId: number) =>
      apiRequest<AttendanceRead>(`/attendance/${recordId}/check-out`, { method: "POST" }),
    onSuccess: (rec) => {
      void queryClient.invalidateQueries({ queryKey: ["gym-attendance"] });
      void queryClient.invalidateQueries({ queryKey: ["gym-attendance-summary"] });
      toast.success(`${rec.member_name} checked out.`);
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to check out");
    },
  });

  const handlePassCodeCheckIn = (rawCode?: string) => {
    const parsed = parseMemberPassCode(rawCode ?? passCode);
    if (!parsed) {
      toast.error("Enter or scan a valid GymGrid pass QR code or member ID.");
      return;
    }
    checkInMutation.mutate(parsed.memberId);
  };

  const handleCameraScan = useCallback(
    (decodedText: string) => {
      setCameraOpen(false);
      const parsed = parseMemberPassCode(decodedText);
      if (!parsed) {
        toast.error("Unrecognized QR code. Expected a GymGrid member pass.");
        return;
      }
      setPassCode(decodedText);
      checkInMutation.mutate(parsed.memberId);
    },
    [checkInMutation]
  );

  const summary = summaryQuery.data;
  const records = attendanceQuery.data?.items ?? [];

  const preCheckInWarnings: string[] = [];
  if (selectedMember) {
    if (
      selectedMember.days_remaining !== null &&
      selectedMember.days_remaining !== undefined &&
      selectedMember.days_remaining <= 7 &&
      !selectedMember.is_expired
    ) {
      preCheckInWarnings.push(`Plan expires in ${selectedMember.days_remaining} day(s).`);
    }
    if (
      selectedMember.latest_payment_status === "pending" ||
      selectedMember.latest_payment_status === "failed" ||
      selectedMember.is_overdue
    ) {
      preCheckInWarnings.push(
        `Billing status: ${selectedMember.latest_payment_status ?? "overdue"}.`
      );
    }
  }

  return (
    <AppShell
      title="Daily Attendance"
      subtitle="Front-desk check-in terminal and live floor occupancy log"
    >
      {/* KPI Overview */}
      <MetricStrip columns={3}>
        <StatCard
          label="Visits Today"
          value={summary?.total_visits ?? "—"}
          subtext={`Selected date: ${selectedDate}`}
          icon={<ClipboardCheck className="h-4 w-4" />}
          accent="indigo"
        />
        <StatCard
          label="Currently On Floor"
          value={summary?.currently_checked_in ?? "—"}
          subtext="Active check-ins across facility"
          icon={<Activity className="h-4 w-4" />}
          accent="emerald"
        />
        <StatCard
          label="Completed Sessions"
          value={summary?.completed_sessions ?? "—"}
          subtext="Signed out cleanly"
          icon={<CheckCircle2 className="h-4 w-4" />}
          accent="sky"
        />
      </MetricStrip>

      {/* Quick Check-In Desk */}
      <Card>
        <CardHeader className="pb-3">
          <CardTitle className="text-base flex items-center gap-2">
            <UserCheck className="h-4 w-4 text-muted-foreground" />
            Quick Member Check-In
          </CardTitle>
          <CardDescription>
            Search any active member or scan their digital pass code (e.g. GYMGRID:MEMBER:3:1)
          </CardDescription>
        </CardHeader>
        <CardContent className="space-y-3">
          <div className="flex flex-col sm:flex-row gap-3">
            <MemberCombobox
              id="checkin-member-select"
              ariaLabel="Search active member to check in"
              placeholder="Search active member by name or email..."
              statusFilter="active"
              value={checkInMemberId}
              onChange={(id, member) => {
                setCheckInMemberId(id);
                setSelectedMember(member ?? null);
              }}
              className="sm:w-80"
            />
            <Input
              id="checkin-notes"
              name="notes"
              aria-label="Session check-in notes"
              placeholder="Session notes (e.g. Locker key issued)..."
              value={notes}
              onChange={(e) => setNotes(e.target.value)}
              className="sm:max-w-xs"
            />
            <Button
              disabled={!checkInMemberId || checkInMutation.isPending}
              onClick={() => checkInMutation.mutate(undefined)}
            >
              <LogIn className="h-4 w-4" />
              {checkInMutation.isPending ? "Checking In..." : "Check In Member"}
            </Button>
          </div>
          {selectedMember && preCheckInWarnings.length > 0 && (
            <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-2 rounded-xl border border-amber-500/40 bg-amber-500/10 px-4 py-3 text-xs">
              <div className="flex items-center gap-2 text-amber-800 dark:text-amber-200">
                <AlertTriangle className="h-4 w-4 shrink-0 text-amber-600 dark:text-amber-400" />
                <span>
                  <strong>Reception Alert ({selectedMember.full_name}):</strong>{" "}
                  {preCheckInWarnings.join(" ")}
                </span>
              </div>
              <Link
                href={`/gym/members/${selectedMember.id}`}
                className="font-semibold underline underline-offset-4 text-foreground shrink-0"
              >
                Review Account &rarr;
              </Link>
            </div>
          )}
          <div className="flex flex-col sm:flex-row items-stretch sm:items-center gap-2 border-t border-border/60 pt-3">
            <div className="relative flex-1 sm:max-w-sm">
              <QrCode className="pointer-events-none absolute left-3 top-3 h-4 w-4 text-muted-foreground" />
              <Input
                id="checkin-pass-code"
                aria-label="Scan or paste pass code"
                placeholder="Scan QR pass code (GYMGRID:MEMBER:3:1) or ID..."
                className="pl-9 font-mono text-xs"
                value={passCode}
                onChange={(e) => setPassCode(e.target.value)}
                onKeyDown={(e) => {
                  if (e.key === "Enter") {
                    e.preventDefault();
                    handlePassCodeCheckIn();
                  }
                }}
              />
            </div>
            <Button
              type="button"
              variant="outline"
              disabled={!passCode.trim() || checkInMutation.isPending}
              onClick={() => handlePassCodeCheckIn()}
            >
              Quick Scan Check-In
            </Button>
            <Button
              type="button"
              variant="secondary"
              disabled={checkInMutation.isPending}
              onClick={() => setCameraOpen(true)}
            >
              <Camera className="h-4 w-4" />
              Scan with Camera
            </Button>
          </div>
        </CardContent>
      </Card>

      {/* Daily Attendance Table */}
      <Card>
        <CardHeader className="space-y-4 border-b border-border/60">
          <div className="flex flex-col lg:flex-row lg:items-center justify-between gap-4">
            <div>
              <CardTitle>Floor Log ({selectedDate})</CardTitle>
              <CardDescription>Chronological check-ins and checkout timestamps</CardDescription>
            </div>
            <div className="inline-flex rounded-xl bg-muted/80 p-1 border border-border/60 self-start lg:self-auto">
              {STATUS_TABS.map((tab) => (
                <button
                  key={tab.label}
                  type="button"
                  onClick={() => {
                    setStatusFilter(tab.value);
                    setPage(1);
                  }}
                  className={cn(
                    "px-3 py-1.5 text-xs font-semibold rounded-lg transition-all",
                    statusFilter === tab.value
                      ? "bg-card text-foreground shadow-sm"
                      : "text-muted-foreground hover:text-foreground"
                  )}
                >
                  {tab.label}
                </button>
              ))}
            </div>
          </div>

          <div className="flex flex-col sm:flex-row gap-3">
            <div className="relative sm:w-48">
              <Calendar className="pointer-events-none absolute left-3 top-3 h-4 w-4 text-muted-foreground" />
              <Input
                id="attendance-date"
                name="attendance_date"
                aria-label="Attendance date"
                type="date"
                value={selectedDate}
                onChange={(e) => {
                  setSelectedDate(e.target.value);
                  setPage(1);
                }}
                className="pl-9"
              />
            </div>
            <div className="relative sm:w-64">
              <Search className="absolute left-3 top-3 h-4 w-4 text-muted-foreground" />
              <Input
                id="attendance-search"
                name="search"
                aria-label="Search member visits"
                placeholder="Search member..."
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
          {attendanceQuery.isLoading ? (
            <div className="p-6 space-y-3">
              {[...Array(4)].map((_, i) => (
                <Skeleton key={i} className="h-14 w-full rounded-xl" />
              ))}
            </div>
          ) : records.length === 0 ? (
            <EmptyState
              icon={<ClipboardCheck className="h-6 w-6" />}
              title="No attendance records for this filter"
              description={`No member check-ins were logged on ${selectedDate} matching your filters.`}
            />
          ) : (
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Member</TableHead>
                  <TableHead>Plan</TableHead>
                  <TableHead>Check In</TableHead>
                  <TableHead>Check Out</TableHead>
                  <TableHead>Notes</TableHead>
                  <TableHead className="text-right">Action</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {records.map((rec) => (
                  <TableRow key={rec.id}>
                    <TableCell>
                      <div className="flex items-center gap-3">
                        <Avatar name={rec.member_name} size="sm" />
                        <div>
                          <p className="font-semibold text-foreground">{rec.member_name}</p>
                          <p className="text-xs text-muted-foreground">{rec.member_email}</p>
                        </div>
                      </div>
                    </TableCell>
                    <TableCell>
                      <Badge variant="secondary">{rec.plan_name || "No plan"}</Badge>
                    </TableCell>
                    <TableCell className="text-sm tabular-nums">
                      {new Date(rec.check_in_at).toLocaleTimeString([], {
                        hour: "2-digit",
                        minute: "2-digit",
                      })}
                    </TableCell>
                    <TableCell className="text-sm tabular-nums">
                      {rec.check_out_at ? (
                        new Date(rec.check_out_at).toLocaleTimeString([], {
                          hour: "2-digit",
                          minute: "2-digit",
                        })
                      ) : (
                        <Badge variant="success" dot>
                          On Floor
                        </Badge>
                      )}
                    </TableCell>
                    <TableCell className="text-sm text-muted-foreground">{rec.notes || "—"}</TableCell>
                    <TableCell className="text-right">
                      {!rec.check_out_at ? (
                        <Button
                          size="sm"
                          variant="outline"
                          disabled={checkOutMutation.isPending}
                          onClick={() => checkOutMutation.mutate(rec.id)}
                        >
                          <LogOut className="h-3.5 w-3.5" />
                          Check Out
                        </Button>
                      ) : (
                        <span className="text-xs text-muted-foreground">Completed</span>
                      )}
                    </TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          )}

          {attendanceQuery.data && records.length > 0 && (
            <Pagination
              page={attendanceQuery.data.page}
              totalPages={attendanceQuery.data.total_pages}
              total={attendanceQuery.data.total}
              onPageChange={setPage}
            />
          )}
        </CardContent>
      </Card>

      {cameraOpen && (
        <QrCameraScanner
          open={cameraOpen}
          onClose={() => setCameraOpen(false)}
          onScan={handleCameraScan}
        />
      )}
    </AppShell>
  );
}

export default function GymAttendancePage() {
  return (
    <Suspense
      fallback={
        <div className="flex min-h-screen items-center justify-center bg-background text-sm text-muted-foreground">
          Loading attendance workspace...
        </div>
      }
    >
      <GymAttendanceContent />
    </Suspense>
  );
}
