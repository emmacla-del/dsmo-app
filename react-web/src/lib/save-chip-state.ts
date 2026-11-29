"use client";

// The save chip of the phone questionnaire's top bar (owner, 2026-11-29,
// phone-wizard-phase1.md §3). Three honest states and one transient one:
//
// - « Enregistré »: the answers are kept and the last save to the account
//   did not fail. Shown, never announced: a screen reader is not told each
//   time nothing went wrong (owner, 2026-11-29).
// - « Hors ligne »: the phone has no network (navigator.onLine is false), or
//   the last save failed because the server could not be reached. The
//   answers stay on the phone (IndexedDB, onefop-drafts.ts). Announced.
// - « Pas enregistré · Réessayer »: the server refused the save. Announced;
//   tapping it retries.
// - « Enregistrement… »: a save to the account still running after one
//   second. A quicker save shows nothing new, so the chip never flickers.

import { useEffect, useState } from "react";
import type { ServerSaveState } from "./use-onefop-server-save";

export type SaveChipState = "saved" | "saving" | "offline" | "failed";

/** How long a save runs before the chip says « Enregistrement… ». */
export const SLOW_SAVE_MS = 1000;

export interface SaveChipInput {
  online: boolean;
  serverState: ServerSaveState;
  failedOffline: boolean;
  /** The save in flight has been running for longer than SLOW_SAVE_MS. */
  slowSave: boolean;
}

export function saveChipState({ online, serverState, failedOffline, slowSave }: SaveChipInput): SaveChipState {
  if (!online) return "offline";
  if (serverState === "failed") return failedOffline ? "offline" : "failed";
  if (serverState === "saving" && slowSave) return "saving";
  return "saved";
}

/** Whether the chip's state is one a screen reader is told about. */
export function isAnnouncedSaveState(state: SaveChipState): boolean {
  return state === "offline" || state === "failed";
}

/** navigator.onLine, kept current. True where the browser cannot say. */
export function useOnline(): boolean {
  const [online, setOnline] = useState(true);
  useEffect(() => {
    if (typeof navigator === "undefined") return;
    const update = () => setOnline(navigator.onLine !== false);
    update();
    window.addEventListener("online", update);
    window.addEventListener("offline", update);
    return () => {
      window.removeEventListener("online", update);
      window.removeEventListener("offline", update);
    };
  }, []);
  return online;
}

/** True once a save has been running for SLOW_SAVE_MS; false again when it ends. */
export function useSlowSave(serverState: ServerSaveState | undefined): boolean {
  const [slow, setSlow] = useState(false);
  const saving = serverState === "saving";
  useEffect(() => {
    if (!saving) return;
    const timer = window.setTimeout(() => setSlow(true), SLOW_SAVE_MS);
    return () => {
      window.clearTimeout(timer);
      setSlow(false);
    };
  }, [saving]);
  return saving && slow;
}
