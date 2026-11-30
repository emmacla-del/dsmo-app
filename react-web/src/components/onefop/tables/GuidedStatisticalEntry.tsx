"use client";

import React, { useState, useId, useRef, useEffect, useLayoutEffect, useMemo, useCallback, type KeyboardEvent, type ReactNode } from "react";
import { useLocale, useTranslations } from "next-intl";
import type { FormData } from "@/lib/onefop-schema";
import type {
  FixedMatrixDefinition,
} from "./StatisticalTableDefinition";
import { resolveGuidedScope, type GuidedQuestionItem } from "./resolveGuidedScope";
import { useGuidedReviewGate } from "./GuidedReviewGate";
import { parseCountInput, wholeNumberMessage } from "@/lib/onefop-validation";
import { useIsPhoneViewport } from "@/lib/use-entry-mode";
import { QuestionBlock } from "../table/TableQuestionHeading";
import { KeyboardAccessory } from "../phone/KeyboardAccessory";
import { usePhoneNextCaption } from "@/lib/phone-next-caption";

export interface GuidedStatisticalEntryProps {
  definition: FixedMatrixDefinition;
  data: FormData;
  onChange: (fieldKey: string, value: unknown) => void;
  onBatchChange?: (updates: Record<string, unknown>) => void;
  className?: string;
  disabled?: boolean;
  onOpenScope?: () => void;
  /** Kept for callers; Guidé moves on with the wizard's own Continuer (single primary action). */
  onAdvanceTable?: () => void;
  /** Cells still empty after Continuer (the table's blocking message). */
  missingFieldKeys?: string[];
  /** Bumped when the respondent taps that message: open the first question with one. */
  missingJump?: number;
  /**
   * Phone, one screen per category (phone-wizard-phase1.md D): the table's
   * question for the QuestionBlock, « Tableau n sur N », and the blocking
   * message and advisory chip drawn under the category name. Given only
   * for a table the category card can show (isPhoneCardTable).
   */
  phoneHeader?: { question: string; tableOf: string | null; next?: string | null; extras: ReactNode };
  /**
   * S22Q03: the staff category in hand, one per screen, and the way to the
   * next; every category's questions, for the summary's rows.
   */
  cspStep?: {
    index: number;
    total: number;
    label: string;
    nextLabel: string | null;
    next: () => void;
    prev: () => void;
    goTo?: (index: number) => void;
    slices?: { key: string; label: string; questions: GuidedQuestionItem[] }[];
  };
}

type Gender = "female" | "male";

const hasValue = (v: unknown) => v !== undefined && v !== null && v !== "";

function findGenderBreakdowns(q: GuidedQuestionItem) {
  const maleB = q.breakdowns.find(
    (b) => b.key === "male" || b.fieldKey.toLowerCase().includes("male") || b.fieldKey.toLowerCase().includes("homme") || b.label.toLowerCase().includes("homme") || b.label.toLowerCase().includes("men")
  );
  const femaleB = q.breakdowns.find(
    (b) => b.key === "female" || b.fieldKey.toLowerCase().includes("female") || b.fieldKey.toLowerCase().includes("femme") || b.label.toLowerCase().includes("femme") || b.label.toLowerCase().includes("women")
  );
  const isGenderSplit = Boolean(maleB && femaleB && q.breakdowns.length === 2);
  return { maleB, femaleB, isGenderSplit };
}

/**
 * Whether the phone's category card can show a table (D): every question a
 * count, alone or split by sex, with no written answer beside it. Other
 * shapes keep one question per screen.
 */
export function isPhoneCardTable(questions: GuidedQuestionItem[]): boolean {
  return (
    questions.length > 0 &&
    questions.every((q) => !q.textField && (q.breakdowns.length === 1 || findGenderBreakdowns(q).isGenderSplit))
  );
}

/** « 15 à 24 » → « 15 à 24 ans », as the summary reads an age band. */
/** The first open box of a phone card's row. */
function rowInput(root: ParentNode | null, qid: string): HTMLInputElement | null {
  const row = Array.from(root?.querySelectorAll<HTMLElement>("[data-qid]") ?? []).find((el) => el.dataset.qid === qid);
  return row?.querySelector<HTMLInputElement>("input:not([disabled])") ?? null;
}

function ageText(d: string | undefined, isEn: boolean): string | undefined {
  if (!d || !/^\d/.test(d)) return d;
  if (isEn) return /^\d+ to \d+$/.test(d) ? `${d} years` : d;
  return d.replace(/^(\d+) à (\d+)$/, "$1 à $2 ans").replace(/^(\d+) et \+$/, "$1 ans et +");
}

/**
 * Guided Statistical Entry — one question per screen.
 *
 * The questions come from `resolveGuidedScope`, i.e. only the categories and
 * age groups kept by the preliminary quiz (EventFactInterview). Each screen
 * shows its context (category · dimension + contract type), the question, a
 * total, and — when the total is above 0 — the women/men split with the other
 * gender deduced automatically. The wizard's bottom Continuer / Précédent step
 * through the questions via the GuidedReviewGate `advance` / `retreat` hooks;
 * after the last question the official summary table opens for confirmation.
 *
 * Data writes are unchanged from the previous continuous-scroll version: the
 * same field keys, totals and zero-fill values are committed.
 */
export function GuidedStatisticalEntry({
  definition,
  data,
  onChange,
  onBatchChange,
  className = "",
  disabled = false,
  onOpenScope,
  missingFieldKeys,
  missingJump = 0,
  phoneHeader,
  cspStep,
}: GuidedStatisticalEntryProps) {
  const locale = useLocale().startsWith("en") ? "en" : "fr";
  const isEn = locale === "en";
  const t = useTranslations("modernJobs.guided");
  const tp = useTranslations("phoneWizard");
  const baseId = useId();
  const containerRef = useRef<HTMLDivElement>(null);
  const reviewRegistry = useGuidedReviewGate();
  // On a phone, Continuer on the last question goes straight to the next
  // table: no per-table summary (owner, 2026-11-29).
  const isPhone = useIsPhoneViewport();

  // Scope-pruned conversational questions (rows/age bands already filtered
  // by the quiz answers in resolveTableScope).
  const { questions } = useMemo(
    () => resolveGuidedScope(definition, data, locale),
    [definition, data, locale]
  );

  const isQuestionAnswered = useCallback(
    (q: GuidedQuestionItem): boolean => q.breakdowns.some((b) => hasValue(data[b.fieldKey])),
    [data]
  );

  const firstUnansweredIndex = useCallback(() => {
    const idx = questions.findIndex((q) => !isQuestionAnswered(q));
    return idx === -1 ? 0 : idx;
  }, [questions, isQuestionAnswered]);

  const unansweredQuestions = useMemo(
    () => questions.filter((q) => !isQuestionAnswered(q)),
    [questions, isQuestionAnswered]
  );
  const allAnswered = unansweredQuestions.length === 0 && questions.length > 0;

  // Phone, Guidé: the category card (D) and its summary (F) — see below.
  const phoneCards = isPhone && !!phoneHeader && isPhoneCardTable(questions);
  const isAccordion = phoneCards && definition.activeCsp != null;
  // S22Q03 is complete when every staff category is, not the one in hand.
  const tableComplete =
    isAccordion && cspStep?.slices?.length
      ? cspStep.slices.every((sl) => sl.questions.length > 0 && sl.questions.every(isQuestionAnswered))
      : allAnswered;
  // Moving between S22Q03's staff categories opens the category, not the
  // summary its completeness would otherwise open.
  const forceEntryRef = useRef(false);

  // Summary (official table) — opens after the last question. A table that
  // is already fully answered (resumed draft, or coming back from the next
  // table) opens straight on its summary.
  const [isReviewStage, setIsReviewStage] = useState<boolean>(tableComplete);
  const [currentIdx, setCurrentIdx] = useState<number>(() => firstUnansweredIndex());
  const [error, setError] = useState<string | null>(null);
  // Input whose last keystroke/paste was refused because it was not a whole
  // number ("2.5", "12abc", "-3"): marked invalid next to the error message.
  const [rejectedInput, setRejectedInput] = useState<string | null>(null);

  // Per-question typed total inputs (cache string values while typing)
  const [targetTotalInputs, setTargetTotalInputs] = useState<Record<string, string>>({});
  // Per-question typed split value (kept locally so an over-total entry can be
  // flagged instead of being silently clamped)
  const [splitDrafts, setSplitDrafts] = useState<Record<string, string>>({});
  // Multi-category cells whose typed text is not a whole number, kept as typed
  // (by field key) so what is shown is what was typed, never a rewritten value.
  const [breakdownDrafts, setBreakdownDrafts] = useState<Record<string, string>>({});
  // Which gender the respondent prefers entering first per question (default: women)
  const [preferredFirstGender, setPreferredFirstGender] = useState<Record<string, Gender>>({});

  // Reset when switching table / CSP slice (state reset during render —
  // avoids a setState-in-effect cascade).
  const resetKey = `${definition.id}|${definition.activeCsp ?? ""}`;
  const [prevResetKey, setPrevResetKey] = useState(resetKey);
  if (prevResetKey !== resetKey) {
    setPrevResetKey(resetKey);
    setIsReviewStage(forceEntryRef.current ? false : tableComplete);
    forceEntryRef.current = false;
    setCurrentIdx(firstUnansweredIndex());
    setError(null);
    setRejectedInput(null);
    setTargetTotalInputs({});
    setSplitDrafts({});
    setBreakdownDrafts({});
  }

  const safeIdx = Math.min(Math.max(0, currentIdx), Math.max(0, questions.length - 1));
  const q: GuidedQuestionItem | undefined = questions[safeIdx];

  const answeredCount = questions.length - unansweredQuestions.length;

  // ── Phone: one screen per category (owner, 2026-11-29,
  // phone-wizard-phase1.md D). A category's age bands share one card, each
  // a Total and a « dont femmes », the men deduced as before. The diploma
  // table (S22Q03, one staff category per screen) lists its diplomas, one
  // open at a time. Same handlers, same keys and values as one question per
  // screen: only how the cells are reached changes.
  const groups = useMemo(() => {
    const out: { key: string; title: string; items: { q: GuidedQuestionItem; idx: number }[] }[] = [];
    questions.forEach((qq, idx) => {
      const last = out[out.length - 1];
      if (last && last.key === qq.rowId) last.items.push({ q: qq, idx });
      else out.push({ key: qq.rowId, title: qq.categoryTag || qq.rowLabel, items: [{ q: qq, idx }] });
    });
    return out;
  }, [questions]);
  const currentGroup = Math.max(0, groups.findIndex((g) => g.items.some((it) => it.idx === safeIdx)));
  const screenItems = isAccordion ? groups.flatMap((g) => g.items) : (groups[currentGroup]?.items ?? []);
  const screenKey = `${resetKey}|${isAccordion ? "all" : currentGroup}`;
  // Continuer was refused on this screen: its rows say why.
  const [attemptedScreen, setAttemptedScreen] = useState<string | null>(null);

  // « Suivant » names what comes next, under the bottom bar's button: the
  // next category, « Voir le tableau » on the last; on the summary the
  // button reads « Valider », over the next table or topic (D, F).
  const setNextCaption = usePhoneNextCaption();
  const nextCategory = isAccordion
    ? (cspStep && cspStep.index < cspStep.total - 1 ? cspStep.nextLabel : null)
    : (groups[currentGroup + 1]?.title ?? null);
  const hintLabel = phoneCards && isReviewStage ? tp("validate") : null;
  const hintCaption = !phoneCards
    ? null
    : isReviewStage
      ? (phoneHeader?.next ?? null)
      : (nextCategory ?? tp("seeTable"));
  useEffect(() => {
    if (!setNextCaption) return;
    setNextCaption(hintLabel || hintCaption ? { label: hintLabel, caption: hintCaption } : null);
    return () => setNextCaption(null);
  }, [setNextCaption, hintLabel, hintCaption]);

  // ── Commit helpers (same writes as before) ──
  const handleCommitUpdates = (updates: Record<string, unknown>) => {
    if (onBatchChange) {
      onBatchChange(updates);
    } else {
      Object.entries(updates).forEach(([k, v]) => onChange(k, v));
    }
  };

  const displayTotalFor = (qq: GuidedQuestionItem): string => {
    const raw = targetTotalInputs[qq.id];
    if (raw !== undefined) return raw;
    const hasAny = qq.breakdowns.some((b) => hasValue(data[b.fieldKey]));
    const total = qq.getCurrentTotal(data);
    return hasAny || total > 0 ? String(total) : "";
  };

  const readNum = (fieldKey?: string): number | null =>
    fieldKey && hasValue(data[fieldKey]) ? Number(data[fieldKey]) : null;

  // Primary total. For a gender split, a known primary-gender value is kept and
  // the other gender re-deduced when the total changes.
  const handleTargetTotalChange = (qq: GuidedQuestionItem, valStr: string) => {
    // Only whole non-negative numbers are answers. Anything else stays on
    // screen exactly as typed, with the reason, and is never rewritten into
    // another number: refusing a keystroke instead let the next digit be
    // appended to the last accepted text ("2" + "5" after a refused "." gave
    // 25). While the text is not a count, the question holds no answer
    // (its cells are cleared), so neither 25 nor a stale 2 can be kept.
    const input = parseCountInput(valStr);
    if (input.kind === "invalid") {
      setRejectedInput("total");
      setError(wholeNumberMessage(locale));
      setTargetTotalInputs((prev) => ({ ...prev, [qq.id]: valStr }));
      // A multi-category question's cells are typed one by one, not derived
      // from this total, so they are kept; validateQuestion still blocks.
      if (qq.breakdowns.length <= 2) {
        const updates: Record<string, unknown> = {};
        if (qq.totalFieldKey) updates[qq.totalFieldKey] = null;
        qq.breakdowns.forEach((b) => {
          updates[b.fieldKey] = null;
        });
        handleCommitUpdates(updates);
      }
      return;
    }
    const clean = input.kind === "empty" ? "" : input.text;
    setRejectedInput(null);
    setTargetTotalInputs((prev) => ({ ...prev, [qq.id]: clean }));
    setError(null);

    if (clean === "") {
      const updates: Record<string, unknown> = {};
      if (qq.totalFieldKey) updates[qq.totalFieldKey] = null;
      qq.breakdowns.forEach((b) => {
        updates[b.fieldKey] = null;
      });
      setSplitDrafts((prev) => ({ ...prev, [qq.id]: "" }));
      handleCommitUpdates(updates);
      return;
    }

    const parsed = parseInt(clean, 10);
    if (Number.isNaN(parsed) || parsed < 0) return;

    if (parsed === 0) {
      const updates: Record<string, unknown> = {};
      if (qq.totalFieldKey) updates[qq.totalFieldKey] = 0;
      qq.breakdowns.forEach((b) => {
        updates[b.fieldKey] = 0;
      });
      setSplitDrafts((prev) => ({ ...prev, [qq.id]: "" }));
      handleCommitUpdates(updates);
      return;
    }

    if (qq.breakdowns.length === 1) {
      const updates: Record<string, unknown> = {
        [qq.breakdowns[0].fieldKey]: parsed,
      };
      if (qq.totalFieldKey) updates[qq.totalFieldKey] = parsed;
      handleCommitUpdates(updates);
      return;
    }

    const { maleB, femaleB, isGenderSplit } = findGenderBreakdowns(qq);
    if (isGenderSplit && maleB && femaleB) {
      const first = preferredFirstGender[qq.id] || "female";
      const primaryKey = first === "female" ? femaleB.fieldKey : maleB.fieldKey;
      const draft = splitDrafts[qq.id];
      const primary = draft !== undefined && draft !== "" ? Number(draft) : readNum(primaryKey);
      if (primary != null && primary <= parsed) {
        const secondary = parsed - primary;
        const updates: Record<string, unknown> = {
          [femaleB.fieldKey]: first === "female" ? primary : secondary,
          [maleB.fieldKey]: first === "female" ? secondary : primary,
        };
        if (qq.totalFieldKey) updates[qq.totalFieldKey] = parsed;
        handleCommitUpdates(updates);
      }
    }
  };

  // Smart split: the respondent types one gender, the other is deduced.
  const handleGenderSplitChange = (qq: GuidedQuestionItem, primaryGender: Gender, rawVal: string, totalCount: number) => {
    const { maleB, femaleB } = findGenderBreakdowns(qq);
    if (!maleB || !femaleB) return;
    const input = parseCountInput(rawVal);
    if (input.kind === "invalid") {
      // Kept as typed, with the reason; neither sex is stored (nor deduced)
      // from it — see handleTargetTotalChange.
      setRejectedInput("split");
      setError(wholeNumberMessage(locale));
      setSplitDrafts((prev) => ({ ...prev, [qq.id]: rawVal }));
      handleCommitUpdates({ [femaleB.fieldKey]: null, [maleB.fieldKey]: null });
      return;
    }
    const clean = input.kind === "empty" ? "" : input.text;
    setRejectedInput(null);
    setSplitDrafts((prev) => ({ ...prev, [qq.id]: clean }));

    if (clean === "") {
      setError(null);
      handleCommitUpdates({
        [primaryGender === "female" ? femaleB.fieldKey : maleB.fieldKey]: null,
      });
      return;
    }

    const parsedPrimary = parseInt(clean, 10);
    if (Number.isNaN(parsedPrimary) || parsedPrimary < 0) return;

    if (parsedPrimary > totalCount) {
      // Not committed: flagged so the respondent corrects it (no silent clamp).
      setError(t("cannotExceedTotal", { total: totalCount }));
      return;
    }
    setError(null);

    const deducedSecondary = totalCount - parsedPrimary;
    const updates: Record<string, unknown> = {
      [femaleB.fieldKey]: primaryGender === "female" ? parsedPrimary : deducedSecondary,
      [maleB.fieldKey]: primaryGender === "female" ? deducedSecondary : parsedPrimary,
    };
    if (qq.totalFieldKey) updates[qq.totalFieldKey] = totalCount;
    handleCommitUpdates(updates);
  };

  // General sub-breakdown numeric input change for multi-category tables (>2 breakdowns)
  const handleGeneralBreakdownChange = (qq: GuidedQuestionItem, fieldKey: string, rawVal: string) => {
    const input = parseCountInput(rawVal);
    // Kept as typed while it is not a count (see handleTargetTotalChange);
    // the cell itself is cleared, never set to a rewritten number.
    if (input.kind === "invalid") {
      setBreakdownDrafts((prev) => ({ ...prev, [fieldKey]: rawVal }));
      setRejectedInput(fieldKey);
      setError(wholeNumberMessage(locale));
    } else {
      setBreakdownDrafts((prev) => {
        if (!(fieldKey in prev)) return prev;
        const next = { ...prev };
        delete next[fieldKey];
        return next;
      });
      setRejectedInput(null);
      setError(null);
    }
    const val: number | null = input.kind === "count" ? input.value : null;

    const updates: Record<string, unknown> = { [fieldKey]: val };
    let newSum = 0;
    let anyFilled = false;
    qq.breakdowns.forEach((b) => {
      const curV = b.fieldKey === fieldKey ? val : readNum(b.fieldKey);
      if (curV != null) {
        newSum += curV;
        anyFilled = true;
      }
    });
    if (qq.totalFieldKey) {
      updates[qq.totalFieldKey] = anyFilled ? newSum : null;
    }
    const curTarget = targetTotalInputs[qq.id];
    if (anyFilled && (!curTarget || Number(curTarget) === 0)) {
      setTargetTotalInputs((prev) => ({ ...prev, [qq.id]: String(newSum) }));
    }
    handleCommitUpdates(updates);
  };

  // Auto-fill remainder into first unfilled/zero breakdown
  const handleAutoFillRemainder = (qq: GuidedQuestionItem, target: number, currentSum: number) => {
    if (target <= currentSum) return;
    const remainder = target - currentSum;
    const emptyB =
      qq.breakdowns.find((b) => !hasValue(data[b.fieldKey]) || Number(data[b.fieldKey]) === 0) ||
      qq.breakdowns[qq.breakdowns.length - 1];
    if (emptyB) {
      const curVal = Number(data[emptyB.fieldKey] ?? 0);
      const updates: Record<string, unknown> = { [emptyB.fieldKey]: curVal + remainder };
      if (qq.totalFieldKey) updates[qq.totalFieldKey] = target;
      setError(null);
      setRejectedInput(null);
      handleCommitUpdates(updates);
    }
  };

  const handleClearQuestion = (qq: GuidedQuestionItem) => {
    const updates: Record<string, null> = {};
    if (qq.totalFieldKey) updates[qq.totalFieldKey] = null;
    qq.breakdowns.forEach((b) => {
      updates[b.fieldKey] = null;
    });
    setTargetTotalInputs((prev) => {
      const next = { ...prev };
      delete next[qq.id];
      return next;
    });
    setSplitDrafts((prev) => {
      const next = { ...prev };
      delete next[qq.id];
      return next;
    });
    setBreakdownDrafts((prev) => {
      const next = { ...prev };
      qq.breakdowns.forEach((b) => delete next[b.fieldKey]);
      return next;
    });
    setError(null);
    setRejectedInput(null);
    handleCommitUpdates(updates);
  };

  // ── Validation of the current screen (structural, blocks Continuer only
  // for an unanswered or internally inconsistent question) ──
  const validateQuestion = (qq: GuidedQuestionItem): string | null => {
    const totalStr = displayTotalFor(qq);
    if (totalStr === "") {
      return t("enterTotalOrNone");
    }
    // Text kept as typed that is not a whole number is not an answer.
    const typed = [totalStr, splitDrafts[qq.id] ?? "", ...qq.breakdowns.map((b) => breakdownDrafts[b.fieldKey] ?? "")];
    if (typed.some((v) => parseCountInput(v).kind === "invalid")) {
      return wholeNumberMessage(locale);
    }
    const target = parseInt(totalStr, 10);
    if (qq.textField && target > 0 && !String(data[qq.textField.fieldKey] ?? "").trim()) {
      return t("specifyTextField", { field: qq.textField.label.replace(/\s*\d+$/, "").toLowerCase() });
    }
    if (target === 0 || qq.breakdowns.length <= 1) return null;

    const { maleB, femaleB, isGenderSplit } = findGenderBreakdowns(qq);
    if (isGenderSplit && maleB && femaleB) {
      const draft = splitDrafts[qq.id];
      if (draft !== undefined && draft !== "" && Number(draft) > target) {
        return t("cannotExceedTotal", { total: target });
      }
      const m = readNum(maleB.fieldKey);
      const f = readNum(femaleB.fieldKey);
      if (m == null || f == null || m + f !== target) {
        return t("enterWomenCount");
      }
      return null;
    }

    const sum = qq.breakdowns.reduce((acc, b) => acc + (readNum(b.fieldKey) ?? 0), 0);
    if (sum < target) {
      return t("remainingToDistributeSentence", { count: target - sum });
    }
    if (sum > target) {
      return t("exceedsTotalSentence", { count: sum - target });
    }
    return null;
  };

  // Focus the first input of the screen after a step (not on first mount);
  // on the summary, its heading, so focus is not left on a removed input.
  const focusAfterStepRef = useRef(false);
  useEffect(() => {
    if (!focusAfterStepRef.current) return;
    focusAfterStepRef.current = false;
    const root = containerRef.current;
    if (!root) return;
    if (isReviewStage) {
      root.querySelector<HTMLElement>("[data-guided-review-heading]")?.focus({ preventScroll: true });
      return;
    }
    root.scrollIntoView({ behavior: "smooth", block: "nearest" });
    const rowId = questions[safeIdx]?.id;
    const input =
      (phoneCards && rowId
        ? rowInput(root, rowId)
        : null) ?? root.querySelector<HTMLInputElement>("input:not([disabled])");
    if (input) {
      input.focus();
      input.select();
    }
  }, [safeIdx, isReviewStage]);

  const goTo = useCallback((idx: number) => {
    focusAfterStepRef.current = true;
    setError(null);
    setRejectedInput(null);
    setIsReviewStage(false);
    setCurrentIdx(idx);
  }, []);

  // The table's « N cases restent à remplir » was tapped: open the first
  // question holding an empty cell (a breakdown, its total or its text).
  const shownMissingJump = useRef(missingJump);
  useEffect(() => {
    if (shownMissingJump.current === missingJump) return;
    shownMissingJump.current = missingJump;
    const missing = new Set(missingFieldKeys ?? []);
    const idx = questions.findIndex(
      (item) =>
        item.breakdowns.some((b) => missing.has(b.fieldKey)) ||
        (item.totalFieldKey !== undefined && missing.has(item.totalFieldKey)) ||
        (item.textField !== undefined && missing.has(item.textField.fieldKey))
    );
    const target = idx === -1 ? firstUnansweredIndex() : idx;
    if (target === safeIdx && !isReviewStage) {
      // Already on that question: no step to trigger the focus effect.
      const input = containerRef.current?.querySelector<HTMLInputElement>("input:not([disabled])");
      input?.focus();
      input?.scrollIntoView({ block: "center" });
      return;
    }
    goTo(target);
  }, [missingJump, missingFieldKeys, questions, goTo, firstUnansweredIndex, safeIdx, isReviewStage]);

  const openReview = useCallback(() => {
    setError(null);
    setIsReviewStage(true);
  }, []);

  const exitReview = useCallback(() => {
    setIsReviewStage(false);
  }, []);

  // A phone's row, checked as Continuer checks a question; an empty total
  // asks for a number, there being no « Aucun (0) » button on the card.
  const phoneRowError = (qq: GuidedQuestionItem): string | null =>
    displayTotalFor(qq) === "" ? tp("enterNumber") : validateQuestion(qq);

  const advancePhoneCards = (): boolean => {
    const bad = screenItems.find(({ q: qq }) => phoneRowError(qq));
    if (bad) {
      setAttemptedScreen(screenKey);
      if (isAccordion) setCurrentIdx(bad.idx);
      requestAnimationFrame(() => {
        rowInput(containerRef.current, bad.q.id)?.focus();
      });
      return true;
    }
    setAttemptedScreen(null);
    if (isAccordion) {
      if (cspStep && cspStep.index < cspStep.total - 1) {
        forceEntryRef.current = true;
        cspStep.next();
        return true;
      }
    } else if (currentGroup < groups.length - 1) {
      goTo(groups[currentGroup + 1].items[0].idx);
      return true;
    }
    // The last category: the table's summary (F), then Valider moves on.
    focusAfterStepRef.current = true;
    openReview();
    containerRef.current?.scrollIntoView({ block: "start" });
    return true;
  };

  const advance = (): boolean => {
    if (questions.length === 0 || isReviewStage || !q) return false;
    if (phoneCards) return advancePhoneCards();
    const err = validateQuestion(q);
    if (err) {
      setError(err);
      const root = containerRef.current;
      const bad = root?.querySelector<HTMLInputElement>("input[data-guided-primary]");
      bad?.focus();
      return true;
    }
    if (safeIdx < questions.length - 1) {
      goTo(safeIdx + 1);
    } else if (isPhone) {
      // Not handled here: the section opens the next table.
      return false;
    } else {
      focusAfterStepRef.current = true;
      openReview();
      containerRef.current?.scrollIntoView({ behavior: "smooth", block: "start" });
    }
    return true;
  };

  const retreat = (): boolean => {
    if (questions.length === 0) return false;
    if (isReviewStage) {
      goTo(questions.length - 1);
      return true;
    }
    if (phoneCards) {
      setAttemptedScreen(null);
      if (isAccordion) {
        if (cspStep && cspStep.index > 0) {
          forceEntryRef.current = true;
          cspStep.prev();
          return true;
        }
        return false;
      }
      if (currentGroup > 0) {
        goTo(groups[currentGroup - 1].items[0].idx);
        return true;
      }
      return false;
    }
    if (safeIdx > 0) {
      goTo(safeIdx - 1);
      return true;
    }
    return false;
  };

  // Latest step handlers for the section-level gate (read at click time).
  const advanceRef = useRef(advance);
  const retreatRef = useRef(retreat);
  // Layout effect: refreshed synchronously after each commit, so a Continuer
  // click right after "Aucun (0)" never runs a stale handler.
  useLayoutEffect(() => {
    advanceRef.current = advance;
    retreatRef.current = retreat;
  });

  // Register in section-level review gate
  useEffect(() => {
    if (!reviewRegistry) return;
    reviewRegistry.register(definition.id, {
      tableId: definition.id,
      isReviewing: isReviewStage,
      allAnswered,
      openReview,
      exitReview,
      advance: () => advanceRef.current(),
      retreat: () => retreatRef.current(),
    });
    return () => {
      reviewRegistry.unregister(definition.id);
    };
  }, [reviewRegistry, definition.id, isReviewStage, allAnswered, openReview, exitReview]);

  // Enter: total → split (if needed) → next question / summary
  const handleKeyDown = (e: KeyboardEvent<HTMLInputElement>) => {
    if (e.key !== "Enter") return;
    e.preventDefault();
    const root = containerRef.current;
    const inputs = Array.from(root?.querySelectorAll<HTMLInputElement>("input:not([disabled])") || []);
    const i = inputs.indexOf(e.currentTarget);
    const next = i >= 0 ? inputs[i + 1] : undefined;
    if (next && next.value === "") {
      next.focus();
      next.select();
      return;
    }
    // On a phone the last question has no summary to open: close the
    // keyboard instead, so the pinned Continuer comes back into view.
    if (!advance()) e.currentTarget.blur();
  };

  // Enter goes to the next box in reading order; on the last it closes the
  // keyboard and leaves the screen as it is (phone-wizard-phase1.md E).
  const handlePhoneKeyDown = (e: KeyboardEvent<HTMLInputElement>) => {
    if (e.key !== "Enter") return;
    e.preventDefault();
    const inputs = Array.from(
      containerRef.current?.querySelectorAll<HTMLInputElement>(".cam-cat-input:not([disabled])") ?? [],
    );
    const next = inputs[inputs.indexOf(e.currentTarget) + 1];
    if (next) {
      next.focus();
      next.select();
    } else {
      e.currentTarget.blur();
    }
  };
  // The box being typed in stays in the middle of what the keyboard leaves.
  const keepInView = (el: HTMLElement) => {
    window.setTimeout(() => {
      if (document.activeElement === el) el.scrollIntoView?.({ block: "center" });
    }, 300);
  };

  function renderPhoneRow(qq: GuidedQuestionItem, category: string, isLastRow: boolean) {
    const { femaleB, isGenderSplit } = findGenderBreakdowns(qq);
    const totalStr = displayTotalFor(qq);
    const totalIn = parseCountInput(totalStr);
    const target = totalIn.kind === "count" ? totalIn.value : null;
    const draft = splitDrafts[qq.id];
    const womenCommitted = readNum(femaleB?.fieldKey);
    const womenShown =
      target === 0 ? "0" : draft !== undefined ? draft : womenCommitted != null ? String(womenCommitted) : "";
    const womenIn = parseCountInput(womenShown);
    const men =
      isGenderSplit && target != null && target > 0 && womenIn.kind === "count" && womenIn.value <= target
        ? target - womenIn.value
        : null;
    const live =
      totalIn.kind === "invalid" || womenIn.kind === "invalid"
        ? wholeNumberMessage(locale)
        : target != null && womenIn.kind === "count" && womenIn.value > target
          ? t("cannotExceedTotal", { total: target })
          : null;
    const err = live ?? (attemptedScreen === screenKey ? phoneRowError(qq) : null);
    const label = ageText(qq.dimensionTag, isEn) ?? qq.rowLabel;
    const errId = `${baseId}-${qq.id}-err`;
    const common = {
      type: "text" as const,
      inputMode: "numeric" as const,
      pattern: "[0-9]*",
      autoComplete: "off",
      className: "cam-cat-input",
      "aria-invalid": err ? true : undefined,
      "aria-describedby": err ? errId : undefined,
      onKeyDown: handlePhoneKeyDown,
      onFocus: (e: React.FocusEvent<HTMLInputElement>) => keepInView(e.currentTarget),
    };
    return (
      <div key={qq.id} className="cam-cat-row" data-qid={qq.id} data-split={isGenderSplit ? "" : undefined}>
        <div className="cam-cat-label">
          <span>{label}</span>
          {men != null && <span className="cam-cat-men">{tp("menDeduced", { n: men })}</span>}
        </div>
        {/* On a small phone or with large text the row reflows and each box
            shows its own label (phone-wizard-phase1.md M); otherwise the
            wrapper and its label are not drawn and the column heads serve. */}
        <div className="cam-cat-field">
          <span className="cam-cat-field-label" aria-hidden="true">
            {tp("totalCol")}
          </span>
          <input
            {...common}
            value={totalStr}
            disabled={disabled}
            enterKeyHint={isLastRow && !isGenderSplit ? "done" : "next"}
            aria-label={`${category}, ${label}, ${tp("cellTotal")}`}
            data-cell-name={`${label} · ${tp("cellTotal")}`}
            onChange={(e) => handleTargetTotalChange(qq, e.target.value)}
          />
        </div>
        {isGenderSplit && (
          <div className="cam-cat-field">
            <span className="cam-cat-field-label" aria-hidden="true">
              {tp("womenCol")}
            </span>
            <input
              {...common}
              value={womenShown}
              disabled={disabled || target == null || target === 0}
              enterKeyHint={isLastRow ? "done" : "next"}
              aria-label={`${category}, ${label}, ${tp("cellWomen")}`}
              data-cell-name={`${label} · ${tp("cellWomen")}`}
              onChange={(e) => handleGenderSplitChange(qq, "female", e.target.value, target ?? 0)}
            />
          </div>
        )}
        {/* A line kept for the message, so one appearing moves nothing. */}
        <p id={errId} className="cam-cat-error" role={err ? "alert" : undefined}>
          {err ?? ""}
        </p>
      </div>
    );
  }

  function phoneTotals(items: { q: GuidedQuestionItem }[]) {
    let total = 0;
    let women = 0;
    let men = 0;
    let split = false;
    // A row whose total is typed but whose women are not yet: its total
    // counts, but the sexes cannot be summed until it is answered.
    let pending = false;
    let typed = false;
    for (const { q: qq } of items) {
      if (!isQuestionAnswered(qq)) {
        const shown = parseCountInput(displayTotalFor(qq));
        if (shown.kind === "count") {
          total += shown.value;
          typed = true;
          pending = true;
        }
        continue;
      }
      typed = true;
      total += qq.getCurrentTotal(data);
      const { maleB, femaleB, isGenderSplit } = findGenderBreakdowns(qq);
      if (isGenderSplit) {
        split = true;
        women += readNum(femaleB?.fieldKey) ?? 0;
        men += readNum(maleB?.fieldKey) ?? 0;
      }
    }
    return { total, women, men, split: split && !pending, typed };
  }

  function phoneTotalLine(category: string, items: { q: GuidedQuestionItem }[]) {
    const { total, women, men, split } = phoneTotals(items);
    const name = isEn ? category : category.charAt(0).toLocaleLowerCase("fr") + category.slice(1);
    return split
      ? tp("categoryTotal", { category: name, total, women, men })
      : tp("categoryTotalPlain", { category: name, total });
  }

  function renderPhoneGrid(items: { q: GuidedQuestionItem }[], category: string) {
    const split = items.some(({ q: qq }) => findGenderBreakdowns(qq).isGenderSplit);
    const ages = items.every(({ q: qq }) => /^\d/.test(qq.dimensionTag ?? ""));
    return (
      <>
        <div className="cam-cat-head" data-split={split ? "" : undefined} aria-hidden="true">
          <span>{ages ? tp("ageCol") : ""}</span>
          <span>{tp("totalCol")}</span>
          {split && <span>{tp("womenCol")}</span>}
        </div>
        {items.map(({ q: qq }, i) => renderPhoneRow(qq, category, i === items.length - 1))}
      </>
    );
  }

  function renderPhoneCards(header: NonNullable<GuidedStatisticalEntryProps["phoneHeader"]>) {
    const category = isAccordion ? (cspStep?.label ?? "") : (groups[currentGroup]?.title ?? "");
    const position = isAccordion
      ? cspStep && cspStep.total > 1
        ? tp("categoryOf", { n: cspStep.index + 1, total: cspStep.total })
        : null
      : groups.length > 1
        ? tp("categoryOf", { n: currentGroup + 1, total: groups.length })
        : null;
    const meta = [header.tableOf, position].filter(Boolean).join(" · ") || null;
    return (
      <div
        ref={containerRef}
        id={`guided-table-${definition.id}`}
        className={`cam-cat-entry ${className}`}
        data-testid={`guided-table-${definition.id}`}
      >
        <QuestionBlock question={header.question} howTo={tp("byCategory")} meta={meta} />
        <h3 className="cam-cat-title">{category}</h3>
        {header.extras}
        <div className="cam-cat-card">
          {isAccordion
            ? groups.map((g, gi) => {
                const open = gi === currentGroup;
                const sum = phoneTotals(g.items);
                const answered = sum.typed;
                const bodyId = `${baseId}-dip-${g.key}`;
                return (
                  <div key={g.key} className="cam-dip" data-open={open ? "" : undefined}>
                    <button
                      type="button"
                      className="cam-dip-head"
                      aria-expanded={open}
                      aria-controls={bodyId}
                      onClick={() => {
                        if (!open) setCurrentIdx(g.items[0].idx);
                      }}
                    >
                      <span className="cam-dip-name">{g.title}</span>
                      <span className="cam-dip-sum">
                        {answered
                          ? sum.split
                            ? tp("womenShort", { total: sum.total, women: sum.women })
                            : String(sum.total)
                          : tp("toFill")}
                      </span>
                      <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
                        <path d={open ? "M6 15l6-6 6 6" : "M6 9l6 6 6-6"} />
                      </svg>
                    </button>
                    {open && (
                      <div id={bodyId} className="cam-dip-body">
                        {renderPhoneGrid(g.items, `${category}, ${g.title}`)}
                      </div>
                    )}
                  </div>
                );
              })
            : renderPhoneGrid(screenItems, category)}
          <p className="cam-cat-footer">{phoneTotalLine(category, screenItems)}</p>
        </div>
        <p className="cam-cat-zero">{tp("zeroHint")}</p>
        <KeyboardAccessory containerRef={containerRef} />
      </div>
    );
  }


  // ── Phone: the table's summary (owner, 2026-11-29, phone-wizard-phase1.md
  // F). A matrix, category × age band in scope, each number with its women
  // under it; « Modifier » reopens a category. Valider (the wizard's bottom
  // bar) moves on. S22Q03's rows are its staff categories, summed over the
  // diplomas.
  function renderPhoneSummary(header: NonNullable<GuidedStatisticalEntryProps["phoneHeader"]>) {
    type SummaryRow = { key: string; title: string; items: GuidedQuestionItem[]; edit: () => void };
    const rows: SummaryRow[] =
      isAccordion && cspStep?.slices?.length
        ? cspStep.slices.map((sl, i) => ({
            key: sl.key,
            title: sl.label,
            items: sl.questions,
            edit: () => {
              if (i === cspStep.index) {
                goTo(0);
              } else {
                forceEntryRef.current = true;
                cspStep.goTo?.(i);
              }
            },
          }))
        : groups.map((g) => ({
            key: g.key,
            title: g.title,
            items: g.items.map((it) => it.q),
            edit: () => goTo(g.items[0].idx),
          }));
    const all = rows.flatMap((r) => r.items);
    const bands: string[] = [];
    for (const qq of all) {
      if (qq.dimensionTag && !bands.includes(qq.dimensionTag)) bands.push(qq.dimensionTag);
    }
    const split = all.some((qq) => findGenderBreakdowns(qq).isGenderSplit);
    const complete = all.length > 0 && all.every(isQuestionAnswered);

    // One cell: the answered questions it covers, or null while one is not.
    const cell = (items: GuidedQuestionItem[]) => {
      if (items.length === 0 || !items.every(isQuestionAnswered)) return null;
      let total = 0;
      let women = 0;
      for (const qq of items) {
        total += qq.getCurrentTotal(data);
        const { femaleB } = findGenderBreakdowns(qq);
        women += readNum(femaleB?.fieldKey) ?? 0;
      }
      return { total, women };
    };
    const renderCell = (items: GuidedQuestionItem[], key: string) => {
      const v = cell(items);
      return (
        <td key={key} className="cam-sum-num">
          {v ? (
            <>
              <span>{v.total}</span>
              {split && <span className="cam-sum-women">{tp("womenAbbr", { n: v.women })}</span>}
            </>
          ) : (
            <span className="cam-sum-missing" aria-label={t("notAnswered")}>—</span>
          )}
        </td>
      );
    };
    const byBand = (items: GuidedQuestionItem[], band: string) => items.filter((qq) => qq.dimensionTag === band);
    const firstMissing = all.find((qq) => !isQuestionAnswered(qq));
    const firstMissingRow = firstMissing ? rows.find((r) => r.items.includes(firstMissing)) : undefined;

    return (
      <div
        ref={containerRef}
        id={`guided-review-${definition.id}`}
        className={`cam-sum ${className}`}
        data-testid={`guided-review-${definition.id}`}
        // The summary heads the table as the question block does: the
        // part's own title above it is hidden (globals.css).
        data-named-heading=""
      >
        <div className="cam-sum-head">
          <h3 data-guided-review-heading tabIndex={-1} className="cam-sum-title">
            {t("checkAnswers")}
          </h3>
          {complete && (
            <span className="cam-sum-complete">
              <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.5" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
                <path d="M5 12l5 5L20 7" />
              </svg>
              {tp("complete")}
            </span>
          )}
        </div>
        <div className="cam-sum-question">
          <p className="cam-sum-kicker">{tp("question")}</p>
          <p className="cam-sum-qtext">{header.question}</p>
        </div>
        {header.extras}
        {!complete && firstMissingRow && (
          <div role="status" className="cam-sum-incomplete">
            <span>{t("unansweredCount", { count: all.filter((qq) => !isQuestionAnswered(qq)).length })}</span>
            <button type="button" onClick={firstMissingRow.edit}>
              {t("answerThem")}
            </button>
          </div>
        )}
        <div className="cam-sum-card">
          <div className="cam-sum-scroll">
            <table className="cam-sum-table">
              <thead>
                <tr>
                  <th scope="col" className="cam-sum-cat">{tp("categoryCol")}</th>
                  {bands.map((b) => (
                    <th key={b} scope="col" className="cam-sum-num">{ageText(b, isEn)}</th>
                  ))}
                  <th scope="col" className="cam-sum-num">{tp("totalCol")}</th>
                </tr>
              </thead>
              <tbody>
                {rows.map((r) => (
                  <tr key={r.key}>
                    <th scope="row" className="cam-sum-cat">
                      <span className="cam-sum-name">{r.title}</span>
                      <button type="button" className="cam-sum-edit" onClick={r.edit}>
                        {tp("edit")}
                        <span className="sr-only"> {r.title}</span>
                      </button>
                    </th>
                    {bands.map((b) => renderCell(byBand(r.items, b), b))}
                    {renderCell(r.items, "total")}
                  </tr>
                ))}
              </tbody>
              <tfoot>
                <tr>
                  <th scope="row" className="cam-sum-cat">{tp("totalCol")}</th>
                  {bands.map((b) => renderCell(byBand(all, b), b))}
                  {renderCell(all, "total")}
                </tr>
              </tfoot>
            </table>
          </div>
        </div>
      </div>
    );
  }

  // ── EMPTY STATE: Scope completely excludes this table ──
  if (questions.length === 0) {
    return (
      <div
        className={`w-full flex flex-col items-center justify-center p-8 bg-[var(--cam-surface-subtle)] border border-[var(--cam-border)] rounded-[6px] text-center gap-3 font-sans ${className}`}
        data-testid={`guided-empty-${definition.id}`}
      >
        <h4 className="text-[length:var(--cam-font-size-base)] font-bold text-[var(--cam-text)]">
          {t("noActiveCategories")}
        </h4>
        <p className="text-[length:var(--cam-font-size-2xs)] text-[var(--cam-text-muted)] max-w-md">
          {t("excludedByQuiz")}
        </p>
        {onOpenScope && (
          <button
            type="button"
            onClick={onOpenScope}
            className="mt-2 inline-flex items-center gap-1.5 px-3.5 py-1.5 rounded-[4px] text-[length:var(--cam-font-size-2xs)] font-semibold bg-white border border-[var(--cam-green)] text-[var(--cam-green)] hover:bg-[var(--cam-success-bg)] transition-colors cursor-pointer"
          >
            {t("modifyScope")}
          </button>
        )}
      </div>
    );
  }

  // ── SUMMARY: a plain list of the answers (no grid — Guidé never shows the
  // Tableau view). Each line can be reopened; the wizard's bottom Continuer
  // is the single action that moves on to the next table.
  if (isReviewStage && phoneCards && phoneHeader) {
    return renderPhoneSummary(phoneHeader);
  }

  if (isReviewStage) {
    const people = (n: number) =>
      t("people", { count: n });
    const splitText = (qq: GuidedQuestionItem) => {
      const { maleB: mB, femaleB: fB, isGenderSplit: gs } = findGenderBreakdowns(qq);
      if (gs && mB && fB) {
        const m = readNum(mB.fieldKey) ?? 0;
        const f = readNum(fB.fieldKey) ?? 0;
        return t("menWomenSplit", { men: m, women: f });
      }
      if (qq.breakdowns.length > 1) {
        return qq.getCurrentBreakdowns(data).map((b) => `${b.label} ${b.value ?? 0}`).join(" · ");
      }
      return "";
    };

    // Group lines by category (row) so the category is read once.
    const groups: { title: string; items: { q: GuidedQuestionItem; idx: number }[] }[] = [];
    questions.forEach((qq, idx) => {
      const title = qq.categoryTag || qq.rowLabel;
      const last = groups[groups.length - 1];
      if (last && last.title === title) last.items.push({ q: qq, idx });
      else groups.push({ title, items: [{ q: qq, idx }] });
    });

    const grandTotal = questions.reduce((sum, qq) => sum + (isQuestionAnswered(qq) ? qq.getCurrentTotal(data) : 0), 0);
    const contract = questions[0]?.contractType;
    const contractLabel =
      contract === "permanent" ? t("permanentCdi")
        : contract === "temporary" ? t("temporaryCdd") : null;

    return (
      <div
        ref={containerRef}
        id={`guided-review-${definition.id}`}
        className={`w-full flex flex-col gap-4 font-sans max-w-[760px] ${className}`}
        data-testid={`guided-review-${definition.id}`}
      >
        <div className="flex flex-wrap items-start justify-between gap-3">
          <div>
            <h3 data-guided-review-heading tabIndex={-1} className="text-[length:var(--cam-font-size-base)] font-bold text-[var(--cam-text)] m-0 outline-none">
              {t("checkAnswers")}
            </h3>
            <p className="text-[length:var(--cam-font-size-2xs)] text-[var(--cam-text-muted)] mt-1 mb-0">
              {t("checkAnswersHint")}
            </p>
          </div>
          {contractLabel && (
            <span
              className={`text-[length:var(--cam-font-size-3xs)] font-bold uppercase tracking-wider px-2.5 py-0.5 rounded-[3px] border ${
                contract === "permanent"
                  ? "text-emerald-800 bg-emerald-50 border-emerald-200"
                  : "text-amber-800 bg-amber-50 border-amber-200"
              }`}
            >
              {contractLabel}
            </span>
          )}
        </div>

        {!allAnswered && (
          <div
            role="status"
            className="flex flex-wrap items-center justify-between gap-3 text-[length:var(--cam-font-size-xs)] font-semibold px-3.5 py-2.5 rounded-[6px] border bg-[var(--cam-warning-bg)] border-[var(--cam-warning-border)] text-[var(--cam-text)]"
          >
            <span>
              {t("unansweredCount", { count: unansweredQuestions.length })}
            </span>
            <button
              type="button"
              onClick={() => goTo(firstUnansweredIndex())}
              className="underline text-[var(--cam-green)] bg-transparent border-none p-0 cursor-pointer font-semibold"
            >
              {t("answerThem")}
            </button>
          </div>
        )}

        <div className="bg-white border border-[var(--cam-border)] rounded-[8px] divide-y divide-[var(--cam-border-subtle)]">
          {groups.map((g) => (
            <div key={g.title} className="px-4 sm:px-5 py-3">
              <div className="text-[length:var(--cam-font-size-xs)] font-bold text-[var(--cam-text)] mb-1">{g.title}</div>
              {g.items.map(({ q: qq, idx }) => {
                const answered = isQuestionAnswered(qq);
                const total = qq.getCurrentTotal(data);
                const typed = qq.textField ? String(data[qq.textField.fieldKey] ?? "").trim() : "";
                const ageLabel = (d?: string) => {
                  if (!d || !/^\d/.test(d)) return d;
                  if (isEn) return /^\d+ to \d+$/.test(d) ? `${d} years` : d;
                  return d.replace(/^(\d+) à (\d+)$/, "$1 à $2 ans").replace(/^(\d+) et \+$/, "$1 ans et +");
                };
                const label = typed || ageLabel(qq.dimensionTag) || t("number");
                const detail = answered && total > 0 ? splitText(qq) : "";
                return (
                  <div key={qq.id} className="flex items-baseline justify-between gap-3 py-1.5">
                    <span className="text-[length:var(--cam-font-size-xs)] text-[var(--cam-text-muted)] min-w-0">{label}</span>
                    <span className="flex items-baseline gap-3 shrink-0">
                      {answered ? (
                        <span className="text-[length:var(--cam-font-size-xs)] text-[var(--cam-text)] text-right">
                          <b className="tabular-nums">{people(total)}</b>
                          {detail && <span className="text-[var(--cam-text-muted)]"> ({detail})</span>}
                        </span>
                      ) : (
                        <span className="text-[length:var(--cam-font-size-xs)] font-semibold text-[var(--cam-warning)]">
                          {t("notAnswered")}
                        </span>
                      )}
                      <button
                        type="button"
                        onClick={() => goTo(idx)}
                        className="text-[length:var(--cam-font-size-2xs)] font-semibold text-[var(--cam-green)] underline bg-transparent border-none p-0 cursor-pointer"
                      >
                        {t("change")}
                        {/* "Change" alone is ambiguous in a list of links. */}
                        <span className="sr-only">
                          {" "}
                          {label === t("number") ? g.title : `${g.title}, ${label}`}
                        </span>
                      </button>
                    </span>
                  </div>
                );
              })}
            </div>
          ))}
          <div className="px-4 sm:px-5 py-3 flex items-baseline justify-between gap-3 bg-[var(--cam-surface-subtle)] rounded-b-[8px]">
            <span className="text-[length:var(--cam-font-size-xs)] font-bold text-[var(--cam-text)]">{t("total")}</span>
            <b className="text-[length:var(--cam-font-size-xs)] tabular-nums text-[var(--cam-text)]">{people(grandTotal)}</b>
          </div>
        </div>
      </div>
    );
  }

  if (phoneCards && phoneHeader) {
    return renderPhoneCards(phoneHeader);
  }

  // ── ONE QUESTION PER SCREEN ──
  if (!q) return null;
  const { maleB, femaleB, isGenderSplit } = findGenderBreakdowns(q);
  const displayTotal = displayTotalFor(q);
  // Only a whole number is a total; "2.5" kept as typed is not (parseInt would read 2).
  const totalInput = parseCountInput(displayTotal);
  const targetNum = totalInput.kind === "count" ? totalInput.value : null;
  const qBreakdowns = q.getCurrentBreakdowns(data);
  const hasMultipleBreakdowns = qBreakdowns.length > 1;
  const hasAnyVal = qBreakdowns.some((b) => hasValue(data[b.fieldKey]));
  const maleVal = readNum(maleB?.fieldKey);
  const femaleVal = readNum(femaleB?.fieldKey);
  const firstGender: Gender = preferredFirstGender[q.id] || "female";
  const committedPrimary = firstGender === "female" ? femaleVal : maleVal;
  const splitDraft = splitDrafts[q.id];
  const splitShown = splitDraft !== undefined ? splitDraft : committedPrimary != null ? String(committedPrimary) : "";
  const deduced =
    targetNum != null && parseCountInput(splitShown).kind === "count" && Number(splitShown) <= targetNum
      ? targetNum - Number(splitShown)
      : null;

  const isPermanent = q.contractType === "permanent";
  const isTemporary = q.contractType === "temporary";
  // State colours from the tokens (UI grammar G1: no Tailwind palette).
  const contractBadgeClass = isPermanent
    ? "text-[var(--cam-text)] bg-[var(--cam-success-bg)] border-[var(--cam-success-border)]"
    : "text-[var(--cam-text)] bg-[var(--cam-warning-bg)] border-[var(--cam-warning-border)]";
  const contractBadgeLabel = isPermanent
    ? t("permanentCdi")
    : isTemporary
      ? t("temporaryCdd")
      : null;

  // An answer box like every other: 40px, regular weight, the answer size.
  const inputBase =
    "h-10 w-36 px-3 text-center font-normal text-[length:var(--cam-answer-size)] tabular-nums text-[var(--cam-text)] bg-[var(--cam-surface)] border rounded-[var(--cam-radius-control)] outline-none transition-colors focus:border-[var(--cam-green)] focus:shadow-[var(--cam-focus-shadow)]";
  const inputBorder = (bad: boolean) =>
    bad ? "border-[var(--cam-error)]" : "border-[var(--cam-border-strong)]";

  return (
    <div
      ref={containerRef}
      id={`guided-table-${definition.id}`}
      className={`w-full flex flex-col gap-5 font-sans max-w-[760px] scroll-mt-24 ${className}`}
      data-testid={`guided-table-${definition.id}`}
    >
      {/* ── Progress ── */}
      <div className="flex items-center gap-3">
        <div
          className="flex-1 h-1.5 bg-[var(--cam-border)] rounded-full overflow-hidden"
          role="progressbar"
          aria-valuemin={0}
          aria-valuemax={questions.length}
          aria-valuenow={answeredCount}
        >
          <div
            className="h-full bg-[var(--cam-green)] transition-all duration-300"
            style={{ width: `${(answeredCount / questions.length) * 100}%` }}
          />
        </div>
        <span className="text-[length:var(--cam-font-size-2xs)] font-semibold text-[var(--cam-text-muted)] whitespace-nowrap">
          {t("questionOf", { current: safeIdx + 1, total: questions.length })}
        </span>
      </div>

      <div
        id={`guided-q-${definition.id}-${q.id}`}
        className="cam-guided-q flex flex-col gap-4 border-t border-[var(--cam-border)] pt-5"
      >
        {/* ── Context: group being asked about. A muted line, not a grey
            box inside a card (owner, 2026-10-10: no decoration). ── */}
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div className="text-[length:var(--cam-font-size-sm)] text-[var(--cam-text-muted)]">
            {q.categoryTag || q.rowLabel}
            {q.dimensionTag && <span className="font-semibold"> · {q.dimensionTag}</span>}
          </div>
          <div className="flex items-center gap-3">
            {contractBadgeLabel && (
              <span className={`text-[length:var(--cam-font-size-2xs)] font-semibold px-2 py-0.5 rounded-[var(--cam-radius-sm)] border ${contractBadgeClass}`}>
                {contractBadgeLabel}
              </span>
            )}
            {hasAnyVal && (
              <button
                type="button"
                onClick={() => handleClearQuestion(q)}
                disabled={disabled}
                className="text-[length:var(--cam-font-size-2xs)] font-medium text-[var(--cam-error)] hover:underline cursor-pointer bg-transparent border-none p-0"
              >
                {t("clear")}
              </button>
            )}
          </div>
        </div>

        {/* ── Question ── */}
        <div className="flex flex-col gap-1.5">
          {/* 18px, the block-heading step: under the 24px screen title. */}
          <h3 className="text-[length:var(--cam-font-size-lg)] font-bold text-[var(--cam-text)] leading-snug m-0">
            {q.prompt}
          </h3>
          <p
            // « 0 is a valid answer » is said once, on a table's first
            // question; the « None (0) » button says it after that. Phone
            // only (globals.css, 2026-11-29).
            className="cam-guided-hint text-[length:var(--cam-font-size-2xs)] text-[var(--cam-text-muted)] m-0"
            data-repeat={safeIdx > 0 && !q.textField ? "" : undefined}
          >
            {q.textField
              ? t("fewerThanThree")
              : t("zeroIsValid")}
          </p>
        </div>

        {/* ── Free-text reason / domain (bound to the AST text field) ── */}
        {q.textField && (
          <div className="flex flex-col gap-2">
            <label
              htmlFor={`${baseId}_text_${q.id}`}
              className="text-[length:var(--cam-font-size-2xs)] font-bold text-[var(--cam-text-muted)]"
            >
              {q.textField.label}
            </label>
            <input
              id={`${baseId}_text_${q.id}`}
              type="text"
              autoComplete="off"
              disabled={disabled}
              placeholder={q.textField.placeholder}
              value={String(data[q.textField.fieldKey] ?? "")}
              onChange={(e) => {
                setError(null);
                onChange(q.textField!.fieldKey, e.target.value);
              }}
              onKeyDown={handleKeyDown}
              enterKeyHint="next"
              className="h-10 w-full max-w-[520px] px-3 text-[length:var(--cam-answer-size)] text-[var(--cam-text)] bg-[var(--cam-surface)] border border-[var(--cam-text-muted)] rounded-[var(--cam-radius-control)] outline-none focus:border-[var(--cam-green)] focus:shadow-[var(--cam-focus-shadow)]"
            />
          </div>
        )}

        {/* ── Total ── */}
        <div className="flex flex-col gap-2">
          <label
            htmlFor={`${baseId}_total_${q.id}`}
            // The box's name for a screen reader. On a phone it is not shown
            // when the box is the question's only one: « How many … » above
            // already says what to type (globals.css, 2026-11-29). Beside a
            // text field it stays, to tell the two apart.
            className="cam-guided-total-label text-[length:var(--cam-font-size-2xs)] font-bold text-[var(--cam-text-muted)]"
            data-alone={q.textField ? undefined : ""}
          >
            {t("totalNumber")}
          </label>
          <div className="flex items-center gap-3 flex-wrap">
            <input
              id={`${baseId}_total_${q.id}`}
              data-guided-primary=""
              type="text"
              inputMode="numeric"
              autoComplete="off"
              disabled={disabled}
              value={displayTotal}
              aria-invalid={(Boolean(error) && displayTotal === "") || rejectedInput === "total"}
              aria-describedby={error ? `${baseId}_error` : undefined}
              onChange={(e) => handleTargetTotalChange(q, e.target.value)}
              onKeyDown={handleKeyDown}
              enterKeyHint="next"
              onFocus={(e) => e.target.select()}
              className={`${inputBase} ${inputBorder((Boolean(error) && displayTotal === "") || rejectedInput === "total")}`}
            />
            <span className="text-[length:var(--cam-font-size-sm)] text-[var(--cam-text-muted)]">{t("persons")}</span>
          </div>
          {(targetNum === null || targetNum === 0) && (
            <div className="flex items-center gap-2.5 flex-wrap mt-1">
              <button
                type="button"
                disabled={disabled}
                onClick={() => handleTargetTotalChange(q, "0")}
                className="cam-button cam-button-secondary cam-button-sm"
              >
                {t("none0")}
              </button>
              {targetNum === 0 && (
                <span className="text-[length:var(--cam-font-size-2xs)] font-semibold text-[var(--cam-green)]">
                  {t("declaredZero")}
                </span>
              )}
            </div>
          )}
        </div>

        {/* ── Women / men split (other gender deduced) ── */}
        {hasMultipleBreakdowns && targetNum !== null && targetNum > 0 && isGenderSplit && (
          <div className="pl-4 sm:pl-5 border-l-2 border-[var(--cam-border-subtle)] flex flex-col gap-2.5">
            <label
              htmlFor={`${baseId}_${q.id}_split`}
              className="cam-question"
            >
              {firstGender === "female"
                ? t("howManyWomen")
                : t("howManyMen")}
            </label>
            <div className="flex items-center gap-3 flex-wrap">
              <input
                id={`${baseId}_${q.id}_split`}
                type="text"
                inputMode="numeric"
                autoComplete="off"
                disabled={disabled}
                value={splitShown}
                aria-invalid={Boolean(error) && rejectedInput !== "total"}
                aria-describedby={error ? `${baseId}_error` : undefined}
                onChange={(e) => handleGenderSplitChange(q, firstGender, e.target.value, targetNum)}
                onKeyDown={handleKeyDown}
                enterKeyHint="next"
                onFocus={(e) => e.target.select()}
                className={`${inputBase} !w-28 ${inputBorder(Boolean(error) && displayTotal !== "" && rejectedInput !== "total")}`}
              />
              <span className="text-[length:var(--cam-font-size-sm)] text-[var(--cam-text-muted)]">
                {firstGender === "female" ? t("women") : t("men")}
              </span>
              {deduced !== null && (
                <span className="inline-flex items-center gap-2 text-[length:var(--cam-font-size-xs)] px-3 py-2 rounded-[6px] bg-[var(--cam-success-bg)] border border-[var(--cam-success-border)] text-[var(--cam-text)]">
                  <b className="text-[length:var(--cam-font-size-lg)] text-[var(--cam-green)]">{deduced}</b>
                  {firstGender === "female"
                    ? t("menDeduced")
                    : t("womenDeduced")}
                </span>
              )}
            </div>
            <button
              type="button"
              onClick={() => {
                setPreferredFirstGender((prev) => ({ ...prev, [q.id]: firstGender === "female" ? "male" : "female" }));
                setSplitDrafts((prev) => {
                  const next = { ...prev };
                  delete next[q.id];
                  return next;
                });
                setError(null);
              }}
              className="self-start text-[length:var(--cam-font-size-3xs)] font-semibold text-[var(--cam-text-muted)] hover:text-[var(--cam-green)] underline cursor-pointer bg-transparent border-none p-0"
            >
              {firstGender === "female"
                ? t("enterMenFirst")
                : t("enterWomenFirst")}
            </button>
          </div>
        )}

        {/* ── Multi-breakdown (>2 categories) ── */}
        {hasMultipleBreakdowns && targetNum !== null && targetNum > 0 && !isGenderSplit && (() => {
          const sum = qBreakdowns.reduce((acc, b) => acc + (b.value ?? 0), 0);
          return (
            <div className="pl-4 sm:pl-5 border-l-2 border-[var(--cam-border-subtle)] flex flex-col gap-3">
              <div className="flex flex-col sm:flex-row sm:items-baseline justify-between gap-2">
                <p className="cam-question m-0">{q.subPrompt}</p>
                {sum === targetNum ? (
                  <span className="text-[length:var(--cam-font-size-2xs)] font-bold text-[var(--cam-green)]">
                    {t("totalReached", { sum })}
                  </span>
                ) : sum < targetNum ? (
                  <span className="flex items-center gap-2">
                    <span className="text-[length:var(--cam-font-size-2xs)] font-semibold text-[var(--cam-warning)]">
                      {t("remainingToDistribute", { count: targetNum - sum })}
                    </span>
                    <button
                      type="button"
                      onClick={() => handleAutoFillRemainder(q, targetNum, sum)}
                      className="px-2 py-0.5 rounded-[3px] text-[length:var(--cam-font-size-2xs)] font-bold bg-white text-[var(--cam-green)] border border-[var(--cam-green)] hover:bg-[var(--cam-success-bg)] cursor-pointer"
                    >
                      {t("fillRest")}
                    </button>
                  </span>
                ) : (
                  <span className="text-[length:var(--cam-font-size-2xs)] font-bold text-[var(--cam-error)]">
                    {t("exceedsBy", { count: sum - targetNum })}
                  </span>
                )}
              </div>
              <div className="flex flex-col gap-2.5">
                {qBreakdowns.map((b) => {
                  const inputId = `${baseId}_${q.id}_${b.fieldKey}`;
                  return (
                    <div key={b.fieldKey} className="flex items-center justify-between max-w-sm gap-4">
                      <label htmlFor={inputId} className="text-[length:var(--cam-font-size-sm)] font-medium text-[var(--cam-text)]">
                        {b.label}
                      </label>
                      <input
                        id={inputId}
                        type="text"
                        inputMode="numeric"
                        autoComplete="off"
                        disabled={disabled}
                        value={breakdownDrafts[b.fieldKey] ?? (b.value != null ? String(b.value) : "")}
                        placeholder="0"
                        aria-invalid={rejectedInput === b.fieldKey}
                        aria-describedby={rejectedInput === b.fieldKey ? `${baseId}_error` : undefined}
                        onChange={(e) => handleGeneralBreakdownChange(q, b.fieldKey, e.target.value)}
                        onKeyDown={handleKeyDown}
                        enterKeyHint="next"
                        onFocus={(e) => e.target.select()}
                        className={`w-20 h-10 px-2.5 text-center font-bold text-[length:var(--cam-font-size-lg)] tabular-nums text-[var(--cam-text)] bg-white border rounded-[4px] outline-none focus:border-[var(--cam-green)] ${
                          rejectedInput === b.fieldKey ? "border-[var(--cam-error)]" : "border-[var(--cam-border-strong)]"
                        }`}
                      />
                    </div>
                  );
                })}
              </div>
            </div>
          );
        })()}

        {error && (
          <div
            id={`${baseId}_error`}
            role="alert"
            className="text-[length:var(--cam-font-size-xs)] font-semibold px-3.5 py-2.5 rounded-[6px] border bg-[var(--cam-error-bg)] border-[var(--cam-error-border)] text-[var(--cam-error)]"
          >
            {error}
          </div>
        )}

        <p className="text-[length:var(--cam-font-size-3xs)] text-[var(--cam-text-muted)] m-0 hidden sm:block">
          {t("pressEnter")}
        </p>
      </div>
    </div>
  );
}
