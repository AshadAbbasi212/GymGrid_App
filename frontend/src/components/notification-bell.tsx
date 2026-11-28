"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { AlertTriangle, Bell, CheckCheck, Clock } from "lucide-react";
import Link from "next/link";
import { useEffect, useRef, useState } from "react";
import { useAuth } from "@/components/providers";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { apiRequest } from "@/lib/api-client";
import type { InAppNotificationRead, InAppNotificationsResponse } from "@/lib/types";
import { cn, formatDate } from "@/lib/utils";

export function NotificationBell() {
  const { user } = useAuth();
  const queryClient = useQueryClient();
  const containerRef = useRef<HTMLDivElement>(null);
  const [open, setOpen] = useState(false);

  const isMember = user?.role === "member";
  const isTrainer = user?.role === "trainer";
  const listPath = isMember
    ? "/member/me/notifications"
    : isTrainer
      ? "/trainers/me/notifications"
      : "/reminders/notifications";
  const markReadPath = isMember
    ? "/member/me/notifications/read"
    : isTrainer
      ? "/trainers/me/notifications/read"
      : "/reminders/notifications/read";

  const notificationsQuery = useQuery({
    queryKey: ["notifications", user?.id, user?.role],
    queryFn: () => apiRequest<InAppNotificationsResponse>(listPath, { params: { limit: 15 } }),
    enabled: Boolean(user),
    refetchInterval: 60 * 1000,
  });

  const markReadMutation = useMutation({
    mutationFn: (notificationId?: number) =>
      apiRequest(markReadPath, {
        method: "POST",
        body: JSON.stringify(notificationId ? { notification_id: notificationId } : {}),
      }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ["notifications"] });
    },
  });

  useEffect(() => {
    const onOutsideClick = (e: MouseEvent) => {
      if (containerRef.current && !containerRef.current.contains(e.target as Node)) {
        setOpen(false);
      }
    };
    document.addEventListener("mousedown", onOutsideClick);
    return () => document.removeEventListener("mousedown", onOutsideClick);
  }, []);

  if (!user) return null;

  const data = notificationsQuery.data;
  const unreadCount = data?.unread_count ?? 0;
  const items = data?.items ?? [];

  const handleItemClick = (item: InAppNotificationRead) => {
    if (!item.is_read) {
      markReadMutation.mutate(item.id);
    }
    setOpen(false);
  };

  return (
    <div ref={containerRef} className="relative">
      <Button
        type="button"
        variant="ghost"
        size="icon"
        aria-label={`Notifications${unreadCount > 0 ? ` (${unreadCount} unread)` : ""}`}
        onClick={() => setOpen((prev) => !prev)}
        className="relative"
      >
        <Bell className="h-4 w-4" />
        {unreadCount > 0 && (
          <span className="absolute -right-0.5 -top-0.5 flex h-4 min-w-4 items-center justify-center rounded-full bg-rose-600 px-1 font-mono text-[10px] font-bold text-white">
            {unreadCount > 99 ? "99+" : unreadCount}
          </span>
        )}
      </Button>

      {open && (
        <div className="absolute right-0 z-50 mt-2 w-80 sm:w-96 overflow-hidden rounded-2xl border border-border bg-card shadow-xl">
          <div className="flex items-center justify-between border-b border-border px-4 py-3">
            <div>
              <p className="text-sm font-semibold">Reminders &amp; Alerts</p>
              <p className="text-[11px] text-muted-foreground">
                {unreadCount > 0 ? `${unreadCount} unread notice(s)` : "You are all caught up"}
              </p>
            </div>
            {unreadCount > 0 && (
              <Button
                type="button"
                variant="ghost"
                size="sm"
                className="h-7 px-2 text-xs"
                onClick={() => markReadMutation.mutate(undefined)}
                disabled={markReadMutation.isPending}
              >
                <CheckCheck className="h-3.5 w-3.5" />
                Mark all read
              </Button>
            )}
          </div>

          <div className="max-h-80 overflow-y-auto divide-y divide-border/70">
            {notificationsQuery.isLoading ? (
              <p className="p-4 text-xs text-muted-foreground">Loading reminders...</p>
            ) : items.length === 0 ? (
              <p className="p-6 text-center text-xs text-muted-foreground">
                No renewal or overdue fee reminders yet.
              </p>
            ) : (
              items.map((item) => (
                <Link
                  key={item.id}
                  href={item.action_href}
                  onClick={() => handleItemClick(item)}
                  className={cn(
                    "block px-4 py-3 transition-colors hover:bg-muted/60",
                    !item.is_read && "bg-muted/35"
                  )}
                >
                  <div className="flex items-start justify-between gap-2">
                    <div className="flex items-center gap-1.5 min-w-0">
                      {item.reminder_type === "overdue_fee" ? (
                        <AlertTriangle className="h-3.5 w-3.5 shrink-0 text-rose-500" />
                      ) : (
                        <Clock className="h-3.5 w-3.5 shrink-0 text-amber-500" />
                      )}
                      <span className="truncate text-xs font-semibold text-foreground">
                        {item.title}
                      </span>
                    </div>
                    {!item.is_read && (
                      <span className="mt-1 h-2 w-2 shrink-0 rounded-full bg-rose-500" />
                    )}
                  </div>
                  <p className="mt-1 line-clamp-2 text-xs text-muted-foreground leading-relaxed">
                    {item.message}
                  </p>
                  <div className="mt-1.5 flex items-center justify-between text-[10px] text-muted-foreground">
                    <Badge
                      variant={
                        item.reminder_type === "overdue_fee"
                          ? "destructive"
                          : item.reminder_type === "new_booking" ||
                              item.reminder_type === "booking_update"
                            ? "default"
                            : "warning"
                      }
                      className="text-[10px] py-0"
                    >
                      {item.reminder_type === "overdue_fee"
                        ? "Overdue Fee"
                        : item.reminder_type === "new_booking"
                          ? "New Booking"
                          : item.reminder_type === "booking_update"
                            ? "Trainer Session"
                            : "Expiring Soon"}
                    </Badge>
                    <span className="tabular-nums">{formatDate(item.sent_at)}</span>
                  </div>
                </Link>
              ))
            )}
          </div>

          {!isMember && user.role === "gym_admin" && (
            <div className="border-t border-border bg-muted/25 px-4 py-2.5 text-right">
              <Link
                href="/gym/reminders"
                onClick={() => setOpen(false)}
                className="text-xs font-medium text-foreground hover:underline"
              >
                Open Reminders Console &rarr;
              </Link>
            </div>
          )}
        </div>
      )}
    </div>
  );
}
