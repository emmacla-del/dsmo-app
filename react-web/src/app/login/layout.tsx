import type { ReactNode } from "react";
import { AuthFrame } from "@/components/auth/AuthFrame";

// The sign-in family opens under the CAMLEAP masthead (owner, 2026-11-25).
export default function Layout({ children }: { children: ReactNode }) {
  return <AuthFrame>{children}</AuthFrame>;
}
