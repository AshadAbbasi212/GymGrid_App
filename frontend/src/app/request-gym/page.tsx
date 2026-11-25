"use client";

import { zodResolver } from "@hookform/resolvers/zod";
import { useMutation } from "@tanstack/react-query";
import { Building2, CheckCircle2, ShieldCheck, Users } from "lucide-react";
import { useState } from "react";
import { useForm } from "react-hook-form";
import { toast } from "sonner";
import { z } from "zod";
import { Footer } from "@/components/footer";
import { Navbar } from "@/components/navbar";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { ApiError, apiRequest } from "@/lib/api-client";
import type { GymRequestRead } from "@/lib/types";

const requestSchema = z.object({
  name: z.string().min(2, "Please enter your name or gym contact name"),
  email: z.string().email("Please enter a valid email address"),
  phone: z.string().min(5, "Please enter a valid phone number"),
  message: z.string().min(10, "Tell us a little about your gym (name, address, capacity)"),
});

type RequestFormValues = z.infer<typeof requestSchema>;

const STEPS = [
  {
    title: "1. Submit Facility Inquiry",
    desc: "Share your gym name, location, and contact details.",
    icon: Building2,
  },
  {
    title: "2. Super Admin Verification",
    desc: "Our platform admin approves your facility and provisions your tenant.",
    icon: ShieldCheck,
  },
  {
    title: "3. Launch Operations",
    desc: "Publish plans, enroll members, assign lockers, and track attendance.",
    icon: Users,
  },
];

export default function RequestGymPage() {
  const [submitted, setSubmitted] = useState(false);

  const {
    register,
    handleSubmit,
    reset,
    formState: { errors },
  } = useForm<RequestFormValues>({
    resolver: zodResolver(requestSchema),
  });

  const mutation = useMutation({
    mutationFn: (values: RequestFormValues) =>
      apiRequest<GymRequestRead>("/public/gym-requests", {
        method: "POST",
        body: JSON.stringify(values),
      }),
    onSuccess: () => {
      setSubmitted(true);
      reset();
      toast.success("Gym registration request submitted!");
    },
    onError: (err) => {
      toast.error(err instanceof ApiError ? err.message : "Failed to submit request");
    },
  });

  return (
    <div className="flex min-h-screen flex-col">
      <Navbar />
      <main className="flex-1 mx-auto w-full max-w-6xl px-4 py-12 sm:px-6 lg:px-8 flex items-center">
        <div className="grid w-full grid-cols-1 gap-10 lg:grid-cols-12 items-start">
          <div className="lg:col-span-5 space-y-6 pt-2">
            <Badge variant="default">Partner Onboarding</Badge>
            <h1 className="text-3xl sm:text-4xl font-extrabold tracking-tight">
              Bring your gym onto GymGrid
            </h1>
            <p className="text-muted-foreground leading-relaxed">
              Launch an isolated operations portal for your gym admins and a self-service
              membership portal for your members.
            </p>
            <div className="space-y-4 pt-2">
              {STEPS.map((step) => {
                const Icon = step.icon;
                return (
                  <div
                    key={step.title}
                    className="flex items-start gap-3.5 rounded-xl border border-border/80 bg-card p-4"
                  >
                    <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full border border-border bg-muted text-foreground">
                      <Icon className="h-4 w-4" />
                    </div>
                    <div>
                      <p className="text-sm font-semibold">{step.title}</p>
                      <p className="text-xs text-muted-foreground mt-0.5">{step.desc}</p>
                    </div>
                  </div>
                );
              })}
            </div>
          </div>

          <Card className="lg:col-span-7">
            <CardHeader>
              <CardTitle className="text-2xl">Request to Register a Gym</CardTitle>
              <CardDescription>
                Fill out your contact information and facility summary below.
              </CardDescription>
            </CardHeader>
            <CardContent>
              {submitted ? (
                <div className="rounded-2xl border border-emerald-200 bg-emerald-50/70 dark:border-emerald-900 dark:bg-emerald-950/40 p-8 text-center space-y-3">
                  <CheckCircle2 className="mx-auto h-12 w-12 text-emerald-600" />
                  <h3 className="font-bold text-xl">Request Received</h3>
                  <p className="text-sm text-muted-foreground max-w-md mx-auto">
                    Thank you for contacting GymGrid. A Super Admin will review your submission and
                    provision your gym account shortly.
                  </p>
                  <div className="pt-2">
                    <Button variant="outline" onClick={() => setSubmitted(false)}>
                      Submit Another Request
                    </Button>
                  </div>
                </div>
              ) : (
                <form
                  onSubmit={handleSubmit((vals) => mutation.mutate(vals))}
                  className="space-y-4"
                >
                  <div className="space-y-1.5">
                    <Label htmlFor="name">Contact Name</Label>
                    <Input id="name" placeholder="Jordan Vance" {...register("name")} />
                    {errors.name && <p className="text-xs text-red-600">{errors.name.message}</p>}
                  </div>

                  <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
                    <div className="space-y-1.5">
                      <Label htmlFor="email">Email Address</Label>
                      <Input
                        id="email"
                        type="email"
                        placeholder="owner@yourgym.com"
                        {...register("email")}
                      />
                      {errors.email && (
                        <p className="text-xs text-red-600">{errors.email.message}</p>
                      )}
                    </div>
                    <div className="space-y-1.5">
                      <Label htmlFor="phone">Phone Number</Label>
                      <Input id="phone" placeholder="+1-555-0199" {...register("phone")} />
                      {errors.phone && (
                        <p className="text-xs text-red-600">{errors.phone.message}</p>
                      )}
                    </div>
                  </div>

                  <div className="space-y-1.5">
                    <Label htmlFor="message">Gym Name, Address &amp; Details</Label>
                    <Textarea
                      id="message"
                      rows={4}
                      placeholder="Gym name, street address, approximate member count..."
                      {...register("message")}
                    />
                    {errors.message && (
                      <p className="text-xs text-red-600">{errors.message.message}</p>
                    )}
                  </div>

                  <Button type="submit" size="lg" className="w-full" disabled={mutation.isPending}>
                    {mutation.isPending ? "Submitting..." : "Submit Registration Request"}
                  </Button>
                </form>
              )}
            </CardContent>
          </Card>
        </div>
      </main>
      <Footer />
    </div>
  );
}
