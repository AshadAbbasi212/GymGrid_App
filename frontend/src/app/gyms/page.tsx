"use client";

import { keepPreviousData, useQuery } from "@tanstack/react-query";
import { Building2, Calendar, CheckCircle2, MapPin, Phone, Search } from "lucide-react";
import Link from "next/link";
import { useState } from "react";
import { Footer } from "@/components/footer";
import { Navbar } from "@/components/navbar";
import { useAuth } from "@/components/providers";
import { Badge } from "@/components/ui/badge";
import { buttonVariants } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { EmptyState } from "@/components/ui/empty-state";
import { Input } from "@/components/ui/input";
import { Pagination } from "@/components/ui/pagination";
import { Skeleton } from "@/components/ui/skeleton";
import { apiRequest } from "@/lib/api-client";
import type { PaginatedResponse, PublicGymWithPlans } from "@/lib/types";
import { useDebouncedValue } from "@/lib/use-debounce";
import { formatCurrency } from "@/lib/utils";

export default function RegisteredGymsPage() {
  const { user } = useAuth();
  const [search, setSearch] = useState("");
  const debouncedSearch = useDebouncedValue(search, 250);
  const [page, setPage] = useState(1);

  const { data, isLoading, isError } = useQuery({
    queryKey: ["public-gyms", debouncedSearch, page],
    queryFn: () =>
      apiRequest<PaginatedResponse<PublicGymWithPlans>>("/public/gyms", {
        params: { search: debouncedSearch, page, page_size: 10 },
      }),
    placeholderData: keepPreviousData,
  });

  return (
    <div className="flex min-h-screen flex-col">
      <Navbar />
      <main className="flex-1 mx-auto w-full max-w-6xl px-4 py-12 sm:px-6 lg:px-8 space-y-8">
        <div className="flex flex-col sm:flex-row sm:items-end justify-between gap-4 border-b border-border/80 pb-6">
          <div>
            <Badge variant="default" className="mb-2">
              Gym Directory
            </Badge>
            <h1 className="text-3xl font-extrabold tracking-tight">Registered Gyms &amp; Plans</h1>
            <p className="mt-1 text-muted-foreground">
              Explore partner locations, transparent pricing, and membership durations.
            </p>
          </div>
          <div className="relative w-full sm:w-80">
            <Search className="absolute left-3.5 top-3 h-4 w-4 text-muted-foreground" />
            <Input
              id="public-gym-search"
              name="search"
              aria-label="Search gyms"
              placeholder="Search gyms by name or address..."
              className="pl-10"
              value={search}
              onChange={(e) => {
                setSearch(e.target.value);
                setPage(1);
              }}
            />
          </div>
        </div>

        {isLoading ? (
          <div className="grid gap-6">
            {[1, 2].map((i) => (
              <Skeleton key={i} className="h-56 w-full rounded-2xl" />
            ))}
          </div>
        ) : isError ? (
          <EmptyState
            icon={Building2}
            title="Unable to load gyms"
            description="Could not reach the GymGrid API. Verify the backend server is running."
          />
        ) : data && data.items.length === 0 ? (
          <EmptyState
            icon={Search}
            title="No gyms matched your search."
            description="Try a different gym name, street, or city keyword."
          />
        ) : (
          <div className="space-y-8">
            {data?.items.map((gym) => (
              <Card key={gym.id} className="overflow-hidden">
                <CardHeader className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4 border-b border-border/70 bg-muted/25">
                  <div className="space-y-1.5">
                    <div className="flex items-center gap-2.5">
                      <div className="flex h-9 w-9 items-center justify-center rounded-full bg-primary text-primary-foreground">
                        <Building2 className="h-4 w-4" />
                      </div>
                      <CardTitle className="text-xl">{gym.name}</CardTitle>
                    </div>
                    <CardDescription className="flex flex-wrap items-center gap-x-5 gap-y-1">
                      <span className="inline-flex items-center gap-1.5">
                        <MapPin className="h-3.5 w-3.5 text-muted-foreground" />
                        {gym.address}
                      </span>
                      <span className="inline-flex items-center gap-1.5">
                        <Phone className="h-3.5 w-3.5 text-muted-foreground" />
                        {gym.contact_number}
                      </span>
                    </CardDescription>
                  </div>
                  {!user ? (
                    <Link href="/register" className={buttonVariants({ size: "sm" })}>
                      Join This Gym
                    </Link>
                  ) : user.role === "member" ? (
                    <Link
                      href="/member/change-plan"
                      className={buttonVariants({ size: "sm", variant: "outline" })}
                    >
                      Switch / Renew Here
                    </Link>
                  ) : null}
                </CardHeader>

                <CardContent className="pt-6">
                  {(gym.plans ?? []).length === 0 ? (
                    <p className="text-sm italic text-muted-foreground">
                      No active membership plans published yet.
                    </p>
                  ) : (
                    <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3">
                      {(gym.plans ?? []).map((plan) => (
                        <div
                          key={plan.id}
                          className="flex flex-col justify-between rounded-xl border border-border bg-background/50 p-5 transition-colors hover:border-foreground/30"
                        >
                          <div>
                            <div className="flex items-start justify-between gap-2">
                              <h4 className="font-bold text-base">{plan.name}</h4>
                              <Badge variant="secondary" className="shrink-0">
                                <Calendar className="h-3 w-3" />
                                {plan.duration_in_days}d
                              </Badge>
                            </div>
                            <p className="mt-3 text-2xl font-extrabold tabular-nums">
                              {formatCurrency(plan.price, plan.gym_currency || gym.currency)}
                            </p>
                            <p className="mt-2 text-xs text-muted-foreground leading-relaxed">
                              {plan.description || "Full gym floor access and standard amenities."}
                            </p>
                          </div>
                          <div className="mt-4 flex items-center gap-1.5 border-t border-border/70 pt-3 text-xs text-emerald-700 dark:text-[#d9f99d] font-medium">
                            <CheckCircle2 className="h-3.5 w-3.5" />
                            <span>Instant enrollment available</span>
                          </div>
                        </div>
                      ))}
                    </div>
                  )}
                </CardContent>
              </Card>
            ))}

            {data && data.total_pages > 1 && (
              <Card>
                <Pagination
                  page={data.page}
                  totalPages={data.total_pages}
                  total={data.total}
                  onPageChange={setPage}
                />
              </Card>
            )}
          </div>
        )}
      </main>
      <Footer />
    </div>
  );
}
