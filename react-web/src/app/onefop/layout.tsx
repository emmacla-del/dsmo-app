import type { Viewport } from "next";

// The questionnaires only (owner, 2026-11-29, phone-wizard-phase1.md E): the
// on-screen keyboard resizes the page instead of covering it, so the field
// being typed in and the bar above the keyboard stay in view. Every other
// route keeps the default viewport.
export const viewport: Viewport = {
  width: "device-width",
  initialScale: 1,
  interactiveWidget: "resizes-content",
};

export default function OnefopLayout({ children }: { children: React.ReactNode }) {
  return children;
}
