"use client";

import { zodResolver } from "@hookform/resolvers/zod";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Building2, Pencil, Phone, Plus, Search, ShieldCheck, Trash2 } from "lucide-react";
import { useState } from "react";
import { useForm } from "react-hook-form";
import { toast } from "sonner";
import { z } from "zod";
import { AppShell } from "@/components/app-shell";
import { Avatar } from "@/components/ui/avatar";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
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
import type { GymAdminRead, GymRead, PaginatedResponse } from "@/lib/types";
import { useDebouncedValue } from "@/lib/use-debounce";

const createAdminSchema = z.object({
  username: z.string().min(3, "Username must be at least 3 characters"),
  email: z.string().email("Valid email required"),
  password: z.string().min(8, "Password must be at least 8 characters"),
  first_name: z.string().min(1, "First name required"),
  last_name: z.string().min(1, "Last name required"),
  phone: z.string(),
  gym_id: z.string().min(1, "Please select a gym"),
});

const editAdminSchema = z.object({
  first_name: z.string().min(1, "First name required"),
  last_name: z.string().min(1, "Last name required"),
  phone: z.string(),
  gym_id: z.string().min(1, "Please select a gym"),
  is_active: z.boolean(),
});

type CreateAdminValues = z.infer<typeof createAdminSchema>;
type EditAdminValues = z.infer<typeof editAdminSchema>;

export default function GymAdminsPage() {
  const queryClient = useQueryClient();
  const [search, setSearch] = useState("");
  const debouncedSearch = useDebouncedValue(search, 250);
  const [gymFilter, setGymFilter] = useState("");
  const [page, setPage] = useState(1);
  const [createOpen, setCreateOpen] = useState(false);
  const [editing, setEditing] = useState<GymAdminRead | null>(null);

  const gymsQuery = useQuery({
    queryKey: ["admin-gyms-dropdown"],
    queryFn: () =>
      apiRequest<PaginatedResponse<GymRead>>("/gyms", {
        params: { page: 1, page_size: 100 },
      }),
  });

  const adminsQuery = useQuery({
    queryKey: ["gym-admins", debouncedSearch, gymFilter, page],
    queryFn: () =>
      apiRequest<PaginatedResponse<GymAdminRead>>("/gym-admins", {
        params: { search: debouncedSearch, gym_id: gymFilter || undefined, page, page_size: 10 },
      }),
  });

  const createForm = useForm<CreateAdminValues>({
    resolver: zodResolver(createAdminSchema),
    defaultValues: {
      username: "",
      email: "",
      password: "",
      first_name: "",
      last_name: "",
      phone: "",
      gym_id: "",
    },
  });

  const editForm = useForm<EditAdminValues>({
    resolver: zodResolver(editAdminSchema),
  });

  const createMutation = useMutation({
    mutationFn: (values: CreateAdminValues) =>
      apiRequest<GymAdminRead>("/gym-admins", {
        method: "POST",
        body: JSON.stringify({ ...values, gym_id: Number(values.gym_id) }),
      }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["gym-admins"] });
      void queryClient.invalidateQueries({ queryKey: ["dashboard-stats"] });
      setCreateOpen(false);
      createForm.reset();
      toast.success("Gym admin account created.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to create gym admin");
    },
  });

  const editMutation = useMutation({
    mutationFn: (values: EditAdminValues) =>
      apiRequest<GymAdminRead>(`/gym-admins/${editing?.id}`, {
        method: "PATCH",
        body: JSON.stringify({ ...values, gym_id: Number(values.gym_id) }),
      }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["gym-admins"] });
      setEditing(null);
      toast.success("Gym admin updated.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to update gym admin");
    },
  });

  const deleteMutation = useMutation({
    mutationFn: (id: number) => apiRequest(`/gym-admins/${id}`, { method: "DELETE" }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["gym-admins"] });
      void queryClient.invalidateQueries({ queryKey: ["dashboard-stats"] });
      toast.success("Gym admin removed.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to delete gym admin");
    },
  });

  const gyms = gymsQuery.data?.items ?? [];
  const admins = adminsQuery.data?.items ?? [];

  return (
    <AppShell
      title="Gym Admin Accounts"
      subtitle="Provision and scope operators assigned to individual gym locations"
      actions={
        <Button size="sm" onClick={() => setCreateOpen(true)}>
          <Plus className="h-4 w-4" />
          Add Gym Admin
        </Button>
      }
    >
      <Card>
        <CardHeader className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 border-b border-border/60">
          <div>
            <CardTitle>Facility Administrators</CardTitle>
            <CardDescription>
              Scoped accounts have full read/write access strictly within their assigned gym
            </CardDescription>
          </div>
          <div className="flex flex-col sm:flex-row gap-3">
            <Select
              id="admin-gym-filter"
              name="gym_filter"
              aria-label="Filter by gym"
              value={gymFilter}
              onChange={(e) => {
                setGymFilter(e.target.value);
                setPage(1);
              }}
              className="sm:w-48"
            >
              <option value="">All Gyms</option>
              {gyms.map((g) => (
                <option key={g.id} value={g.id}>
                  {g.name}
                </option>
              ))}
            </Select>
            <div className="relative sm:w-64">
              <Search className="absolute left-3 top-3 h-4 w-4 text-muted-foreground" />
              <Input
                id="admin-search"
                name="search"
                aria-label="Search administrators"
                placeholder="Search name, email..."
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
          {adminsQuery.isLoading ? (
            <div className="p-6 space-y-3">
              {[...Array(4)].map((_, i) => (
                <Skeleton key={i} className="h-14 w-full rounded-xl" />
              ))}
            </div>
          ) : admins.length === 0 ? (
            <EmptyState
              icon={<ShieldCheck className="h-6 w-6" />}
              title="No gym administrators found"
              description={
                debouncedSearch || gymFilter
                  ? "No admin accounts matched the current filters."
                  : "Create a gym administrator account to delegate day-to-day facility operations."
              }
              action={
                !debouncedSearch && !gymFilter ? (
                  <Button size="sm" onClick={() => setCreateOpen(true)}>
                    <Plus className="h-4 w-4" />
                    Add Gym Admin
                  </Button>
                ) : undefined
              }
            />
          ) : (
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Administrator</TableHead>
                  <TableHead>Handle</TableHead>
                  <TableHead>Assigned Gym</TableHead>
                  <TableHead>Phone</TableHead>
                  <TableHead>Status</TableHead>
                  <TableHead className="text-right">Actions</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {admins.map((admin) => (
                  <TableRow key={admin.id}>
                    <TableCell>
                      <div className="flex items-center gap-3">
                        <Avatar name={admin.full_name} size="md" />
                        <div className="min-w-0">
                          <p className="font-semibold text-foreground">{admin.full_name}</p>
                          <p className="text-xs text-muted-foreground truncate">{admin.email}</p>
                        </div>
                      </div>
                    </TableCell>
                    <TableCell>
                      <code className="text-xs font-mono bg-muted/80 px-2 py-1 rounded-md">
                        @{admin.username}
                      </code>
                    </TableCell>
                    <TableCell>
                      <span className="inline-flex items-center gap-1.5 rounded-full border border-border bg-muted/60 px-2.5 py-0.5 text-xs font-medium text-foreground">
                        <Building2 className="h-3 w-3 text-muted-foreground" />
                        {admin.gym_name}
                      </span>
                    </TableCell>
                    <TableCell>
                      {admin.phone ? (
                        <span className="inline-flex items-center gap-1.5 text-sm text-muted-foreground">
                          <Phone className="h-3.5 w-3.5" />
                          {admin.phone}
                        </span>
                      ) : (
                        <span className="text-muted-foreground">—</span>
                      )}
                    </TableCell>
                    <TableCell>
                      <Badge variant={admin.is_active ? "success" : "secondary"} dot>
                        {admin.is_active ? "Active" : "Disabled"}
                      </Badge>
                    </TableCell>
                    <TableCell className="text-right space-x-1">
                      <Button
                        variant="ghost"
                        size="icon"
                        aria-label={`Edit ${admin.full_name}`}
                        onClick={() => {
                          setEditing(admin);
                          editForm.reset({
                            first_name: admin.first_name,
                            last_name: admin.last_name,
                            phone: admin.phone,
                            gym_id: String(admin.gym_id),
                            is_active: admin.is_active,
                          });
                        }}
                      >
                        <Pencil className="h-4 w-4" />
                      </Button>
                      <Button
                        variant="ghost"
                        size="icon"
                        aria-label={`Delete ${admin.full_name}`}
                        onClick={() => {
                          if (window.confirm(`Remove gym admin "${admin.username}"?`)) {
                            deleteMutation.mutate(admin.id);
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

          {adminsQuery.data && (
            <Pagination
              page={adminsQuery.data.page}
              totalPages={adminsQuery.data.total_pages}
              total={adminsQuery.data.total}
              onPageChange={setPage}
            />
          )}
        </CardContent>
      </Card>

      <Dialog
        open={createOpen}
        onClose={() => setCreateOpen(false)}
        title="Provision Gym Admin"
        description="Assign an operator account scoped to a single gym location."
      >
        <form
          onSubmit={createForm.handleSubmit((vals) => createMutation.mutate(vals))}
          className="space-y-4"
        >
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="create-first-name">First Name</Label>
              <Input
                id="create-first-name"
                autoComplete="given-name"
                {...createForm.register("first_name")}
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="create-last-name">Last Name</Label>
              <Input
                id="create-last-name"
                autoComplete="family-name"
                {...createForm.register("last_name")}
              />
            </div>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="create-username">Username</Label>
            <Input
              id="create-username"
              autoComplete="username"
              {...createForm.register("username")}
            />
            {createForm.formState.errors.username && (
              <p className="text-xs text-rose-500">
                {createForm.formState.errors.username.message}
              </p>
            )}
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="create-email">Email</Label>
            <Input
              id="create-email"
              type="email"
              autoComplete="email"
              {...createForm.register("email")}
            />
            {createForm.formState.errors.email && (
              <p className="text-xs text-rose-500">{createForm.formState.errors.email.message}</p>
            )}
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="create-password">Initial Password</Label>
            <Input
              id="create-password"
              type="password"
              autoComplete="new-password"
              {...createForm.register("password")}
            />
            {createForm.formState.errors.password && (
              <p className="text-xs text-rose-500">
                {createForm.formState.errors.password.message}
              </p>
            )}
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="create-gym-id">Assign Gym</Label>
              <Select id="create-gym-id" {...createForm.register("gym_id")}>
                <option value="">Select gym</option>
                {gyms.map((g) => (
                  <option key={g.id} value={g.id}>
                    {g.name}
                  </option>
                ))}
              </Select>
              {createForm.formState.errors.gym_id && (
                <p className="text-xs text-rose-500">
                  {createForm.formState.errors.gym_id.message}
                </p>
              )}
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="create-phone">Phone</Label>
              <Input id="create-phone" autoComplete="tel" {...createForm.register("phone")} />
            </div>
          </div>
          <div className="flex justify-end gap-2 pt-3 border-t border-border/60">
            <Button type="button" variant="outline" onClick={() => setCreateOpen(false)}>
              Cancel
            </Button>
            <Button type="submit" disabled={createMutation.isPending}>
              {createMutation.isPending ? "Creating..." : "Create Account"}
            </Button>
          </div>
        </form>
      </Dialog>

      <Dialog
        open={Boolean(editing)}
        onClose={() => setEditing(null)}
        title="Edit Gym Admin"
        description="Update gym assignment or toggle operator access."
      >
        <form
          onSubmit={editForm.handleSubmit((vals) => editMutation.mutate(vals))}
          className="space-y-4"
        >
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="edit-first-name">First Name</Label>
              <Input id="edit-first-name" {...editForm.register("first_name")} />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="edit-last-name">Last Name</Label>
              <Input id="edit-last-name" {...editForm.register("last_name")} />
            </div>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="edit-gym-id">Assigned Gym</Label>
            <Select id="edit-gym-id" {...editForm.register("gym_id")}>
              {gyms.map((g) => (
                <option key={g.id} value={g.id}>
                  {g.name}
                </option>
              ))}
            </Select>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="edit-phone">Phone</Label>
            <Input id="edit-phone" {...editForm.register("phone")} />
          </div>
          <label className="flex items-center gap-2.5 text-sm font-medium cursor-pointer select-none">
            <input
              type="checkbox"
              className="h-4 w-4 rounded border-border accent-primary"
              {...editForm.register("is_active")}
            />
            <span>Account Active</span>
          </label>
          <div className="flex justify-end gap-2 pt-3 border-t border-border/60">
            <Button type="button" variant="outline" onClick={() => setEditing(null)}>
              Cancel
            </Button>
            <Button type="submit" disabled={editMutation.isPending}>
              {editMutation.isPending ? "Saving..." : "Save Changes"}
            </Button>
          </div>
        </form>
      </Dialog>
    </AppShell>
  );
}
