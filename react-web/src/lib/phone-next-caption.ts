"use client";

// What « Continuer » leads to, named under it on a phone (owner, 2026-11-29,
// phone-wizard-phase1.md D: « Suivant » with caption « Agents de maîtrise »).
// The table in hand sets it; the wizard's bottom bar shows it.

import { createContext, useContext } from "react";

export const PhoneNextCaptionContext = createContext<((caption: string | null) => void) | null>(null);

export function usePhoneNextCaption() {
  return useContext(PhoneNextCaptionContext);
}
