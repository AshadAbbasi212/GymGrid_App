"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Coffee, Cookie, Dumbbell, Package, Search, ShoppingBag } from "lucide-react";
import { useRouter } from "next/navigation";
import { useEffect, useState } from "react";
import { toast } from "sonner";
import { AppShell } from "@/components/app-shell";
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
import type {
  MemberSelfProfileRead,
  PaginatedResponse,
  PaymentMethod,
  ProductCategory,
  StoreOrderRead,
  StoreProductRead,
} from "@/lib/types";
import { useDebouncedValue } from "@/lib/use-debounce";
import { cn, formatCurrency, formatDate } from "@/lib/utils";

const CATEGORY_TABS: { value: "" | ProductCategory; label: string }[] = [
  { value: "", label: "All Items" },
  { value: "supplement", label: "Supplements" },
  { value: "drink", label: "Drinks" },
  { value: "snack", label: "Snacks" },
  { value: "gear", label: "Gear" },
];

function CategoryIcon({ category }: { category: ProductCategory }) {
  if (category === "drink") return <Coffee className="h-4 w-4 text-muted-foreground" />;
  if (category === "snack") return <Cookie className="h-4 w-4 text-muted-foreground" />;
  if (category === "gear") return <Dumbbell className="h-4 w-4 text-muted-foreground" />;
  return <Package className="h-4 w-4 text-muted-foreground" />;
}

export default function MemberShopPage() {
  const router = useRouter();
  const queryClient = useQueryClient();
  const [category, setCategory] = useState<"" | ProductCategory>("");
  const [search, setSearch] = useState("");
  const debouncedSearch = useDebouncedValue(search, 250);
  const [ordersPage, setOrdersPage] = useState(1);

  const [buyingProduct, setBuyingProduct] = useState<StoreProductRead | null>(null);
  const [quantity, setQuantity] = useState(1);
  const [paymentMethod, setPaymentMethod] = useState<PaymentMethod>("card");
  const [notes, setNotes] = useState("");

  const profileQuery = useQuery({
    queryKey: ["member-me"],
    queryFn: () => apiRequest<MemberSelfProfileRead>("/member/me"),
  });

  useEffect(() => {
    if (profileQuery.data && !profileQuery.data.member) {
      router.replace("/onboarding");
    }
  }, [profileQuery.data, router]);

  const productsQuery = useQuery({
    queryKey: ["member-shop-products", category, debouncedSearch],
    queryFn: () =>
      apiRequest<PaginatedResponse<StoreProductRead>>("/store/products", {
        params: {
          category: category || undefined,
          search: debouncedSearch || undefined,
          active_only: true,
          page: 1,
          page_size: 48,
        },
      }),
    enabled: Boolean(profileQuery.data?.member),
  });

  const ordersQuery = useQuery({
    queryKey: ["member-shop-orders", ordersPage],
    queryFn: () =>
      apiRequest<PaginatedResponse<StoreOrderRead>>("/store/orders", {
        params: { page: ordersPage, page_size: 8 },
      }),
    enabled: Boolean(profileQuery.data?.member),
  });

  const buyMutation = useMutation({
    mutationFn: () => {
      if (!buyingProduct) throw new Error("No product selected");
      return apiRequest<StoreOrderRead>("/store/orders", {
        method: "POST",
        body: JSON.stringify({
          product_id: buyingProduct.id,
          quantity,
          payment_method: paymentMethod,
          notes: notes.trim() || null,
        }),
      });
    },
    onSuccess: (order) => {
      void queryClient.invalidateQueries({ queryKey: ["member-shop-products"] });
      void queryClient.invalidateQueries({ queryKey: ["member-shop-orders"] });
      setBuyingProduct(null);
      setQuantity(1);
      setNotes("");
      toast.success(
        order.status === "paid"
          ? `Purchased ${order.quantity}× ${order.product_name}!`
          : `Order reserved (${order.quantity}× ${order.product_name}) — please pay at front desk.`
      );
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Purchase failed");
    },
  });

  const member = profileQuery.data?.member;
  const products = productsQuery.data?.items ?? [];
  const orders = ordersQuery.data?.items ?? [];
  const orderTotal = buyingProduct
    ? (Number.parseFloat(buyingProduct.price) || 0) * Math.max(1, quantity)
    : 0;

  return (
    <AppShell
      title="Supplements, Drinks & Snacks"
      subtitle={
        member
          ? `Order pre-workout, protein shakes, hydration, and snacks at ${member.gym_name}`
          : "Order gym supplements, drinks, and snacks"
      }
    >
      {/* Catalog Section */}
      <Card>
        <CardHeader className="flex flex-col lg:flex-row lg:items-center justify-between gap-4 border-b border-border/60">
          <div className="flex flex-wrap gap-1 rounded-xl bg-muted/80 p-1 border border-border/60 w-fit">
            {CATEGORY_TABS.map((t) => (
              <button
                key={t.label}
                type="button"
                onClick={() => setCategory(t.value)}
                className={cn(
                  "px-3 py-1.5 text-xs font-semibold rounded-lg transition-all cursor-pointer",
                  category === t.value
                    ? "bg-card text-foreground shadow-sm"
                    : "text-muted-foreground hover:text-foreground"
                )}
              >
                {t.label}
              </button>
            ))}
          </div>
          <div className="relative w-full lg:w-64">
            <Search className="absolute left-3 top-3 h-4 w-4 text-muted-foreground" />
            <Input
              placeholder="Search shakes, drinks, bars..."
              className="pl-9"
              value={search}
              onChange={(e) => setSearch(e.target.value)}
            />
          </div>
        </CardHeader>

        <CardContent className="pt-6">
          {productsQuery.isLoading || profileQuery.isLoading ? (
            <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
              {[...Array(6)].map((_, i) => (
                <Skeleton key={i} className="h-44 rounded-2xl" />
              ))}
            </div>
          ) : products.length === 0 ? (
            <EmptyState
              icon={<ShoppingBag className="h-6 w-6" />}
              title="No products available right now"
              description="Your gym has not stocked matching supplements, drinks, or snacks yet."
            />
          ) : (
            <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
              {products.map((p) => {
                const outOfStock = p.stock_quantity <= 0;
                return (
                  <div
                    key={p.id}
                    className="flex flex-col justify-between rounded-2xl border border-border bg-card p-5 transition-colors hover:border-foreground/30"
                  >
                    <div className="space-y-3">
                      <div className="flex items-start justify-between gap-2">
                        <Badge variant="secondary" className="capitalize inline-flex items-center gap-1.5">
                          <CategoryIcon category={p.category} />
                          {p.category}
                        </Badge>
                        <Badge
                          dot
                          variant={
                            outOfStock
                              ? "destructive"
                              : p.stock_quantity <= 5
                                ? "warning"
                                : "success"
                          }
                        >
                          {outOfStock ? "Out of stock" : `${p.stock_quantity} left`}
                        </Badge>
                      </div>
                      <div>
                        <h3 className="font-semibold text-base text-foreground">{p.name}</h3>
                        <p className="mt-1 text-xs text-muted-foreground leading-relaxed line-clamp-2">
                          {p.description || "Available for front-desk pickup at your club."}
                        </p>
                      </div>
                    </div>

                    <div className="mt-5 flex items-center justify-between gap-3 pt-4 border-t border-border/70">
                      <span className="font-display text-xl font-bold tabular-nums">
                        {formatCurrency(p.price, p.gym_currency)}
                      </span>
                      <Button
                        size="sm"
                        disabled={outOfStock}
                        onClick={() => {
                          setBuyingProduct(p);
                          setQuantity(1);
                          setPaymentMethod("card");
                          setNotes("");
                        }}
                      >
                        <ShoppingBag className="h-3.5 w-3.5" />
                        {outOfStock ? "Sold Out" : "Buy Now"}
                      </Button>
                    </div>
                  </div>
                );
              })}
            </div>
          )}
        </CardContent>
      </Card>

      {/* Member Purchase History */}
      <Card>
        <CardHeader className="border-b border-border/70">
          <CardTitle className="text-base">My Supplement & Snack Orders</CardTitle>
          <CardDescription>Your recent purchases and desk pickup status</CardDescription>
        </CardHeader>
        <CardContent className="p-0">
          {ordersQuery.isLoading ? (
            <div className="p-6 space-y-3">
              {[...Array(3)].map((_, i) => (
                <Skeleton key={i} className="h-12 w-full rounded-xl" />
              ))}
            </div>
          ) : orders.length === 0 ? (
            <div className="p-6">
              <EmptyState
                icon={ShoppingBag}
                title="No store purchases yet"
                description="Order a protein shake, drink, or snack above and pick it up at reception."
              />
            </div>
          ) : (
            <>
              <Table>
                <TableHeader>
                  <TableRow>
                    <TableHead>Date</TableHead>
                    <TableHead>Item</TableHead>
                    <TableHead>Qty</TableHead>
                    <TableHead>Total</TableHead>
                    <TableHead>Method</TableHead>
                    <TableHead className="text-right">Status</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {orders.map((ord) => (
                    <TableRow key={ord.id}>
                      <TableCell className="tabular-nums">{formatDate(ord.purchased_at)}</TableCell>
                      <TableCell>
                        <p className="font-semibold">{ord.product_name}</p>
                        <p className="text-xs text-muted-foreground capitalize">
                          {ord.product_category}
                        </p>
                      </TableCell>
                      <TableCell className="tabular-nums">{ord.quantity}</TableCell>
                      <TableCell className="font-semibold tabular-nums">
                        {formatCurrency(ord.total_amount, ord.gym_currency)}
                      </TableCell>
                      <TableCell className="capitalize">{ord.payment_method}</TableCell>
                      <TableCell className="text-right">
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
                          {ord.status === "pending" ? "Pay at Desk" : ord.status}
                        </Badge>
                      </TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
              {ordersQuery.data && ordersQuery.data.total_pages > 1 && (
                <Pagination
                  page={ordersQuery.data.page}
                  totalPages={ordersQuery.data.total_pages}
                  total={ordersQuery.data.total}
                  onPageChange={setOrdersPage}
                />
              )}
            </>
          )}
        </CardContent>
      </Card>

      {/* Buy Checkout Dialog */}
      <Dialog
        open={Boolean(buyingProduct)}
        onClose={() => setBuyingProduct(null)}
        title={buyingProduct ? `Buy ${buyingProduct.name}` : "Complete Purchase"}
        description={
          buyingProduct
            ? `${formatCurrency(buyingProduct.price, buyingProduct.gym_currency)} each · ${buyingProduct.stock_quantity} available`
            : ""
        }
      >
        {buyingProduct && (
          <div className="space-y-4">
            <div className="grid grid-cols-2 gap-3">
              <div className="space-y-1.5">
                <Label htmlFor="buy-qty">Quantity</Label>
                <Input
                  id="buy-qty"
                  type="number"
                  min={1}
                  max={buyingProduct.stock_quantity}
                  value={quantity}
                  onChange={(e) =>
                    setQuantity(
                      Math.max(1, Math.min(buyingProduct.stock_quantity, Number(e.target.value) || 1))
                    )
                  }
                />
              </div>
              <div className="space-y-1.5">
                <Label htmlFor="buy-method">Payment Method</Label>
                <Select
                  id="buy-method"
                  value={paymentMethod}
                  onChange={(e) => setPaymentMethod(e.target.value as PaymentMethod)}
                >
                  <option value="card">Card (Instant Paid)</option>
                  <option value="cash">Cash (Pay at Front Desk)</option>
                  <option value="bank">Bank Transfer (Pending)</option>
                </Select>
              </div>
            </div>

            <div className="space-y-1.5">
              <Label htmlFor="buy-notes">Pickup Notes (optional)</Label>
              <Input
                id="buy-notes"
                placeholder="e.g. Chilled, vanilla flavor..."
                value={notes}
                onChange={(e) => setNotes(e.target.value)}
              />
            </div>

            <div className="rounded-xl border border-border bg-muted/50 px-4 py-3 flex items-center justify-between">
              <span className="text-sm text-muted-foreground">Total Amount</span>
              <span className="font-display text-xl font-bold tabular-nums">
                {formatCurrency(orderTotal, buyingProduct.gym_currency)}
              </span>
            </div>

            <div className="flex justify-end gap-2 pt-3 border-t border-border">
              <Button type="button" variant="outline" onClick={() => setBuyingProduct(null)}>
                Cancel
              </Button>
              <Button
                type="button"
                disabled={buyMutation.isPending}
                onClick={() => buyMutation.mutate()}
              >
                {buyMutation.isPending ? "Processing..." : "Confirm Purchase"}
              </Button>
            </div>
          </div>
        )}
      </Dialog>
    </AppShell>
  );
}
