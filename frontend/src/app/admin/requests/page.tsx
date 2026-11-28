"use client";

import { zodResolver } from "@hookform/resolvers/zod";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Check, ClipboardList, Mail, Phone, Rocket, Search, X } from "lucide-react";
import { useState } from "react";
import { useForm, useWatch } from "react-hook-form";
import { toast } from "sonner";
import { z } from "zod";
import { AppShell } from "@/components/app-shell";
import { CurrencyCombobox } from "@/components/currency-combobox";
import { Avatar } from "@/components/ui/avatar";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Dialog } from "@/components/ui/dialog";
import { EmptyState } from "@/components/ui/empty-state";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Pagination } from "@/components/ui/pagination";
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
  GymRequestProvisionResponse,
  GymRequestRead,
  PaginatedResponse,
  RequestStatus,
} from "@/lib/types";
import { useDebouncedValue } from "@/lib/use-debounce";
import { cn, formatDate } from "@/lib/utils";

const provisionSchema = z.object({
  gym_name: z.string().min(2, "Gym name is required"),
  gym_address: z.string().min(3, "Address is required"),
  gym_contact_number: z.string().min(5, "Contact number is required"),
  currency: z.string().min(3).max(10),
  admin_first_name: z.string().min(1, "First name required"),
  admin_last_name: z.string().min(1, "Last name required"),
  admin_username: z.string().min(3, "Username must be at least 3 chars"),
  admin_email: z.string().email("Valid admin email required"),
  admin_password: z.string().min(8, "Password must be at least 8 chars"),
  admin_phone: z.string().max(20),
});

type ProvisionValues = z.infer<typeof provisionSchema>;

const STATUS_TABS: { label: string; value: string }[] = [
  { label: "All", value: "" },
  { label: "Pending", value: "pending" },
  { label: "Approved", value: "approved" },
  { label: "Rejected", value: "rejected" },
];

export default function GymRequestsPage() {
  const queryClient = useQueryClient();
  const [search, setSearch] = useState("");
  const debouncedSearch = useDebouncedValue(search, 250);
  const [statusFilter, setStatusFilter] = useState<string>("");
  const [page, setPage] = useState(1);
  const [provisioningReq, setProvisioningReq] = useState<GymRequestRead | null>(null);

  const provisionForm = useForm<ProvisionValues>({
    resolver: zodResolver(provisionSchema),
    defaultValues: {
      gym_name: "",
      gym_address: "",
      gym_contact_number: "",
      currency: "USD",
      admin_first_name: "",
      admin_last_name: "",
      admin_username: "",
      admin_email: "",
      admin_password: "",
      admin_phone: "",
    },
  });
  const provCurrency = useWatch({ control: provisionForm.control, name: "currency" }) || "USD";

  const openProvisionModal = (req: GymRequestRead) => {
    const parts = req.name.trim().split(/\s+/);
    const first = parts[0] || "Gym";
    const last = parts.slice(1).join(" ") || "Admin";
    const slug = req.name
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, "_")
      .replace(/^_|_$/g, "")
      .slice(0, 18);
    setProvisioningReq(req);
    provisionForm.reset({
      gym_name: `${req.name} Studio`,
      gym_address: "",
      gym_contact_number: req.phone,
      currency: "USD",
      admin_first_name: first,
      admin_last_name: last,
      admin_username: `admin_${slug || req.id}`,
      admin_email: req.email,
      admin_password: "",
      admin_phone: req.phone,
    });
  };

  const requestsQuery = useQuery({
    queryKey: ["gym-requests", debouncedSearch, statusFilter, page],
    queryFn: () =>
      apiRequest<PaginatedResponse<GymRequestRead>>("/gym-requests", {
        params: {
          search: debouncedSearch,
          status: statusFilter || undefined,
          page,
          page_size: 10,
        },
      }),
  });

  const updateMutation = useMutation({
    mutationFn: ({ id, status }: { id: number; status: RequestStatus }) =>
      apiRequest<GymRequestRead>(`/gym-requests/${id}`, {
        method: "PATCH",
        body: JSON.stringify({ status }),
      }),
    onSuccess: (updated) => {
      void queryClient.invalidateQueries({ queryKey: ["gym-requests"] });
      void queryClient.invalidateQueries({ queryKey: ["dashboard-stats"] });
      toast.success(`Request marked as ${updated.status}.`);
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to update request");
    },
  });

  const provisionMutation = useMutation({
    mutationFn: ({ id, values }: { id: number; values: ProvisionValues }) =>
      apiRequest<GymRequestProvisionResponse>(`/gym-requests/${id}/provision`, {
        method: "POST",
        body: JSON.stringify(values),
      }),
    onSuccess: (res) => {
      void queryClient.invalidateQueries({ queryKey: ["gym-requests"] });
      void queryClient.invalidateQueries({ queryKey: ["admin-gyms"] });
      void queryClient.invalidateQueries({ queryKey: ["admin-gym-admins"] });
      void queryClient.invalidateQueries({ queryKey: ["dashboard-stats"] });
      setProvisioningReq(null);
      toast.success(`Provisioned ${res.gym.name} and admin @${res.gym_admin.username}.`);
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to provision gym");
    },
  });

  const requests = requestsQuery.data?.items ?? [];

  return (
    <AppShell
      title="Gym Onboarding Requests"
      subtitle="Review and triage partnership applications submitted by prospective gym owners"
    >
      <Card>
        <CardHeader className="flex flex-col lg:flex-row lg:items-center justify-between gap-4 border-b border-border/60">
          <div>
            <CardTitle>Submitted Applications</CardTitle>
            <CardDescription>
              Approve qualified facilities or archive declined inquiries
            </CardDescription>
          </div>
          <div className="flex flex-col sm:flex-row sm:items-center gap-3">
            <div className="inline-flex rounded-xl bg-muted/80 p-1 border border-border/60">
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
            <div className="relative sm:w-64">
              <Search className="absolute left-3 top-3 h-4 w-4 text-muted-foreground" />
              <Input
                id="requests-search"
                name="search"
                aria-label="Search requests"
                placeholder="Search contact or message..."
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
          {requestsQuery.isLoading ? (
            <div className="p-6 space-y-3">
              {[...Array(4)].map((_, i) => (
                <Skeleton key={i} className="h-16 w-full rounded-xl" />
              ))}
            </div>
          ) : requests.length === 0 ? (
            <EmptyState
              icon={<ClipboardList className="h-6 w-6" />}
              title="No onboarding requests"
              description={
                statusFilter || debouncedSearch
                  ? "No applications match the active filter criteria."
                  : "Incoming gym partnership inquiries will appear here for review."
              }
            />
          ) : (
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Applicant</TableHead>
                  <TableHead>Inquiry Details</TableHead>
                  <TableHead>Submitted</TableHead>
                  <TableHead>Status</TableHead>
                  <TableHead className="text-right">Decision</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {requests.map((req) => (
                  <TableRow key={req.id}>
                    <TableCell>
                      <div className="flex items-center gap-3">
                        <Avatar name={req.name} size="md" />
                        <div className="min-w-0">
                          <p className="font-semibold text-foreground">{req.name}</p>
                          <div className="flex flex-wrap items-center gap-x-3 gap-y-0.5 text-xs text-muted-foreground mt-0.5">
                            <span className="inline-flex items-center gap-1">
                              <Mail className="h-3 w-3" />
                              {req.email}
                            </span>
                            {req.phone && (
                              <span className="inline-flex items-center gap-1">
                                <Phone className="h-3 w-3" />
                                {req.phone}
                              </span>
                            )}
                          </div>
                        </div>
                      </div>
                    </TableCell>
                    <TableCell className="max-w-sm">
                      <p className="text-sm text-muted-foreground line-clamp-2 leading-relaxed">
                        {req.message}
                      </p>
                    </TableCell>
                    <TableCell className="text-sm text-muted-foreground whitespace-nowrap">
                      {formatDate(req.created_at)}
                    </TableCell>
                    <TableCell>
                      <Badge
                        dot
                        variant={
                          req.status === "approved"
                            ? "success"
                            : req.status === "rejected"
                              ? "destructive"
                              : "warning"
                        }
                      >
                        {req.status}
                      </Badge>
                    </TableCell>
                    <TableCell className="text-right space-x-1.5 whitespace-nowrap">
                      {req.status !== "approved" && (
                        <Button
                          size="sm"
                          onClick={() => openProvisionModal(req)}
                          aria-label={`Provision gym for ${req.name}`}
                        >
                          <Rocket className="h-3.5 w-3.5" />
                          Provision
                        </Button>
                      )}
                      <Button
                        size="sm"
                        variant={req.status === "approved" ? "secondary" : "outline"}
                        disabled={req.status === "approved" || updateMutation.isPending}
                        aria-label={`Approve request from ${req.name}`}
                        onClick={() => updateMutation.mutate({ id: req.id, status: "approved" })}
                      >
                        <Check className="h-3.5 w-3.5 text-emerald-600" />
                        Approve
                      </Button>
                      <Button
                        size="sm"
                        variant="ghost"
                        disabled={req.status === "rejected" || updateMutation.isPending}
                        aria-label={`Reject request from ${req.name}`}
                        onClick={() => updateMutation.mutate({ id: req.id, status: "rejected" })}
                      >
                        <X className="h-3.5 w-3.5 text-rose-500" />
                        Reject
                      </Button>
                    </TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          )}
          {requestsQuery.data && (
            <Pagination
              page={requestsQuery.data.page}
              totalPages={requestsQuery.data.total_pages}
              total={requestsQuery.data.total}
              onPageChange={setPage}
            />
          )}
        </CardContent>
      </Card>

      <Dialog
        open={Boolean(provisioningReq)}
        onClose={() => setProvisioningReq(null)}
        title="Approve & Provision Gym + Admin"
        description="Creates the gym tenant, assigns a primary Gym Admin login, and approves this request."
        className="max-w-xl"
      >
        <form
          onSubmit={provisionForm.handleSubmit((values) => {
            if (!provisioningReq) return;
            provisionMutation.mutate({ id: provisioningReq.id, values });
          })}
          className="space-y-4 max-h-[75vh] overflow-y-auto pr-1"
        >
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="prov-gym-name">Gym Name</Label>
              <Input id="prov-gym-name" {...provisionForm.register("gym_name")} />
              {provisionForm.formState.errors.gym_name && (
                <p className="text-xs text-rose-500">
                  {provisionForm.formState.errors.gym_name.message}
                </p>
              )}
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="prov-currency">Currency</Label>
              <CurrencyCombobox
                id="prov-currency"
                value={provCurrency}
                onChange={(code) => provisionForm.setValue("currency", code, { shouldDirty: true })}
              />
            </div>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="prov-gym-address">Gym Address</Label>
            <Textarea id="prov-gym-address" rows={2} {...provisionForm.register("gym_address")} />
            {provisionForm.formState.errors.gym_address && (
              <p className="text-xs text-rose-500">
                {provisionForm.formState.errors.gym_address.message}
              </p>
            )}
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="prov-contact">Gym Contact</Label>
              <Input id="prov-contact" {...provisionForm.register("gym_contact_number")} />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="prov-admin-phone">Admin Phone</Label>
              <Input id="prov-admin-phone" {...provisionForm.register("admin_phone")} />
            </div>
          </div>
          <div className="grid grid-cols-2 gap-3 border-t border-border pt-3">
            <div className="space-y-1.5">
              <Label htmlFor="prov-first">Admin First Name</Label>
              <Input id="prov-first" {...provisionForm.register("admin_first_name")} />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="prov-last">Admin Last Name</Label>
              <Input id="prov-last" {...provisionForm.register("admin_last_name")} />
            </div>
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="prov-user">Admin Username</Label>
              <Input id="prov-user" {...provisionForm.register("admin_username")} />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="prov-email">Admin Email</Label>
              <Input id="prov-email" type="email" {...provisionForm.register("admin_email")} />
            </div>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="prov-pass">Temporary Password (min 8 chars)</Label>
            <Input
              id="prov-pass"
              type="password"
              autoComplete="new-password"
              {...provisionForm.register("admin_password")}
            />
            {provisionForm.formState.errors.admin_password && (
              <p className="text-xs text-rose-500">
                {provisionForm.formState.errors.admin_password.message}
              </p>
            )}
          </div>
          <div className="flex justify-end gap-2 pt-3 border-t border-border">
            <Button type="button" variant="outline" onClick={() => setProvisioningReq(null)}>
              Cancel
            </Button>
            <Button type="submit" disabled={provisionMutation.isPending}>
              {provisionMutation.isPending ? "Provisioning..." : "Approve & Provision"}
            </Button>
          </div>
        </form>
      </Dialog>
    </AppShell>
  );
}
