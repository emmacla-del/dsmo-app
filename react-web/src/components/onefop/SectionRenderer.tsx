"use client";

import { useState, useEffect, useRef, useMemo } from "react";
import { useLocale, useTranslations } from "next-intl";
import type { FormData, OnefopField, OnefopSection } from "@/lib/onefop-schema";
import { computeSubsectionLayout, isFieldVisible, localized, sectionChunkStarterIds } from "@/lib/onefop-schema";
import type { ValidationIssue } from "@/lib/onefop-validation";
import { EntryModeSwitchSlot } from "./EntryModeSwitch";
import { FieldRenderer } from "./FieldRenderer";
import { PhoneTableHeadingContext } from "./table/TableQuestionHeading";
import { PhoneTopicChips } from "./phone/PhoneTopicChips";
import { FormGrid, FormCol } from "./ui/FormGrid";
import { FormSectionCard } from "./ui/FormSectionCard";
import { RequiredQuestionsInfo } from "./ui/OptionalSuffix";
import type { FormStatus } from "./form/StatusChip";
import { CameroonGeographySelector } from "@/components/modern-jobs/geography/CameroonGeographySelector";
import { Section1ThematicRenderer } from "@/components/modern-jobs/section1/Section1ThematicRenderer";
import { isCompanionHiddenByGateway, resolveTableStatusFieldId } from "@/components/modern-jobs/conditional/ConditionalTable";
import { canonicalGatewayId } from "@/components/modern-jobs/conditional/gateway-catalog";
import { GUIDED_ONLY_TEMPLATES, getModernJobsTableDefinition, getGuidedOnlyTableDefinition } from "./tables/definitions/modernJobsTableDefinitions";
import { getStatisticalTableCompletion } from "./tables/StatisticalTableDefinition";
import { quizGovernsEntry, missingQuizFieldKeys } from "./tables/quizRequired";
import { isRowTextEmbeddedInTable } from "@/lib/onefop-tables";
import { TABLE_MAX_WIDTH_PX } from "./tables/tableLayout";
import { resetScroll } from "@/lib/reset-scroll";
import { useViewportSize } from "./useViewportSize";
import { formatSectionTitle, sectionNumberFromId } from "@/lib/onefop-section-title";
import { ppSection4TableName } from "@/lib/pp-section4-tables";
import { ppIdentificationTitle, ppNatureKindOf, ppWording } from "@/lib/pp-nature-wording";
import { GuidedReviewGateContext, type GuidedReviewHandle, type GuidedReviewRegistry } from "./tables/GuidedReviewGate";

export interface SectionTableNavState {
  current: number;
  total: number;
  hasMultiple: boolean;
  isDeckFocus: boolean;
  currentTitle?: string;
  nextTitle?: string;
  prevTitle?: string;
}

interface SectionRendererProps {
  section: OnefopSection;
  data: FormData;
  onChange: (fieldId: string, value: unknown) => void;
  entityType?: string;
  issues?: ValidationIssue[];
  /** Respondent Identification (Section 0) only: field ids the user has
   * blurred at least once. Gates whether a required-field error is shown
   * for that field — see the section0 branch below. Every other section
   * ignores this and keeps showing `issues` unconditionally, unchanged. */
  touchedFields?: Set<string>;
  /** Called on blur for a field, so its error can start showing once left. */
  onFieldTouch?: (fieldId: string) => void;
  /** The text field being typed in whose error waits until it is left
   * (ModernJobsWizard): never shown while it has focus. */
  quietFieldId?: string | null;
  /** True when user tried to advance/continue, revealing all required field errors. */
  attemptedContinue?: boolean;
  /** Optional callback to open the facts interview */
  onOpenScope?: () => void;
  /** Active table id for two-way synchronization with sidebar */
  activeTableId?: string;
  onSelectTable?: (fieldId: string) => void;
  /** Called when the last table in the section is completed/advanced */
  onSectionComplete?: () => void;
  /** Reports table progression state to parent wizard */
  onTableNavStateChange?: (state: SectionTableNavState | null) => void;
  /** Ref to delegate wizard next/prev to table navigation */
  sectionNavRef?: React.MutableRefObject<{ onNext: () => boolean; onPrev: () => boolean } | null>;
  /** Tableau / Guidé choice shared by every section and table (owned by the wizard). */
  entryMode?: "grid" | "guided";
  onEntryModeChange?: (mode: "grid" | "guided") => void;
}

/**
 * Section 0's intro line, by entity: it says who the respondent is
 * answering for, and « pour le compte de l'établissement » is not what a
 * project, an NGO or a council is. Same rule as S0Q02's own label.
 */
const RESPONDENT_INTRO_KEYS: Record<string, string> = {
  projectProgram: "section0IntroProject",
  administration: "section0IntroAdministration",
  ong: "section0IntroNgo",
  cooperative: "section0IntroCooperative",
  ctd: "section0IntroCtd",
};

function isTableShaped(field: OnefopField): boolean {
  return field.type === "table" || field.type === "repeating_table" || !!field.table;
}

/** Where a jump puts a table: clear of the pinned wizard header. Nothing
 *  else is pinned over the column since the table list went (owner,
 *  2026-10-20), so --mj-pills-h is nobody's any more and falls back to 0. */
const CHUNK_SCROLL_MARGIN = "calc(var(--mj-header-h, 0px) + var(--cam-space-4, 16px))";

/** Longest a table's name may be in the table list before it is cut. */
const TABLE_CHUNK_NAME_MAX = 46;

/**
 * What a table is called in the table list and in the Previous / Next
 * labels, when it is a screen of its own. The Project/Programme Section 4
 * tables have names of their own, the ones the preliminary quiz already
 * uses; any other table is named by its own question, shortened at a word
 * boundary. Never the paper code (S3Q01 …): that is an internal id, and §8
 * keeps it off a respondent's screen.
 */
function tableChunkName(field: OnefopField, locale: "fr" | "en"): string | undefined {
  const named = ppSection4TableName(field.id, field.paperCode, locale);
  if (named) return named;

  const question = localized(field.label, locale).trim();
  if (!question) return undefined;
  if (question.length <= TABLE_CHUNK_NAME_MAX) return question.replace(/\s*\?$/, "");
  const cut = question.slice(0, TABLE_CHUNK_NAME_MAX);
  const lastSpace = cut.lastIndexOf(" ");
  return `${(lastSpace > 20 ? cut.slice(0, lastSpace) : cut).trim()}…`;
}

function isShortField(field: OnefopField): boolean {
  return (
    field.type === "text" ||
    field.type === "number" ||
    field.type === "email" ||
    field.type === "tel" ||
    field.type === "date"
  );
}

function getFieldSpan(field: OnefopField): 1 | 2 | 3 | "full" {
  if (field.type === "table" || field.type === "repeating_table") {
    return "full";
  }
  if (field.id.endsWith("_REGION")) {
    return "full";
  }
  if (field.type === "textarea") {
    return "full";
  }
  if (field.type === "checkbox" || field.type === "radio") {
    return field.options && field.options.length <= 3 ? 2 : "full";
  }
  if (isShortField(field)) {
    // A one-third column only fits a short question on one line; give longer
    // questions more room instead of wrapping them over two or three lines.
    const longest = Math.max(field.label?.fr?.length ?? 0, field.label?.en?.length ?? 0);
    if (longest <= 26) return 1;
    return longest <= 60 ? 2 : "full";
  }
  return 2;
}

/**
 * Modernized SectionRenderer for the Modern Jobs Wizard (all non-VT entities).
 * Renders subsections inside structured FormSectionCard containers and arranges
 * questions in responsive CSS FormGrids (1-col mobile, 2-col tablet, 3-col desktop),
 * binds cascading administrative geography, and shows statistical tables as the preliminary quiz decides (ConditionalTable).
 */
export function SectionRenderer({
  section,
  data,
  onChange,
  entityType,
  issues = [],
  touchedFields,
  onFieldTouch,
  quietFieldId = null,
  attemptedContinue = false,
  onOpenScope,
  activeTableId,
  onSelectTable,
  onSectionComplete,
  onTableNavStateChange,
  sectionNavRef,
  entryMode: entryModeProp,
  onEntryModeChange,
}: SectionRendererProps) {
  const locale: "fr" | "en" = useLocale().startsWith("en") ? "en" : "fr";
  const t = useTranslations("modernJobs.section");
  const tpw = useTranslations("phoneWizard");
  const { headingByFieldId } = computeSubsectionLayout(section, locale);
  const issueByFieldId = new Map(issues.map((issue) => [issue.fieldId, issue.message]));

  const shouldShowError = (fieldId: string) => {
    return (
      fieldId !== quietFieldId &&
      (touchedFields?.has(fieldId) || attemptedContinue) &&
      issueByFieldId.has(fieldId)
    );
  };

  // Tableau/Guidé: the wizard owns one choice for the whole declaration, so
  // it carries across sections and tables until the user changes it. The
  // local state is only a fallback when rendered outside the wizard.
  const [localEntryMode, setLocalEntryMode] = useState<"grid" | "guided">(() =>
    typeof window !== "undefined" && window.matchMedia?.("(max-width: 767px)").matches ? "guided" : "grid",
  );
  const sectionEntryMode = entryModeProp ?? localEntryMode;
  const setSectionEntryMode = onEntryModeChange ?? setLocalEntryMode;

  // Tableau shows the whole section at once: every table the preliminary
  // questionnaire kept for it stands in one continuous column, which the
  // respondent fills by scrolling rather than by walking six screens.
  // Guidé keeps one table at a time — asking one question per screen is
  // what it is for, and a column of guided flows would not be one.
  const deckMode: "focus" | "all" = sectionEntryMode === "guided" ? "focus" : "all";

  // The table list used to pin under the header and publish its height as
  // --mj-pills-h, so a table's block tabs could pin below it. Nothing pins
  // there now, so nobody sets the variable and AdaptiveStatisticalTable's
  // `var(--mj-pills-h, 0px)` falls back to 0: its tabs sit straight under
  // the header.
  const [focusedIndex, setFocusedIndex] = useState(0);
  const [showShortcutsHelp, setShowShortcutsHelp] = useState(false);

  // Guidé on a phone (2026-11-29, owner): one table on screen, not every
  // table of the part. A part can hold several (enterprise and NGO Section 2
  // « Recrutements » holds four), and stacked they were four walkers each
  // on « Question 1 sur 4 », 2,500px of page, with Continuer moving the
  // first unfinished one wherever the respondent was. Here the part shows
  // the table in hand; the others are one line each, which opens it, and
  // Continuer / Précédent move from table to table once one is done.
  const viewportWidth = useViewportSize();
  const phoneGuided = sectionEntryMode === "guided" && viewportWidth !== null && viewportWidth < 600;
  const [phoneTableIdx, setPhoneTableIdx] = useState(0);
  // Previous from the next part lands on this part's last table, not its first.
  const landOnLastTableRef = useRef(false);
  // Bring the table just opened to the top of the screen, after it renders.
  const phoneTableSwitchedRef = useRef(false);
  const gateMapRef = useRef<Map<string, GuidedReviewHandle>>(new Map());
  const reviewRegistry = useMemo<GuidedReviewRegistry>(() => ({
    register: (id: string, handle: GuidedReviewHandle) => {
      gateMapRef.current.set(id, handle);
    },
    unregister: (id: string) => {
      gateMapRef.current.delete(id);
    },
    getHandles: () => Array.from(gateMapRef.current.values()),
  }), []);

  // Partition fields into subsection chunks
  const visibleFields = section.fields.filter((field) => isFieldVisible(field, data));

  interface SubsectionChunk {
    headingId: string;
    title: string | null;
    /** The table list's own label, when the chunk is one table rather than a
     *  subsection of the paper form. Shown verbatim, so a chunk that already
     *  carries a form number ("4.1 …") is not renumbered by its position. */
    pillLabel?: string;
    /** The label is the official form's own numbered name for this table
     *  ("4.1 Permanents recensés"), not a cut-down copy of its question. */
    pillNumbered?: boolean;
    fields: OnefopField[];
  }

  // A section the paper form divides into subsections (Section 2 of the
  // employer forms: 2.1, 2.2, 2.3) is cut along those. A section that
  // declares none but carries several tables — Project/Programme Section 4
  // and its six tables, Sections 3 and 4 of the other employer forms — is
  // cut at each table. The cut is not a screen: in Tableau the chunks stand
  // under each other in one column, and it is what the table list names and
  // jumps to. Guidé walks them one at a time.
  const chunkStarterIds = sectionChunkStarterIds(section);
  const splitAtEachTable = section.subsections.length === 0 && section.fields.filter(isTableShaped).length > 1;

  const chunks: SubsectionChunk[] = [];
  let currentChunk: SubsectionChunk = {
    headingId: "init",
    title: null,
    fields: [],
  };

  for (const field of visibleFields) {
    const startsTableChunk = splitAtEachTable && isTableShaped(field);
    if (chunkStarterIds.has(field.id)) {
      if (currentChunk.fields.length > 0) {
        chunks.push(currentChunk);
      }
      const numberedName = startsTableChunk
        ? ppSection4TableName(field.id, field.paperCode, locale)
        : undefined;
      const tableName = startsTableChunk ? tableChunkName(field, locale) : undefined;
      currentChunk = {
        headingId: field.id,
        title: headingByFieldId.get(field.id) ?? tableName ?? null,
        pillLabel: tableName,
        pillNumbered: numberedName !== undefined,
        fields: [field],
      };
    } else {
      currentChunk.fields.push(field);
    }
  }
  if (currentChunk.fields.length > 0) {
    chunks.push(currentChunk);
  }

  const isHandledByGeography = (field: OnefopField) => {
    if (field.id.endsWith("_DEPT") || field.id.endsWith("_SUBDIV") || field.id.endsWith("_LOCALITY")) {
      const prefix = field.id.replace(/_(DEPT|SUBDIV|LOCALITY)$/, "");
      return section.fields.some((f) => f.id === `${prefix}_REGION`);
    }
    return false;
  };

  const isStandaloneStatusField = (field: OnefopField) => {
    return field.id.endsWith("_RESPONSE_STATUS");
  };

  // S3Q02_REASON_n_TEXT / S4Q02_DOMAIN_n_TEXT / S4Q03_DOMAIN_n_TEXT are typed
  // in their table's first column (TableRenderer's GenericGrid), bound to
  // these same field ids — so their standalone inputs are not rendered again.
  // They still count for completion/validation (isFieldSatisfied).
  const isShownInsideTable = (field: OnefopField) =>
    isRowTextEmbeddedInTable(field.id, section.fields);

  const isTableFieldHiddenByScope = (field: OnefopField) => {
    if (field.type === "table" || field.type === "repeating_table" || !!field.table) {
      const statusFieldId = resolveTableStatusFieldId(field, data);
      return data[statusFieldId] === "NONE";
    }
    return false;
  };

  // Single source of truth for "is this field answered" — used by the
  // section's completed-tables count, its per-card status chip, and its
  // step pills alike, so the three can't disagree with each other. A table
  // field is checked against its own entry cells (via the shared
  // getStatisticalTableCompletion), not the field's own `data[f.id]`, which
  // is never set for table-shaped fields — their data lives under many
  // separately-keyed cell fields instead.
  const isFieldSatisfied = (f: OnefopField): boolean => {
    const isTable = f.type === "table" || f.type === "repeating_table" || !!f.table;
    const statusFieldId = isTable ? resolveTableStatusFieldId(f, data) : "";
    const isReportedTable = isTable && data[statusFieldId] === "REPORTED";
    if (!f.required && !isReportedTable) return true;
    if (isCompanionHiddenByGateway(f, data, section.fields)) return true;
    if (isTableFieldHiddenByScope(f)) return true;
    if (isTable) {
      const modernDef = getModernJobsTableDefinition(f, data) ?? getGuidedOnlyTableDefinition(f, data);
      if (modernDef) {
        if (quizGovernsEntry(data)) {
          return missingQuizFieldKeys(modernDef, data).length === 0;
        }
        return getStatisticalTableCompletion(modernDef, data) === "complete";
      }
    }
    const val = data[f.id];
    return val !== undefined && val !== null && val !== "";
  };

  const gatewayErrorForTable = (field: OnefopField): string | undefined => {
    if (field.type !== "table" && field.type !== "repeating_table") {
      return issueByFieldId.get(field.id);
    }
    const paper = canonicalGatewayId(field.paperCode || field.id);
    return (
      issueByFieldId.get(`${paper}_RESPONSE_STATUS`) ??
      issueByFieldId.get(`${field.id}_RESPONSE_STATUS`) ??
      issueByFieldId.get(field.id)
    );
  };

  // Filter valid renderable chunks (exclude chunks where all fields are hidden by scope)
  const validChunks = chunks.filter((chunk) => {
    const renderable = chunk.fields.filter(
      (f) =>
        !isStandaloneStatusField(f) &&
        !isShownInsideTable(f) &&
        !isHandledByGeography(f) &&
        !isCompanionHiddenByGateway(f, data, section.fields) &&
        !isTableFieldHiddenByScope(f)
    );
    return renderable.length > 0;
  });

  const sectionHasTables = section.fields.some(
    (f) => f.type === "table" || f.type === "repeating_table" || !!f.table
  );

  const isMultiTableSection = sectionHasTables && validChunks.length > 1;
  const sectionHasAdaptiveTables = validChunks.some((chunk) =>
    chunk.fields.some(
      (f) =>
        (f.type === "table" || !!f.table) &&
        (getModernJobsTableDefinition(f, data) !== null || GUIDED_ONLY_TEMPLATES.has(f.table?.template ?? "")),
    ),
  );

  const completedChunksCount = validChunks.filter((chunk) =>
    chunk.fields.every(isFieldSatisfied)
  ).length;

  // What the section's summary counts in Tableau: the tables themselves,
  // not the parts the list is cut into. The two are the same for a section
  // the paper form gives no subsections (Project/Programme Section 4 and
  // its six), but one part of enterprise Section 2 holds five tables, and
  // with the whole column on screen "3 tableaux" over eight of them is
  // plainly wrong. Guidé walks the parts, so it still counts those.
  const sectionTableFields = validChunks.flatMap((chunk) =>
    chunk.fields.filter(
      (f) =>
        isTableShaped(f) &&
        !isShownInsideTable(f) &&
        !isCompanionHiddenByGateway(f, data, section.fields) &&
        !isTableFieldHiddenByScope(f),
    ),
  );
  const completedTablesCount = sectionTableFields.filter(isFieldSatisfied).length;

  const formatCleanTitle = (raw?: string): string => {
    if (!raw) return "";
    let t = raw
      .replace(/^[0-9]+(\.[0-9]+)*\s*[-–.]?\s*/i, "")
      .replace(/^[A-Z][0-9]+[A-Z0-9]*\s*[-–.]?\s*/i, "")
      .trim();
    if (t === t.toUpperCase() && t.length > 3) {
      t = t.charAt(0).toUpperCase() + t.slice(1).toLowerCase();
    }
    return t;
  };

  // Sync focused index with activeTableId from sidebar / external
  useEffect(() => {
    if (!activeTableId) return;
    const idx = validChunks.findIndex((chunk) =>
      chunk.fields.some(
        (f) =>
          f.id.toLowerCase() === activeTableId.toLowerCase() ||
          (f.paperCode && f.paperCode.toLowerCase() === activeTableId.toLowerCase())
      )
    );
    if (idx !== -1) {
      setFocusedIndex(idx);
    }
  }, [activeTableId, validChunks]);

  // Reset to first chunk when section changes
  useEffect(() => {
    setFocusedIndex(0);
  }, [section.id]);

  const clampedIndex = Math.min(Math.max(0, focusedIndex), Math.max(0, validChunks.length - 1));
  const activeDeckChunk = validChunks[clampedIndex];
  const activeTableField = activeDeckChunk?.fields.find((f) => f.type === "table" || !!f.table);

  // The tables a part puts on screen, in order: the same filters the part's
  // own rendering applies below.
  const renderedTablesOf = (chunk?: (typeof validChunks)[number]): OnefopField[] =>
    (chunk?.fields ?? []).filter(
      (f) =>
        (f.type === "table" || f.type === "repeating_table") &&
        !isStandaloneStatusField(f) &&
        !isShownInsideTable(f) &&
        !isTableFieldHiddenByScope(f) &&
        !isCompanionHiddenByGateway(f, data, section.fields) &&
        !isHandledByGeography(f),
    );
  const phoneTables = phoneGuided ? renderedTablesOf(activeDeckChunk) : [];
  const phoneTableCurrent = Math.min(phoneTableIdx, Math.max(0, phoneTables.length - 1));
  const phoneOneTable = phoneGuided && phoneTables.length > 1;

  // A new part opens on its first table, or on its last when Précédent
  // came back from the part after it.
  useEffect(() => {
    setPhoneTableIdx(landOnLastTableRef.current ? Number.MAX_SAFE_INTEGER : 0);
    landOnLastTableRef.current = false;
  }, [clampedIndex, section.id]);

  useEffect(() => {
    if (!phoneTableSwitchedRef.current) return;
    phoneTableSwitchedRef.current = false;
    // The table's short name when it shows one, else « Tableau n sur N ».
    const target =
      document.querySelector("[data-named-heading]") ?? document.getElementById("mj-phone-guided-table");
    target?.scrollIntoView({ block: "start" });
  }, [phoneTableCurrent]);

  // A part's name as its topic chip reads it.
  const topicLabel = (chunk: (typeof validChunks)[number], i: number): string =>
    chunk.pillLabel ??
    (chunk.title ? formatCleanTitle(chunk.title) : t("phoneTableOf", { current: i + 1, total: validChunks.length }));
  // What the table summary's Valider opens (phone-wizard-phase1.md F): the
  // part's next table, else the next topic; nothing at the section's end.
  const phoneNextName = !phoneGuided
    ? null
    : phoneOneTable && phoneTableCurrent < phoneTables.length - 1
      ? t("phoneTableOf", { current: phoneTableCurrent + 2, total: phoneTables.length })
      : deckMode === "focus" && validChunks[clampedIndex + 1]
        ? tpw("nextTopic", { name: topicLabel(validChunks[clampedIndex + 1], clampedIndex + 1) })
        : null;

  const openPhoneTable = (index: number) => {
    phoneTableSwitchedRef.current = true;
    setPhoneTableIdx(index);
  };

  const handleSelectDeckIndex = (idx: number, carryCursor = false) => {
    setFocusedIndex(idx);
    const targetChunk = validChunks[idx];
    const targetField = targetChunk?.fields.find((f) => f.type === "table" || !!f.table);
    if (targetField && onSelectTable) {
      onSelectTable(targetField.id);
    }
    if (deckMode === "all" && targetChunk) {
      const el = document.getElementById(targetChunk.headingId !== "init" ? `subsection-${targetChunk.headingId}` : "");
      if (el) {
        el.scrollIntoView({ behavior: "smooth", block: "start" });
        // Tab out of a table's last cell has to land in the next table:
        // the keystroke is handled here, so without this the cursor would
        // stay behind while the column scrolled away from it.
        if (carryCursor) {
          const first = el.querySelector<HTMLElement>(
            "input:not([disabled]):not([type=hidden]), select:not([disabled]), textarea:not([disabled])",
          );
          first?.focus({ preventScroll: true });
        }
      }
    }
  };


  /** `from` is the table the request came out of — in one continuous column
   *  that is not necessarily the one the table list last pointed at. */
  const handleAdvance = (from: number = clampedIndex) => {
    if (from < validChunks.length - 1) {
      handleSelectDeckIndex(from + 1, deckMode === "all");
      if (deckMode === "focus") resetScroll(80);
    } else if (onSectionComplete) {
      onSectionComplete();
    }
  };

  const handlePrevious = (from: number = clampedIndex) => {
    if (from > 0) {
      handleSelectDeckIndex(from - 1, deckMode === "all");
      if (deckMode === "focus") resetScroll(80);
    }
  };

  // Register nav delegation to parent wizard
  useEffect(() => {
    if (!sectionNavRef) return;
    sectionNavRef.current = {
      onNext: () => {
        if (sectionEntryMode === "guided") {
          const handles = reviewRegistry.getHandles();
          // One question per screen: the active guided table steps first
          // (next question → summary). Once its summary is shown, fall
          // through so the deck moves on to the next table.
          for (const h of handles) {
            if (h.advance && h.advance()) return true;
          }
          // A phone shows one table: once it is done, the next one opens.
          if (phoneOneTable && phoneTableCurrent < phoneTables.length - 1) {
            openPhoneTable(phoneTableCurrent + 1);
            return true;
          }
          const unreviewed = handles.filter((h: GuidedReviewHandle) => !h.advance && !h.isReviewing);
          if (unreviewed.length > 0) {
            unreviewed.forEach((h: GuidedReviewHandle) => h.openReview());
            const firstId = unreviewed[0].tableId;
            const targetEl =
              document.getElementById(`guided-review-${firstId}`) ||
              document.getElementById(`guided-table-${firstId}`);
            if (targetEl) {
              targetEl.scrollIntoView({ behavior: "smooth", block: "start" });
            }
            return true;
          }
        }

        if (deckMode === "focus" && clampedIndex < validChunks.length - 1) {
          handleSelectDeckIndex(clampedIndex + 1);
          resetScroll(80);
          return true;
        }
        return false;
      },
      onPrev: () => {
        if (sectionEntryMode === "guided") {
          const handles = reviewRegistry.getHandles();
          for (const h of handles) {
            if (h.retreat && h.retreat()) return true;
          }
          if (phoneOneTable && phoneTableCurrent > 0) {
            openPhoneTable(phoneTableCurrent - 1);
            return true;
          }
          const reviewing = handles.filter((h: GuidedReviewHandle) => !h.retreat && h.isReviewing);
          if (reviewing.length > 0) {
            reviewing.forEach((h: GuidedReviewHandle) => h.exitReview());
            resetScroll(80);
            return true;
          }
        }

        if (deckMode === "focus" && clampedIndex > 0) {
          if (phoneGuided) landOnLastTableRef.current = true;
          handleSelectDeckIndex(clampedIndex - 1);
          resetScroll(80);
          return true;
        }
        return false;
      },
    };
    return () => {
      if (sectionNavRef) {
        sectionNavRef.current = null;
      }
    };
  });

  // Report table nav state to parent wizard
  useEffect(() => {
    if (!onTableNavStateChange) return;
    if (sectionHasTables && validChunks.length > 1) {
      const currentChunk = validChunks[clampedIndex];
      const prevChunk = clampedIndex > 0 ? validChunks[clampedIndex - 1] : undefined;
      const nextChunk = clampedIndex < validChunks.length - 1 ? validChunks[clampedIndex + 1] : undefined;

      const getChunkTitle = (c?: typeof currentChunk) => c?.pillLabel ?? c?.title ?? undefined;

      onTableNavStateChange({
        current: clampedIndex + 1,
        total: validChunks.length,
        hasMultiple: true,
        isDeckFocus: deckMode === "focus" && sectionEntryMode !== "guided",
        currentTitle: getChunkTitle(currentChunk),
        prevTitle: getChunkTitle(prevChunk),
        nextTitle: getChunkTitle(nextChunk),
      });
    } else {
      onTableNavStateChange(null);
    }
  }, [sectionHasTables, validChunks.length, clampedIndex, deckMode, sectionEntryMode, onTableNavStateChange]);

  // Cross-table coherence guidance badge
  const renderCoherenceBadge = (tid?: string) => {
    if (!tid) return null;
    const lower = tid.toLowerCase();

    // S22Q03 (Diplômes) or S22Q04 (Handicap) or S22Q05 (Vulnérables)
    if (lower.includes("s22q03") || lower.includes("s22q04") || lower.includes("s22q05")) {
      const permM = Number(data["s22q01_total_male_total"] ?? 0);
      const permF = Number(data["s22q01_total_female_total"] ?? 0);
      const permTotal = Number(data["s22q01_total_total_total"] ?? data["s22q01_total_total"] ?? (permM + permF));

      const tempM = Number(data["s22q02_total_male_total"] ?? 0);
      const tempF = Number(data["s22q02_total_female_total"] ?? 0);
      const tempTotal = Number(data["s22q02_total_total_total"] ?? data["s22q02_total_total"] ?? (tempM + tempF));

      const grandTotalRecruits = permTotal + tempTotal;

      if (grandTotalRecruits > 0) {
        return (
          <div
            style={{
              display: "flex",
              alignItems: "center",
              gap: 8,
              padding: "8px 12px",
              borderRadius: "var(--cam-radius-sm)",
              background: "var(--vt-accent-soft)",
              border: "1px solid var(--cam-green)",
              color: "var(--cam-green)",
              fontSize: "var(--cam-font-size-xs)",
              fontWeight: "var(--cam-font-weight-semibold)",
            }}
          >
            <span>
              {t("recallRecruits", { total: grandTotalRecruits, permanent: permTotal, temporary: tempTotal })}
            </span>
          </div>
        );
      }
    }

    // S3Q02 or S3Q03 (Motifs de départ / Licenciements)
    if (lower.includes("s3q02") || lower.includes("s3q03")) {
      const depTotal = Number(data["s3q01_total_total"] ?? data["s3q01_total_ensemble_total"] ?? 0);
      if (depTotal > 0) {
        return (
          <div
            style={{
              display: "flex",
              alignItems: "center",
              gap: 8,
              padding: "8px 12px",
              borderRadius: "var(--cam-radius-sm)",
              background: "var(--cam-success-bg)",
              border: "1px solid var(--cam-green)",
              color: "var(--cam-green)",
              fontSize: "var(--cam-font-size-xs)",
              fontWeight: "var(--cam-font-weight-semibold)",
            }}
          >
            <span>
              {t("recallDepartures", { count: depTotal })}
            </span>
          </div>
        );
      }
    }

    return null;
  };

  const renderChunkCard = (chunk: SubsectionChunk, index: number, isFocusView: boolean = false) => {
    const chunkHasTable = chunk.fields.some((f) => f.type === "table" || f.type === "repeating_table" || !!f.table);
    const hasChunkErrors = chunk.fields.some((f) => issueByFieldId.has(f.id));
    const allChunkAnswered = chunk.fields.every(isFieldSatisfied);

    const status: FormStatus = hasChunkErrors
      ? "has-errors"
      : allChunkAnswered
        ? "complete"
        : "in-progress";

    const statusLabel =
      status === "has-errors"
        ? t("statusToCorrect")
        : status === "complete"
          ? t("statusCompleted")
          : t("statusInProgress");

    const tableField = chunk.fields.find((f) => f.type === "table" || !!f.table);
    const isGuided = sectionEntryMode === "guided";

    const cardTitle =
      // A table the official form numbers and names ("4.1 Permanents
      // recensés") is headed by that name, beside the table, the way
      // the form prints it (owner, 2026-10-20). It is not the question
      // the table asks, so the two do not say the same thing twice, and
      // it is what the table list names: without it, picking "4.2" in
      // the list landed the respondent on a question with no sign of
      // which table they had reached.
      //
      // A chunk whose label is only its own question cut to length
      // keeps no heading: there the card title WOULD say the same thing
      // twice, once with its form number stripped. A real subsection
      // heading still shows — it names something the table does not,
      // and in one continuous column it is what says where one group of
      // tables ends and the next begins (§8, duplicated headings).
      chunk.pillNumbered && chunkHasTable
        ? chunk.pillLabel
        : isGuided
          ? chunk.pillLabel || !chunk.title
            ? undefined
            : formatCleanTitle(chunk.title)
          : chunkHasTable
            ? deckMode === "all" && chunk.title && !chunk.pillLabel
              ? formatCleanTitle(chunk.title)
              : undefined
            : (chunk.title ?? undefined);
    // Guidé on a phone: the part's heading names the table in place of its
    // long question, with « Tableau n sur N » when the part holds several
    // (owner, 2026-11-29). The table shows it (NamedTableHeading) and the
    // heading over the card and the step line are hidden (globals.css).
    // Since step 2 of the phone wizard (phone-wizard-phase1.md, owner
    // 2026-11-29) the table opens on its QuestionBlock instead: the topic
    // chips name the part, the block says « Tableau n sur N ».
    const phoneTableHeading =
      phoneGuided && index === clampedIndex
        ? {
            name: cardTitle ?? "",
            tableOf: phoneOneTable
              ? t("phoneTableOf", { current: phoneTableCurrent + 1, total: phoneTables.length })
              : null,
            next: phoneNextName,
          }
        : null;

    return (
      <FormSectionCard
        key={chunk.headingId || index}
        id={chunk.headingId !== "init" ? `subsection-${chunk.headingId}` : undefined}
        title={cardTitle}
        className="cam-chunk-card"
        status={isGuided ? undefined : (chunkHasTable ? undefined : (chunk.title ? status : undefined))}
        statusLabel={statusLabel}
        style={
          isGuided
            ? {
                background: "transparent",
                border: "none",
                boxShadow: "none",
                borderRadius: 0,
                padding: "0 0 var(--cam-space-5) 0",
                marginBottom: "var(--cam-space-5)",
                borderBottom: index < validChunks.length - 1 ? "1px solid var(--cam-border)" : "none",
                maxWidth: "840px",
                scrollMarginTop: CHUNK_SCROLL_MARGIN,
              }
            : chunkHasTable
              ? deckMode === "all"
                ? // In one column, six bordered cards would be six boxes
                  // down the page: the tables are separated by a rule and
                  // the space around it instead (§8, unnecessary cards).
                  {
                    background: "transparent",
                    border: "none",
                    boxShadow: "none",
                    borderRadius: 0,
                    padding: "0 0 var(--cam-space-4) 0",
                    marginBottom: "var(--cam-space-5)",
                    borderBottom: index < validChunks.length - 1 ? "1px solid var(--cam-border)" : "none",
                    maxWidth: `${TABLE_MAX_WIDTH_PX}px`,
                    scrollMarginTop: CHUNK_SCROLL_MARGIN,
                  }
                : { maxWidth: `calc(${TABLE_MAX_WIDTH_PX}px + 2 * var(--cam-space-5) + 2px)` }
              : deckMode === "all"
                ? { scrollMarginTop: CHUNK_SCROLL_MARGIN }
                : undefined
        }
      >
        {chunkHasTable && tableField && renderCoherenceBadge(tableField.id)}
        <FormGrid cols={3}>
          {chunk.fields.map((field) => {
            if (isStandaloneStatusField(field)) return null;
            if (isShownInsideTable(field)) return null;
            if (isTableFieldHiddenByScope(field)) return null;
            if (isCompanionHiddenByGateway(field, data, section.fields)) return null;
            if (isHandledByGeography(field)) return null;

            if (field.id.endsWith("_REGION")) {
              const prefix = field.id.replace(/_REGION$/, "");
              const deptFieldId = `${prefix}_DEPT`;
              const subdivFieldId = `${prefix}_SUBDIV`;
              const localityFieldId = `${prefix}_LOCALITY`;
              const hasLocality = section.fields.some((f) => f.id === localityFieldId);

              const geoErrors: Record<string, string> = {};
              if (shouldShowError(field.id) && issueByFieldId.has(field.id)) geoErrors[field.id] = issueByFieldId.get(field.id)!;
              if (shouldShowError(deptFieldId) && issueByFieldId.has(deptFieldId)) geoErrors[deptFieldId] = issueByFieldId.get(deptFieldId)!;
              if (shouldShowError(subdivFieldId) && issueByFieldId.has(subdivFieldId)) geoErrors[subdivFieldId] = issueByFieldId.get(subdivFieldId)!;
              if (hasLocality && shouldShowError(localityFieldId) && issueByFieldId.has(localityFieldId)) {
                geoErrors[localityFieldId] = issueByFieldId.get(localityFieldId)!;
              }

              return (
                <FormCol key={field.id} span="full">
                  <CameroonGeographySelector
                    regionFieldId={field.id}
                    departmentFieldId={deptFieldId}
                    subdivisionFieldId={subdivFieldId}
                    localityFieldId={hasLocality ? localityFieldId : undefined}
                    data={data}
                    onChange={onChange}
                    locale={locale}
                    required={field.required}
                    errors={geoErrors}
                  />
                </FormCol>
              );
            }

            const span = getFieldSpan(field);
            // Guidé on a phone: the table in hand only. The part's other
            // tables are not shown; Continuer / Précédent reach them.
            const phoneTableIndex =
              phoneOneTable && index === clampedIndex ? phoneTables.indexOf(field) : -1;
            if (phoneTableIndex !== -1 && phoneTableIndex !== phoneTableCurrent) return null;
            return (
              <FormCol key={field.id} span={span}>
                {phoneTableIndex !== -1 && (
                  <p id="mj-phone-guided-table" className="cam-phone-table-step">
                    {t("phoneTableOf", { current: phoneTableIndex + 1, total: phoneTables.length })}
                  </p>
                )}
                <PhoneTableHeadingContext.Provider
                  value={phoneTableHeading && (field.type === "table" || !!field.table) ? phoneTableHeading : null}
                >
                  <FieldRenderer
                    field={field}
                    value={data[field.id]}
                    data={data}
                    onChange={onChange}
                    sectionId={section.id}
                    entityType={entityType}
                    errorMessage={
                      field.type === "table" || field.type === "repeating_table"
                        ? (attemptedContinue ? gatewayErrorForTable(field) : undefined)
                        : shouldShowError(field.id)
                          ? issueByFieldId.get(field.id)
                          : undefined
                    }
                    onFieldTouch={onFieldTouch}
                    onAdvanceTable={() => handleAdvance(index)}
                    onPreviousTable={() => handlePrevious(index)}
                    autoFocusFirstCell={isFocusView}
                    entryMode={sectionEntryMode}
                    onEntryModeChange={setSectionEntryMode}
                    showTableModeToggle={false}
                    onOpenScope={onOpenScope}
                    attemptedContinue={attemptedContinue}
                  />
                </PhoneTableHeadingContext.Provider>
              </FormCol>
            );
          })}
        </FormGrid>
      </FormSectionCard>
    );
  };

  // One Tableau/Guidé switch for the section (it portals to the app bar)
  // and the keyboard cheat sheet. They stay beside the title, and stay on
  // screen when a wide screen hides the title: the rail already names the
  // section (owner, 2026-10-22).
  const toolbar = sectionHasAdaptiveTables ? (
    <div
      style={{
        display: "flex",
        alignItems: "center",
        justifyContent: "flex-end",
        gap: "var(--cam-space-2, 8px)",
      }}
    >
      <EntryModeSwitchSlot mode={sectionEntryMode} onChange={setSectionEntryMode} />
      <button
        type="button"
        onClick={() => setShowShortcutsHelp((v) => !v)}
        aria-expanded={showShortcutsHelp}
        title={t("shortcutsTitle")}
        aria-label={t("shortcutsAria")}
        // Keyboard shortcuts: not offered on a phone (globals.css).
        className="cam-hoverable mj-shortcuts-button"
        style={{
          background: showShortcutsHelp ? "var(--cam-surface-subtle)" : "var(--cam-surface)",
          border: "1px solid var(--cam-border)",
          borderRadius: "var(--cam-radius-control, 6px)",
          width: 32,
          height: 32,
          display: "inline-flex",
          alignItems: "center",
          justifyContent: "center",
          color: "var(--cam-text-muted)",
          cursor: "pointer",
        }}
      >
        <svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
          <rect x="2" y="4" width="20" height="16" rx="2" ry="2" />
          <line x1="6" y1="8" x2="6" y2="8" />
          <line x1="10" y1="8" x2="10" y2="8" />
          <line x1="14" y1="8" x2="14" y2="8" />
          <line x1="18" y1="8" x2="18" y2="8" />
          <line x1="6" y1="12" x2="6" y2="12" />
          <line x1="18" y1="12" x2="18" y2="12" />
          <line x1="7" y1="16" x2="17" y2="16" />
        </svg>
      </button>
    </div>
  ) : null;

  return (
    <GuidedReviewGateContext.Provider value={reviewRegistry}>
    <section
      id={section.id}
      aria-labelledby={`${section.id}-heading`}
      style={{
        marginBottom: "var(--cam-space-6, 24px)",
        scrollMarginTop: "80px",
      }}
    >
      {/* ── Section masthead ──
          The rail names the section. On a wide screen this title is kept
          for the screen reader and for useStepFocus, and is not shown
          (.cam-rail-named). Under 1024px the rail is a drawer, so the
          title stays. The mode switch and the required-questions note
          stay either way: they are not the section's name. */}
      <div
        className="mj-section-masthead"
        style={{
          display: "flex",
          alignItems: "center",
          justifyContent: "space-between",
          flexWrap: "wrap",
          gap: "var(--cam-space-4, 16px)",
          borderBottom: "1px solid var(--cam-border)",
          paddingBottom: "var(--cam-space-3, 12px)",
          marginBottom: "var(--cam-space-4, 16px)",
          width: "100%",
          boxSizing: "border-box",
        }}
      >
          {/* Title, with the table count in brackets. Each used to take a
              line of its own between the title and the first table
              (owner, 2026-10-22). */}
          <div className="mj-section-heading cam-rail-named" style={{ flex: 1, minWidth: 260 }}>
            <div style={{ display: "flex", alignItems: "baseline", flexWrap: "wrap", columnGap: "var(--cam-space-2, 8px)" }}>
            <h1
              id={`${section.id}-heading`}
              // Focus target of the wizard on every section change (see
              // useStepFocus); not a Tab stop and not given a focus ring.
              tabIndex={-1}
              style={{
                outline: "none",
                fontSize: "var(--cam-font-size-xl, 1.5rem)",
                fontWeight: "var(--cam-font-weight-bold)",
                color: "var(--cam-text)",
                margin: 0,
                lineHeight: 1.25,
              }}
            >
              {section.id === "section0"
                ? t("section0Heading")
                : section.id === "section1_projectProgram"
                  // « Identification de la structure » named one of the
                  // three bodies; this names the one PP_S1Q01 says it is.
                  ? `Section 1. ${ppIdentificationTitle(ppNatureKindOf(data), locale)}`
                  : formatSectionTitle(
                    localized(section.title, locale),
                    sectionNumberFromId(section.id, 0),
                  ) || section.id}
            </h1>
            {isMultiTableSection && (
              <span
                // Hidden on a phone: the progress card and « Question n sur
                // N » already count (globals.css, 2026-11-29).
                className="mj-section-count"
                style={{
                  fontFamily: "var(--cam-font-sans)",
                  fontSize: "var(--cam-font-size-xs, 0.8125rem)",
                  color: "var(--cam-text-muted)",
                }}
              >
                (
                {sectionEntryMode === "guided"
                  ? t("topicsSummary", { total: validChunks.length, completed: completedChunksCount })
                  : t("tablesSummary", { total: sectionTableFields.length, completed: completedTablesCount })}
                )
              </span>
            )}
            </div>
            {!isMultiTableSection && (
            <p
              style={{
                fontFamily: "var(--cam-font-sans)",
                fontSize: "var(--cam-font-size-xs, 0.8125rem)",
                color: "var(--cam-text-muted)",
                margin: "var(--cam-space-1, 4px) 0 0 0",
              }}
            >
              {section.id === "section0" ? (
                // Who the respondent is answering for, in the words of their
                // own body — the rule S0Q02's label already follows. An
                // entity with no wording of its own keeps "l'établissement".
                // The project form names the body PP_S1Q01 says it is.
                t(RESPONDENT_INTRO_KEYS[entityType ?? ""] ?? "section0Intro", {
                  entity: (() => {
                    const w = ppWording(ppNatureKindOf(data), locale);
                    return locale === "fr" ? w.of : w.the;
                  })(),
                })
              ) : section.description ? (
                localized(section.description, locale)
              ) : null}
            </p>
            )}
          </div>

          {(toolbar || visibleFields.length > 0) && (
            <div
              className="mj-section-tools"
              style={{
                display: "flex",
                alignItems: "center",
                gap: "var(--cam-space-2, 8px)",
                marginLeft: "auto",
              }}
            >
              {visibleFields.length > 0 && <RequiredQuestionsInfo />}
              {toolbar}
            </div>
          )}
      </div>


      {/* Shortcuts Help Box (if toggled) */}
      {sectionHasAdaptiveTables && showShortcutsHelp && (
        <div
          className="cam-panel-fade-in"
          style={{
            marginBottom: "var(--cam-space-3, 12px)",
            background: "var(--cam-surface-subtle)",
            border: "1px solid var(--cam-border)",
            borderRadius: "var(--cam-radius-control, 6px)",
            padding: "10px 14px",
            fontSize: "var(--cam-font-size-xs, 0.8125rem)",
            color: "var(--cam-text)",
            display: "flex",
            flexWrap: "wrap",
            gap: 16,
          }}
        >
          <div><kbd style={{ background: "var(--cam-border)", padding: "2px 6px", borderRadius: 3, fontWeight: "var(--cam-font-weight-bold)" }}>Tab</kbd> : {t("shortcutNextCell")}</div>
          <div><kbd style={{ background: "var(--cam-border)", padding: "2px 6px", borderRadius: 3, fontWeight: "var(--cam-font-weight-bold)" }}>{t("keyShiftTab")}</kbd> : {t("shortcutPrevCell")}</div>
          <div><kbd style={{ background: "var(--cam-border)", padding: "2px 6px", borderRadius: 3, fontWeight: "var(--cam-font-weight-bold)" }}>{t("keyEnter")}</kbd> : {t("shortcutConfirmNext")}</div>
          <div><kbd style={{ background: "var(--cam-border)", padding: "2px 6px", borderRadius: 3, fontWeight: "var(--cam-font-weight-bold)" }}>{t("keyCtrlEnter")}</kbd> : {t("shortcutJumpNext")}</div>
          <div><kbd style={{ background: "var(--cam-border)", padding: "2px 6px", borderRadius: 3, fontWeight: "var(--cam-font-weight-bold)" }}>↑ ↓ ← →</kbd> : {t("shortcutArrows")}</div>
        </div>
      )}


      {section.id.startsWith("section1_") ? (
        <Section1ThematicRenderer
          section={section}
          data={data}
          onChange={onChange}
          issues={issues}
          locale={locale}
          touchedFields={touchedFields}
          onFieldTouch={onFieldTouch}
          quietFieldId={quietFieldId}
          attemptedContinue={attemptedContinue}
        />
      ) : section.id === "section0" ? (
        <div
          className="cam-form-card cam-respondent-card"
          style={{
            background: "var(--cam-surface)",
            border: "var(--cam-border-width, 1px) solid var(--cam-border)",
            borderRadius: "var(--cam-radius-md)",
            padding: "var(--cam-space-5)",
            maxWidth: 780,
            width: "100%",
            boxSizing: "border-box",
            boxShadow: "var(--cam-shadow-sm, 0 1px 2px rgba(20, 30, 20, 0.04))",
          }}
        >
          {(() => {
            const allSec0Fields = section.fields.filter(
              (f) => !isStandaloneStatusField(f) && !isHandledByGeography(f)
            );
            const nameField = allSec0Fields.find((f) => f.id === "S0Q01");
            const functionField = allSec0Fields.find((f) => f.id === "S0Q02");
            const tel1Field = allSec0Fields.find((f) => f.id === "S0Q03_TEL1");
            const tel2Field = allSec0Fields.find((f) => f.id === "S0Q03_TEL2");
            const emailField = allSec0Fields.find((f) => f.id === "S0Q03_EMAIL");
            const handledIds = new Set(["S0Q01", "S0Q02", "S0Q03_TEL1", "S0Q03_TEL2", "S0Q03_EMAIL"]);
            const remainingFields = allSec0Fields.filter((f) => !handledIds.has(f.id));

            return (
              <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
                {nameField && (
                  <FieldRenderer
                    field={nameField}
                    value={data[nameField.id]}
                    data={data}
                    onChange={onChange}
                    sectionId={section.id}
                    entityType={entityType}
                    errorMessage={shouldShowError(nameField.id) ? issueByFieldId.get(nameField.id) : undefined}
                    onFieldTouch={onFieldTouch}
                    attemptedContinue={attemptedContinue}
                  />
                )}

                {functionField && (
                  <FieldRenderer
                    field={functionField}
                    value={data[functionField.id]}
                    data={data}
                    onChange={onChange}
                    sectionId={section.id}
                    entityType={entityType}
                    errorMessage={shouldShowError(functionField.id) ? issueByFieldId.get(functionField.id) : undefined}
                    onFieldTouch={onFieldTouch}
                    attemptedContinue={attemptedContinue}
                  />
                )}

                {(tel1Field || tel2Field) && (
                  <div
                    style={{
                      display: "grid",
                      // Side by side only when both questions fit on one line each.
                      gridTemplateColumns: "repeat(auto-fit, minmax(min(100%, 400px), 1fr))",
                      gap: 12,
                    }}
                  >
                    {tel1Field && (
                      <FieldRenderer
                        field={tel1Field}
                        value={data[tel1Field.id]}
                        data={data}
                        onChange={onChange}
                        sectionId={section.id}
                        entityType={entityType}
                        errorMessage={shouldShowError(tel1Field.id) ? issueByFieldId.get(tel1Field.id) : undefined}
                        onFieldTouch={onFieldTouch}
                        noBottomMargin
                        attemptedContinue={attemptedContinue}
                      />
                    )}
                    {tel2Field && (
                      <FieldRenderer
                        field={tel2Field}
                        value={data[tel2Field.id]}
                        data={data}
                        onChange={onChange}
                        sectionId={section.id}
                        entityType={entityType}
                        errorMessage={shouldShowError(tel2Field.id) ? issueByFieldId.get(tel2Field.id) : undefined}
                        onFieldTouch={onFieldTouch}
                        noBottomMargin
                        attemptedContinue={attemptedContinue}
                      />
                    )}
                  </div>
                )}

                {emailField && (
                  <FieldRenderer
                    field={emailField}
                    value={data[emailField.id]}
                    data={data}
                    onChange={onChange}
                    sectionId={section.id}
                    entityType={entityType}
                    errorMessage={shouldShowError(emailField.id) ? issueByFieldId.get(emailField.id) : undefined}
                    onFieldTouch={onFieldTouch}
                    attemptedContinue={attemptedContinue}
                  />
                )}

                {remainingFields.map((f) => (
                  <FieldRenderer
                    key={f.id}
                    field={f}
                    value={data[f.id]}
                    data={data}
                    onChange={onChange}
                    sectionId={section.id}
                    entityType={entityType}
                    errorMessage={shouldShowError(f.id) ? issueByFieldId.get(f.id) : undefined}
                    onFieldTouch={onFieldTouch}
                    attemptedContinue={attemptedContinue}
                  />
                ))}
              </div>
            );
          })()}
        </div>
      ) : (
        (() => {
          if (validChunks.length === 0 && section.fields.length > 0) {
            return (
              <div
                style={{
                  background: "var(--cam-surface)",
                  border: "1px dashed var(--cam-border)",
                  borderRadius: "var(--cam-radius-md)",
                  padding: "36px 24px",
                  textAlign: "center",
                }}
              >
                <h3
                  style={{
                    fontSize: "var(--cam-font-size-base)",
                    fontWeight: "var(--cam-font-weight-bold)",
                    margin: "0 0 8px",
                    color: "var(--cam-text)",
                  }}
                >
                  {t("allNone")}
                </h3>
                <p
                  style={{
                    fontSize: "var(--cam-font-size-xs)",
                    color: "var(--cam-text-muted)",
                    maxWidth: 520,
                    margin: "0 auto 20px",
                    lineHeight: 1.5,
                  }}
                >
                  {t("noTablesFromQuiz")}
                </p>
                {onOpenScope && (
                  <button
                    type="button"
                    onClick={onOpenScope}
                    style={{
                      background: "var(--cam-surface)",
                      border: "1px solid var(--cam-border)",
                      borderRadius: "var(--cam-radius-sm)",
                      padding: "8px 18px",
                      fontSize: "var(--cam-font-size-xs)",
                      fontWeight: "var(--cam-font-weight-semibold)",
                      color: "var(--cam-green)",
                      cursor: "pointer",
                      transition: "all 0.15s ease",
                    }}
                  >
                    {t("editQuiz")}
                  </button>
                )}
              </div>
            );
          }

          return (
            <div>
              {/* Guidé walks the section one table at a time; Tableau puts
                  every one of them in a single column, as a section with
                  one table has always been rendered. */}
              <div
                key={isMultiTableSection && deckMode === "focus" ? `${section.id}-focus-${clampedIndex}` : `${section.id}-all`}
                className="deck-view-transition"
                style={{
                  display: "flex",
                  flexDirection: "column",
                  gap: 0,
                }}
              >
                {phoneGuided && isMultiTableSection && deckMode === "focus" && validChunks.length > 1 && (
                  <PhoneTopicChips
                    topics={validChunks.map((chunk, i) => ({
                      key: chunk.headingId || String(i),
                      label: topicLabel(chunk, i),
                      state:
                        i === clampedIndex
                          ? "current"
                          : !chunk.fields.some((f) => issueByFieldId.has(f.id)) && chunk.fields.every(isFieldSatisfied)
                            ? "done"
                            : "todo",
                    }))}
                    onSelect={(i) => {
                      if (i === clampedIndex) return;
                      handleSelectDeckIndex(i);
                      resetScroll(80);
                    }}
                  />
                )}
                {isMultiTableSection && deckMode === "focus" ? (
                  activeDeckChunk && renderChunkCard(activeDeckChunk, clampedIndex, true)
                ) : (
                  validChunks.map((chunk, index) => renderChunkCard(chunk, index, false))
                )}
              </div>
            </div>
          );
        })()
      )}
    </section>
    </GuidedReviewGateContext.Provider>
  );
}
