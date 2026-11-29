"use client";

import { useTranslations } from "next-intl";
import React, { useState, useMemo, useCallback, useEffect, useRef } from "react";
import { ScopeConfirmDialog } from "./ScopeConfirmDialog";
import type { FormData, OnefopEntity, OnefopField } from "@/lib/onefop-schema";
import { canonicalGatewayId, resolveTableStatusFieldId } from "../conditional/gateway-catalog";
import type {
  ScopeState,
  BeatDefinition,
  PrimaryQuestionId,
  ChildBeatId,
  FilterOption,
  TrackerChipItem,
  TrackerRow,
} from "./ScopeTypes";
import {
  DEFAULT_SCOPE,
  AGE_BAND_OPTIONS,
  CSP_OPTIONS,
  DEPARTURE_REASON_OPTIONS,
  DIPLOMA_OPTIONS,
  INTERNSHIP_TYPE_OPTIONS,
  RECRUITMENT_TYPE_OPTIONS,
} from "./ScopeTypes";
import {
  EVENT_TABLE_MAPPING,
  TABLE_PREFIX_MAP,
  findKeysMatchingPrefixes,
  hasEnteredData,
  hasEnteredDataForEvent,
  isTableReported,
} from "./ScopeDataManagement";
import {
  deriveQuizTableStatus,
  hasDisabilityTable,
  hasVulnerableTable,
  isAdministrationLayout,
  isQuizQuestionComplete,
  quizQuestionsFor,
  zeroedCellsBackInView,
} from "./QuizSemantics";
import { FactsReview } from "./FactsReview";
import { EventQuestion } from "./EventQuestion";

export interface EventFactInterviewProps {
  entity: OnefopEntity;
  data: FormData;
  onChange: (fieldId: string, value?: unknown) => void;
  onComplete: () => void;
  onBack: () => void;
  locale?: "fr" | "en";
  establishmentName?: string;
  navigationRef?: React.MutableRefObject<{
    onPrev: () => boolean;
    onNext: () => boolean;
  } | null>;
  /** The theme in hand, n of the themes asked, for the phone's top bar;
   * null on the answers' review. */
  onThemeChange?: (theme: { index: number; total: number } | null) => void;
}

/** The facts review's row title of each theme (modernJobs.facts.row). */
const THEME_ROW_KEY: Record<PrimaryQuestionId, string> = {
  applications: "applications",
  recruitment: "recruitment",
  primo_seekers: "primoSeekers",
  primo_workers: "primoWorkers",
  departures: "departures",
  interns: "interns",
  skills: "skills",
  training: "training",
};

export function EventFactInterview({
  entity,
  data,
  onChange,
  onComplete,
  onBack,
  locale = "fr",
  establishmentName,
  navigationRef,
  onThemeChange,
}: EventFactInterviewProps) {
  const t = useTranslations("modernJobs.scope");
  const tFacts = useTranslations("modernJobs.facts");

  // Catalog entity tables in Sections 2, 3, 4
  const entityTables = useMemo(() => {
    const map = new Map<string, OnefopField>();
    for (const sec of entity.sections) {
      if (sec.id === "section0" || sec.id.startsWith("section1_")) continue;
      for (const f of sec.fields) {
        if (f.type === "table" || f.type === "repeating_table" || f.table) {
          const code = (f.paperCode || canonicalGatewayId(f.id)).toUpperCase();
          map.set(code, f);
          map.set(f.id.toUpperCase(), f);
        }
      }
    }
    return map;
  }, [entity]);

  const hasTable = useCallback((code: string) => entityTables.has(code.toUpperCase()), [entityTables]);
  const getTable = useCallback((code: string) => entityTables.get(code.toUpperCase()), [entityTables]);

  const isEnterprise = entity.entityType === "enterprise";

  // Determine available primary questions for this entity
  const availableQuestionIds: PrimaryQuestionId[] = useMemo(() => quizQuestionsFor(hasTable), [hasTable]);

  // Restore saved scope if present
  const initialScope = useMemo(() => {
    if (data._scopeConfig && typeof data._scopeConfig === "object") {
      return { ...DEFAULT_SCOPE, ...(data._scopeConfig as Partial<ScopeState>) };
    }
    return { ...DEFAULT_SCOPE };
  }, [data._scopeConfig]);

  const [scope, setScope] = useState<ScopeState>(initialScope);

  const isQuestionComplete = useCallback(
    (qId: PrimaryQuestionId, s: ScopeState): boolean => isQuizQuestionComplete(qId, s, hasTable),
    [hasTable],
  );

  // Compute active ordered beats based on current scope
  const orderedBeats = useMemo<BeatDefinition[]>(() => {
    const beats: BeatDefinition[] = [];

    for (const qId of availableQuestionIds) {
      // 1. Main beat
      beats.push({ mainId: qId });

      // 2. Child beats if answered "Oui"
      if (qId === "applications" && scope.applications === true) {
        beats.push({ mainId: "applications", childBeatId: "application_csp" });
        beats.push({ mainId: "applications", childBeatId: "application_age" });
      } else if (qId === "recruitment" && scope.recruit === true) {
        if (hasTable("S22Q02")) {
          beats.push({ mainId: "recruitment", childBeatId: "recruit_types" });
        }
        if (!isAdministrationLayout(hasTable)) {
          beats.push({ mainId: "recruitment", childBeatId: "recruit_csp" });
        }
        beats.push({ mainId: "recruitment", childBeatId: "recruit_age" });
        if (hasTable("S22Q03")) {
          beats.push({ mainId: "recruitment", childBeatId: "recruit_diploma" });
        }
        if (hasDisabilityTable(hasTable)) {
          beats.push({ mainId: "recruitment", childBeatId: "recruit_disability" });
        }
        if (hasVulnerableTable(hasTable)) {
          beats.push({ mainId: "recruitment", childBeatId: "recruit_vulnerable" });
        }
      } else if (qId === "primo_seekers" && scope.primo_seekers === true) {
        beats.push({ mainId: "primo_seekers", childBeatId: "primo_seekers_csp" });
        beats.push({ mainId: "primo_seekers", childBeatId: "primo_seekers_age" });
      } else if (qId === "primo_workers" && scope.primo_workers === true) {
        beats.push({ mainId: "primo_workers", childBeatId: "primo_workers_types" });
        beats.push({ mainId: "primo_workers", childBeatId: "primo_workers_csp" });
        beats.push({ mainId: "primo_workers", childBeatId: "primo_workers_age" });
      } else if (qId === "departures" && scope.departures === true) {
        beats.push({ mainId: "departures", childBeatId: "departure_reasons" });
        // Technical dismissal only if licenciement is selected and entity has S3Q03
        if (hasTable("S3Q03") && scope.departure_reasons.includes("licenciement")) {
          beats.push({ mainId: "departures", childBeatId: "dismissal_technical" });
        }
      } else if (qId === "interns" && scope.interns === true) {
        beats.push({ mainId: "interns", childBeatId: "intern_types" });
      }
    }

    return beats;
  }, [availableQuestionIds, hasTable, scope]);

  // Active beat
  const [activeBeat, setActiveBeat] = useState<BeatDefinition>(() => {
    const firstUnansweredQ = availableQuestionIds.find((qId) => !isQuestionComplete(qId, initialScope));
    return { mainId: firstUnansweredQ ?? availableQuestionIds[0] ?? "recruitment" };
  });

  // Review screen shown once every quiz question is answered: a table of the
  // answers the respondent can check (and click to change) before the
  // statistical tables open. Returning to a finished quiz lands here too.
  const [isReviewing, setIsReviewing] = useState<boolean>(
    () =>
      Boolean(data._scopeConfig) &&
      availableQuestionIds.length > 0 &&
      availableQuestionIds.every((qId) => isQuestionComplete(qId, initialScope))
  );

  const [showDroppedDataModal, setShowDroppedDataModal] = useState(false);
  const [pendingNoEvent, setPendingNoEvent] = useState<PrimaryQuestionId | null>(null);
  const [showPlausibilityModal, setShowPlausibilityModal] = useState(false);

  // Commit scope choices to official FormData status keys
  const commitScopeToFormData = useCallback(
    (finalScope: ScopeState) => {
      const activeCsps = new Set<string>();
      const activeAges = new Set<string>();

      if (finalScope.applications === true) {
        finalScope.application_csp?.forEach((c) => activeCsps.add(c));
        finalScope.application_age?.forEach((a) => activeAges.add(a));
      }
      if (finalScope.recruit === true) {
        finalScope.recruit_csp?.forEach((c) => activeCsps.add(c));
        finalScope.recruit_age?.forEach((a) => activeAges.add(a));
      }
      if (finalScope.primo_seekers === true) {
        finalScope.primo_seekers_csp?.forEach((c) => activeCsps.add(c));
        finalScope.primo_seekers_age?.forEach((a) => activeAges.add(a));
      }
      if (finalScope.primo_workers === true) {
        finalScope.primo_workers_csp?.forEach((c) => activeCsps.add(c));
        finalScope.primo_workers_age?.forEach((a) => activeAges.add(a));
      }

      onChange("_scopeConfig", finalScope);
      onChange("_scopeCsp", Array.from(activeCsps));
      onChange("_scopeAge", Array.from(activeAges));

      // A table or category the quiz opens again comes back blank, not with
      // the 0 it was given while it was closed (audit C4).
      const next: FormData = {
        ...data,
        _scopeConfig: finalScope,
        _scopeCsp: Array.from(activeCsps),
        _scopeAge: Array.from(activeAges),
      };
      for (const key of zeroedCellsBackInView(entity, data, next)) onChange(key, "");

      // Statuses follow the quiz answers (QuizSemantics). A question still
      // unanswered writes nothing: it must never become NONE by default.
      const written = new Set<string>();
      for (const mapping of Object.values(EVENT_TABLE_MAPPING)) {
        for (const tableCode of mapping.tableCodes) {
          const field = getTable(tableCode);
          if (!field) continue;
          const status = deriveQuizTableStatus(tableCode, finalScope, hasTable);
          if (!status) continue;
          const statusKey = resolveTableStatusFieldId(field, data);
          if (written.has(statusKey)) continue;
          written.add(statusKey);
          onChange(statusKey, status);
        }
      }
    },
    [data, entity, getTable, hasTable, onChange]
  );

  const handleUpdateScope = (partial: Partial<ScopeState>) => {
    let updated = { ...scope, ...partial };
    // Rule: if licenciement is unselected, clear dismissal_technical
    if (partial.departure_reasons !== undefined) {
      if (!partial.departure_reasons.includes("licenciement") && updated.dismissal_technical !== null) {
        updated = { ...updated, dismissal_technical: null };
      }
    }
    setScope(updated);
    commitScopeToFormData(updated);
  };

  // Check if every table would be NONE
  const isGlobalNone = useMemo(() => {
    if (scope.applications === true) return false;
    if (scope.recruit === true) return false;
    if (scope.primo_seekers === true) return false;
    if (scope.primo_workers === true) return false;
    if (scope.departures === true) return false;
    if (scope.interns === true && scope.intern_types.length > 0) return false;
    if (scope.skills_needs === true) return false;
    if (scope.training_needs === true) return false;
    return true;
  }, [scope]);

  // Helper to purge all cell/text keys belonging to tables configured as NONE
  const purgeAllDroppedTablesData = useCallback(
    (targetScope: ScopeState) => {
      for (const [tableCode, prefixes] of Object.entries(TABLE_PREFIX_MAP)) {
        if (hasTable(tableCode) && !isTableReported(tableCode, targetScope)) {
          const keys = findKeysMatchingPrefixes(data, prefixes);
          for (const k of keys) {
            onChange(k, undefined);
          }
        }
      }
    },
    [data, hasTable, onChange]
  );

  // Check if any previously entered figures for tables now set to NONE will be excluded
  const hasDroppedDataWarning = useMemo(() => {
    const checkTableDropped = (code: string) => {
      if (!isTableReported(code, scope) && hasTable(code)) {
        const prefixes = TABLE_PREFIX_MAP[code] ?? [code.toLowerCase() + "_"];
        const keys = findKeysMatchingPrefixes(data, prefixes);
        return hasEnteredData(data, keys);
      }
      return false;
    };

    for (const code of Object.keys(TABLE_PREFIX_MAP)) {
      if (checkTableDropped(code)) return true;
    }
    return false;
  }, [data, hasTable, scope]);

  // Proceed to the statistical tables: checks plausibility and dropped data.
  // From the review screen the dropped-data warning is already shown inline.
  const handleFinalProceed = useCallback(
    (fromReview = false) => {
      if (isGlobalNone) {
        setShowPlausibilityModal(true);
        return;
      }
      if (hasDroppedDataWarning && !fromReview) {
        setPendingNoEvent(null);
        setShowDroppedDataModal(true);
        return;
      }
      if (hasDroppedDataWarning) {
        purgeAllDroppedTablesData(scope);
      }
      commitScopeToFormData(scope);
      onComplete();
    },
    [commitScopeToFormData, hasDroppedDataWarning, isGlobalNone, onComplete, purgeAllDroppedTablesData, scope]
  );

  // End of the quiz: show the answers for checking instead of jumping straight to the tables.
  const openReview = useCallback(() => {
    setIsReviewing(true);
  }, []);

  // Immediate "Oui" click handler: writes row immediately, switches to first child beat
  const handleSelectMainYes = useCallback(
    (mainId: PrimaryQuestionId) => {
      let updated: ScopeState = { ...scope };
      switch (mainId) {
        case "applications":
          updated.applications = true;
          break;
        case "recruitment":
          updated.recruit = true;
          break;
        case "primo_seekers":
          updated.primo_seekers = true;
          break;
        case "primo_workers":
          updated.primo_workers = true;
          break;
        case "departures":
          updated.departures = true;
          break;
        case "interns":
          updated.interns = true;
          break;
        case "skills":
          updated.skills_needs = true;
          break;
        case "training":
          updated.training_needs = true;
          break;
      }

      setScope(updated);
      commitScopeToFormData(updated);

      // Determine next beat
      if (mainId === "applications") {
        setActiveBeat({ mainId: "applications", childBeatId: "application_csp" });
      } else if (mainId === "recruitment") {
        const firstChild: ChildBeatId = hasTable("S22Q02")
          ? "recruit_types"
          : isAdministrationLayout(hasTable)
            ? "recruit_age"
            : "recruit_csp";
        setActiveBeat({ mainId: "recruitment", childBeatId: firstChild });
      } else if (mainId === "primo_seekers") {
        setActiveBeat({ mainId: "primo_seekers", childBeatId: "primo_seekers_csp" });
      } else if (mainId === "primo_workers") {
        setActiveBeat({ mainId: "primo_workers", childBeatId: "primo_workers_types" });
      } else if (mainId === "departures") {
        setActiveBeat({ mainId: "departures", childBeatId: "departure_reasons" });
      } else if (mainId === "interns") {
        setActiveBeat({ mainId: "interns", childBeatId: "intern_types" });
      } else {
        // Main without children -> move to next main question or complete
        const currIdx = availableQuestionIds.indexOf(mainId);
        if (currIdx < availableQuestionIds.length - 1) {
          setActiveBeat({ mainId: availableQuestionIds[currIdx + 1] });
        } else {
          openReview();
        }
      }
    },
    [availableQuestionIds, commitScopeToFormData, openReview, hasTable, scope]
  );

  // Helper to atomically apply "Non" to an event: clears its cell/text data, updates scope, commits status to NONE
  const applyEventNo = useCallback(
    (mainId: PrimaryQuestionId) => {
      const mapping = EVENT_TABLE_MAPPING[mainId];
      if (mapping) {
        const keysToClear = findKeysMatchingPrefixes(data, mapping.prefixes);
        for (const k of keysToClear) {
          onChange(k, undefined);
        }
      }

      const updated: ScopeState = {
        ...scope,
        ...(mapping ? mapping.resetScope : {}),
      };

      setScope(updated);
      commitScopeToFormData(updated);

      const currIdx = availableQuestionIds.indexOf(mainId);
      if (currIdx < availableQuestionIds.length - 1) {
        setActiveBeat({ mainId: availableQuestionIds[currIdx + 1] });
      } else {
        openReview();
      }
    },
    [availableQuestionIds, commitScopeToFormData, data, onChange, openReview, scope]
  );

  // Immediate "Non" click handler: prompts confirmation if entered figures exist, else applies immediately
  const handleSelectMainNo = useCallback(
    (mainId: PrimaryQuestionId) => {
      if (hasEnteredDataForEvent(mainId, data, hasTable)) {
        setPendingNoEvent(mainId);
        setShowDroppedDataModal(true);
        return;
      }
      applyEventNo(mainId);
    },
    [applyEventNo, data, hasTable]
  );

  // Answers are already committed by handleUpdateScope, handleSelectMainYes,
  // and handleSelectMainNo. Committing again here rewrites every status key
  // and retriggers autosave. The closing commit stays in handleFinalProceed.
  const handleContinue = useCallback(() => {
    const currentBeatIdx = orderedBeats.findIndex(
      (b) => b.mainId === activeBeat.mainId && b.childBeatId === activeBeat.childBeatId
    );

    if (currentBeatIdx >= 0 && currentBeatIdx < orderedBeats.length - 1) {
      setActiveBeat(orderedBeats[currentBeatIdx + 1]);
    } else {
      openReview();
    }
  }, [activeBeat, openReview, orderedBeats]);

  // Sequential backward navigation across ordered beats
  const handlePrev = useCallback(() => {
    const currentBeatIdx = orderedBeats.findIndex(
      (b) => b.mainId === activeBeat.mainId && b.childBeatId === activeBeat.childBeatId
    );
    if (currentBeatIdx > 0) {
      setActiveBeat(orderedBeats[currentBeatIdx - 1]);
    } else {
      onBack();
    }
  }, [activeBeat, onBack, orderedBeats]);

  const handleConfirmGlobalNone = useCallback(() => {
    setShowPlausibilityModal(false);
    purgeAllDroppedTablesData(scope);
    commitScopeToFormData(scope);
    onComplete();
  }, [commitScopeToFormData, onComplete, purgeAllDroppedTablesData, scope]);

  // Each question opens at the top of the page, at once: no glide, and no
  // question opened half-way down because the last one was long (2026-11-29;
  // Continue left the page where it was, Previous glided from 160px down).
  // On every change of question, and to and from the review.
  const beatKey = isReviewing ? "review" : `${activeBeat.mainId}/${activeBeat.childBeatId ?? ""}`;
  const shownBeatKey = useRef(beatKey);
  useEffect(() => {
    if (shownBeatKey.current === beatKey) return;
    shownBeatKey.current = beatKey;
    if (typeof window !== "undefined" && window.scrollY > 0) {
      window.scrollTo({ top: 0, behavior: "instant" });
    }
  }, [beatKey]);

  // Synchronize with external navigation buttons
  useEffect(() => {
    if (!navigationRef) return;
    navigationRef.current = {
      onPrev: () => {
        if (isReviewing) {
          setIsReviewing(false);
          if (orderedBeats.length > 0) setActiveBeat(orderedBeats[orderedBeats.length - 1]);
          return true;
        }
        const currentBeatIdx = orderedBeats.findIndex(
          (b) => b.mainId === activeBeat.mainId && b.childBeatId === activeBeat.childBeatId
        );
        if (currentBeatIdx > 0) {
          setActiveBeat(orderedBeats[currentBeatIdx - 1]);
          return true;
        }
        return false; // let parent exit to Section 1
      },
      onNext: () => {
        if (isReviewing) handleFinalProceed(true);
        else handleContinue();
        return true;
      },
    };
    return () => {
      navigationRef.current = null;
    };
  }, [navigationRef, activeBeat, orderedBeats, handleContinue, isReviewing, handleFinalProceed]);

  // Rows of the review table: one per answered question, with the chosen
  // categories, ages, diplomas, reasons… Clicking a cell reopens that question.
  const trackerRows = useMemo<TrackerRow[]>(() => {
    const pick = (options: FilterOption[], ids: string[]): TrackerChipItem[] =>
      options
        .filter((o) => ids.includes(o.id))
        .map((o) => ({
          label: (locale === "en" ? o.shortEn ?? o.en : o.shortFr ?? o.fr) as string,
          tooltip: locale === "en" ? o.en : o.fr,
        }));
    const yesNo = (v: boolean | null) => (v === null ? null : v ? tFacts("yes") : tFacts("no"));
    const answer = (v: boolean | null): "Oui" | "Non" | null => (v === null ? null : v ? "Oui" : "Non");
    const other = (label: string, v: boolean | null, beat: ChildBeatId): TrackerChipItem[] =>
      v === null ? [] : [{ label: tFacts("other.item", { label, answer: yesNo(v) ?? "" }), beat }];

    const rows: TrackerRow[] = [];
    for (const qId of availableQuestionIds) {
      switch (qId) {
        case "applications":
          if (scope.applications === null) break;
          rows.push({
            mainId: qId,
            title: tFacts("row.applications"),
            reponse: answer(scope.applications),
            personnels: pick(CSP_OPTIONS, scope.application_csp),
            ages: pick(AGE_BAND_OPTIONS, scope.application_age),
            cellBeats: { personnels: "application_csp", ages: "application_age" },
          });
          break;
        case "recruitment":
          if (scope.recruit === null) break;
          rows.push({
            mainId: qId,
            title: tFacts("row.recruitment"),
            reponse: answer(scope.recruit),
            typesMotifs: pick(RECRUITMENT_TYPE_OPTIONS, scope.recruit_types),
            personnels: pick(CSP_OPTIONS, scope.recruit_csp),
            ages: pick(AGE_BAND_OPTIONS, scope.recruit_age),
            diplomes: pick(DIPLOMA_OPTIONS, scope.recruit_diploma),
            autre: [
              ...other(tFacts("other.disability"), scope.disability, "recruit_disability"),
              ...other(tFacts("other.vulnerable"), scope.vulnerable, "recruit_vulnerable"),
            ],
            cellBeats: {
              typesMotifs: "recruit_types",
              personnels: "recruit_csp",
              ages: "recruit_age",
              diplomes: "recruit_diploma",
              autre: "recruit_disability",
            },
          });
          break;
        case "primo_seekers":
          if (scope.primo_seekers === null) break;
          rows.push({
            mainId: qId,
            title: tFacts("row.primoSeekers"),
            reponse: answer(scope.primo_seekers),
            personnels: pick(CSP_OPTIONS, scope.primo_seekers_csp),
            ages: pick(AGE_BAND_OPTIONS, scope.primo_seekers_age),
            cellBeats: { personnels: "primo_seekers_csp", ages: "primo_seekers_age" },
          });
          break;
        case "primo_workers":
          if (scope.primo_workers === null) break;
          rows.push({
            mainId: qId,
            title: tFacts("row.primoWorkers"),
            reponse: answer(scope.primo_workers),
            typesMotifs: pick(RECRUITMENT_TYPE_OPTIONS, scope.primo_workers_types),
            personnels: pick(CSP_OPTIONS, scope.primo_workers_csp),
            ages: pick(AGE_BAND_OPTIONS, scope.primo_workers_age),
            cellBeats: { typesMotifs: "primo_workers_types", personnels: "primo_workers_csp", ages: "primo_workers_age" },
          });
          break;
        case "departures":
          if (scope.departures === null) break;
          rows.push({
            mainId: qId,
            title: tFacts("row.departures"),
            reponse: answer(scope.departures),
            typesMotifs: pick(DEPARTURE_REASON_OPTIONS, scope.departure_reasons),
            autre: other(tFacts("other.technical"), scope.dismissal_technical, "dismissal_technical"),
            cellBeats: { typesMotifs: "departure_reasons", autre: "dismissal_technical" },
          });
          break;
        case "interns":
          if (scope.interns === null) break;
          rows.push({
            mainId: qId,
            title: tFacts("row.interns"),
            reponse: answer(scope.interns),
            typesMotifs: pick(INTERNSHIP_TYPE_OPTIONS, scope.intern_types),
            cellBeats: { typesMotifs: "intern_types" },
          });
          break;
        case "skills":
          if (scope.skills_needs === null) break;
          rows.push({ mainId: qId, title: tFacts("row.skills"), reponse: answer(scope.skills_needs) });
          break;
        case "training":
          if (scope.training_needs === null) break;
          rows.push({ mainId: qId, title: tFacts("row.training"), reponse: answer(scope.training_needs) });
          break;
      }
    }
    return rows;
  }, [availableQuestionIds, locale, scope, tFacts]);

  const handleSelectBeatFromReview = useCallback(
    (beat: BeatDefinition) => {
      setIsReviewing(false);
      setActiveBeat(beat);
    },
    []
  );

  // Active beat index in ordered beats
  const activeBeatIndex = useMemo(() => {
    const idx = orderedBeats.findIndex(
      (b) => b.mainId === activeBeat.mainId && b.childBeatId === activeBeat.childBeatId
    );
    return idx >= 0 ? idx : 0;
  }, [activeBeat, orderedBeats]);

  // The phone's top bar: « thème n sur N », N the themes this form asks.
  const themeIndex = availableQuestionIds.indexOf(activeBeat.mainId);
  const themeTotal = availableQuestionIds.length;
  useEffect(() => {
    if (!onThemeChange) return;
    onThemeChange(isReviewing || themeIndex < 0 ? null : { index: themeIndex + 1, total: themeTotal });
  }, [onThemeChange, isReviewing, themeIndex, themeTotal]);
  const themeName = (id: PrimaryQuestionId) => tFacts(`row.${THEME_ROW_KEY[id]}`);
  const nextBeat = orderedBeats[activeBeatIndex + 1];
  const nextCaption =
    nextBeat && nextBeat.mainId !== activeBeat.mainId
      ? t("nextTheme", { theme: themeName(nextBeat.mainId) })
      : undefined;

  return (
    <div
      style={{
        boxSizing: "border-box",
        width: "100%",
        margin: "0 auto",
      }}
    >
      <header className="cam-step-head">
        <h1
          // Focus target of ModernJobsWizard when the quiz opens (useStepFocus).
          id="mj-scope-heading"
          tabIndex={-1}
          className="cam-step-title cam-rail-named"
        >
          {t("title")}
        </h1>
      </header>

      <div style={{ width: "100%" }}>
        {isReviewing ? (
          <FactsReview
            rows={trackerRows}
            onSelectBeat={handleSelectBeatFromReview}
            hasDroppedDataWarning={hasDroppedDataWarning}
            onConfirmProceed={() => handleFinalProceed(true)}
          />
        ) : (
        <EventQuestion
          beat={activeBeat}
          beatIndex={activeBeatIndex}
          totalBeats={orderedBeats.length}
          isLastBeat={activeBeatIndex === orderedBeats.length - 1}
          scope={scope}
          onUpdateScope={handleUpdateScope}
          onPrev={handlePrev}
          onContinue={handleContinue}
          onSelectMainYes={handleSelectMainYes}
          onSelectMainNo={handleSelectMainNo}
          hasTable={hasTable}
          isEnterprise={isEnterprise}
          themeName={themeName(activeBeat.mainId)}
          nextCaption={nextCaption}
        />
        )}
      </div>

      {/* Dropped Data Warning Modal (if modifying previous answers excludes existing entries) */}
      {showDroppedDataModal && (
        <ScopeConfirmDialog
          id="mj-dropped"
          title={t("excludedTitle")}
          body={t("excludedBody")}
          cancelLabel={t("modifyQuiz")}
          confirmLabel={t("confirmOpen")}
          onCancel={() => {
            setShowDroppedDataModal(false);
            setPendingNoEvent(null);
          }}
          onConfirm={() => {
            setShowDroppedDataModal(false);
            if (pendingNoEvent) {
              const target = pendingNoEvent;
              setPendingNoEvent(null);
              applyEventNo(target);
            } else {
              purgeAllDroppedTablesData(scope);
              commitScopeToFormData(scope);
              onComplete();
            }
          }}
        />
      )}

      {/* Global-NONE Plausibility Modal */}
      {showPlausibilityModal && (
        <ScopeConfirmDialog
          id="mj-nil"
          title={t("nilTitle")}
          body={t("nilBody")}
          cancelLabel={t("reviewFacts")}
          confirmLabel={t("confirmNil")}
          onCancel={() => setShowPlausibilityModal(false)}
          onConfirm={handleConfirmGlobalNone}
        />
      )}
    </div>
  );
}

// Aliases for compatibility
export const ScopeConfigurationWizard = EventFactInterview;
export type ScopeConfigurationWizardProps = EventFactInterviewProps;
