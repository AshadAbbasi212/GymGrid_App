"use client";

import { zodResolver } from "@hookform/resolvers/zod";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import {
  Calendar,
  Eye,
  KeyRound,
  Plus,
  RefreshCw,
  Search,
  Trash2,
  UserCheck,
  Users,
  UserX,
} from "lucide-react";
import Link from "next/link";
import { useSearchParams } from "next/navigation";
import { Suspense, useState } from "react";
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
import { Textarea } from "@/components/ui/textarea";
import { ApiError, apiRequest } from "@/lib/api-client";
import type {
  LockerRead,
  MemberDetailRead,
  MemberRead,
  MembershipPlanRead,
  PaginatedResponse,
  TrainerRead,
} from "@/lib/types";
import { useDebouncedValue } from "@/lib/use-debounce";
import { cn, formatCurrency, formatDate } from "@/lib/utils";

const STATUS_TABS: { label: string; value: string }[] = [
  { label: "All", value: "" },
  { label: "Active", value: "active" },
  { label: "Pending Activation", value: "pending_activation" },
  { label: "Expiring Soon", value: "expiring_soon" },
  { label: "Expired", value: "expired" },
  { label: "Inactive", value: "inactive" },
];

const createMemberSchema = z.object({
  username: z.string().min(3, "Username must be at least 3 characters"),
  email: z.string().email("Valid email required"),
  password: z.string().min(8, "Password must be at least 8 characters"),
  first_name: z.string().min(1, "First name required"),
  last_name: z.string().min(1, "Last name required"),
  phone: z.string().max(20),
  address: z.string().max(500),
  membership_plan_id: z.string(),
  locker_id: z.string(),
  assigned_trainer_id: z.string(),
  start_date: z.string(),
  end_date: z.string(),
  payment_method: z.enum(["cash", "bank", "card"]),
  payment_status: z.enum(["paid", "pending", "failed"]),
});

const assignPlanSchema = z.object({
  membership_plan_id: z.string().min(1, "Select a plan"),
  start_date: z.string(),
  end_date: z.string(),
  create_payment: z.boolean(),
  payment_method: z.enum(["cash", "bank", "card"]),
  payment_status: z.enum(["paid", "pending", "failed"]),
});

type CreateMemberValues = z.infer<typeof createMemberSchema>;
type AssignPlanValues = z.infer<typeof assignPlanSchema>;

const VALID_STATUSES = new Set([
  "",
  "active",
  "pending_activation",
  "expiring_soon",
  "expired",
  "inactive",
]);

function GymMembersContent() {
  const queryClient = useQueryClient();
  const searchParams = useSearchParams();
  const initialStatus = searchParams.get("status") ?? "";
  const [search, setSearch] = useState("");
  const debouncedSearch = useDebouncedValue(search, 250);
  const [statusFilter, setStatusFilter] = useState(
    VALID_STATUSES.has(initialStatus) ? initialStatus : ""
  );
  const [planFilter, setPlanFilter] = useState("");
  const [sortBy, setSortBy] = useState("created_at");
  const [page, setPage] = useState(1);

  const [createOpen, setCreateOpen] = useState(false);
  const [assigningMember, setAssigningMember] = useState<MemberRead | null>(null);

  const plansQuery = useQuery({
    queryKey: ["gym-plans-all"],
    queryFn: () =>
      apiRequest<PaginatedResponse<MembershipPlanRead>>("/plans", {
        params: { page: 1, page_size: 100 },
      }),
  });

  const availableLockersQuery = useQuery({
    queryKey: ["gym-lockers-available"],
    queryFn: () =>
      apiRequest<PaginatedResponse<LockerRead>>("/lockers", {
        params: { is_available: true, page: 1, page_size: 100 },
      }),
    enabled: createOpen,
  });

  const trainersQuery = useQuery({
    queryKey: ["gym-trainers-select"],
    queryFn: () =>
      apiRequest<PaginatedResponse<TrainerRead>>("/trainers", {
        params: { page: 1, page_size: 100 },
      }),
    enabled: createOpen,
  });

  const membersQuery = useQuery({
    queryKey: ["gym-members", debouncedSearch, statusFilter, planFilter, sortBy, page],
    queryFn: () =>
      apiRequest<PaginatedResponse<MemberRead>>("/members", {
        params: {
          search: debouncedSearch,
          status: statusFilter || undefined,
          plan_id: planFilter || undefined,
          sort_by: sortBy,
          sort_dir: sortBy === "name" ? "asc" : "desc",
          page,
          page_size: 10,
        },
      }),
  });

  const createForm = useForm<CreateMemberValues>({
    resolver: zodResolver(createMemberSchema),
    defaultValues: {
      username: "",
      email: "",
      password: "",
      first_name: "",
      last_name: "",
      phone: "",
      address: "",
      membership_plan_id: "",
      locker_id: "",
      assigned_trainer_id: "",
      start_date: new Date().toISOString().slice(0, 10),
      end_date: "",
      payment_method: "cash",
      payment_status: "paid",
    },
  });

  const assignForm = useForm<AssignPlanValues>({
    resolver: zodResolver(assignPlanSchema),
    defaultValues: {
      membership_plan_id: "",
      start_date: new Date().toISOString().slice(0, 10),
      end_date: "",
      create_payment: true,
      payment_method: "cash",
      payment_status: "paid",
    },
  });

  const createMutation = useMutation({
    mutationFn: (values: CreateMemberValues) =>
      apiRequest<MemberDetailRead>("/members", {
        method: "POST",
        body: JSON.stringify({
          username: values.username,
          email: values.email,
          password: values.password,
          first_name: values.first_name,
          last_name: values.last_name,
          phone: values.phone,
          address: values.address,
          membership_plan_id: values.membership_plan_id
            ? Number(values.membership_plan_id)
            : null,
          locker_id: values.locker_id ? Number(values.locker_id) : null,
          assigned_trainer_id: values.assigned_trainer_id
            ? Number(values.assigned_trainer_id)
            : null,
          start_date: values.start_date || null,
          end_date: values.end_date || null,
          is_active: values.payment_status === "paid",
          create_initial_payment: Boolean(values.membership_plan_id),
          payment_method: values.payment_method,
          payment_status: values.payment_status,
        }),
      }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["gym-members"] });
      void queryClient.invalidateQueries({ queryKey: ["gym-lockers"] });
      void queryClient.invalidateQueries({ queryKey: ["gym-lockers-available"] });
      void queryClient.invalidateQueries({ queryKey: ["dashboard-stats"] });
      setCreateOpen(false);
      createForm.reset();
      toast.success("Member created.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to create member");
    },
  });

  const assignPlanMutation = useMutation({
    mutationFn: (values: AssignPlanValues) =>
      apiRequest<MemberDetailRead>(`/members/${assigningMember?.id}/assign-plan`, {
        method: "POST",
        body: JSON.stringify({
          membership_plan_id: Number(values.membership_plan_id),
          start_date: values.start_date || null,
          end_date: values.end_date || null,
          create_payment: values.create_payment,
          payment_method: values.payment_method,
          payment_status: values.payment_status,
        }),
      }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["gym-members"] });
      void queryClient.invalidateQueries({ queryKey: ["dashboard-stats"] });
      setAssigningMember(null);
      toast.success("Plan assigned.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to assign plan");
    },
  });

  const toggleStatusMutation = useMutation({
    mutationFn: ({ id, active }: { id: number; active: boolean }) =>
      apiRequest<MemberRead>(`/members/${id}/${active ? "deactivate" : "activate"}`, {
        method: "POST",
      }),
    onSuccess: (updated) => {
      void queryClient.invalidateQueries({ queryKey: ["gym-members"] });
      void queryClient.invalidateQueries({ queryKey: ["dashboard-stats"] });
      toast.success(
        `${updated.full_name} ${updated.is_active ? "activated" : "deactivated"}.`
      );
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to change member status");
    },
  });

  const deleteMutation = useMutation({
    mutationFn: (id: number) => apiRequest(`/members/${id}`, { method: "DELETE" }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["gym-members"] });
      void queryClient.invalidateQueries({ queryKey: ["dashboard-stats"] });
      toast.success("Member removed.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to delete member");
    },
  });

  const plans = plansQuery.data?.items ?? [];
  const availableLockers = availableLockersQuery.data?.items ?? [];
  const members = membersQuery.data?.items ?? [];

  return (
    <AppShell
      title="Member Directory"
      subtitle="Enroll members, assign plans, track expirations, and manage activation"
      actions={
        <Button size="sm" onClick={() => setCreateOpen(true)}>
          <Plus className="h-4 w-4" />
          Add Member
        </Button>
      }
    >
      <Card>
        <CardHeader className="space-y-4 border-b border-border/60">
          <div className="flex flex-col lg:flex-row lg:items-center justify-between gap-4">
            <div>
              <CardTitle>Enrolled Athletes</CardTitle>
              <CardDescription>
                Click any member name to inspect payment history and locker assignment
              </CardDescription>
            </div>
            <div className="inline-flex flex-wrap rounded-xl bg-muted/80 p-1 border border-border/60">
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

          <div className="grid grid-cols-1 gap-2.5 sm:grid-cols-3">
            <div className="relative">
              <Search className="absolute left-3 top-3 h-4 w-4 text-muted-foreground" />
              <Input
                id="members-search"
                name="search"
                aria-label="Search members"
                placeholder="Search name, email, phone..."
                className="pl-9"
                value={search}
                onChange={(e) => {
                  setSearch(e.target.value);
                  setPage(1);
                }}
              />
            </div>
            <Select
              id="members-plan-filter"
              name="plan_id"
              aria-label="Filter by membership plan"
              value={planFilter}
              onChange={(e) => {
                setPlanFilter(e.target.value);
                setPage(1);
              }}
            >
              <option value="">All Plans</option>
              {plans.map((p) => (
                <option key={p.id} value={p.id}>
                  {p.name}
                </option>
              ))}
            </Select>
            <Select
              id="members-sort"
              name="sort_by"
              aria-label="Sort members"
              value={sortBy}
              onChange={(e) => setSortBy(e.target.value)}
            >
              <option value="created_at">Sort: Newest First</option>
              <option value="end_date">Sort: Expiry Date</option>
              <option value="start_date">Sort: Start Date</option>
              <option value="name">Sort: Name (A–Z)</option>
            </Select>
          </div>
        </CardHeader>

        <CardContent className="p-0">
          {membersQuery.isLoading ? (
            <div className="p-6 space-y-3">
              {[...Array(5)].map((_, i) => (
                <Skeleton key={i} className="h-14 w-full rounded-xl" />
              ))}
            </div>
          ) : members.length === 0 ? (
            <EmptyState
              icon={<Users className="h-6 w-6" />}
              title="No members matched"
              description={
                debouncedSearch || statusFilter || planFilter
                  ? "Adjust your search or status pills to view other members."
                  : "Start building your roster by adding your first gym member."
              }
              action={
                !debouncedSearch && !statusFilter && !planFilter ? (
                  <Button size="sm" onClick={() => setCreateOpen(true)}>
                    <Plus className="h-4 w-4" />
                    Enroll First Member
                  </Button>
                ) : undefined
              }
            />
          ) : (
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Member</TableHead>
                  <TableHead>Plan</TableHead>
                  <TableHead>Term Dates</TableHead>
                  <TableHead>Locker</TableHead>
                  <TableHead>Status</TableHead>
                  <TableHead>Billing</TableHead>
                  <TableHead className="text-right">Actions</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {members.map((member) => (
                  <TableRow key={member.id}>
                    <TableCell>
                      <Link
                        href={`/gym/members/${member.id}`}
                        className="flex items-center gap-3 group"
                      >
                        <Avatar name={member.full_name} size="md" />
                        <div className="min-w-0">
                          <p className="font-semibold text-foreground group-hover:underline">
                            {member.full_name}
                          </p>
                          <p className="text-xs text-muted-foreground truncate">
                            {member.email}
                            {member.phone ? ` • ${member.phone}` : ""}
                          </p>
                        </div>
                      </Link>
                    </TableCell>
                    <TableCell>
                      {member.membership_plan_name ? (
                        <div>
                          <p className="font-semibold text-sm">{member.membership_plan_name}</p>
                          <p className="text-xs text-muted-foreground tabular-nums">
                            {formatCurrency(member.membership_plan_price, member.gym_currency)}
                          </p>
                        </div>
                      ) : (
                        <span className="text-xs text-muted-foreground">No plan</span>
                      )}
                    </TableCell>
                    <TableCell>
                      {member.start_date || member.end_date ? (
                        <div className="text-xs space-y-0.5">
                          <p className="inline-flex items-center gap-1 text-muted-foreground">
                            <Calendar className="h-3 w-3" />
                            {formatDate(member.start_date)} – {formatDate(member.end_date)}
                          </p>
                          {member.days_remaining !== null && member.days_remaining !== undefined && (
                            <p
                              className={cn(
                                "font-semibold tabular-nums",
                                member.days_remaining <= 0
                                  ? "text-rose-500"
                                  : member.days_remaining <= 7
                                    ? "text-amber-600 dark:text-amber-400"
                                    : "text-emerald-600 dark:text-emerald-400"
                              )}
                            >
                              {member.days_remaining <= 0
                                ? "Term elapsed"
                                : `${member.days_remaining}d left`}
                            </p>
                          )}
                        </div>
                      ) : (
                        <span className="text-xs text-muted-foreground">—</span>
                      )}
                    </TableCell>
                    <TableCell>
                      {member.locker_number ? (
                        <span className="inline-flex items-center gap-1 rounded-full border border-border bg-muted/60 px-2.5 py-0.5 text-xs font-medium font-mono text-foreground">
                          <KeyRound className="h-3 w-3 text-muted-foreground" />#{member.locker_number}
                        </span>
                      ) : (
                        <span className="text-xs text-muted-foreground">None</span>
                      )}
                    </TableCell>
                    <TableCell>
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
                        {member.is_expired ? "Expired" : member.is_active ? "Active" : "Inactive"}
                      </Badge>
                    </TableCell>
                    <TableCell>
                      <div className="flex flex-wrap items-center gap-1">
                        {member.latest_payment_status ? (
                          <Badge
                            dot
                            variant={
                              member.latest_payment_status === "paid"
                                ? "success"
                                : member.latest_payment_status === "pending"
                                  ? "warning"
                                  : "destructive"
                            }
                          >
                            {member.latest_payment_status}
                          </Badge>
                        ) : (
                          <Badge variant="secondary">No fee</Badge>
                        )}
                        {member.is_overdue && <Badge variant="destructive">Overdue</Badge>}
                      </div>
                    </TableCell>
                    <TableCell className="text-right whitespace-nowrap space-x-1">
                      <Link
                        href={`/gym/members/${member.id}`}
                        className={buttonVariants({ variant: "ghost", size: "icon" })}
                        aria-label={`View profile for ${member.full_name}`}
                      >
                        <Eye className="h-4 w-4" />
                      </Link>
                      <Button
                        variant="ghost"
                        size="icon"
                        aria-label={`Assign plan to ${member.full_name}`}
                        onClick={() => {
                          setAssigningMember(member);
                          assignForm.reset({
                            membership_plan_id: member.membership_plan_id
                              ? String(member.membership_plan_id)
                              : "",
                            start_date: new Date().toISOString().slice(0, 10),
                            end_date: "",
                            create_payment: true,
                            payment_method: "cash",
                            payment_status: "paid",
                          });
                        }}
                      >
                        <RefreshCw className="h-4 w-4 text-foreground" />
                      </Button>
                      <Button
                        variant="ghost"
                        size="icon"
                        aria-label={
                          member.is_active
                            ? `Deactivate ${member.full_name}`
                            : `Activate ${member.full_name}`
                        }
                        onClick={() =>
                          toggleStatusMutation.mutate({
                            id: member.id,
                            active: member.is_active,
                          })
                        }
                      >
                        {member.is_active ? (
                          <UserX className="h-4 w-4 text-amber-600" />
                        ) : (
                          <UserCheck className="h-4 w-4 text-emerald-600" />
                        )}
                      </Button>
                      <Button
                        variant="ghost"
                        size="icon"
                        aria-label={`Delete ${member.full_name}`}
                        onClick={() => {
                          if (window.confirm(`Delete member "${member.full_name}"?`)) {
                            deleteMutation.mutate(member.id);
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
          )}

          {membersQuery.data && (
            <Pagination
              page={membersQuery.data.page}
              totalPages={membersQuery.data.total_pages}
              total={membersQuery.data.total}
              onPageChange={setPage}
            />
          )}
        </CardContent>
      </Card>

      {/* Create Member Dialog */}
      <Dialog
        open={createOpen}
        onClose={() => setCreateOpen(false)}
        title="Enroll New Member"
        description="Provision account credentials, membership plan, and initial billing."
        className="max-w-xl"
      >
        <form
          onSubmit={createForm.handleSubmit((vals) => createMutation.mutate(vals))}
          className="space-y-4 max-h-[75vh] overflow-y-auto pr-1"
        >
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="m-first-name">First Name</Label>
              <Input id="m-first-name" {...createForm.register("first_name")} />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="m-last-name">Last Name</Label>
              <Input id="m-last-name" {...createForm.register("last_name")} />
            </div>
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="m-username">Username</Label>
              <Input id="m-username" autoComplete="username" {...createForm.register("username")} />
              {createForm.formState.errors.username && (
                <p className="text-xs text-rose-500">
                  {createForm.formState.errors.username.message}
                </p>
              )}
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="m-email">Email</Label>
              <Input id="m-email" type="email" autoComplete="email" {...createForm.register("email")} />
              {createForm.formState.errors.email && (
                <p className="text-xs text-rose-500">
                  {createForm.formState.errors.email.message}
                </p>
              )}
            </div>
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="m-password">Initial Password</Label>
              <Input
                id="m-password"
                type="password"
                autoComplete="new-password"
                {...createForm.register("password")}
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="m-phone">Phone</Label>
              <Input id="m-phone" autoComplete="tel" {...createForm.register("phone")} />
            </div>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="m-address">Address</Label>
            <Textarea id="m-address" rows={2} {...createForm.register("address")} />
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="m-plan">Membership Plan</Label>
              <Select id="m-plan" {...createForm.register("membership_plan_id")}>
                <option value="">No plan yet</option>
                {plans.map((p) => (
                  <option key={p.id} value={p.id}>
                    {p.name} — {formatCurrency(p.price, p.gym_currency)} ({p.duration_in_days}d)
                  </option>
                ))}
              </Select>
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="m-locker">Assign Locker (optional)</Label>
              <Select id="m-locker" {...createForm.register("locker_id")}>
                <option value="">No locker</option>
                {availableLockers.map((l) => (
                  <option key={l.id} value={l.id}>
                    Locker #{l.locker_number}
                  </option>
                ))}
              </Select>
            </div>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="m-trainer">Assign Trainer (optional)</Label>
            <Select id="m-trainer" {...createForm.register("assigned_trainer_id")}>
              <option value="">No trainer assigned</option>
              {(trainersQuery.data?.items ?? []).map((t) => (
                <option key={t.id} value={t.id}>
                  {t.full_name} — {t.specialty}
                </option>
              ))}
            </Select>
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="m-start">Start Date</Label>
              <Input id="m-start" type="date" {...createForm.register("start_date")} />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="m-end">End Date (optional)</Label>
              <Input id="m-end" type="date" {...createForm.register("end_date")} />
            </div>
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="m-method">Payment Method</Label>
              <Select id="m-method" {...createForm.register("payment_method")}>
                <option value="cash">Cash</option>
                <option value="bank">Bank Transfer</option>
                <option value="card">Card</option>
              </Select>
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="m-pay-status">Initial Payment Status</Label>
              <Select id="m-pay-status" {...createForm.register("payment_status")}>
                <option value="paid">Paid</option>
                <option value="pending">Pending</option>
              </Select>
            </div>
          </div>
          <div className="flex justify-end gap-2 pt-3 border-t border-border/60">
            <Button type="button" variant="outline" onClick={() => setCreateOpen(false)}>
              Cancel
            </Button>
            <Button type="submit" disabled={createMutation.isPending}>
              {createMutation.isPending ? "Creating..." : "Create Member"}
            </Button>
          </div>
        </form>
      </Dialog>

      {/* Assign / Renew Plan Dialog */}
      <Dialog
        open={Boolean(assigningMember)}
        onClose={() => setAssigningMember(null)}
        title={`Assign / Renew Plan — ${assigningMember?.full_name ?? ""}`}
        description="Update membership tier dates and optionally record a fee transaction."
      >
        <form
          onSubmit={assignForm.handleSubmit((vals) => assignPlanMutation.mutate(vals))}
          className="space-y-4"
        >
          <div className="space-y-1.5">
            <Label htmlFor="assign-plan-select">Membership Plan</Label>
            <Select id="assign-plan-select" {...assignForm.register("membership_plan_id")}>
              <option value="">Select plan</option>
              {plans.map((p) => (
                <option key={p.id} value={p.id}>
                  {p.name} — {formatCurrency(p.price, p.gym_currency)} ({p.duration_in_days}d)
                </option>
              ))}
            </Select>
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="assign-start">Start Date</Label>
              <Input id="assign-start" type="date" {...assignForm.register("start_date")} />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="assign-end">End Date (auto if empty)</Label>
              <Input id="assign-end" type="date" {...assignForm.register("end_date")} />
            </div>
          </div>
          <label className="flex items-center gap-2.5 text-sm font-medium cursor-pointer select-none">
            <input
              type="checkbox"
              className="h-4 w-4 rounded border-border accent-primary"
              {...assignForm.register("create_payment")}
            />
            <span>Create fee payment record for this assignment</span>
          </label>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="assign-method">Method</Label>
              <Select id="assign-method" {...assignForm.register("payment_method")}>
                <option value="cash">Cash</option>
                <option value="bank">Bank Transfer</option>
                <option value="card">Card</option>
              </Select>
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="assign-status">Status</Label>
              <Select id="assign-status" {...assignForm.register("payment_status")}>
                <option value="paid">Paid</option>
                <option value="pending">Pending</option>
              </Select>
            </div>
          </div>
          <div className="flex justify-end gap-2 pt-3 border-t border-border/60">
            <Button type="button" variant="outline" onClick={() => setAssigningMember(null)}>
              Cancel
            </Button>
            <Button type="submit" disabled={assignPlanMutation.isPending}>
              {assignPlanMutation.isPending ? "Saving..." : "Assign Plan"}
            </Button>
          </div>
        </form>
      </Dialog>
    </AppShell>
  );
}

export default function GymMembersPage() {
  return (
    <Suspense
      fallback={
        <div className="flex min-h-screen items-center justify-center bg-background text-sm text-muted-foreground">
          Loading workspace...
        </div>
      }
    >
      <GymMembersContent />
    </Suspense>
  );
}
