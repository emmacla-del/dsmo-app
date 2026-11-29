"use client";

import { useEffect, useRef } from "react";
import { useTranslations } from "next-intl";

export interface PhoneTopic {
  key: string;
  label: string;
  state: "done" | "current" | "todo";
}

/**
 * The section's topics on a phone (owner, 2026-11-29,
 * phone-wizard-phase1.md « Topic chips »): one chip per part of the section
 * the quiz kept — « Demandes d'emploi », « Recrutements »… — the one in
 * hand filled, a finished one ticked. A tap opens that topic. The row
 * scrolls sideways on its own; the page never does.
 */
export function PhoneTopicChips({ topics, onSelect }: { topics: PhoneTopic[]; onSelect: (index: number) => void }) {
  const t = useTranslations("phoneWizard");
  const rowRef = useRef<HTMLDivElement | null>(null);
  const currentIndex = topics.findIndex((topic) => topic.state === "current");

  // Keep the topic in hand in view as the respondent moves on.
  useEffect(() => {
    const row = rowRef.current;
    const chip = row?.querySelector<HTMLElement>('[aria-current="step"]');
    if (!row || !chip) return;
    const left = chip.offsetLeft - (row.clientWidth - chip.offsetWidth) / 2;
    row.scrollTo?.({ left: Math.max(0, left) });
  }, [currentIndex]);

  return (
    <nav className="cam-phone-topics" aria-label={t("topicsLabel")}>
      <div ref={rowRef} className="cam-phone-topics-row">
        {topics.map((topic, i) => (
          <button
            key={topic.key}
            type="button"
            className="cam-phone-topic"
            data-state={topic.state}
            aria-current={topic.state === "current" ? "step" : undefined}
            onClick={() => onSelect(i)}
          >
            {topic.state === "done" && (
              <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="3" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
                <path d="M5 12l5 5 9-10" />
              </svg>
            )}
            {topic.label}
            {topic.state === "done" && <span className="sr-only"> ({t("statusDone")})</span>}
          </button>
        ))}
      </div>
    </nav>
  );
}
