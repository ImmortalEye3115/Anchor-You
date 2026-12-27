"use client";

import type { ReactNode } from "react";
import { AppShell } from "@/components/layout/app-shell";
import { AuthGuard } from "@/features/auth";
import { LocksRuntime } from "@/features/locked-notes/locks-runtime";
import { LookSync } from "@/features/look";

export default function AppLayout({ children }: { children: ReactNode }) {
  return (
    <AuthGuard>
      <AppShell>{children}</AppShell>
      <LookSync />
      <LocksRuntime />
    </AuthGuard>
  );
}
