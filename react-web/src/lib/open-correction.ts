// Whether the respondent's file for a campaign was sent back for correction
// (owner, 2026-11-29, phone-wizard-phase1.md L), read from their own list of
// files (GET /onefop/submissions), as the home page reads it: a correction is
// open while no newer file of that campaign is pending review or endorsed.

export interface OwnSubmission {
  status: string;
  quarterCode?: string;
  period?: string;
  [key: string]: unknown;
}

export interface OpenCorrection {
  /** The reviewer's text, when the list gives it (it does not today). */
  reason: string | null;
}

export function openCorrection(
  submissions: readonly OwnSubmission[] | undefined,
  quarterCode: string | undefined,
): OpenCorrection | null {
  if (!submissions || !quarterCode) return null;
  const mine = submissions.filter((s) => s.quarterCode === quarterCode || s.period === quarterCode);
  if (mine.some((s) => s.status === "PENDING_REVIEW" || s.status === "APPROVED")) return null;
  const correction = mine.find((s) => s.status === "CORRECTION_REQUESTED");
  if (!correction) return null;
  const reason = typeof correction.rejectionReason === "string" ? correction.rejectionReason.trim() : "";
  return { reason: reason || null };
}
