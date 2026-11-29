"use client";

import { useRef, useState } from "react";
import { useLocale, useTranslations } from "next-intl";
import type { OverviewRowState } from "@/lib/phone-wizard-progress";
import type { SaveChipState } from "@/lib/save-chip-state";
import { useDialogFocus } from "@/lib/use-dialog-focus";

export interface OverviewRow {
  key: string;
  title: string;
  /** « Terminé », « À faire », « En cours : … ». */
  statusLine: string;
  state: OverviewRowState;
  /** The quiz: shown in the list, not counted as a step. */
  numbered: boolean;
  /** Its number among the counted steps, from 1. */
  number?: number;
  onOpen: () => void;
}

export interface PhoneOverviewProps {
  establishmentName?: string;
  /** « 4e trimestre 2026 ». */
  periodName?: string | null;
  rows: OverviewRow[];
  /** Counted steps complete, and their number. */
  done: number;
  total: number;
  /** Each counted step's progress, for the bar. */
  segments: ("done" | "partial" | "todo")[];
  saveState: SaveChipState;
  deadline?: Date | null;
  /** « Vérifier et déposer » opens once every step is complete. */
  reviewOpen: boolean;
  onOpenReview: () => void;
  onResume: () => void;
  /** Where « Reprendre » goes, named under it. */
  resumeCaption: string;
  /** Replaces « Reprendre » (« Renvoyer au MINEFOP » once a correction is ready). */
  resumeLabel?: string;
  /**
   * The file was sent back for correction (L): the reviewer's text when the
   * API gives it, quoted as written; null shows the card without a quote.
   */
  correction?: { reason: string | null } | null;
  onBack: () => void;
}

function CheckIcon() {
  return (
    <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="3" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      <path d="M5 12l5 5 9-10" />
    </svg>
  );
}

function Chevron({ direction = "right" }: { direction?: "left" | "right" }) {
  return (
    <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.9" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      <path d={direction === "left" ? "M15 6l-6 6 6 6" : "M9 6l6 6-6 6"} />
    </svg>
  );
}

/**
 * The phone questionnaire's overview (owner, 2026-11-29,
 * phone-wizard-phase1.md screen A): progress, the steps, and « Reprendre »,
 * which opens the first cell still to answer. The wizard opens on it below
 * 600px, and ✕ comes back to it from any screen.
 */
export function PhoneOverview({
  establishmentName,
  periodName,
  rows,
  done,
  total,
  segments,
  saveState,
  deadline,
  reviewOpen,
  onOpenReview,
  onResume,
  resumeCaption,
  resumeLabel,
  correction = null,
  onBack,
}: PhoneOverviewProps) {
  const t = useTranslations("phoneWizard");
  const locale = useLocale();
  const [sheetOpen, setSheetOpen] = useState(false);
  const sheetRef = useRef<HTMLDivElement | null>(null);
  useDialogFocus(sheetOpen, sheetRef, () => setSheetOpen(false));

  const subtitle = [establishmentName, periodName].filter(Boolean).join(" · ");
  const deadlineText = deadline
    ? new Intl.DateTimeFormat(locale.startsWith("en") ? "en-GB" : "fr-FR", { day: "numeric", month: "long" }).format(deadline)
    : null;
  const saveLine =
    saveState === "offline" ? t("overviewOffline") : saveState === "failed" ? t("overviewNotSaved") : t("overviewSaved");

  return (
    <div className="cam-phone-overview" data-testid="mj-phone-overview">
      <header className="cam-phone-overview-head">
        <button type="button" className="cam-phone-bar-close" onClick={onBack} aria-label={t("backHome")}>
          <Chevron direction="left" />
        </button>
        <div style={{ minWidth: 0 }}>
          <h1 className="cam-phone-overview-title">{t("overviewTitle")}</h1>
          {subtitle && <p className="cam-phone-overview-sub">{subtitle}</p>}
        </div>
      </header>

      <main className="cam-phone-overview-main">
        {correction && (
          <section className="cam-phone-correction" aria-labelledby="mj-overview-correction">
            <h2 className="cam-phone-correction-title" id="mj-overview-correction">
              {t("correctionTitle")}
            </h2>
            {correction.reason && <blockquote className="cam-phone-correction-quote">« {correction.reason} »</blockquote>}
            <p className="cam-phone-correction-text">{t("correctionBody")}</p>
          </section>
        )}
        <section className="cam-phone-card cam-phone-progress-card" aria-labelledby="mj-overview-progress">
          <span className="cam-phone-tricolour" aria-hidden="true">
            <span /><span /><span />
          </span>
          <p className="cam-phone-progress-kicker" id="mj-overview-progress">{t("progressKicker")}</p>
          <p className="cam-phone-progress-count">
            <span className="cam-phone-progress-figure">{t("stepsDoneFigure", { done, total })}</span>
            <span>{t("stepsDoneWords", { done })}</span>
          </p>
          <div
            className="cam-phone-progress-segments"
            role="progressbar"
            aria-valuemin={0}
            aria-valuemax={total}
            aria-valuenow={done}
            aria-label={t("progressKicker")}
          >
            {segments.map((s, i) => (
              <span key={i} data-state={s} />
            ))}
          </div>
          <p className="cam-phone-progress-save" data-state={saveState}>
            {saveLine}
            {deadlineText && ` ${t("deadline", { date: deadlineText })}`}
          </p>
        </section>

        <nav aria-label={t("stepsLabel")} className="cam-phone-card cam-phone-steps">
          {rows.map((row) => (
            <button
              key={row.key}
              type="button"
              className="cam-phone-step-row"
              data-state={row.state}
              aria-current={row.state === "current" ? "step" : undefined}
              onClick={row.onOpen}
            >
              <span className="cam-phone-step-mark" aria-hidden="true">
                {row.state === "done" ? <CheckIcon /> : row.numbered ? row.number : <span className="cam-phone-step-dot" />}
              </span>
              <span className="cam-phone-step-text">
                <span className="cam-phone-step-title">{row.title}</span>
                <span className="cam-phone-step-status">{row.statusLine}</span>
              </span>
              <Chevron />
            </button>
          ))}
          <button
            type="button"
            className="cam-phone-step-row"
            data-state={reviewOpen ? "todo" : "locked"}
            onClick={onOpenReview}
            disabled={!reviewOpen}
          >
            <span className="cam-phone-step-mark" aria-hidden="true">
              <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.9" strokeLinecap="round" strokeLinejoin="round">
                <rect x="5" y="11" width="14" height="10" rx="2" />
                <path d="M8 11V8a4 4 0 0 1 8 0v3" />
              </svg>
            </span>
            <span className="cam-phone-step-text">
              <span className="cam-phone-step-title">{t("reviewRow")}</span>
              <span className="cam-phone-step-status">
                {reviewOpen ? t("reviewReady") : t("reviewLocked", { total })}
              </span>
            </span>
            <Chevron />
          </button>
        </nav>

        <button type="button" className="cam-phone-computer-row" onClick={() => setSheetOpen(true)}>
          <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.9" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
            <rect x="4" y="5" width="16" height="11" rx="1.5" />
            <path d="M2 19h20" />
          </svg>
          <span>
            {t("preferBigTables")} <b>{t("continueOnComputer")}</b>
          </span>
        </button>
      </main>

      <footer className="cam-phone-overview-foot">
        <button type="button" className="cam-phone-primary" onClick={onResume}>
          <span className="cam-phone-primary-label">
            {resumeLabel ?? t("resume")}
            <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.9" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
              <path d="M5 12h14" />
              <path d="M13 6l6 6-6 6" />
            </svg>
          </span>
          <span className="cam-phone-primary-caption">{resumeCaption}</span>
        </button>
      </footer>

      {sheetOpen && (
        <div
          role="dialog"
          aria-modal="true"
          aria-labelledby="mj-computer-sheet-title"
          className="cam-sheet-scrim cam-drawer-backdrop-in"
          onClick={() => setSheetOpen(false)}
        >
          <div ref={sheetRef} tabIndex={-1} className="cam-sheet cam-drawer-sheet-in" onClick={(e) => e.stopPropagation()}>
            <div className="cam-sheet-head">
              <h2 id="mj-computer-sheet-title" className="cam-sheet-title">{t("continueOnComputer")}</h2>
              <button type="button" className="cam-text-button" onClick={() => setSheetOpen(false)}>
                {t("dismiss")}
              </button>
            </div>
            <p className="cam-phone-sheet-body">{t("computerSheetBody")}</p>
          </div>
        </div>
      )}
    </div>
  );
}
