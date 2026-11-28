"use client";

import { zodResolver } from "@hookform/resolvers/zod";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import {
  Building2,
  ClipboardList,
  DollarSign,
  MapPin,
  Pencil,
  Phone,
  Plus,
  Search,
  ShieldCheck,
  Trash2,
  Users,
} from "lucide-react";
import Link from "next/link";
import { useState } from "react";
import { useForm, useWatch } from "react-hook-form";
import { toast } from "sonner";
import { z } from "zod";
import { AppShell } from "@/components/app-shell";
import { CurrencyCombobox } from "@/components/currency-combobox";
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
import type { DashboardStatsRead, GymRead, PaginatedResponse } from "@/lib/types";
import { useDebouncedValue } from "@/lib/use-debounce";
import { formatCurrency } from "@/lib/utils";

const gymSchema = z.object({
  name: z.string().min(2, "Gym name is required"),
  address: z.string().min(3, "Address is required"),
  contact_number: z.string().min(5, "Contact number is required"),
  currency: z.string().min(3, "Currency is required").max(10),
  is_active: z.boolean(),
});

type GymFormValues = z.infer<typeof gymSchema>;

export default function SuperAdminGymsPage() {
  const queryClient = useQueryClient();
  const [search, setSearch] = useState("");
  const debouncedSearch = useDebouncedValue(search, 250);
  const [page, setPage] = useState(1);
  const [dialogOpen, setDialogOpen] = useState(false);
  const [editingGym, setEditingGym] = useState<GymRead | null>(null);

  const statsQuery = useQuery({
    queryKey: ["dashboard-stats", "super"],
    queryFn: () => apiRequest<DashboardStatsRead>("/dashboard/stats"),
  });

  const gymsQuery = useQuery({
    queryKey: ["admin-gyms", debouncedSearch, page],
    queryFn: () =>
      apiRequest<PaginatedResponse<GymRead>>("/gyms", {
        params: { search: debouncedSearch, page, page_size: 10 },
      }),
  });

  const {
    register,
    handleSubmit,
    reset,
    control,
    setValue,
    formState: { errors },
  } = useForm<GymFormValues>({
    resolver: zodResolver(gymSchema),
    defaultValues: { name: "", address: "", contact_number: "", currency: "USD", is_active: true },
  });
  const selectedCurrency = useWatch({ control, name: "currency" }) || "USD";

  const openCreate = () => {
    setEditingGym(null);
    reset({ name: "", address: "", contact_number: "", currency: "USD", is_active: true });
    setDialogOpen(true);
  };

  const openEdit = (gym: GymRead) => {
    setEditingGym(gym);
    reset({
      name: gym.name,
      address: gym.address,
      contact_number: gym.contact_number,
      currency: gym.currency || "USD",
      is_active: gym.is_active,
    });
    setDialogOpen(true);
  };

  const saveMutation = useMutation({
    mutationFn: (values: GymFormValues) =>
      editingGym
        ? apiRequest<GymRead>(`/gyms/${editingGym.id}`, {
            method: "PATCH",
            body: JSON.stringify(values),
          })
        : apiRequest<GymRead>("/gyms", {
            method: "POST",
            body: JSON.stringify(values),
          }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["admin-gyms"] });
      void queryClient.invalidateQueries({ queryKey: ["dashboard-stats"] });
      setDialogOpen(false);
      toast.success(editingGym ? "Gym updated." : "Gym created.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to save gym");
    },
  });

  const deleteMutation = useMutation({
    mutationFn: (id: number) => apiRequest(`/gyms/${id}`, { method: "DELETE" }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["admin-gyms"] });
      void queryClient.invalidateQueries({ queryKey: ["dashboard-stats"] });
      toast.success("Gym deleted.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to delete gym");
    },
  });

  const stats = statsQuery.data;
  const gyms = gymsQuery.data?.items ?? [];

  return (
    <AppShell
      title="Platform Gyms"
      subtitle="Manage registered fitness locations and tenant infrastructure across GymGrid"
      actions={
        <div className="flex flex-wrap items-center gap-2">
          <Link
            href="/admin/requests"
            className={buttonVariants({ variant: "outline", size: "sm" })}
          >
            <ClipboardList className="h-4 w-4" />
            Requests ({stats?.pending_gym_requests ?? 0})
          </Link>
          <Button size="sm" onClick={openCreate}>
            <Plus className="h-4 w-4" />
            Add Gym
          </Button>
        </div>
      }
    >
      {/* Platform Stats */}
      <MetricStrip>
        <StatCard
          label="Total Gyms"
          value={stats?.total_gyms ?? "—"}
          subtext="Registered tenant locations"
          icon={<Building2 className="h-4 w-4" />}
          accent="indigo"
        />
        <StatCard
          label="Gym Admins"
          value={stats?.total_gym_admins ?? "—"}
          subtext="Scoped facility operators"
          icon={<ShieldCheck className="h-4 w-4" />}
          accent="sky"
        />
        <StatCard
          label="Active Members"
          value={stats?.active_members ?? "—"}
          subtext={`${stats?.total_members ?? 0} total profiles`}
          icon={<Users className="h-4 w-4" />}
          accent="emerald"
        />
        <StatCard
          label="Revenue This Month"
          value={stats ? formatCurrency(stats.revenue_this_month) : "—"}
          subtext={`${stats?.pending_gym_requests ?? 0} pending onboarding requests`}
          icon={<DollarSign className="h-4 w-4" />}
          accent="amber"
        />
      </MetricStrip>

      {/* Gyms Table */}
      <Card>
        <CardHeader className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 border-b border-border/60">
          <div>
            <CardTitle>Registered Locations</CardTitle>
            <CardDescription>
              Each gym maintains isolated members, plans, lockers, and billing ledgers
            </CardDescription>
          </div>
          <div className="relative w-full sm:w-72">
            <Search className="absolute left-3 top-3 h-4 w-4 text-muted-foreground" />
            <Input
              id="admin-gym-search"
              name="search"
              aria-label="Search gyms"
              placeholder="Search gyms by name or address..."
              className="pl-9"
              value={search}
              onChange={(e) => {
                setSearch(e.target.value);
                setPage(1);
              }}
            />
          </div>
        </CardHeader>
        <CardContent className="p-0">
          {gymsQuery.isLoading ? (
            <div className="p-6 space-y-3">
              {[...Array(4)].map((_, i) => (
                <Skeleton key={i} className="h-14 w-full rounded-xl" />
              ))}
            </div>
          ) : gyms.length === 0 ? (
            <EmptyState
              icon={<Building2 className="h-6 w-6" />}
              title="No gyms found"
              description={
                debouncedSearch
                  ? "No registered gyms matched your search filter."
                  : "Get started by adding your first gym facility to the platform."
              }
              action={
                !debouncedSearch ? (
                  <Button size="sm" onClick={openCreate}>
                    <Plus className="h-4 w-4" />
                    Add First Gym
                  </Button>
                ) : undefined
              }
            />
          ) : (
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Location</TableHead>
                  <TableHead>Contact</TableHead>
                  <TableHead>Members</TableHead>
                  <TableHead>Plans</TableHead>
                  <TableHead>Lockers</TableHead>
                  <TableHead>Status</TableHead>
                  <TableHead className="text-right">Actions</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {gyms.map((gym) => (
                  <TableRow key={gym.id}>
                    <TableCell>
                      <div className="flex items-center gap-3">
                        <Avatar name={gym.name} size="md" />
                        <div className="min-w-0">
                          <p className="font-semibold text-foreground">{gym.name}</p>
                          <p className="text-xs text-muted-foreground flex items-center gap-1 mt-0.5 truncate max-w-xs">
                            <MapPin className="h-3 w-3 shrink-0" />
                            {gym.address}
                          </p>
                        </div>
                      </div>
                    </TableCell>
                    <TableCell>
                      <span className="inline-flex items-center gap-1.5 text-sm text-muted-foreground">
                        <Phone className="h-3.5 w-3.5" />
                        {gym.contact_number}
                      </span>
                    </TableCell>
                    <TableCell>
                      <span className="inline-flex items-center rounded-lg bg-muted/80 px-2.5 py-1 text-xs font-semibold tabular-nums">
                        {gym.member_count}
                      </span>
                    </TableCell>
                    <TableCell>
                      <span className="inline-flex items-center rounded-lg bg-muted/80 px-2.5 py-1 text-xs font-semibold tabular-nums">
                        {gym.plan_count}
                      </span>
                    </TableCell>
                    <TableCell>
                      <span className="inline-flex items-center rounded-lg bg-muted/80 px-2.5 py-1 text-xs font-semibold tabular-nums">
                        {gym.locker_count}
                      </span>
                    </TableCell>
                    <TableCell>
                      <Badge variant={gym.is_active ? "success" : "secondary"} dot>
                        {gym.is_active ? "Active" : "Inactive"}
                      </Badge>
                    </TableCell>
                    <TableCell className="text-right space-x-1">
                      <Button
                        variant="ghost"
                        size="icon"
                        aria-label={`Edit ${gym.name}`}
                        onClick={() => openEdit(gym)}
                      >
                        <Pencil className="h-4 w-4" />
                      </Button>
                      <Button
                        variant="ghost"
                        size="icon"
                        aria-label={`Delete ${gym.name}`}
                        onClick={() => {
                          if (window.confirm(`Delete "${gym.name}" and all its records?`)) {
                            deleteMutation.mutate(gym.id);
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
          {gymsQuery.data && (
            <Pagination
              page={gymsQuery.data.page}
              totalPages={gymsQuery.data.total_pages}
              total={gymsQuery.data.total}
              onPageChange={setPage}
            />
          )}
        </CardContent>
      </Card>

      {/* Create / Edit Dialog */}
      <Dialog
        open={dialogOpen}
        onClose={() => setDialogOpen(false)}
        title={editingGym ? "Edit Gym Facility" : "Register New Gym"}
        description="Configure location details and facility status."
      >
        <form onSubmit={handleSubmit((v) => saveMutation.mutate(v))} className="space-y-4">
          <div className="space-y-2">
            <Label htmlFor="gym-name">Gym Name</Label>
            <Input id="gym-name" placeholder="e.g. Apex Athletic Club" {...register("name")} />
            {errors.name && <p className="text-xs text-rose-500">{errors.name.message}</p>}
          </div>
          <div className="space-y-2">
            <Label htmlFor="gym-address">Address</Label>
            <Textarea
              id="gym-address"
              placeholder="Street address, suite, city..."
              rows={2}
              {...register("address")}
            />
            {errors.address && <p className="text-xs text-rose-500">{errors.address.message}</p>}
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-2">
              <Label htmlFor="gym-contact">Contact Number</Label>
              <Input
                id="gym-contact"
                placeholder="+1 (555) 234-5678"
                {...register("contact_number")}
              />
              {errors.contact_number && (
                <p className="text-xs text-rose-500">{errors.contact_number.message}</p>
              )}
            </div>
            <div className="space-y-2">
              <Label htmlFor="gym-currency">Currency</Label>
              <CurrencyCombobox
                id="gym-currency"
                value={selectedCurrency}
                onChange={(code) => setValue("currency", code, { shouldDirty: true })}
              />
            </div>
          </div>
          <label className="flex items-center gap-2.5 text-sm font-medium cursor-pointer select-none">
            <input
              type="checkbox"
              className="h-4 w-4 rounded border-border accent-primary"
              {...register("is_active")}
            />
            Active on platform directory
          </label>
          <div className="flex justify-end gap-2 pt-3 border-t border-border/60">
            <Button type="button" variant="outline" onClick={() => setDialogOpen(false)}>
              Cancel
            </Button>
            <Button type="submit" disabled={saveMutation.isPending}>
              {saveMutation.isPending ? "Saving..." : editingGym ? "Save Changes" : "Create Gym"}
            </Button>
          </div>
        </form>
      </Dialog>
    </AppShell>
  );
}
