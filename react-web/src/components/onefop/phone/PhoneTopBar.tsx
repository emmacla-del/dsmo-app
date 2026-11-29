"use client";

import { useEffect, useRef, useState } from "react";
import { useTextEntryFocus } from "@/lib/use-text-entry-focus";
import { useTranslations } from "next-intl";
import type { SectionProgressStatus } from "@/lib/section-progress";
import type { ServerSaveState } from "@/lib/use-onefop-server-save";
import {
  isAnnouncedSaveState,
  saveChipState,
  useOnline,
  useSlowSave,
  type SaveChipState,
} from "@/lib/save-chip-state";
import { segmentColour } from "../WizardPhoneProgress";

/** The draft's save state, as the wizard receives it (WizardShell's serverSave). */
export interface PhoneSaveStatus {
  state: ServerSaveState;
  failedOffline?: boolean;
  hasUnsavedChanges: boolean;
  onRetry: () => void;
}

export interface PhoneTopBarProps {
  /** The small first line: « Étape 3 sur 5 », or the quiz's line. */
  stepLine: string;
  /** The step's name, on one line with an ellipsis. */
  title: string;
  /** One segment per counted step, in order. */
  statuses: SectionProgressStatus[];
  /** The segment in hand, or -1 (the quiz sits between two steps). */
  current: number;
  saveStatus?: PhoneSaveStatus;
  /** ✕: save, then back to the overview. */
  onClose: () => void;
}

const OFFLINE_BANNER_KEY = "cam-mj-offline-banner-shown";

function readBannerShown(): boolean {
  try {
    return sessionStorage.getItem(OFFLINE_BANNER_KEY) === "1";
  } catch {
    return false;
  }
}

function writeBannerShown() {
  try {
    sessionStorage.setItem(OFFLINE_BANNER_KEY, "1");
  } catch {
    // Storage blocked: the banner may show again on the next visit.
  }
}

/**
 * The phone questionnaire's top bar (owner, 2026-11-29,
 * phone-wizard-phase1.md): ✕ back to the overview, « Étape n sur N » and the
 * step's name, the save chip, and one segment per step. It replaces the
 * masthead below 600px; the wordmark, the establishment and the PDF button
 * are not shown inside the wizard there.
 */
export function PhoneTopBar({ stepLine, title, statuses, current, saveStatus, onClose }: PhoneTopBarProps) {
  const t = useTranslations("phoneWizard");
  const online = useOnline();
  const slowSave = useSlowSave(saveStatus?.state);
  const chip: SaveChipState = saveChipState({
    online,
    serverState: saveStatus?.state ?? "idle",
    failedOffline: Boolean(saveStatus?.failedOffline),
    slowSave,
  });

  // Back online after a save that could not reach the server: send it again.
  const retryRef = useRef(saveStatus?.onRetry);
  useEffect(() => {
    retryRef.current = saveStatus?.onRetry;
  });
  // Only on the return of the network: a save the server refused is retried
  // by the respondent's tap, never in a loop.
  const failedOfflineRef = useRef(false);
  useEffect(() => {
    failedOfflineRef.current = saveStatus?.state === "failed" && Boolean(saveStatus.failedOffline);
  });
  const wasOnlineRef = useRef(online);
  useEffect(() => {
    const cameBack = online && !wasOnlineRef.current;
    wasOnlineRef.current = online;
    if (cameBack && failedOfflineRef.current) retryRef.current?.();
  }, [online]);

  // The offline banner shows once per session, the first time the chip
  // reads « Hors ligne »; the chip says it from then on.
  const [bannerOpen, setBannerOpen] = useState(false);
  const isOffline = chip === "offline";
  useEffect(() => {
    if (!isOffline || readBannerShown()) return;
    writeBannerShown();
    setBannerOpen(true);
  }, [isOffline]);

  // Published like the masthead's height, so pinned headings and focus
  // margins sit under the bar.
  const barRef = useRef<HTMLElement | null>(null);
  // While a text field of the wizard has focus (the keyboard is up), the bar
  // shrinks to 44px — ✕, the title, the save icon — and the section's
  // Continuer bar goes back into the page (globals.css, data-typing), as
  // the masthead does on wider screens (phone-wizard-phase1.md E).
  const rootRef = useRef<HTMLElement | null>(null);
  const typing = useTextEntryFocus(rootRef);
  useEffect(() => {
    const bar = barRef.current;
    const root = bar?.parentElement;
    if (!bar || !root) return;
    rootRef.current = root;
    const publish = () => {
      const height = `${bar.offsetHeight}px`;
      root.style.setProperty("--mj-header-h", height);
      root.style.setProperty("--mj-header-block", height);
      root.style.setProperty("--cam-wizard-rail-top", height);
    };
    publish();
    if (typeof ResizeObserver === "undefined") return;
    const observer = new ResizeObserver(publish);
    observer.observe(bar);
    return () => observer.disconnect();
  }, []);

  const announcement = isAnnouncedSaveState(chip) ? t(chip === "offline" ? "saveOffline" : "saveFailedLong") : "";

  return (
    <header ref={barRef} className="cam-phone-bar" data-testid="mj-phone-bar" data-typing={typing ? "" : undefined}>
      <div className="cam-phone-bar-row">
        <button type="button" className="cam-phone-bar-close" onClick={onClose} aria-label={t("close")}>
          <svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.9" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
            <path d="M6 6l12 12M18 6L6 18" />
          </svg>
        </button>
        <div className="cam-phone-bar-titles">
          <p className="cam-phone-bar-step">{stepLine}</p>
          <p className="cam-phone-bar-title">{title}</p>
        </div>
        <SaveChip state={chip} onRetry={saveStatus?.state === "failed" ? saveStatus.onRetry : undefined} />
      </div>
      <div className="cam-phone-bar-segments" aria-hidden="true">
        {statuses.map((status, i) => (
          <span key={i} data-status={i === current ? "current" : status} style={{ background: segmentColour(status, i === current) }} />
        ))}
      </div>
      {bannerOpen && isOffline && (
        <div className="cam-phone-bar-banner">
          <span>{t("offlineBanner")}</span>
          <button type="button" className="cam-text-button" onClick={() => setBannerOpen(false)}>
            {t("dismiss")}
          </button>
        </div>
      )}
      {/* Only « Hors ligne » and « Pas enregistré » are announced (owner,
          2026-11-29); « Enregistré » is for the eye. Always mounted, so a
          change of text is read. */}
      <p className="sr-only" role="status" aria-live="polite">
        {announcement}
      </p>
    </header>
  );
}

function CloudIcon({ kind }: { kind: "ok" | "off" | "alert" }) {
  return (
    <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.9" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      <path d="M7 18a4.5 4.5 0 0 1-.6-8.96A6 6 0 0 1 17.7 9.5 4.3 4.3 0 0 1 17 18z" />
      {kind === "ok" && <path d="M9.5 13.5l2 2 3.5-3.5" />}
      {kind === "off" && <path d="M4 4l16 16" />}
      {kind === "alert" && <path d="M12 10v3M12 16h.01" />}
    </svg>
  );
}

function SaveChip({ state, onRetry }: { state: SaveChipState; onRetry?: () => void }) {
  const t = useTranslations("phoneWizard");
  const icon = <CloudIcon kind={state === "failed" ? "alert" : state === "offline" ? "off" : "ok"} />;
  const label =
    state === "failed" ? t("saveFailed") : state === "offline" ? t("saveOffline") : state === "saving" ? t("saving") : t("saved");
  // A save that did not land can be sent again from the chip, whether the
  // server refused it or could not be reached.
  if (onRetry && (state === "failed" || state === "offline")) {
    return (
      <button
        type="button"
        className="cam-save-chip"
        data-state={state}
        data-testid="mj-save-chip"
        onClick={onRetry}
        aria-label={state === "failed" ? t("saveFailedRetry") : t("saveOfflineRetry")}
      >
        {icon}
        <span>{label}</span>
      </button>
    );
  }
  return (
    <span className="cam-save-chip" data-state={state} data-testid="mj-save-chip">
      {icon}
      <span>{label}</span>
    </span>
  );
}
