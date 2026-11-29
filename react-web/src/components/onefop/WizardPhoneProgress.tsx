"use client";

import { useTranslations } from "next-intl";
import type { SectionProgressStatus } from "@/lib/section-progress";

interface WizardPhoneProgressProps {
  /** Index of the section in hand, from 0. */
  current: number;
  /** Each section's status, in order. */
  statuses: SectionProgressStatus[];
  /** The section in hand's name, read to a screen reader only: the heading
   * just below shows it. */
  sectionName: string;
  onOpen: () => void;
  /** The preliminary quiz, which sits between two sections: the card names
   * it in place of « Étape n sur N », and no segment is the one in hand. */
  quiz?: boolean;
}

/** The colour of one segment: the section in hand, then by status. */
export function segmentColour(status: SectionProgressStatus, isCurrent: boolean): string {
  if (isCurrent) return "var(--cam-green-dark)";
  switch (status) {
    case "complete":
      return "var(--cam-green)";
    case "has-errors":
      return "var(--cam-error)";
    case "in-progress":
      return "var(--cam-success-border)";
    default:
      return "var(--cam-border)";
  }
}

/**
 * The phone's progress card (owner, 2026-11-28, as in the Flutter wizard):
 * « Étape n sur N », « Sommaire » that opens the sections sheet, and one
 * segment per section — green complete, red to correct, dark the one in hand.
 * « Étape », not « Section »: the sections count from 0 on paper. Below 600px,
 * in a section; it replaces the plain « Sommaire » opener there.
 */
export function WizardPhoneProgress({ current, statuses, sectionName, onOpen, quiz = false }: WizardPhoneProgressProps) {
  const t = useTranslations("wizardRail");
  const step = quiz ? t("quiz") : t("stepOf", { current: current + 1, total: statuses.length });
  return (
    <button
      type="button"
      className="cam-phone-progress"
      data-testid="mj-phone-progress"
      aria-label={t("openOutline", { step, section: sectionName })}
      onClick={onOpen}
    >
      <span className="cam-phone-progress-head" aria-hidden="true">
        <span className="cam-phone-progress-step">{step}</span>
        <span className="cam-phone-progress-open">
          {t("title")}
          <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
            <path d="m6 9 6 6 6-6" />
          </svg>
        </span>
      </span>
      <span className="cam-phone-progress-bar" aria-hidden="true">
        {statuses.map((status, i) => (
          <span
            key={i}
            data-status={i === current ? "current" : status}
            style={{ background: segmentColour(status, i === current) }}
          />
        ))}
      </span>
    </button>
  );
}
