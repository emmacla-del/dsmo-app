"use client";

// What the questionnaire pre-filled from the respondent's account
// (onefop-autofill.ts). On a phone, Section 0 marks a field « Repris de
// votre compte » while it still holds that value (owner, 2026-11-29,
// phone-wizard-phase1.md screen B). Display only: nothing is written.

import { createContext, useContext } from "react";

export const AccountPrefillContext = createContext<Record<string, unknown> | undefined>(undefined);

export function useAccountPrefill(): Record<string, unknown> | undefined {
  return useContext(AccountPrefillContext);
}

/** True while a field still holds the value its account gave it. */
export function isFromAccount(
  fieldId: string,
  value: unknown,
  prefill: Record<string, unknown> | undefined,
): boolean {
  if (!prefill) return false;
  const given = prefill[fieldId];
  if (typeof given !== "string" || given.trim() === "") return false;
  return typeof value === "string" && value.trim() === given.trim();
}
