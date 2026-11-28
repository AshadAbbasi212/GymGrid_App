"use client";

import { zodResolver } from "@hookform/resolvers/zod";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import {
  CheckCircle2,
  Package,
  Pencil,
  Plus,
  Search,
  ShoppingBag,
  Trash2,
  XCircle,
} from "lucide-react";
import { useState } from "react";
import { useForm, useWatch } from "react-hook-form";
import { toast } from "sonner";
import { z } from "zod";
import { AppShell } from "@/components/app-shell";
import { MemberCombobox } from "@/components/member-combobox";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardHeader } from "@/components/ui/card";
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
  PaginatedResponse,
  ProductCategory,
  StoreOrderRead,
  StoreOrderStatus,
  StoreProductRead,
} from "@/lib/types";
import { useDebouncedValue } from "@/lib/use-debounce";
import { cn, formatCurrency, formatDate } from "@/lib/utils";

const PRODUCT_CATEGORIES: { value: ProductCategory; label: string }[] = [
  { value: "supplement", label: "Supplements" },
  { value: "drink", label: "Drinks & Hydration" },
  { value: "snack", label: "Snacks & Bars" },
  { value: "gear", label: "Gear & Accessories" },
  { value: "other", label: "Other" },
];

const productSchema = z.object({
  name: z.string().min(2, "Product name is required").max(120),
  category: z.enum(["supplement", "drink", "snack", "gear", "other"]),
  price: z.number().min(0, "Price must be >= 0"),
  stock_quantity: z.number().int().min(0, "Stock must be >= 0"),
  description: z.string().max(500),
  is_active: z.boolean(),
});

type ProductFormValues = z.infer<typeof productSchema>;

const posOrderSchema = z.object({
  product_id: z.number().min(1, "Select a product"),
  quantity: z.number().int().min(1, "Quantity must be >= 1"),
  member_id: z.string(),
  payment_method: z.enum(["cash", "card", "bank"]),
  status: z.enum(["paid", "pending"]),
  notes: z.string().max(255),
});

type PosOrderFormValues = z.infer<typeof posOrderSchema>;

export default function GymStorePage() {
  const queryClient = useQueryClient();
  const [tab, setTab] = useState<"catalog" | "orders">("catalog");
  const [catFilter, setCatFilter] = useState("");
  const [orderStatusFilter, setOrderStatusFilter] = useState("");
  const [search, setSearch] = useState("");
  const debouncedSearch = useDebouncedValue(search, 250);
  const [prodPage, setProdPage] = useState(1);
  const [orderPage, setOrderPage] = useState(1);

  const [productDialogOpen, setProductDialogOpen] = useState(false);
  const [editingProduct, setEditingProduct] = useState<StoreProductRead | null>(null);
  const [posDialogOpen, setPosDialogOpen] = useState(false);

  const productsQuery = useQuery({
    queryKey: ["gym-store-products", debouncedSearch, catFilter, prodPage],
    queryFn: () =>
      apiRequest<PaginatedResponse<StoreProductRead>>("/store/products", {
        params: {
          search: debouncedSearch || undefined,
          category: catFilter || undefined,
          page: prodPage,
          page_size: 12,
        },
      }),
  });

  const allActiveProductsQuery = useQuery({
    queryKey: ["gym-store-products-active"],
    queryFn: () =>
      apiRequest<PaginatedResponse<StoreProductRead>>("/store/products", {
        params: { active_only: true, page: 1, page_size: 100 },
      }),
    enabled: posDialogOpen,
  });

  const ordersQuery = useQuery({
    queryKey: ["gym-store-orders", debouncedSearch, catFilter, orderStatusFilter, orderPage],
    queryFn: () =>
      apiRequest<PaginatedResponse<StoreOrderRead>>("/store/orders", {
        params: {
          search: debouncedSearch || undefined,
          category: catFilter || undefined,
          status: orderStatusFilter || undefined,
          page: orderPage,
          page_size: 12,
        },
      }),
  });

  const prodForm = useForm<ProductFormValues>({
    resolver: zodResolver(productSchema),
    defaultValues: {
      name: "",
      category: "supplement",
      price: 5,
      stock_quantity: 20,
      description: "",
      is_active: true,
    },
  });

  const posForm = useForm<PosOrderFormValues>({
    resolver: zodResolver(posOrderSchema),
    defaultValues: {
      product_id: 0,
      quantity: 1,
      member_id: "",
      payment_method: "cash",
      status: "paid",
      notes: "",
    },
  });

  const selectedPosProductId = useWatch({ control: posForm.control, name: "product_id" });
  const selectedPosQty = useWatch({ control: posForm.control, name: "quantity" }) || 1;
  const selectedPosMemberId = useWatch({ control: posForm.control, name: "member_id" }) || "";
  const activeProducts = allActiveProductsQuery.data?.items ?? productsQuery.data?.items ?? [];
  const chosenProduct = activeProducts.find((p) => p.id === Number(selectedPosProductId));
  const posPreviewTotal = chosenProduct
    ? (Number.parseFloat(chosenProduct.price) || 0) * Math.max(1, Number(selectedPosQty) || 1)
    : 0;

  const openCreateProduct = () => {
    setEditingProduct(null);
    prodForm.reset({
      name: "",
      category: "supplement",
      price: 5,
      stock_quantity: 20,
      description: "",
      is_active: true,
    });
    setProductDialogOpen(true);
  };

  const openEditProduct = (product: StoreProductRead) => {
    setEditingProduct(product);
    prodForm.reset({
      name: product.name,
      category: product.category,
      price: Number.parseFloat(product.price) || 0,
      stock_quantity: product.stock_quantity,
      description: product.description || "",
      is_active: product.is_active,
    });
    setProductDialogOpen(true);
  };

  const openPosModal = () => {
    const firstAvail = (productsQuery.data?.items ?? []).find((p) => p.is_active && p.stock_quantity > 0);
    posForm.reset({
      product_id: firstAvail?.id ?? 0,
      quantity: 1,
      member_id: "",
      payment_method: "cash",
      status: "paid",
      notes: "",
    });
    setPosDialogOpen(true);
  };

  const saveProductMutation = useMutation({
    mutationFn: (values: ProductFormValues) =>
      editingProduct
        ? apiRequest<StoreProductRead>(`/store/products/${editingProduct.id}`, {
            method: "PATCH",
            body: JSON.stringify(values),
          })
        : apiRequest<StoreProductRead>("/store/products", {
            method: "POST",
            body: JSON.stringify(values),
          }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["gym-store-products"] });
      void queryClient.invalidateQueries({ queryKey: ["gym-store-products-active"] });
      setProductDialogOpen(false);
      toast.success(editingProduct ? "Product updated." : "Product added to store.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to save product");
    },
  });

  const deleteProductMutation = useMutation({
    mutationFn: (id: number) => apiRequest(`/store/products/${id}`, { method: "DELETE" }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["gym-store-products"] });
      toast.success("Product removed.");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to delete product");
    },
  });

  const createPosOrderMutation = useMutation({
    mutationFn: (values: PosOrderFormValues) =>
      apiRequest<StoreOrderRead>("/store/orders", {
        method: "POST",
        body: JSON.stringify({
          product_id: Number(values.product_id),
          quantity: Number(values.quantity),
          member_id: values.member_id ? Number(values.member_id) : null,
          payment_method: values.payment_method,
          status: values.status,
          notes: values.notes || null,
        }),
      }),
    onSuccess: (order) => {
      void queryClient.invalidateQueries({ queryKey: ["gym-store-orders"] });
      void queryClient.invalidateQueries({ queryKey: ["gym-store-products"] });
      void queryClient.invalidateQueries({ queryKey: ["gym-monthly-report"] });
      void queryClient.invalidateQueries({ queryKey: ["dashboard-stats"] });
      setPosDialogOpen(false);
      toast.success(
        `Sale #${order.id} recorded (${formatCurrency(order.total_amount, order.gym_currency)}).`
      );
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to record purchase");
    },
  });

  const updateOrderMutation = useMutation({
    mutationFn: ({ id, status }: { id: number; status: StoreOrderStatus }) =>
      apiRequest<StoreOrderRead>(`/store/orders/${id}`, {
        method: "PATCH",
        body: JSON.stringify({ status }),
      }),
    onSuccess: (updated) => {
      void queryClient.invalidateQueries({ queryKey: ["gym-store-orders"] });
      void queryClient.invalidateQueries({ queryKey: ["gym-store-products"] });
      void queryClient.invalidateQueries({ queryKey: ["gym-monthly-report"] });
      void queryClient.invalidateQueries({ queryKey: ["dashboard-stats"] });
      toast.success(`Order #${updated.id} marked as ${updated.status}.`);
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to update order");
    },
  });

  const products = productsQuery.data?.items ?? [];
  const orders = ordersQuery.data?.items ?? [];

  return (
    <AppShell
      title="Supplements, Drinks & POS"
      subtitle="Manage nutrition stock, hydration & snacks inventory, and record front-desk or member purchases"
      actions={
        <div className="flex flex-wrap gap-2">
          <Button variant="outline" size="sm" onClick={openPosModal}>
            <ShoppingBag className="h-4 w-4" />
            Record Sale (POS)
          </Button>
          <Button size="sm" onClick={openCreateProduct}>
            <Plus className="h-4 w-4" />
            Add Product
          </Button>
        </div>
      }
    >
      <Card>
        <CardHeader className="flex flex-col lg:flex-row lg:items-center justify-between gap-4 border-b border-border/60">
          <div className="inline-flex rounded-xl bg-muted/80 p-1 border border-border/60 w-fit">
            <button
              type="button"
              onClick={() => setTab("catalog")}
              className={cn(
                "px-4 py-1.5 text-xs font-semibold rounded-lg transition-all cursor-pointer",
                tab === "catalog"
                  ? "bg-card text-foreground shadow-sm"
                  : "text-muted-foreground hover:text-foreground"
              )}
            >
              Product Catalog ({productsQuery.data?.total ?? 0})
            </button>
            <button
              type="button"
              onClick={() => setTab("orders")}
              className={cn(
                "px-4 py-1.5 text-xs font-semibold rounded-lg transition-all cursor-pointer",
                tab === "orders"
                  ? "bg-card text-foreground shadow-sm"
                  : "text-muted-foreground hover:text-foreground"
              )}
            >
              Purchases & Orders ({ordersQuery.data?.total ?? 0})
            </button>
          </div>

          <div className="flex flex-wrap items-center gap-2.5">
            <Select
              aria-label="Filter category"
              value={catFilter}
              onChange={(e) => {
                setCatFilter(e.target.value);
                setProdPage(1);
                setOrderPage(1);
              }}
              className="w-44"
            >
              <option value="">All Categories</option>
              {PRODUCT_CATEGORIES.map((c) => (
                <option key={c.value} value={c.value}>
                  {c.label}
                </option>
              ))}
            </Select>
            {tab === "orders" && (
              <Select
                aria-label="Filter order status"
                value={orderStatusFilter}
                onChange={(e) => {
                  setOrderStatusFilter(e.target.value);
                  setOrderPage(1);
                }}
                className="w-36"
              >
                <option value="">All Statuses</option>
                <option value="paid">Paid</option>
                <option value="pending">Pending</option>
                <option value="cancelled">Cancelled</option>
              </Select>
            )}
            <div className="relative w-56">
              <Search className="absolute left-3 top-3 h-4 w-4 text-muted-foreground" />
              <Input
                placeholder={tab === "catalog" ? "Search products..." : "Search orders or member..."}
                className="pl-9"
                value={search}
                onChange={(e) => {
                  setSearch(e.target.value);
                  setProdPage(1);
                  setOrderPage(1);
                }}
              />
            </div>
          </div>
        </CardHeader>

        <CardContent className="p-0">
          {tab === "catalog" ? (
            productsQuery.isLoading ? (
              <div className="p-6 space-y-3">
                {[...Array(4)].map((_, i) => (
                  <Skeleton key={i} className="h-14 w-full rounded-xl" />
                ))}
              </div>
            ) : products.length === 0 ? (
              <EmptyState
                icon={<Package className="h-6 w-6" />}
                title="No store products yet"
                description="Add protein shakes, creatine, hydration drinks, or snacks for members to purchase."
                action={
                  <Button size="sm" onClick={openCreateProduct}>
                    <Plus className="h-4 w-4" />
                    Add First Product
                  </Button>
                }
              />
            ) : (
              <>
                <Table>
                  <TableHeader>
                    <TableRow>
                      <TableHead>Product</TableHead>
                      <TableHead>Category</TableHead>
                      <TableHead>Price</TableHead>
                      <TableHead>Stock</TableHead>
                      <TableHead>Visibility</TableHead>
                      <TableHead className="text-right">Actions</TableHead>
                    </TableRow>
                  </TableHeader>
                  <TableBody>
                    {products.map((prod) => (
                      <TableRow key={prod.id}>
                        <TableCell>
                          <p className="font-semibold text-foreground">{prod.name}</p>
                          {prod.description && (
                            <p className="text-xs text-muted-foreground max-w-md truncate">
                              {prod.description}
                            </p>
                          )}
                        </TableCell>
                        <TableCell>
                          <Badge variant="secondary" className="capitalize">
                            {prod.category}
                          </Badge>
                        </TableCell>
                        <TableCell className="font-semibold tabular-nums">
                          {formatCurrency(prod.price, prod.gym_currency)}
                        </TableCell>
                        <TableCell>
                          <Badge
                            dot
                            variant={
                              prod.stock_quantity === 0
                                ? "destructive"
                                : prod.stock_quantity <= 5
                                  ? "warning"
                                  : "success"
                            }
                          >
                            {prod.stock_quantity} left
                          </Badge>
                        </TableCell>
                        <TableCell>
                          <Badge variant={prod.is_active ? "success" : "secondary"}>
                            {prod.is_active ? "Available" : "Hidden"}
                          </Badge>
                        </TableCell>
                        <TableCell className="text-right space-x-1 whitespace-nowrap">
                          <Button
                            variant="ghost"
                            size="icon"
                            aria-label={`Edit ${prod.name}`}
                            onClick={() => openEditProduct(prod)}
                          >
                            <Pencil className="h-4 w-4" />
                          </Button>
                          <Button
                            variant="ghost"
                            size="icon"
                            aria-label={`Delete ${prod.name}`}
                            onClick={() => {
                              if (window.confirm(`Delete "${prod.name}" from catalog?`)) {
                                deleteProductMutation.mutate(prod.id);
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
                {productsQuery.data && (
                  <Pagination
                    page={productsQuery.data.page}
                    totalPages={productsQuery.data.total_pages}
                    total={productsQuery.data.total}
                    onPageChange={setProdPage}
                  />
                )}
              </>
            )
          ) : ordersQuery.isLoading ? (
            <div className="p-6 space-y-3">
              {[...Array(4)].map((_, i) => (
                <Skeleton key={i} className="h-14 w-full rounded-xl" />
              ))}
            </div>
          ) : orders.length === 0 ? (
            <EmptyState
              icon={<ShoppingBag className="h-6 w-6" />}
              title="No product orders yet"
              description="Purchases from members or front-desk POS checkouts will appear here."
              action={
                <Button size="sm" onClick={openPosModal}>
                  <ShoppingBag className="h-4 w-4" />
                  Record Sale
                </Button>
              }
            />
          ) : (
            <>
              <Table>
                <TableHeader>
                  <TableRow>
                    <TableHead>Date</TableHead>
                    <TableHead>Item</TableHead>
                    <TableHead>Customer</TableHead>
                    <TableHead>Qty × Unit</TableHead>
                    <TableHead>Total</TableHead>
                    <TableHead>Method</TableHead>
                    <TableHead>Status</TableHead>
                    <TableHead className="text-right">Actions</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {orders.map((ord) => (
                    <TableRow key={ord.id}>
                      <TableCell className="tabular-nums whitespace-nowrap">
                        {formatDate(ord.purchased_at)}
                      </TableCell>
                      <TableCell>
                        <p className="font-semibold text-foreground">{ord.product_name}</p>
                        <p className="text-xs text-muted-foreground capitalize">
                          {ord.product_category}
                        </p>
                      </TableCell>
                      <TableCell>
                        {ord.member_name ? (
                          <div>
                            <p className="font-medium">{ord.member_name}</p>
                            <p className="text-xs text-muted-foreground">{ord.member_email}</p>
                          </div>
                        ) : (
                          <span className="text-xs text-muted-foreground">Walk-In Customer</span>
                        )}
                      </TableCell>
                      <TableCell className="tabular-nums text-xs text-muted-foreground">
                        {ord.quantity} × {formatCurrency(ord.unit_price, ord.gym_currency)}
                      </TableCell>
                      <TableCell className="font-semibold tabular-nums">
                        {formatCurrency(ord.total_amount, ord.gym_currency)}
                      </TableCell>
                      <TableCell className="capitalize text-xs text-muted-foreground">
                        {ord.payment_method}
                      </TableCell>
                      <TableCell>
                        <Badge
                          dot
                          variant={
                            ord.status === "paid"
                              ? "success"
                              : ord.status === "pending"
                                ? "warning"
                                : "destructive"
                          }
                        >
                          {ord.status}
                        </Badge>
                      </TableCell>
                      <TableCell className="text-right space-x-1 whitespace-nowrap">
                        {ord.status !== "paid" && (
                          <Button
                            size="sm"
                            variant="outline"
                            onClick={() => updateOrderMutation.mutate({ id: ord.id, status: "paid" })}
                            disabled={updateOrderMutation.isPending}
                          >
                            <CheckCircle2 className="h-3.5 w-3.5 text-emerald-600" />
                            Mark Paid
                          </Button>
                        )}
                        {ord.status !== "cancelled" && (
                          <Button
                            size="sm"
                            variant="ghost"
                            onClick={() => {
                              if (
                                window.confirm(
                                  `Cancel order #${ord.id} and restore ${ord.quantity} unit(s) back to stock?`
                                )
                              ) {
                                updateOrderMutation.mutate({ id: ord.id, status: "cancelled" });
                              }
                            }}
                            disabled={updateOrderMutation.isPending}
                          >
                            <XCircle className="h-3.5 w-3.5 text-rose-500" />
                            Cancel
                          </Button>
                        )}
                      </TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
              {ordersQuery.data && (
                <Pagination
                  page={ordersQuery.data.page}
                  totalPages={ordersQuery.data.total_pages}
                  total={ordersQuery.data.total}
                  onPageChange={setOrderPage}
                />
              )}
            </>
          )}
        </CardContent>
      </Card>

      {/* Add / Edit Product Dialog */}
      <Dialog
        open={productDialogOpen}
        onClose={() => setProductDialogOpen(false)}
        title={editingProduct ? "Edit Store Item" : "Add Supplement / Drink / Snack"}
        description="Configure pricing, inventory stock, and member shop availability."
      >
        <form
          onSubmit={prodForm.handleSubmit((v) => saveProductMutation.mutate(v))}
          className="space-y-4"
        >
          <div className="space-y-1.5">
            <Label htmlFor="prod-name">Product Name</Label>
            <Input
              id="prod-name"
              placeholder="e.g. Whey Isolate Shake, Electrolyte Drink, Protein Bar"
              {...prodForm.register("name")}
            />
            {prodForm.formState.errors.name && (
              <p className="text-xs text-rose-500">{prodForm.formState.errors.name.message}</p>
            )}
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="prod-category">Category</Label>
              <Select id="prod-category" {...prodForm.register("category")}>
                {PRODUCT_CATEGORIES.map((c) => (
                  <option key={c.value} value={c.value}>
                    {c.label}
                  </option>
                ))}
              </Select>
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="prod-price">Price</Label>
              <Input
                id="prod-price"
                type="number"
                step="0.01"
                min="0"
                {...prodForm.register("price", { valueAsNumber: true })}
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="prod-stock">Stock Qty</Label>
              <Input
                id="prod-stock"
                type="number"
                min="0"
                {...prodForm.register("stock_quantity", { valueAsNumber: true })}
              />
            </div>
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="prod-desc">Description (optional)</Label>
            <Textarea
              id="prod-desc"
              rows={2}
              placeholder="Serving size, flavor, or nutrition highlights..."
              {...prodForm.register("description")}
            />
          </div>

          <label className="flex items-center gap-2.5 text-sm font-medium cursor-pointer select-none">
            <input
              type="checkbox"
              className="h-4 w-4 rounded border-border accent-primary"
              {...prodForm.register("is_active")}
            />
            Visible for members to buy in the shop
          </label>

          <div className="flex justify-end gap-2 pt-3 border-t border-border">
            <Button type="button" variant="outline" onClick={() => setProductDialogOpen(false)}>
              Cancel
            </Button>
            <Button type="submit" disabled={saveProductMutation.isPending}>
              {saveProductMutation.isPending
                ? "Saving..."
                : editingProduct
                  ? "Save Changes"
                  : "Add Product"}
            </Button>
          </div>
        </form>
      </Dialog>

      {/* POS Sale Dialog */}
      <Dialog
        open={posDialogOpen}
        onClose={() => setPosDialogOpen(false)}
        title="Record Counter / Member Purchase"
        description="Log supplement, drink, or snack sales directly into revenue reports and update inventory."
      >
        <form
          onSubmit={posForm.handleSubmit((v) => createPosOrderMutation.mutate(v))}
          className="space-y-4"
        >
          <div className="space-y-1.5">
            <Label htmlFor="pos-product">Select Item</Label>
            <Select id="pos-product" {...posForm.register("product_id", { valueAsNumber: true })}>
              <option value={0}>Choose product...</option>
              {activeProducts.map((p) => (
                <option key={p.id} value={p.id} disabled={p.stock_quantity === 0}>
                  {p.name} — {formatCurrency(p.price, p.gym_currency)} ({p.stock_quantity} left)
                </option>
              ))}
            </Select>
            {posForm.formState.errors.product_id && (
              <p className="text-xs text-rose-500">
                {posForm.formState.errors.product_id.message}
              </p>
            )}
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="pos-member">Member (optional — leave blank for walk-in)</Label>
            <MemberCombobox
              id="pos-member"
              value={selectedPosMemberId}
              onChange={(id) => posForm.setValue("member_id", id)}
              placeholder="Search member or leave blank..."
            />
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="pos-qty">Quantity</Label>
              <Input
                id="pos-qty"
                type="number"
                min="1"
                max={chosenProduct?.stock_quantity || 500}
                {...posForm.register("quantity", { valueAsNumber: true })}
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="pos-method">Method</Label>
              <Select id="pos-method" {...posForm.register("payment_method")}>
                <option value="cash">Cash</option>
                <option value="card">Card</option>
                <option value="bank">Bank Transfer</option>
              </Select>
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="pos-status">Status</Label>
              <Select id="pos-status" {...posForm.register("status")}>
                <option value="paid">Paid</option>
                <option value="pending">Pending</option>
              </Select>
            </div>
          </div>

          <div className="rounded-xl border border-border bg-muted/50 px-4 py-3 flex items-center justify-between text-sm">
            <span className="text-muted-foreground">Order Total</span>
            <span className="font-display text-lg font-bold tabular-nums">
              {formatCurrency(posPreviewTotal, chosenProduct?.gym_currency || "USD")}
            </span>
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="pos-notes">Notes (optional)</Label>
            <Input id="pos-notes" placeholder="e.g. Chocolate flavor" {...posForm.register("notes")} />
          </div>

          <div className="flex justify-end gap-2 pt-3 border-t border-border">
            <Button type="button" variant="outline" onClick={() => setPosDialogOpen(false)}>
              Cancel
            </Button>
            <Button type="submit" disabled={createPosOrderMutation.isPending}>
              {createPosOrderMutation.isPending ? "Recording..." : "Complete Sale"}
            </Button>
          </div>
        </form>
      </Dialog>
    </AppShell>
  );
}
