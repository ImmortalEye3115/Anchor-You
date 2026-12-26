"use client";

import type { ReactNode } from "react";
import { AppShell } from "@/components/layout/app-shell";
import { AuthGuard } from "@/features/auth";
import { PasswordDialog } from "@/features/hidden-notes/password-dialog";

export default function AppLayout({ children }: { children: ReactNode }) {
  return (
    <AuthGuard>
      <AppShell>{children}</AppShell>
      <PasswordDialog />
    </AuthGuard>
  );
}
