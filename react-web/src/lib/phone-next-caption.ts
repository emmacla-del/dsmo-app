"use client";

// What « Continuer » leads to, named under it on a phone (owner, 2026-11-29,
// phone-wizard-phase1.md D: « Suivant » with caption « Agents de maîtrise »;
// F: « Valider » with caption « Thème suivant : … »). The table in hand sets
// it; the wizard's bottom bar shows it.

import { createContext, useContext } from "react";

export interface PhoneNextHint {
  /** Replaces the button's own label (the table summary's « Valider »). */
  label?: string | null;
  caption: string | null;
}

export const PhoneNextCaptionContext = createContext<((hint: PhoneNextHint | null) => void) | null>(null);

export function usePhoneNextCaption() {
  return useContext(PhoneNextCaptionContext);
}
