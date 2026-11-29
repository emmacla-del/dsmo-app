"use client";

import { SubmissionErrorItems } from "./SubmissionErrorItems";
import type { SubmissionErrorDetail, SubmissionErrorTarget } from "@/lib/onefop-submission";
import { useCallback, useEffect, useMemo, useState, useRef, type ReactNode } from "react";
import { useLocale, useTranslations } from "next-intl";
import { localized, type FormData, type OnefopEntity, type OnefopField } from "@/lib/onefop-schema";
import { QUIZ_ISSUE_FIELD_ID, type ValidationIssue } from "@/lib/onefop-validation";
import { ModernJobsHeader } from "./ModernJobsHeader";
import { EntryModeSlotProvider, useEntryModeSlot } from "./EntryModeSwitch";
import { useEntryMode } from "@/lib/use-entry-mode";
import { ModernJobsSidebar, getSectionProgressSummary } from "./ModernJobsSidebar";
import { SectionProgressText } from "./SectionProgress";
import { ModernJobsNavigation } from "./ModernJobsNavigation";
import { PhoneTopBar, type PhoneSaveStatus } from "./phone/PhoneTopBar";
import { PhoneOverview, type OverviewRow } from "./phone/PhoneOverview";
import { PhoneReview, type PhoneReviewRow } from "./phone/PhoneReview";
import { overviewRowState, resumeTarget } from "@/lib/phone-wizard-progress";
import { saveChipState, useOnline } from "@/lib/save-chip-state";
import { referencePeriodName } from "@/lib/onefop-period-label";
import { SectionRenderer, type SectionTableNavState } from "./SectionRenderer";
import { EventFactInterview } from "@/components/modern-jobs";
import { ProjectProgramScopeQuiz } from "@/components/modern-jobs/scope/ProjectProgramScopeQuiz";
import { useViewportSize } from "./useViewportSize";
import { CoherenceReviewList, useCoherence } from "./coherence/Coherence";
import { resetScroll } from "@/lib/reset-scroll";
import { PhoneNextCaptionContext, type PhoneNextHint } from "@/lib/phone-next-caption";
import { OnefopSubmissionSuccess } from "./OnefopSubmissionSuccess";
import {
  fieldOwnsIssue,
  findIssueOwner,
  isTableField,
  locateIssue,
  preliminaryQuizSlot,
  wizardStepAnnouncement,
} from "@/lib/wizard-navigation";
import { revealIssueElement, useStepFocus } from "@/lib/use-step-focus";
import { useDialogFocus } from "@/lib/use-dialog-focus";
import {
  gatedStep,
  railLock,
  resolveRestoredPosition,
  stepOrdinal,
  type RailGateModel,
  type WizardStep,
} from "@/lib/wizard-rail-gate";
import { readWizardPosition, writeWizardPosition } from "@/lib/wizard-position";
import { sectionNavTitle } from "@/lib/onefop-section-title";
import { isTextEntry } from "@/lib/use-text-entry-focus";

/** Heading ids the wizard moves focus to on each step change. */
const SCOPE_HEADING_ID = "mj-scope-heading";
const REVIEW_HEADING_ID = "mj-review-heading";
const VALIDATION_SUMMARY_ID = "validation-summary-card";
const VALIDATION_SUMMARY_TITLE_ID = "validation-summary-title";

export interface ModernJobsWizardProps {
  entity: OnefopEntity;
  data: FormData;
  onChange: (fieldId: string, value: unknown) => void;
  validationIssues?: ValidationIssue[];
  saving?: boolean;
  lastSavedAt?: Date | null;
  onSaveNow?: () => void;
  onCancel?: () => void;
  onSubmitFinal?: () => void;
  isSubmitting?: boolean;
  submissionResult?: string | null;
  /** The submission reference the server returned, for the receipt. */
  submissionId?: string | null;
  submissionError?: SubmissionErrorDetail | null;
  /** A refused table or question picked in the review window, to open (audit C5). */
  goToRequest?: { target: SubmissionErrorTarget; at: number } | null;
  onPreviewPdf?: (locale?: "fr" | "en") => void;
  isGeneratingPdf?: boolean;
  canSubmit?: boolean;
  quarterStatusMessage?: string;
  establishmentName?: string;
  /** The establishment's CAM-LEAP number, shown in the masthead. */
  establishmentId?: string;
  /** The company's real taxpayer number (NIU), or undefined when it has none. */
  niu?: string;
  quarterCode?: string;
  /** N3: the tenant-scoped draft key once its draft is loaded; the wizard
   *  position is restored from / kept in sessionStorage under it. */
  positionKey?: string | null;
  /** The live PDF preview to show beside the form (WizardShell's
   *  OnefopSidePreviewPanel), as the training-centre wizard does. While it
   *  is open the section rail steps aside, as it does there. */
  sidePreview?: ReactNode;
  /** The draft's state on the server, for the phone's save chip. */
  serverSave?: PhoneSaveStatus;
  /** The round's deadline, named on the phone overview. */
  deadline?: Date | null;
  /**
   * The campaign's file was sent back for correction (CORRECTION_REQUESTED,
   * no newer file pending or endorsed). On a phone the overview says so and
   * filing reads « Renvoyer au MINEFOP » (phone-wizard-phase1.md L).
   */
  correctionRequested?: boolean;
  /** The reviewer's text, when the API gives it (it does not today). */
  correctionReason?: string | null;
}

/**
 * ModernJobsWizard is the unified, canonical declaration wizard for the seven non-VT
 * entity types (Administration, CTD, Coopérative, Entreprise, ONG, Project/Program).
 *
 * Provides a self-respondent-first experience:
 * - 940px maximum content width preventing horizontal stretching
 * - Institutional sidebar outline with completion chips (Complété, En cours, Non entamé, À corriger)
 * - Structured FormSectionCard modules and responsive 1/2/3 column FormGrids
 * - Dual-mode [ Tableau | Guidé ] adaptive statistical tables with zero-fill helpers
 * - Explicit skip logic reassurance banners
 * - Live draft status with save & resume confidence
 */
export function ModernJobsWizard({
  entity,
  data,
  onChange,
  validationIssues = [],
  saving = false,
  lastSavedAt = null,
  onSaveNow,
  onCancel,
  onSubmitFinal,
  isSubmitting = false,
  submissionResult = null,
  submissionId = null,
  submissionError = null,
  goToRequest = null,
  onPreviewPdf,
  isGeneratingPdf = false,
  canSubmit = true,
  quarterStatusMessage,
  establishmentName,
  establishmentId,
  niu,
  quarterCode,
  positionKey = null,
  sidePreview,
  serverSave,
  deadline = null,
  correctionRequested = false,
  correctionReason = null,
}: ModernJobsWizardProps) {
  const tShell = useTranslations("wizardShell");
  const tSidebar = useTranslations("modernJobs.sidebar");
  const tVt = useTranslations("vtValidationScreen");
  const locale: "fr" | "en" = useLocale().startsWith("en") ? "en" : "fr";

  const t = useTranslations("modernJobs.wizard");
  const tPhone = useTranslations("phoneWizard");
  const tRail = useTranslations("wizardRail");
  const viewportWidth = useViewportSize() ?? 1024;
  const isDesktop = viewportWidth >= 1024;
  const isPhone = viewportWidth < 600;

  const effectiveEstablishment =
    establishmentName ||
    (data["S1Q02"] as string) ||
    (data["S0Q01"] as string) ||
    (data["VT1_2"] as string) ||
    undefined;

  const [sectionIndex, setSectionIndex] = useState(0);
  // The one Tableau/Guidé control, filled by whichever section offers the
  // choice (see EntryModeSwitch).
  const entryModeSlot = useEntryModeSlot();
  const [activeTableId, setActiveTableId] = useState<string | undefined>(undefined);
  const [isScopeStage, setIsScopeStage] = useState(false);
  const [isValidationStage, setIsValidationStage] = useState(false);
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);
  // Mirrors mobileMenuOpen but stays true for one extra animation frame after
  // an explicit close (backdrop click / ✕ button), so the drawer's slide-down
  // + fade-out can actually play before the node unmounts — a plain
  // `mobileMenuOpen && (...)` conditional has no way to animate an exit,
  // since React removes the DOM the instant the flag flips.
  const [mobileMenuClosing, setMobileMenuClosing] = useState(false);
  const closeMobileMenu = useCallback(() => {
    setMobileMenuClosing(true);
    window.setTimeout(() => {
      setMobileMenuOpen(false);
      setMobileMenuClosing(false);
    }, 200);
  }, []);

  const handleSelectTable = useCallback((tableId: string) => {
    setActiveTableId(tableId);
    setMobileMenuOpen(false);
  }, []);
  // Respondent Identification (Section 0): which fields the user has
  // actually left (blurred) at least once — SectionRenderer's section0
  // branch only reveals a field's validation error once it's in this set,
  // instead of every required field showing "Champ obligatoire" from the
  // very first render. Never reset/cleared, same as Flutter's own _touched
  // set — once shown, a field's error stays live-updating as they correct
  // it. Other sections are unaffected: SectionRenderer only consults this
  // for section0.
  const [touchedFields, setTouchedFields] = useState<Set<string>>(new Set());
  const [attemptedContinue, setAttemptedContinue] = useState(false);
  const [showReviewAfterSubmit, setShowReviewAfterSubmit] = useState(false);
  // Below 600px the wizard opens on its overview (owner, 2026-11-29,
  // phone-wizard-phase1.md screen A), and ✕ comes back to it. Any step
  // opened, on any width, leaves it.
  const [phoneOverview, setPhoneOverview] = useState(true);
  // The quiz's theme in hand, for the phone's top bar (« thème n sur N »).
  const [quizTheme, setQuizTheme] = useState<{ index: number; total: number } | null>(null);
  // What Continuer leads to on a phone, named under it (the table in hand
  // sets it: the next category, phone-wizard-phase1.md D).
  const [phoneNextHint, setPhoneNextCaption] = useState<PhoneNextHint | null>(null);
  const showOverview = isPhone && phoneOverview && !submissionResult;

  useEffect(() => {
    if (submissionResult) {
      resetScroll(0);
    }
  }, [submissionResult]);

  const handleFieldTouch = useCallback((fieldId: string) => {
    setTouchedFields((prev) => (prev.has(fieldId) ? prev : new Set(prev).add(fieldId)));
  }, []);

  // The text field being typed in, when its error was not on screen as the
  // typing began: that error waits for the field to be left (or for
  // Continue) instead of appearing at the first keystroke. One already
  // shown still clears the moment the value is right. Without this, each
  // keystroke that made the value wrong or right again added or removed a
  // line under the field and moved everything below it, on a phone the
  // very field the next tap was aimed at (2026-11-29).
  const [quietFieldId, setQuietFieldId] = useState<string | null>(null);
  const errorVisibleRef = useRef<(fieldId: string) => boolean>(() => false);
  errorVisibleRef.current = (fieldId: string) =>
    (touchedFields.has(fieldId) || attemptedContinue) &&
    validationIssues.some((issue) => issue.fieldId === fieldId);
  useEffect(() => {
    const onFocusIn = (e: FocusEvent) => {
      const el = e.target as Element | null;
      if (!el || !isTextEntry(el) || !el.id || !el.closest("[data-mj-root]")) return;
      setQuietFieldId(errorVisibleRef.current(el.id) ? null : el.id);
    };
    const onFocusOut = () => setQuietFieldId(null);
    document.addEventListener("focusin", onFocusIn);
    document.addEventListener("focusout", onFocusOut);
    return () => {
      document.removeEventListener("focusin", onFocusIn);
      document.removeEventListener("focusout", onFocusOut);
    };
  }, []);

  const sections = entity.sections;
  // The preliminary quiz sits right after Section 1 (see preliminaryQuizSlot).
  const quizSlot = preliminaryQuizSlot(sections);
  // Sections after the quiz are the statistical-table sections (wide layout).
  const tableSectionsStart = quizSlot?.nextSectionIndex ?? 2;

  // Lets an anomaly tooltip / the review list open the section and table
  // that holds a given cell (see components/onefop/coherence).
  const coherence = useCoherence();
  const registerCoherenceNavigator = coherence?.registerNavigator;
  // The jump itself is assigned further down (coherenceJumpRef), once the
  // N2 rail gate is known, so it always applies the latest gate.
  const coherenceJumpRef = useRef<(tableFieldId: string) => void>(() => {});
  useEffect(() => {
    if (!registerCoherenceNavigator) return;
    registerCoherenceNavigator((tableFieldId: string) => coherenceJumpRef.current(tableFieldId));
    return () => registerCoherenceNavigator(null);
  }, [registerCoherenceNavigator]);

  const clampedSectionIndex = Math.min(Math.max(0, sectionIndex), sections.length - 1);
  const currentSection = sections[clampedSectionIndex];

  // Filter issues for current section (matches direct fieldId, paperCode, or table cell keys)
  const currentSectionFields = currentSection?.fields ?? [];
  const currentSectionFieldIds = new Set(currentSectionFields.map((f) => f.id));
  const sectionIssues = validationIssues.filter((issue) =>
    currentSectionFields.some((f) => fieldOwnsIssue(f, issue.fieldId))
  );

  // -- N2: section-rail gating ---------------------------------------------
  // "Complete" is the check Continue applies: no validation issue owned by
  // the section (as sectionIssues above), and for the preliminary quiz no
  // issue pointing at it (QUIZ_ISSUE_FIELD_ID).
  const sectionComplete = useMemo(
    () =>
      sections.map(
        (sec) => !validationIssues.some((issue) => sec.fields.some((f) => fieldOwnsIssue(f, issue.fieldId))),
      ),
    [sections, validationIssues],
  );
  const gateModel: RailGateModel = {
    sectionComplete,
    quizAfterIndex: quizSlot?.previousSectionIndex ?? null,
    quizComplete: !validationIssues.some((issue) => issue.fieldId === QUIZ_ISSUE_FIELD_ID),
  };
  const currentStep: WizardStep | null = isValidationStage
    ? null
    : isScopeStage
      ? { kind: "quiz" }
      : { kind: "section", index: clampedSectionIndex };
  /** Why a rail item is locked (its title, and read by AT), or null. */
  const railLockReason = (target: WizardStep): string | null => {
    const lock = railLock(gateModel, target, currentStep);
    if (!lock) return null;
    // Rail numbering starts at 0 (section0 is "0").
    return lock.reason === "quiz"
      ? tShell("railLockedQuiz")
      : tShell("railLockedSection", { number: lock.sectionIndex });
  };

  // -- N3: restore the stored position once this declaration's draft is
  // loaded (adjusting state during render, once per key), then keep it.
  const [restoredPositionKey, setRestoredPositionKey] = useState<string | null>(null);
  if (positionKey && restoredPositionKey !== positionKey) {
    setRestoredPositionKey(positionKey);
    const stored = readWizardPosition(positionKey);
    if (stored && sections.length > 0) {
      const position = resolveRestoredPosition(gateModel, stored);
      const index =
        position.kind === "section"
          ? position.index
          : position.kind === "quiz"
            ? (quizSlot?.previousSectionIndex ?? 0)
            : Math.min(Math.max(stored.sectionIndex, 0), sections.length - 1);
      const restoredTable =
        position.kind === "section" &&
        stored.activeTableId &&
        sections[index].fields.some((f) => f.id === stored.activeTableId)
          ? stored.activeTableId
          : undefined;
      setIsValidationStage(position.kind === "review");
      setIsScopeStage(position.kind === "quiz");
      setSectionIndex(index);
      setActiveTableId(restoredTable);
    }
  }
  const storedStage = isValidationStage ? "review" : isScopeStage ? "quiz" : "section";
  useEffect(() => {
    if (!positionKey || restoredPositionKey !== positionKey || submissionResult) return;
    writeWizardPosition(positionKey, {
      stage: storedStage,
      sectionIndex: clampedSectionIndex,
      activeTableId: storedStage === "section" ? activeTableId : undefined,
    });
  }, [positionKey, restoredPositionKey, submissionResult, storedStage, clampedSectionIndex, activeTableId]);

  // A1: focus the new step's heading after every handler-driven transition,
  // and announce the step in the polite live region below.
  const stepKey = submissionResult
    ? "submitted"
    : isScopeStage
      ? "scope"
      : isValidationStage
        ? "review"
        : `section:${currentSection?.id ?? clampedSectionIndex}`;
  const stepHeadingId = submissionResult
    ? null
    : isScopeStage
      ? SCOPE_HEADING_ID
      : isValidationStage
        ? REVIEW_HEADING_ID
        : currentSection
          ? `${currentSection.id}-heading`
          : null;
  const requestStepFocus = useStepFocus(stepKey, stepHeadingId);
  const stepAnnouncement = submissionResult
    ? ""
    : wizardStepAnnouncement(
        isScopeStage
          ? { kind: "label", label: t("stageQuiz") }
          : isValidationStage
            ? { kind: "label", label: t("reviewHeading") }
            : currentSection
              ? {
                  kind: "section",
                  index: clampedSectionIndex,
                  total: sections.length,
                  title: (currentSection.title && localized(currentSection.title, locale)) || currentSection.id,
                }
              : { kind: "none" },
        (values) => t("stepAnnouncement", values),
      );

  const interviewNavRef = useRef<{ onPrev: () => boolean; onNext: () => boolean } | null>(null);
  const sectionNavRef = useRef<{ onNext: () => boolean; onPrev: () => boolean } | null>(null);
  const [tableNavState, setTableNavState] = useState<SectionTableNavState | null>(null);

  const handlePrev = () => {
    if (isValidationStage) {
      // Back from review goes to the last section through the N2 gate, so it
      // lands on the first incomplete step instead of skipping past it.
      handleSelectSection(sections.length - 1);
      return;
    }
    if (isScopeStage) {
      if (interviewNavRef.current) {
        const handled = interviewNavRef.current.onPrev();
        if (handled) return;
      }
      setIsScopeStage(false);
      setSectionIndex(quizSlot?.previousSectionIndex ?? clampedSectionIndex);
      setActiveTableId(undefined);
      setTableNavState(null);
      requestStepFocus();
      resetScroll(0);
      return;
    }

    // Try table-level navigation within active section first
    if (sectionNavRef.current) {
      const handled = sectionNavRef.current.onPrev();
      if (handled) return;
    }

    if (quizSlot && clampedSectionIndex === quizSlot.nextSectionIndex) {
      setIsScopeStage(true);
      setActiveTableId(undefined);
      setTableNavState(null);
      requestStepFocus();
      resetScroll(0);
      return;
    }
    if (clampedSectionIndex > 0) {
      setSectionIndex(clampedSectionIndex - 1);
      setActiveTableId(undefined);
      setTableNavState(null);
      requestStepFocus();
      resetScroll(0);
    }
  };

  // Brings an issue into view: switches the table deck to the table that
  // owns it, then (once that has rendered) scrolls to and focuses it.
  const revealIssue = (issueFieldId: string, owner: OnefopField | undefined) => {
    if (owner && isTableField(owner)) setActiveTableId(owner.id);
    requestAnimationFrame(() => {
      revealIssueElement(issueFieldId, owner?.id);
    });
  };

  // Brings the first error of the current section into view.
  const revealFirstSectionIssue = () => {
    const first = sectionIssues[0];
    if (!first) return;
    revealIssue(first.fieldId, findIssueOwner(currentSectionFields, first.fieldId));
  };

  // A2: the review screen's error summary takes focus (after scrolling into
  // view) when submission is attempted with issues left.
  const focusValidationSummary = () => {
    const summaryEl = document.getElementById(VALIDATION_SUMMARY_ID);
    if (summaryEl) {
      summaryEl.scrollIntoView({ behavior: "smooth", block: "center" });
      summaryEl.focus({ preventScroll: true });
    }
  };

  // The quiz screens' own Continue / Back (EventFactInterview,
  // ProjectProgramScopeQuiz).
  const leaveScopeForward = () => {
    setIsScopeStage(false);
    setSectionIndex(quizSlot?.nextSectionIndex ?? clampedSectionIndex);
    requestStepFocus();
    resetScroll(0);
  };

  const leaveScopeBack = () => {
    setIsScopeStage(false);
    setSectionIndex(quizSlot?.previousSectionIndex ?? clampedSectionIndex);
    requestStepFocus();
    resetScroll(0);
  };

  const handleNext = () => {
    if (isScopeStage) {
      if (interviewNavRef.current) {
        const handled = interviewNavRef.current.onNext();
        if (handled) return;
      }
      setIsScopeStage(false);
      setSectionIndex(quizSlot?.nextSectionIndex ?? clampedSectionIndex);
      setActiveTableId(undefined);
      setTableNavState(null);
      setAttemptedContinue(false);
      requestStepFocus();
      resetScroll(0);
      return;
    }

    // Try table-level navigation within active section first. It must stay
    // free even while the section has errors: the respondent reaches the
    // later tables and guided questions that fix them by moving forward.
    // Errors are not shown for such a step: in Guidé, going to the next
    // question of a table is not leaving it unfinished (2026-11-29).
    if (sectionNavRef.current) {
      const handled = sectionNavRef.current.onNext();
      if (handled) return;
    }

    // Leaving the section is blocked while it still has errors; Continue
    // shows them and takes the respondent to the first one. Coherence
    // warnings are not validation issues, so they stay advisory and never
    // block here.
    if (!isValidationStage && sectionIssues.length > 0) {
      setAttemptedContinue(true);
      setTouchedFields((prev) => {
        const next = new Set(prev);
        currentSectionFieldIds.forEach((id) => next.add(id));
        return next;
      });
      revealFirstSectionIssue();
      return;
    }

    if (quizSlot && clampedSectionIndex === quizSlot.previousSectionIndex) {
      setIsScopeStage(true);
      setActiveTableId(undefined);
      setTableNavState(null);
      setAttemptedContinue(false);
      requestStepFocus();
      resetScroll(0);
      return;
    }
    if (clampedSectionIndex < sections.length - 1) {
      setSectionIndex(clampedSectionIndex + 1);
      setActiveTableId(undefined);
      setTableNavState(null);
      setAttemptedContinue(false);
      requestStepFocus();
      resetScroll(0);
    } else if (!isValidationStage) {
      setIsValidationStage(true);
      setActiveTableId(undefined);
      setTableNavState(null);
      setAttemptedContinue(false);
      requestStepFocus();
      resetScroll(0);
    } else {
      // Already on validation stage: primary button triggers final submission
      if (validationIssues.length > 0) {
        setAttemptedContinue(true);
        focusValidationSummary();
        return;
      }
      if (onSubmitFinal) {
        onSubmitFinal();
      }
    }
  };

  /** Opens a section unconditionally - only reached through the N2 gate below. */
  const openSection = (index: number) => {
    setIsValidationStage(false);
    setIsScopeStage(false);
    setSectionIndex(index);
    setActiveTableId(undefined);
    setTableNavState(null);
    setAttemptedContinue(false);
    setMobileMenuOpen(false);
    setPhoneOverview(false);
    requestStepFocus();
    resetScroll(0);
  };

  const openScope = () => {
    setPhoneOverview(false);
    setIsValidationStage(false);
    setIsScopeStage(true);
    setActiveTableId(undefined);
    setTableNavState(null);
    setMobileMenuOpen(false);
    requestStepFocus();
    resetScroll(0);
  };

  const openStep = (step: WizardStep) => (step.kind === "quiz" ? openScope() : openSection(step.index));

  /**
   * N2: a jump from the rail, the drawer, the review screen or "Corriger".
   * Earlier steps are always reachable; going forward stops at the first
   * incomplete step (section or quiz), which is where a locked target lands.
   */
  const handleSelectSection = (index: number) => {
    const clamped = Math.min(Math.max(0, index), sections.length - 1);
    openStep(gatedStep(gateModel, { kind: "section", index: clamped }, currentStep));
  };

  const goToRefused = (target: SubmissionErrorTarget) => {
    handleSelectSection(target.sectionIndex);
    setActiveTableId(target.fieldId);
  };

  // The review window was closed on a table it named: open that table, once
  // per pick (opening it scrolls and moves focus, so not during render).
  const goToRefusedRef = useRef(goToRefused);
  useEffect(() => {
    goToRefusedRef.current = goToRefused;
  });
  useEffect(() => {
    if (goToRequest) goToRefusedRef.current(goToRequest.target);
  }, [goToRequest]);

  const handleSelectScope = () => {
    openStep(gatedStep(gateModel, { kind: "quiz" }, currentStep));
  };

  // An anomaly link (tooltip / review list) opens the table's section when
  // the gate allows it, otherwise the step that locks it.
  useEffect(() => {
    coherenceJumpRef.current = (tableFieldId: string) => {
      const target = tableFieldId.toLowerCase();
      const idx = sections.findIndex((sec) => sec.fields.some((f) => f.id.toLowerCase() === target));
      if (idx === -1) return;
      const step = gatedStep(gateModel, { kind: "section", index: idx }, currentStep);
      if (step.kind === "section" && step.index === idx) {
        setPhoneOverview(false);
        setIsValidationStage(false);
        setIsScopeStage(false);
        setSectionIndex(idx);
        setActiveTableId(tableFieldId);
      } else {
        openStep(step);
      }
    };
  });

  const handleGoToValidation = () => {
    setPhoneOverview(false);
    setIsValidationStage(true);
    setIsScopeStage(false);
    setMobileMenuOpen(false);
    requestStepFocus();
  };

  // V6: open the section (and table) that owns the first issue. Table-cell
  // issues carry the cell key, so the owner is matched the same way as
  // sectionIssues, then the issue itself is brought into view.
  // N2: the issue taken is the earliest in section order (the quiz sitting
  // after its section), so it is never past the first incomplete step and
  // the rail gate always lets it through.
  const handleCorriger = (issues: readonly ValidationIssue[] = validationIssues) => {
    const target = resumeTarget(issues, sections, gateModel.quizAfterIndex);
    if (target.kind === "review") {
      handleSelectSection(0);
      return;
    }
    if (target.kind === "quiz") {
      handleSelectScope();
      return;
    }
    handleSelectSection(target.index);
    if (target.issueFieldId) revealIssue(target.issueFieldId, target.field);
  };

  const handleSubmitClick = () => {
    if (isSubmitting) return;
    if (validationIssues.length > 0) {
      setAttemptedContinue(true);
      focusValidationSummary();
      return;
    }
    if (onSubmitFinal) {
      onSubmitFinal();
    }
  };

  const canAdvance = true;

  // ── Phone: overview, top bar, and the way back (phone-wizard-phase1.md) ──
  const sectionSummaries = sections.map((sec) => getSectionProgressSummary(sec, data, validationIssues, false));
  const sectionStatuses = sectionSummaries.map((summary) => summary.status);
  const sectionTitle = (index: number) => {
    const sec = sections[index];
    if (!sec) return "";
    return (sec.title && sectionNavTitle(sec.id, localized(sec.title, locale), index, locale, data)) || sec.id;
  };
  const online = useOnline();
  const saveState = saveChipState({
    online,
    serverState: serverSave?.state ?? "idle",
    failedOffline: Boolean(serverSave?.failedOffline),
    slowSave: false,
  });

  // The browser's or the phone's Back from a step goes to the overview: an
  // entry is pushed when the overview is left, and popping it shows it again.
  const historyPushedRef = useRef(false);
  const overviewWasShownRef = useRef(showOverview);
  useEffect(() => {
    if (overviewWasShownRef.current && !showOverview && isPhone && !submissionResult && !historyPushedRef.current) {
      window.history.pushState({ ...(window.history.state ?? {}), camPhoneStep: true }, "");
      historyPushedRef.current = true;
    }
    overviewWasShownRef.current = showOverview;
  }, [showOverview, isPhone, submissionResult]);
  useEffect(() => {
    const onPop = () => {
      if (!historyPushedRef.current) return;
      historyPushedRef.current = false;
      setPhoneOverview(true);
      resetScroll(0);
    };
    window.addEventListener("popstate", onPop);
    return () => window.removeEventListener("popstate", onPop);
  }, []);

  /** ✕: what the account does not have yet is sent, then the overview. */
  const closeToOverview = () => {
    if (serverSave?.hasUnsavedChanges) onSaveNow?.();
    setMobileMenuOpen(false);
    if (historyPushedRef.current) {
      window.history.back();
    } else {
      setPhoneOverview(true);
      resetScroll(0);
    }
  };

  const resume = resumeTarget(validationIssues, sections, gateModel.quizAfterIndex);
  const handleResume = () => {
    if (resume.kind === "review") {
      handleGoToValidation();
      resetScroll(0);
    } else if (resume.kind === "quiz") {
      handleSelectScope();
    } else {
      handleSelectSection(resume.index);
      if (resume.issueFieldId) revealIssue(resume.issueFieldId, resume.field);
    }
  };
  const resumeCaption =
    resume.kind === "review" ? tPhone("reviewRow") : resume.kind === "quiz" ? tPhone("quizRow") : sectionTitle(resume.index);

  const statusLineFor = (index: number): string => {
    const summary = sectionSummaries[index];
    if (summary.status === "complete") return tPhone("statusDone");
    if (summary.status === "has-errors") return tPhone("statusToCorrect");
    if (summary.status === "not-started") return tPhone("statusTodo");
    return summary.tables.total > 0
      ? tPhone("statusTables", { done: summary.tables.completed, total: summary.tables.total })
      : tPhone("statusInProgress");
  };
  const overviewRows: OverviewRow[] = [];
  sections.forEach((_, index) => {
    overviewRows.push({
      key: sections[index].id,
      title: sectionTitle(index),
      statusLine: statusLineFor(index),
      state: overviewRowState(sectionStatuses[index], resume.kind === "section" && resume.index === index),
      numbered: true,
      number: index + 1,
      onOpen: () => handleSelectSection(index),
    });
    if (quizSlot && index === quizSlot.previousSectionIndex) {
      overviewRows.push({
        key: "quiz",
        title: tPhone("quizRow"),
        statusLine: gateModel.quizComplete ? tPhone("statusDone") : tPhone("statusTodo"),
        state: resume.kind === "quiz" ? "current" : gateModel.quizComplete ? "done" : "todo",
        numbered: false,
        onOpen: handleSelectScope,
      });
    }
  });
  const stepsDone = sectionStatuses.filter((status) => status === "complete").length;
  const reviewOpen = sectionComplete.every(Boolean) && gateModel.quizComplete;

  // « Vérifier et déposer » on a phone (J): one row per step, the answers it
  // still owes, and « Compléter » to its first missing cell.
  const issueStep = (issue: ValidationIssue): number | "quiz" | null =>
    issue.fieldId === QUIZ_ISSUE_FIELD_ID ? "quiz" : (locateIssue(sections, issue.fieldId)?.sectionIndex ?? null);
  const phoneReviewRows: PhoneReviewRow[] = [];
  sections.forEach((_sec, idx) => {
    const own = validationIssues.filter((issue) => issueStep(issue) === idx);
    phoneReviewRows.push({
      key: sections[idx].id,
      title: sectionTitle(idx),
      missing: own.length,
      onComplete: () => handleCorriger(own),
    });
    if (gateModel.quizAfterIndex === idx) {
      const quiz = validationIssues.filter((issue) => issueStep(issue) === "quiz");
      phoneReviewRows.push({
        key: "quiz",
        title: tPhone("quizTitle"),
        missing: quiz.length,
        onComplete: () => handleCorriger(quiz),
      });
    }
  });


  // Tableau / Guidé: one choice for the whole declaration — every section
  // and table follows it until the user switches again. This wizard kept a
  // copy of the store the training-centre wizard uses, on the same storage
  // key: two readings of one setting, and the phone rule had to be written
  // in both. It reads the store itself now (use-entry-mode.ts), which is
  // also where Guidé being a phone's only mode is decided.
  const [entryMode, handleEntryModeChange] = useEntryMode();

  // Mobile sections drawer: Escape closes it, focus moves in on open, Tab
  // stays inside, and focus returns to the opener on close.
  const drawerSheetRef = useRef<HTMLDivElement | null>(null);
  useDialogFocus(!isDesktop && mobileMenuOpen, drawerSheetRef, closeMobileMenu);

  return (
    <EntryModeSlotProvider element={entryModeSlot.element}>
    <PhoneNextCaptionContext.Provider value={setPhoneNextCaption}>
    <div
      data-mj-root=""
      style={{
        minHeight: "100vh",
        background: "var(--cam-bg)",
        display: "flex",
        flexDirection: "column",
      }}
    >
      {/* Below 600px: the overview, or the top bar over the step in hand
          (owner, 2026-11-29). The masthead is for wider screens. */}
      {showOverview && (
        <PhoneOverview
          establishmentName={effectiveEstablishment}
          periodName={referencePeriodName(quarterCode, locale)}
          rows={overviewRows}
          done={stepsDone}
          total={sections.length}
          segments={sectionStatuses.map((status) =>
            status === "complete" ? "done" : status === "not-started" ? "todo" : "partial",
          )}
          saveState={saveState}
          deadline={deadline}
          reviewOpen={reviewOpen}
          onOpenReview={handleGoToValidation}
          onResume={handleResume}
          resumeCaption={resumeCaption}
          resumeLabel={correctionRequested && reviewOpen ? tPhone("resend") : undefined}
          correction={correctionRequested ? { reason: correctionReason?.trim() || null } : null}
          onBack={onCancel ?? (() => window.location.assign("/home"))}
        />
      )}
      {isPhone && !showOverview && !submissionResult && (
        <PhoneTopBar
          stepLine={
            isScopeStage
              ? quizTheme
                ? tPhone("quizThemeOf", { n: quizTheme.index, total: quizTheme.total })
                : tPhone("quizStepLine")
              : isValidationStage
                ? tPhone("reviewStepLine")
                : tPhone("stepOf", { n: clampedSectionIndex + 1, total: sections.length })
          }
          title={isScopeStage ? tPhone("quizTitle") : isValidationStage ? tPhone("reviewRow") : sectionTitle(clampedSectionIndex)}
          statuses={sectionStatuses}
          current={isScopeStage || isValidationStage ? -1 : clampedSectionIndex}
          saveStatus={serverSave}
          onClose={closeToOverview}
        />
      )}

      {!isPhone && (
      <ModernJobsHeader
        entityType={entity.entityType}
        establishmentName={establishmentName}
        establishmentId={establishmentId}
        quarterCode={quarterCode}
        saving={saving}
        lastSavedAt={lastSavedAt}
        onExit={onCancel}
        onPreviewPdf={onPreviewPdf ? () => onPreviewPdf(locale) : undefined}
        isGeneratingPdf={isGeneratingPdf}
        isPreviewActive={Boolean(sidePreview)}
        entryModeSlot={entryModeSlot.row}
      />
      )}

      {!showOverview && (
      <div style={{ flex: 1, display: "flex", alignItems: "stretch", minHeight: 0 }}>
        {/* ── Desktop Sidebar Outline ── */}
        {isDesktop && !sidePreview && (
          <ModernJobsSidebar
            entity={entity}
            data={data}
            currentSectionIndex={clampedSectionIndex}
            onSelectSection={handleSelectSection}
            sectionLockReason={(index) => railLockReason({ kind: "section", index })}
            scopeLockReason={railLockReason({ kind: "quiz" })}
            issues={validationIssues}
            isValidationStage={isValidationStage}
            onGoToValidation={handleGoToValidation}
            isScopeStage={isScopeStage}
            onSelectScope={handleSelectScope}
            activeTableId={activeTableId}
            onSelectTable={handleSelectTable}
          />
        )}

        {/* ── Main Questionnaire Stage ── */}
        <main
          style={{
            flex: 1,
            minWidth: 0,
            // The quiz is one short column in the middle of the space under
            // the masthead and beside the rail: equal room above and below,
            // and the 680px quiz measure centred left and right. A quiz taller
            // than that space starts at the top and the page scrolls (the
            // auto margins take nothing once the column fills it). Owner,
            // 2026-10-22.
            // Below 600px the quiz starts at the top like a section: centred,
            // a one-line question sat under some 190px of blank page, and the
            // answers moved each time a follow-up opened (2026-11-28).
            display: isScopeStage && !isPhone ? "flex" : undefined,
            flexDirection: isScopeStage && !isPhone ? "column" : undefined,
            minHeight: isScopeStage && !isPhone
              ? "calc(100dvh - var(--mj-header-block, var(--mj-header-h, 0px)))"
              : undefined,
            // A pinned group heading here paints the page's grey, not a
            // white strip (FormSection.tsx pinnedSubsectionHeadStyle).
            ["--cam-pinned-head-bg" as string]: "var(--cam-bg)",
            paddingTop: "var(--cam-space-5)",
            // 1.5vw, not 3vw (owner, 2026-11-11): at 1280px the gutters
            // took the 30px the widest tables lacked to sit whole.
            paddingLeft: "clamp(12px, 1.5vw, 24px)",
            paddingRight: "clamp(12px, 1.5vw, 24px)",
            paddingBottom: isScopeStage ? "var(--cam-space-5)" : "var(--cam-space-6, 24px)",
          }}
        >
          <div
            style={{
              width: "100%",
              maxWidth: isScopeStage
                ? "var(--cam-container-quiz)"
                : isValidationStage
                  ? // The review's two columns (owner, 2026-11-11).
                    "var(--vt-content-max-wide, 1100px)"
                  : clampedSectionIndex >= tableSectionsStart
                    ? "min(1360px, 100%)"
                    : "var(--vt-content-max, 940px)",
              marginTop: isScopeStage ? "auto" : 0,
              marginBottom: isScopeStage ? "auto" : 0,
              marginLeft: "auto",
              marginRight: "auto",
            }}
          >
            {/* Phone sections drawer: the same opener, sheet and title as the
                VT wizard's (WizardShell, .cam-sheet*), named as the rail it
                opens ("Sommaire"): one name for one list. */}
            {/* On a phone, a section opens under a progress card that also
                opens the sheet (owner, 2026-11-28, as in the Flutter wizard). */}
            {/* The quiz has the same card, naming itself, so the top of the
                screen keeps one shape from Section 1 through the quiz to
                Section 2 (2026-11-29; it was a lone « Sommaire » button). */}
            {/* Below 600px the top bar and the overview replace the progress
                card and the sections sheet (owner, 2026-11-29). */}
            {!isDesktop && !isPhone && (
              <div className="cam-sheet-opener">
                <button
                  type="button"
                  onClick={() => setMobileMenuOpen(true)}
                  className="cam-button cam-button-secondary"
                >
                  {tRail("title")}
                </button>
              </div>
            )}

            {!isDesktop && (mobileMenuOpen || mobileMenuClosing) && (
              <div
                role="dialog"
                aria-modal="true"
                aria-labelledby="mj-sheet-title"
                onClick={closeMobileMenu}
                className={`cam-sheet-scrim ${mobileMenuClosing ? "cam-drawer-backdrop-out" : "cam-drawer-backdrop-in"}`}
              >
                <div
                  ref={drawerSheetRef}
                  tabIndex={-1}
                  onClick={(e) => e.stopPropagation()}
                  className={`cam-sheet ${mobileMenuClosing ? "cam-drawer-sheet-out" : "cam-drawer-sheet-in"}`}
                >
                  <div className="cam-sheet-head">
                    <h2 id="mj-sheet-title" className="cam-sheet-title">{tRail("title")}</h2>
                    <button type="button" onClick={closeMobileMenu} className="cam-text-button">
                      {t("close")}
                    </button>
                  </div>
                  <ModernJobsSidebar
                    sheet
                    entity={entity}
                    data={data}
                    currentSectionIndex={clampedSectionIndex}
                    onSelectSection={handleSelectSection}
                    sectionLockReason={(index) => railLockReason({ kind: "section", index })}
                    scopeLockReason={railLockReason({ kind: "quiz" })}
                    issues={validationIssues}
                    isValidationStage={isValidationStage}
                    onGoToValidation={handleGoToValidation}
                    isScopeStage={isScopeStage}
                    onSelectScope={handleSelectScope}
                    activeTableId={activeTableId}
                    onSelectTable={handleSelectTable}
                  />
                </div>
              </div>
            )}

            {submissionError && (
              <div
                role="alert"
                style={{
                  padding: "12px 16px",
                  background: "var(--cam-error-bg)",
                  border: "1px solid var(--cam-error)",
                  borderRadius: "var(--cam-radius-sm)",
                  color: "var(--cam-error)",
                  fontSize: "var(--cam-font-size-xs)",
                  marginBottom: 16,
                }}
              >
                <div style={{ fontWeight: "var(--cam-font-weight-bold)", marginBottom: 4 }}>{submissionError.summary}</div>
                <SubmissionErrorItems
                  detail={submissionError}
                  onGoTo={goToRefused}
                />
              </div>
            )}

            {/* Content Switch: Submitted Success Screen vs Scope Stage vs Final Review Stage vs Active Section */}
            {submissionResult ? (
              <div style={{ display: "flex", flexDirection: "column", gap: 20 }}>
                <OnefopSubmissionSuccess
                  rawResult={submissionResult}
                  submissionId={submissionId}
                  entityType={entity.entityType}
                  establishmentName={effectiveEstablishment}
                  niu={niu}
                  quarterCode={quarterCode}
                  locale={locale.startsWith("en") ? "en" : "fr"}
                  onDownloadPdf={() => onPreviewPdf?.(locale.startsWith("en") ? "en" : "fr")}
                  isGeneratingPdf={isGeneratingPdf}
                  onPrint={() => window.print()}
                  onReturnToDashboard={onCancel}
                  onToggleReview={() => setShowReviewAfterSubmit((prev) => !prev)}
                  isReviewing={showReviewAfterSubmit}
                  compact={isPhone}
                />

                {showReviewAfterSubmit && (
                  <div
                    style={{
                      background: "var(--cam-surface)",
                      border: "1px solid var(--cam-border)",
                      borderRadius: "var(--cam-radius-md)",
                      padding: "clamp(20px, 4vw, 32px)",
                      boxShadow: "0 1px 3px rgba(0, 0, 0, 0.04)",
                    }}
                  >
                    <div
                      style={{
                        borderLeft: "4px solid var(--cam-green-dark)",
                        paddingLeft: "var(--cam-space-3, 12px)",
                        borderBottom: "1px solid var(--cam-border)",
                        paddingBottom: 12,
                        marginBottom: 20,
                      }}
                    >
                      <h3 style={{ fontSize: "var(--cam-font-size-lg)", fontWeight: "var(--cam-font-weight-bold)", margin: "0 0 6px", color: "var(--cam-text)" }}>
                        {locale === "fr" ? "Copie conforme des données transmises" : "Certified copy of submitted data"}
                      </h3>
                      <p style={{ fontSize: "var(--cam-font-size-xs)", color: "var(--cam-text-muted)", margin: 0 }}>
                        {locale === "fr"
                          ? "Ces données sont désormais archivées et enregistrées auprès de l'ONEFOP."
                          : "These data are now archived and officially recorded with ONEFOP."}
                      </p>
                    </div>

                    <div style={{ display: "flex", flexDirection: "column", gap: 10 }}>
                      {sections.map((sec, sIdx) => (
                        <div
                          key={sec.id}
                          style={{
                            display: "flex",
                            alignItems: "center",
                            justifyContent: "space-between",
                            padding: "10px 14px",
                            borderRadius: "var(--cam-radius-sm)",
                            background: "var(--cam-bg)",
                            border: "1px solid var(--cam-border)",
                          }}
                        >
                          <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
                            <span
                              style={{
                                width: 24,
                                height: 24,
                                borderRadius: 4,
                                display: "grid",
                                placeItems: "center",
                                fontSize: "var(--cam-font-size-2xs)",
                                fontWeight: "var(--cam-font-weight-bold)",
                                background: "var(--cam-green)",
                                color: "var(--cam-white)",
                              }}
                            >
                              ✓
                            </span>
                            <span style={{ fontSize: "var(--cam-font-size-xs)", fontWeight: "var(--cam-font-weight-semibold)", color: "var(--cam-text)" }}>
                              {(sec.title && sectionNavTitle(sec.id, localized(sec.title, locale), sIdx, locale, data)) || sec.id}
                            </span>
                          </div>
                          <span style={{ fontSize: "var(--cam-font-size-3xs)", fontWeight: "var(--cam-font-weight-bold)", color: "var(--cam-green)" }}>
                            {locale === "fr" ? "Transmis ✓" : "Submitted ✓"}
                          </span>
                        </div>
                      ))}
                    </div>
                  </div>
                )}
              </div>
            ) : isScopeStage ? (
              entity.entityType === "projectProgram" ? (
                <ProjectProgramScopeQuiz
                  entity={entity}
                  data={data}
                  onChange={onChange}
                  onComplete={leaveScopeForward}
                  onBack={leaveScopeBack}
                  locale={locale}
                  establishmentName={establishmentName}
                  quarterCode={quarterCode}
                  navigationRef={interviewNavRef}
                  onThemeChange={setQuizTheme}
                />
              ) : (
                <EventFactInterview
                  entity={entity}
                  data={data}
                  onChange={onChange}
                  onComplete={leaveScopeForward}
                  onBack={leaveScopeBack}
                  locale={locale}
                  establishmentName={establishmentName}
                  navigationRef={interviewNavRef}
                  onThemeChange={setQuizTheme}
                />
              )
            ) : isValidationStage && isPhone ? (
              <PhoneReview
                remaining={validationIssues.length}
                rows={phoneReviewRows}
                summaryId={VALIDATION_SUMMARY_ID}
                summaryTitleId={VALIDATION_SUMMARY_TITLE_ID}
                notice={
                  !canSubmit ? (
                    <div className="cam-review-notice cam-review-notice--warning">
                      <p className="cam-review-notice-title">
                        {locale === "fr" ? "Période de déclaration fermée" : "Declaration period closed"}
                      </p>
                      {quarterStatusMessage && <p className="cam-review-notice-text">{quarterStatusMessage}</p>}
                    </div>
                  ) : null
                }
                advisory={<CoherenceReviewList />}
                correction={correctionRequested}
                isSubmitting={isSubmitting}
                onSubmit={onSubmitFinal ? handleSubmitClick : undefined}
                onPreviewPdf={onPreviewPdf ? () => onPreviewPdf(locale) : undefined}
                isGeneratingPdf={isGeneratingPdf}
              />
            ) : isValidationStage ? (
              // The employer review, as the VT review (owner, 2026-11-11): no
              // card, no shadow, no coloured edge; the sections on the left
              // and, beside them under a rule, what submitting means and the
              // actions. One column below 1100px (globals.css .cam-review-*).
              <div className="cam-review-mj">
                <div className="cam-review-head">
                  <h2
                    id={REVIEW_HEADING_ID}
                    tabIndex={-1}
                    // The section heading's style, as the VT review's heading.
                    className="cam-step-title"
                    style={{ margin: "0 0 var(--cam-space-2)" }}
                  >
                    {t("reviewHeading")}
                  </h2>
                  <p className="cam-review-intro">{t("reviewIntro")}</p>
                </div>

                {/* Blocking issues, before the columns: they decide the rest. */}
                {validationIssues.length > 0 && (
                  <div
                    id={VALIDATION_SUMMARY_ID}
                    tabIndex={-1}
                    role="region"
                    aria-labelledby={VALIDATION_SUMMARY_TITLE_ID}
                    className="cam-review-notice cam-review-notice--error"
                  >
                    <h3 id={VALIDATION_SUMMARY_TITLE_ID} className="cam-review-notice-title">
                      {locale === "fr"
                        ? `${validationIssues.length} point(s) à corriger avant la soumission`
                        : `${validationIssues.length} issue(s) require attention before submission`}
                    </h3>
                    <p className="cam-review-notice-text">
                      {locale === "fr"
                        ? "Veuillez renseigner les champs obligatoires ou corriger les formats invalides ci-dessous."
                        : "Please fill required fields or correct invalid formats below."}
                    </p>
                    <ul className="cam-review-issues">
                      {validationIssues.map((issue) => {
                        const location = locateIssue(sections, issue.fieldId);
                        const matchingField = location?.field;
                        const secIdx = location ? location.sectionIndex : -1;
                        const secTitle =
                          secIdx !== -1
                            ? (sections[secIdx].title ? localized(sections[secIdx].title, locale) : `Section ${secIdx + 1}`)
                            : null;
                        return (
                          <li key={issue.fieldId}>
                            <span style={{ fontWeight: "var(--cam-font-weight-semibold)" }}>{issue.message}</span>
                            {secTitle && (
                              <button
                                type="button"
                                className="cam-review-link"
                                onClick={() => {
                                  handleSelectSection(secIdx);
                                  if (matchingField) {
                                    setActiveTableId(matchingField.id);
                                  }
                                }}
                                style={{ marginLeft: "var(--cam-space-2)" }}
                              >
                                ({secTitle})
                              </button>
                            )}
                          </li>
                        );
                      })}
                    </ul>
                  </div>
                )}

                {/* Quarter Closed Warning if applicable */}
                {!canSubmit && (
                  <div className="cam-review-notice cam-review-notice--warning">
                    <p className="cam-review-notice-title">
                      {locale === "fr" ? "Période de déclaration fermée" : "Declaration period closed"}
                    </p>
                    {quarterStatusMessage && <p className="cam-review-notice-text">{quarterStatusMessage}</p>}
                  </div>
                )}

                <div className="cam-review-layout">
                  <div className="cam-review-main">
                    {/* One row per section: its number (the rail's), name,
                        state in words, and the change link naming it. */}
                    <ol className="cam-review-sections">
                      {sections.map((sec, sIdx) => {
                        const progress = getSectionProgressSummary(sec, data, validationIssues, true);
                        const status = progress.status;
                        const statusLabel =
                          status === "complete" ? tSidebar("statusCompleted") :
                          status === "has-errors" ? tSidebar("statusToCorrect") :
                          status === "in-progress" ? tSidebar("statusInProgress") :
                          tRail("stateTodo");
                        const sectionName =
                          (sec.title && sectionNavTitle(sec.id, localized(sec.title, locale), sIdx, locale, data)) || sec.id;
                        return (
                          <li key={sec.id} className="cam-review-section">
                            {/* The section's own number, the one the rail
                                shows (ModernJobsSidebar's `marker: idx`):
                                Modern Jobs numbers its sections from 0, as
                                the paper form does. Its state is the word
                                beside the name, not a glyph in the marker. */}
                            <span className={`cam-review-marker is-${status}`}>{sIdx}</span>
                            <span className="cam-review-section-name">{sectionName}</span>
                            <SectionProgressText status={status}>{statusLabel}</SectionProgressText>
                            <button
                              type="button"
                              className="cam-review-link cam-review-section-edit"
                              onClick={() => handleSelectSection(sIdx)}
                              // Five « Modifier » in a row say nothing to a screen
                              // reader: each names its section (audit C7).
                              aria-label={t("editSectionAria", { section: sectionName })}
                            >
                              {t("edit")}
                            </button>
                          </li>
                        );
                      })}
                    </ol>

                    {/* Non-blocking coherence anomalies still open */}
                    <CoherenceReviewList />

                    <div className="cam-review-back">
                      <button type="button" onClick={handlePrev} className="cam-review-link cam-review-link--quiet">
                        <span aria-hidden="true">← </span>
                        <span>{locale === "fr" ? "Précédent" : "Previous"}</span>
                      </button>
                    </div>
                  </div>

                  <aside className="cam-review-aside" aria-labelledby="mj-review-deposit-title">
                    <h2 id="mj-review-deposit-title" className="cam-review-aside-title">
                      {tVt("depositTitle")}
                    </h2>
                    <p className="cam-review-aside-body">{tVt("depositBody")}</p>

                    {onSubmitFinal && (
                      <button
                        type="button"
                        onClick={handleSubmitClick}
                        disabled={isSubmitting}
                        className="cam-button cam-button-primary"
                      >
                        {isSubmitting ? (
                          t("submitting")
                        ) : (
                          <>
                            {/* « Vérifier » was this screen's own name: the button
                                opens the official copy, where « Confirmer et
                                soumettre » sends it (audit C7). */}
                            <span>{t("submitDeclaration")}</span>
                            <span aria-hidden="true"> →</span>
                          </>
                        )}
                      </button>
                    )}

                    {onPreviewPdf && (
                      <button
                        type="button"
                        onClick={() => onPreviewPdf(locale)}
                        disabled={isGeneratingPdf}
                        className="cam-button cam-button-secondary"
                      >
                        {isGeneratingPdf
                          ? (locale === "fr" ? "Génération en cours..." : "Generating...")
                          : t("pdfPreview")}
                      </button>
                    )}

                    {/* With nothing to correct it only reopened Section 0, a sixth
                        « Modifier » beside the five above (audit C7). */}
                    {validationIssues.length > 0 && (
                      <button type="button" onClick={() => handleCorriger()} className="cam-button cam-button-secondary">
                        {t("fixIssues", { count: validationIssues.length })}
                      </button>
                    )}
                  </aside>
                </div>
              </div>
            ) : (
              currentSection && (
                <SectionRenderer
                  // Fresh instance per section: state (current table, deck index)
                  // starts clean on the first frame instead of rendering the old
                  // table and then snapping to table 1 a frame later.
                  key={currentSection.id}
                  section={currentSection}
                  entityType={entity.entityType}
                  data={data}
                  onChange={onChange}
                  issues={sectionIssues}
                  touchedFields={touchedFields}
                  onFieldTouch={handleFieldTouch}
                  quietFieldId={quietFieldId}
                  attemptedContinue={attemptedContinue}
                  onOpenScope={handleSelectScope}
                  activeTableId={activeTableId}
                  onSelectTable={setActiveTableId}
                  onSectionComplete={handleNext}
                  onTableNavStateChange={setTableNavState}
                  sectionNavRef={sectionNavRef}
                  entryMode={entryMode}
                  onEntryModeChange={handleEntryModeChange}
                />
              )
            )}
          </div>
        </main>

        {sidePreview}
      </div>
      )}

      {/* ── Sticky Bottom Navigation Bar ──
          Suppressed during the preliminary quiz (isScopeStage): EventQuestion
          (rendered inside EventFactInterview above) already has its own
          Précédent/Continuer pair at the bottom of the quiz card, wired to
          the same handlePrev/handleContinue logic via the onPrev/onContinue
          props passed down through ScopeConfigurationWizard. Rendering this
          bar too just duplicated it. */}
      {/* A1: the step announcement, outside every conditional tree so it
          stays mounted (a live region that mounts together with its text
          announces nothing). Visually hidden. */}
      <p className="sr-only" aria-live="polite" aria-atomic="true">
        {stepAnnouncement}
      </p>

      {!submissionResult && !showOverview && !isScopeStage && !isValidationStage && (() => {
        const isTableSection = clampedSectionIndex >= tableSectionsStart && !isValidationStage && !isScopeStage;
        const isTableDeckActive = Boolean(
          !isScopeStage && !isValidationStage && tableNavState?.hasMultiple && tableNavState?.isDeckFocus
        );

        let navStepIndicator: string | undefined = undefined;
        let navNextLabel: string | undefined = undefined;
        let navPrevLabel: string | undefined = undefined;

        if (isScopeStage) {
          navStepIndicator = t("stageQuiz");
          navNextLabel = t("continue");
          navPrevLabel = t("previous");
        } else if (isTableDeckActive && tableNavState) {
          // Extract official section number (e.g. "2" from "section2" or "SECTION 2...")
          const sectionNumMatch =
            currentSection?.id.match(/section(\d+)/i) ||
            (currentSection?.title ? localized(currentSection.title, locale).match(/section\s*(\d+)/i) : null);
          const officialSectionNum = sectionNumMatch ? sectionNumMatch[1] : String(clampedSectionIndex + 1);

          navStepIndicator = t(entryMode === "guided" ? "stepIndicatorGuided" : "stepIndicatorTable", {
            section: officialSectionNum,
            current: tableNavState.current,
            total: tableNavState.total,
          });

          const cleanTargetTitle = (raw?: string) => {
            if (!raw) return "";
            const trimmed = raw.trim();
            return trimmed.length > 28 ? trimmed.slice(0, 27) + "…" : trimmed;
          };

          if (tableNavState.current < tableNavState.total) {
            const nextTarget = cleanTargetTitle(tableNavState.nextTitle);
            navNextLabel = nextTarget
              ? t("continueTo", { target: nextTarget })
              : (entryMode === "guided" ? t("nextStep") : t("nextTable"));
          } else {
            navNextLabel =
              clampedSectionIndex < sections.length - 1
                ? t("nextSection")
                : t("reviewSubmit");
          }

          if (tableNavState.current > 1) {
            const prevTarget = cleanTargetTitle(tableNavState.prevTitle);
            navPrevLabel = prevTarget
              ? t("backTo", { target: prevTarget })
              : (entryMode === "guided" ? t("previousStep") : t("previousTable"));
          } else {
            navPrevLabel = t("previous");
          }
        }

        return (
          <ModernJobsNavigation
            currentSectionIndex={clampedSectionIndex}
            totalSections={sections.length}
            onPrev={handlePrev}
            onNext={handleNext}
            onSave={onSaveNow}
            saving={saving}
            isSubmitting={isSubmitting}
            canAdvance={canAdvance}
            isScopeStage={isScopeStage}
            isValidationStage={isValidationStage}
            isWideLayout={isTableSection}
            isDesktop={isDesktop && !sidePreview}
            stepIndicator={navStepIndicator}
            nextLabel={(isPhone && phoneNextHint?.label) || navNextLabel}
            prevLabel={navPrevLabel}
            nextCaption={isPhone ? (phoneNextHint?.caption ?? null) : null}
          />
        );
      })()}
    </div>
    </PhoneNextCaptionContext.Provider>
    </EntryModeSlotProvider>
  );
}
