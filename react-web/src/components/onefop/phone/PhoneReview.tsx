"use client";

import type { ReactNode } from "react";
import { useTranslations } from "next-intl";

export interface PhoneReviewRow {
  key: string;
  title: string;
  /** Answers still owed in this step; 0 when it is complete. */
  missing: number;
  /** Opens the step's first missing cell. */
  onComplete: () => void;
}

export interface PhoneReviewProps {
  /** Answers still owed in the whole questionnaire. */
  remaining: number;
  rows: PhoneReviewRow[];
  /** The summary card's id: the wizard scrolls to it when filing is refused. */
  summaryId: string;
  summaryTitleId: string;
  /** Advisory notices (coherence), never blocking. */
  advisory?: ReactNode;
  /** The period-closed notice, when filing is not open. */
  notice?: ReactNode;
  /** The file was sent back for correction: the button says « Renvoyer ». */
  correction?: boolean;
  isSubmitting?: boolean;
  onSubmit?: () => void;
  onPreviewPdf?: () => void;
  isGeneratingPdf?: boolean;
}

function CheckIcon() {
  return (
    <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.5" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      <path d="M5 12l5 5 9-10" />
    </svg>
  );
}

function WarnIcon() {
  return (
    <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      <path d="M12 3l10 18H2z" />
      <path d="M12 10v5" />
      <path d="M12 18h.01" />
    </svg>
  );
}

/**
 * « Vérifier et déposer » on a phone (owner, 2026-11-29,
 * phone-wizard-phase1.md J): how many answers are still owed, one row per
 * step with « Compléter » to its first missing cell, the advisory notices,
 * then a bar with the official copy (eye) and « Déposer le questionnaire ».
 * Filing is never disabled: with gaps, the wizard brings the summary into
 * view instead. The official copy still asks « Confirmer et soumettre ».
 */
export function PhoneReview({
  remaining,
  rows,
  summaryId,
  summaryTitleId,
  advisory,
  notice,
  correction = false,
  isSubmitting = false,
  onSubmit,
  onPreviewPdf,
  isGeneratingPdf = false,
}: PhoneReviewProps) {
  const t = useTranslations("phoneWizard");
  const complete = remaining === 0;
  return (
    <div className="cam-phone-review" data-testid="mj-phone-review">
      <section
        id={summaryId}
        tabIndex={-1}
        aria-labelledby={summaryTitleId}
        className="cam-phone-review-summary"
        data-state={complete ? "complete" : "remaining"}
      >
        <h2 id={summaryTitleId} className="cam-phone-review-summary-title">
          {complete ? <CheckIcon /> : <WarnIcon />}
          {complete ? t("reviewAllComplete") : t("remaining", { n: remaining })}
        </h2>
        <p className="cam-phone-review-summary-text">{complete ? t("reviewCanFile") : t("reviewCompleteFirst")}</p>
      </section>

      {notice}

      <ul className="cam-phone-card cam-phone-review-steps" aria-label={t("stepsLabel")}>
        {rows.map((row) => (
          <li key={row.key} className="cam-phone-review-step" data-state={row.missing === 0 ? "complete" : "missing"}>
            <span className="cam-phone-review-step-text">
              <span className="cam-phone-review-step-title">{row.title}</span>
              <span className="cam-phone-review-step-status">
                {row.missing === 0 ? <CheckIcon /> : <WarnIcon />}
                {row.missing === 0 ? t("rowComplete") : t("rowMissing", { n: row.missing })}
              </span>
            </span>
            {row.missing > 0 && (
              <button type="button" className="cam-phone-review-step-link" onClick={row.onComplete}>
                {t("completeLink")}
                <span className="sr-only"> {row.title}</span>
              </button>
            )}
          </li>
        ))}
      </ul>

      {advisory}

      {onSubmit && (
        <footer className="cam-phone-overview-foot cam-phone-review-foot">
          {onPreviewPdf && (
            <button
              type="button"
              className="cam-phone-review-eye"
              onClick={onPreviewPdf}
              disabled={isGeneratingPdf}
              aria-label={t("previewPdf")}
            >
              <svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.9" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
                <path d="M2 12s3.5-7 10-7 10 7 10 7-3.5 7-10 7S2 12 2 12z" />
                <circle cx="12" cy="12" r="3" />
              </svg>
            </button>
          )}
          <button type="button" className="cam-phone-primary" onClick={onSubmit} disabled={isSubmitting}>
            <span className="cam-phone-primary-label">
              {isSubmitting ? t("filing") : correction ? t("resend") : t("file")}
            </span>
          </button>
        </footer>
      )}
    </div>
  );
}
