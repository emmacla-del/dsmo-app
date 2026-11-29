"use client";

import React, { useContext, useState, useEffect, useMemo } from "react";
import { TableHeadingShownContext } from "../table-heading-context";
import { useLocale, useTranslations } from "next-intl";
import type { FormData, LocalizedText } from "@/lib/onefop-schema";
import { localized } from "@/lib/onefop-schema";
import { PhoneTableHeadingContext, QuestionBlock, TableErrorContext, TableQuestionHeading } from "../table/TableQuestionHeading";
import { isComputedCspCell } from "@/lib/onefop-formulas";
import { CSP_ROW_LABELS } from "@/lib/onefop-tables";
import {
  type FixedMatrixDefinition,
  type StatisticalColumnDefinition,
  type NominalRosterDefinition,
  type TablePresentationMode,
  resolveAdaptiveStrategy,
} from "./StatisticalTableDefinition";
import { StatisticalGridRenderer, matrixDataColumnWidthsPx } from "./StatisticalGridRenderer";
import { GuidedStatisticalEntry, isPhoneCardTable } from "./GuidedStatisticalEntry";
import { resolveGuidedScope } from "./resolveGuidedScope";
import { NominalRosterRenderer } from "./NominalRosterRenderer";
import { missingQuizFieldKeys } from "./quizRequired";
import {
  TABLE_LABEL_COL_PX,
  TABLE_MAX_WIDTH_PX,
  tablePreferredWidthPx,
} from "./tableLayout";
import { useIsPhoneViewport } from "@/lib/use-entry-mode";
import { CoherenceChip, useCoherence } from "../coherence/Coherence";

/**
 * The heading a table shows above itself: its own question, from the AST
 * label the definition carries as `title`.
 *
 * Until 2026-10-19 both heading sites rendered `caption || title`, so a
 * definition that carried a caption showed it INSTEAD of its question — and
 * the five captions in modernJobsTableDefinitions.ts all describe the column
 * structure ("Répartition selon le statut d'emploi …") rather than the
 * population counted. Project 4.5 therefore asked the respondent to count
 * people by CSP with the word "handicap" nowhere on screen
 * (docs/audit/e2e-2026-10-19-project-table-4.6.md, D3). The caption is kept:
 * StatisticalGridRenderer renders it as the table's sr-only <caption>.
 */
export function tableHeadingText(
  definition: { title: LocalizedText; caption?: LocalizedText },
  locale?: "fr" | "en",
): string {
  return localized(definition.title, locale);
}

/** A run of consecutive columns sharing one header group (e.g. "Licenciement" → H/F/T). */
interface ColumnBlock {
  key: string;
  title: LocalizedText;
  columns: StatisticalColumnDefinition[];
  /** Every column is calculated (e.g. "Ensemble", or the gender "Total" block). */
  computedOnly: boolean;
}

/**
 * Splits a grouped table's (already scope-filtered) columns into their
 * header-group blocks. Returns null for tables without column groups.
 */
function buildColumnBlocks(columns: StatisticalColumnDefinition[]): ColumnBlock[] | null {
  if (columns.length === 0 || !columns.every((c) => c.group)) return null;
  const blocks: ColumnBlock[] = [];
  for (const col of columns) {
    const key = `${col.group!.fr}|${col.group!.en}`;
    const last = blocks[blocks.length - 1];
    if (last && last.key === key) {
      last.columns.push(col);
    } else {
      blocks.push({ key, title: col.group!, columns: [col], computedOnly: false });
    }
  }
  for (const b of blocks) b.computedOnly = b.columns.every((c) => c.kind === "computed");
  return blocks;
}

export type TableViewMode = TablePresentationMode;

export interface AdaptiveStatisticalTableProps {
  definition: FixedMatrixDefinition | NominalRosterDefinition;
  data: FormData;
  onChange: (fieldKey: string, value: unknown) => void;
  allowToggle?: boolean;
  initialMode?: TablePresentationMode;
  /** Optional external entry mode override */
  mode?: TablePresentationMode;
  /** Callback when presentation mode is toggled */
  onModeChange?: (mode: TablePresentationMode) => void;
  className?: string;
  disabled?: boolean;
  /** Gateway follow-up: keep paper code + mode toggle, skip repeating the question. */
  followUp?: boolean;
  onAdvanceTable?: () => void;
  onPreviousTable?: () => void;
  autoFocusFirstCell?: boolean;
  onOpenScope?: () => void;
  /** Schema field id of this table (e.g. "S22Q04"), for coherence anomalies. */
  tableFieldId?: string;
  /**
   * Cells to mark as missing, when the caller is the authority on them (the
   * VT wizard, once a blocked Suivant is showing a table's problems). Left
   * out, the table derives them from the scope quiz instead.
   */
  markMissingFieldKeys?: string[];
  attemptedContinue?: boolean;
}

/**
 * Adaptive statistical table controller.
 *
 * Employs an explicit, typed Adaptive Strategy to determine whether to present:
 * 1. Direct Grid spreadsheet view (optimal for desktop keyboard entry and wide viewports)
 * 2. Guided step-by-step card view (optimal for mobile touch entry and high-complexity tables)
 *
 * Preserves the Single Source of Truth invariant:
 * - Identical StatisticalTableDefinition
 * - Identical flat FormData dictionary
 * - Identical authoritative calculation contracts
 * - Zero data loss or mutation during view transitions
 */
export function AdaptiveStatisticalTable({
  definition,
  data,
  onChange,
  allowToggle = true,
  initialMode,
  mode,
  onModeChange,
  className = "",
  disabled = false,
  followUp = false,
  onAdvanceTable,
  onPreviousTable,
  autoFocusFirstCell,
  onOpenScope,
  tableFieldId,
  markMissingFieldKeys,
  attemptedContinue = false,
}: AdaptiveStatisticalTableProps) {
  const locale = useLocale().startsWith("en") ? "en" : "fr";
  const t = useTranslations("modernJobs.adaptive");
  const gridT = useTranslations("modernJobs.grid");
  // The screen's heading already names the table (VT Sections 4 and 8).
  const headingShown = useContext(TableHeadingShownContext);

  // Responsive mobile viewport detection (< 768px)
  const [isMobile, setIsMobile] = useState<boolean | undefined>(undefined);

  useEffect(() => {
    if (typeof window === "undefined") return;
    const mediaQuery = window.matchMedia("(max-width: 767px)");
    setIsMobile(mediaQuery.matches);

    const handler = (e: MediaQueryListEvent) => {
      setIsMobile(e.matches);
    };

    mediaQuery.addEventListener("change", handler);
    return () => mediaQuery.removeEventListener("change", handler);
  }, []);

  // Multi-CSP horizontal selector state (e.g. S22Q03 4D)
  const isMultiCsp = Boolean(
    definition.type === "fixed-matrix" &&
    definition.cspSlices &&
    definition.cspSlices.length > 0
  );

  const [selectedCsp, setSelectedCsp] = useState<string | null>(
    (definition.type === "fixed-matrix" ? definition.activeCsp : null) ?? null
  );

  const activeCsp =
    isMultiCsp && definition.type === "fixed-matrix" && definition.cspSlices
      ? (selectedCsp && definition.cspSlices.includes(selectedCsp)
          ? selectedCsp
          : definition.cspSlices[0])
      : null;

  // Derive effective definition for the active CSP slice
  const effectiveDefinition: FixedMatrixDefinition | NominalRosterDefinition = useMemo(() => {
    if (!isMultiCsp || definition.type !== "fixed-matrix" || !activeCsp) {
      return definition;
    }
    const currentRows = definition.buildRowsForCsp
      ? definition.buildRowsForCsp(activeCsp)
      : definition.rows;
    const currentRecalc = definition.recalcForCsp
      ? definition.recalcForCsp(activeCsp)
      : definition.recalc;
    return {
      ...definition,
      rows: currentRows,
      recalc: currentRecalc,
      activeCsp,
    };
  }, [definition, isMultiCsp, activeCsp]);

  // Phone enforcement is handled by useEntryMode/useIsPhoneViewport; import already added
  const isPhoneViewport = useIsPhoneViewport();
  // User manual override state (null = follow strategy)
  const [userOverride, setUserOverride] = useState<TablePresentationMode | null>(
    isPhoneViewport ? null : (mode ?? initialMode ?? null)
  );

  useEffect(() => {
    if (mode && !isPhoneViewport) {
      setUserOverride(mode);
    }
  }, [mode, isPhoneViewport]);

  const handleSetMode = (newMode: TablePresentationMode) => {
    if (isPhoneViewport) return;
    setUserOverride(newMode);
    onModeChange?.(newMode);
  };

  // ── Block tabs for wide grids ──────────────────────────────────────────
  // When a grouped table (e.g. S3Q01: 5 departure types × H/F/T) cannot fit
  // its columns in the frame at their own widths, the grid shows
  // one editable block at a time (tabs above the table) plus the calculated
  // block(s) pinned on the right — no horizontal scrolling. Blocks come from
  // the definition's columns, which the scope quiz has already filtered, so
  // only the blocks the respondent selected ever appear as tabs.
  // Callback ref (not useRef) so the observer attaches whenever the grid
  // frame mounts — including after switching from Guidé to Tableau.
  const [frameEl, setFrameEl] = useState<HTMLDivElement | null>(null);
  const [frameWidth, setFrameWidth] = useState<number>(TABLE_MAX_WIDTH_PX);
  useEffect(() => {
    const el = frameEl;
    if (!el || typeof ResizeObserver === "undefined") return;
    const observer = new ResizeObserver((entries) => {
      const w = entries[0]?.contentRect.width;
      if (w) setFrameWidth(Math.min(w, TABLE_MAX_WIDTH_PX));
    });
    observer.observe(el);
    return () => observer.disconnect();
  }, [frameEl]);

  const [totalsView, setTotalsView] = useState({ definitionId: definition.id, expanded: false });
  const showCalculatedTotals = totalsView.definitionId === definition.id && totalsView.expanded;
  const matrixDefinition = effectiveDefinition.type === "fixed-matrix" ? effectiveDefinition : null;

  // The overall TOTAL group is optional in the entry grid. Keep those values
  // in the form model and PDF, while leaving smaller subtotals (such as each
  // gender's age-band total) visible.
  const grandTotalColumns = matrixDefinition?.columns.filter((column) => {
    const isOverallTotalGroup = [column.group?.en, column.group?.fr]
      .some((label) => label?.trim().toLocaleLowerCase().replace(/\s+/g, " ") === "total");
    return isOverallTotalGroup;
  }) ?? [];
  const hiddenGrandTotalColumns = showCalculatedTotals ? [] : grandTotalColumns;
  const hiddenGrandTotalColumnKeys = new Set(hiddenGrandTotalColumns.map((column) => column.key));
  const compactDefinition: FixedMatrixDefinition | null = matrixDefinition && hiddenGrandTotalColumnKeys.size
    ? {
        ...matrixDefinition,
        columns: matrixDefinition.columns.filter((column) => !hiddenGrandTotalColumnKeys.has(column.key)),
        rows: matrixDefinition.rows.map((row) => ({
          ...row,
          cells: Object.fromEntries(
            Object.entries(row.cells).filter(([key]) => !hiddenGrandTotalColumnKeys.has(key)),
          ),
        })),
        headerGroups: matrixDefinition.headerGroups?.length
          ? buildColumnBlocks(matrixDefinition.columns.filter((column) => !hiddenGrandTotalColumnKeys.has(column.key)))
              ?.map((block) => ({ title: block.title, colSpan: block.columns.length }))
          : matrixDefinition.headerGroups,
      }
    : matrixDefinition;

  const columnBlocks = compactDefinition ? buildColumnBlocks(compactDefinition.columns) : null;
  const editableBlocks = columnBlocks?.filter((b) => !b.computedOnly) ?? [];
  const pinnedBlocks = columnBlocks?.filter((b) => b.computedOnly) ?? [];
  const [activeBlockIdx, setActiveBlockIdx] = useState(0);
  const [focusAfterBlockSwitch, setFocusAfterBlockSwitch] = useState(false);
  const clampedBlockIdx = Math.min(activeBlockIdx, Math.max(editableBlocks.length - 1, 0));

  // Height of the pinned category tabs (S22Q03), so the block tabs can pin
  // just below them. Published as --mj-csp-h on this table's root.
  const [cspTabsEl, setCspTabsEl] = useState<HTMLDivElement | null>(null);
  const [cspTabsH, setCspTabsH] = useState(0);
  useEffect(() => {
    if (!cspTabsEl || typeof ResizeObserver === "undefined") return;
    const observer = new ResizeObserver(() => setCspTabsH(cspTabsEl.offsetHeight));
    observer.observe(cspTabsEl);
    return () => {
      observer.disconnect();
      setCspTabsH(0);
    };
  }, [cspTabsEl]);

  // When an anomaly tooltip / review list asks to show a cell of this table
  // that sits in another block tab, switch to that block first.
  const coherence = useCoherence();
  const focusRequest = coherence?.focusRequest;
  useEffect(() => {
    if (!focusRequest || effectiveDefinition.type !== "fixed-matrix") return;
    const key = focusRequest.cell.fieldKey;
    const colKey = effectiveDefinition.rows
      .flatMap((row) => Object.entries(row.cells))
      .find(([, cell]) => cell.fieldKey === key)?.[0];
    if (!colKey) return;
    const idx = editableBlocks.findIndex((b) => b.columns.some((c) => c.key === colKey));
    // eslint-disable-next-line react-hooks/set-state-in-effect -- responds to an external navigation request
    if (idx !== -1) setActiveBlockIdx(idx);
  }, [focusRequest, effectiveDefinition, editableBlocks]);

  // If nominal roster, delegate directly to NominalRosterRenderer
  if (effectiveDefinition.type === "nominal-roster") {
    return (
      <NominalRosterRenderer
        definition={effectiveDefinition}
        data={data}
        onChange={onChange}
        disabled={disabled}
        className={className}
      />
    );
  }

  // Authoritatively resolve active presentation mode and capabilities
  const decision = resolveAdaptiveStrategy(effectiveDefinition, {
    isMobile: isPhoneViewport || isMobile,
    userOverride: isPhoneViewport ? null : userOverride,
  });
  const viewMode = isPhoneViewport ? "guided" : decision.mode;
  const canToggle = !isPhoneViewport && allowToggle && decision.allowToggle;

  // Authoritative batch cell change with definition.recalc execution
  const handleBatchChange = (updates: Record<string, unknown>) => {
    // 1. Commit all raw changes to FormData
    for (const [key, val] of Object.entries(updates)) {
      onChange(key, val);
    }

    // 2. Perform authoritative 2D table recalculation if defined
    if (effectiveDefinition.type === "fixed-matrix" && effectiveDefinition.recalc) {
      const nextData: Record<string, number> = {};

      for (const row of effectiveDefinition.rows) {
        for (const cell of Object.values(row.cells)) {
          if (cell.kind === "number") {
            const rawVal =
              cell.fieldKey in updates
                ? updates[cell.fieldKey]
                : data[cell.fieldKey];
            if (rawVal !== undefined && rawVal !== null && rawVal !== "") {
              const numVal = Number(rawVal);
              if (!Number.isNaN(numVal)) {
                nextData[cell.fieldKey] = numVal;
              } else {
                nextData[cell.fieldKey] = 0;
              }
            } else {
              nextData[cell.fieldKey] = 0;
            }
          }
        }
      }

      const rawRows =
        effectiveDefinition.rawRows ??
        effectiveDefinition.rows.filter((r) => !r.isTotal).map((r) => r.id);
      const recalculated = effectiveDefinition.recalc(nextData, effectiveDefinition.id, rawRows);
      for (const [k, v] of Object.entries(recalculated)) {
        if (isComputedCspCell(k)) {
          onChange(k, v);
        }
      }
    }
  };

  const handleCellChange = (fieldKey: string, value: unknown) => {
    handleBatchChange({ [fieldKey]: value });
  };

  // The width the whole table wants, measured exactly as
  // StatisticalGridRenderer lays it out. A table that will not fit splits
  // into its own column groups rather than scrolling sideways (owner,
  // 2026-10-11): the trigger used to be a 64px-per-column floor, so VT 4.8
  // only split below a 796px frame although it needs 1021px, and every
  // frame in between — a 1366px laptop with the rail, among others — showed
  // all nine columns and scrolled horizontally instead.
  const preferredTableWidth = tablePreferredWidthPx(
    matrixDataColumnWidthsPx(compactDefinition!, locale),
  );
  const useBlockTabs =
    viewMode === "grid" &&
    !effectiveDefinition.showAllColumnGroups &&
    editableBlocks.length > 1 &&
    preferredTableWidth > frameWidth;
  const activeBlock = useBlockTabs ? editableBlocks[clampedBlockIdx] : undefined;

  // The grid receives a column-sliced view of the same definition: rows,
  // field keys and recalc are untouched (handleBatchChange above still
  // recalculates against the full effectiveDefinition).
  const gridDefinition: FixedMatrixDefinition = activeBlock
    ? {
        ...compactDefinition!,
        id: `${effectiveDefinition.id}__${activeBlock.key}`,
        columns: [...activeBlock.columns, ...pinnedBlocks.flatMap((b) => b.columns)],
        headerGroups: [activeBlock, ...pinnedBlocks].map((b) => ({ title: b.title, colSpan: b.columns.length })),
      }
    : compactDefinition!;

  const fieldId = tableFieldId || definition.id;
  const cleanId = fieldId.replace(/^FIELD_/i, "");
  const responseStatus =
    data[`${fieldId}_RESPONSE_STATUS`] ??
    data[`${fieldId.toUpperCase()}_RESPONSE_STATUS`] ??
    data[`${fieldId.toLowerCase()}_RESPONSE_STATUS`] ??
    data[`${cleanId}_RESPONSE_STATUS`] ??
    data[`${cleanId.toUpperCase()}_RESPONSE_STATUS`] ??
    (definition.paperCode ? data[`${definition.paperCode}_RESPONSE_STATUS`] : undefined) ??
    (definition.paperCode ? data[`${definition.paperCode.toUpperCase()}_RESPONSE_STATUS`] : undefined);

  const isReported =
    responseStatus === "REPORTED" ||
    (!responseStatus && !data._scopeConfig);

  // The training-centre wizard knows its own missing cells (validation's own
  // list, missingVtTableCells) and passes them once it is showing errors; the
  // Modern Jobs wizard derives them from the scope quiz once continue was attempted.
  const missingFieldKeys = useMemo(
    () => markMissingFieldKeys ?? (isReported && attemptedContinue ? missingQuizFieldKeys(effectiveDefinition, data) : []),
    [markMissingFieldKeys, isReported, attemptedContinue, effectiveDefinition, data]
  );

  const blockFillState = (block: ColumnBlock): "empty" | "partial" | "complete" => {
    let total = 0;
    let filled = 0;
    for (const row of effectiveDefinition.rows) {
      if (row.isTotal) continue;
      for (const col of block.columns) {
        const cell = row.cells[col.key];
        if (!cell || cell.kind !== "number") continue;
        total += 1;
        const v = data[cell.fieldKey];
        if (v !== undefined && v !== null && v !== "") filled += 1;
      }
    }
    if (filled === 0) return "empty";
    return filled === total ? "complete" : "partial";
  };

  const goToBlock = (idx: number, focusFirstCell: boolean) => {
    setActiveBlockIdx(idx);
    setFocusAfterBlockSwitch(focusFirstCell);
  };
  const gridAdvance =
    useBlockTabs && clampedBlockIdx < editableBlocks.length - 1
      ? () => goToBlock(clampedBlockIdx + 1, true)
      : onAdvanceTable;
  const gridPrevious =
    useBlockTabs && clampedBlockIdx > 0
      ? () => goToBlock(clampedBlockIdx - 1, true)
      : onPreviousTable;

  // The part's short name in place of the long question (Guidé, phone).
  const phoneHeading = useContext(PhoneTableHeadingContext);
  // Under that name, in order: the blocking message, then the advisory chip.
  // A tap on the message opens the first question with an empty cell.
  const tableError = useContext(TableErrorContext);
  const [missingJump, setMissingJump] = useState(0);

  // Phone, Guidé: the category card (GuidedStatisticalEntry, phone-wizard-
  // phase1.md D) when every question of the table fits it. The card then
  // draws the question block, and the blocking message and advisory chip
  // under the category name; other tables get them here, under the block.
  const phoneCards = useMemo(
    () =>
      phoneHeading != null &&
      viewMode !== "grid" &&
      effectiveDefinition.type === "fixed-matrix" &&
      isPhoneCardTable(resolveGuidedScope(effectiveDefinition, data, locale).questions),
    [phoneHeading, viewMode, effectiveDefinition, data, locale],
  );
  const phoneExtras = (
    <>
      {tableError && (
        <div role="alert" className="cam-table-error-inline">
          <button
            type="button"
            onClick={() => setMissingJump((n) => n + 1)}
            disabled={missingFieldKeys.length === 0}
          >
            {tableError}
          </button>
        </div>
      )}
      <CoherenceChip tableFieldId={tableFieldId} />
    </>
  );
  // S22Q03 on a phone: one staff category per screen, in the quiz's order.
  const cspSlices = isMultiCsp && definition.type === "fixed-matrix" ? (definition.cspSlices ?? []) : [];
  const cspIndex = activeCsp ? cspSlices.indexOf(activeCsp) : -1;
  const cspLabel = (key: string | undefined) => (key ? localized(CSP_ROW_LABELS[key] ?? { fr: key, en: key }, locale) : "");
  // Every staff category's questions, for the table summary's rows (F).
  const cspQuestions = useMemo(
    () =>
      phoneCards && definition.type === "fixed-matrix" && definition.buildRowsForCsp
        ? cspSlices.map((csp) => ({
            key: csp,
            label: cspLabel(csp),
            questions: resolveGuidedScope(
              { ...definition, rows: definition.buildRowsForCsp!(csp), activeCsp: csp },
              data,
              locale,
            ).questions,
          }))
        : [],
    // cspSlices/cspLabel follow definition and locale.
    // eslint-disable-next-line react-hooks/exhaustive-deps
    [phoneCards, definition, data, locale],
  );
  const cspStep =
    phoneCards && cspIndex >= 0
      ? {
          slices: cspQuestions,
          goTo: (i: number) => setSelectedCsp(cspSlices[i]),
          index: cspIndex,
          total: cspSlices.length,
          label: cspLabel(cspSlices[cspIndex]),
          nextLabel: cspIndex < cspSlices.length - 1 ? cspLabel(cspSlices[cspIndex + 1]) : null,
          next: () => setSelectedCsp(cspSlices[cspIndex + 1]),
          prev: () => setSelectedCsp(cspSlices[cspIndex - 1]),
        }
      : undefined;

  const handleGuidedAdvance = () => {
    if (isMultiCsp && definition.type === "fixed-matrix" && definition.cspSlices) {
      const curIdx = definition.cspSlices.indexOf(activeCsp!);
      if (curIdx >= 0 && curIdx < definition.cspSlices.length - 1) {
        setSelectedCsp(definition.cspSlices[curIdx + 1]);
        return;
      }
    }
    onAdvanceTable?.();
  };

  return (
    <div
      className={`w-full my-4 flex flex-col gap-3 ${className}`}
      style={{ ["--mj-csp-h" as string]: `${cspTabsH}px` } as React.CSSProperties}
      data-testid={`adaptive-table-${definition.id}`}
      data-view-mode={viewMode}
    >
      {/* ── Table Top Bar with Prompt, Inline Code Info, Status Badge (Tableur) or Clean Title (Guided) ── */}
      {viewMode === "grid" ? (
        <div style={{ display: "flex", flexDirection: "column", gap: "var(--cam-space-3, 12px)", marginBottom: "var(--cam-space-2, 8px)" }}>
          {/* Row 1: Official Prompt Text + Code Info + Status Badge */}
          <div style={{ display: "flex", alignItems: "flex-start", justifyContent: "space-between", gap: "var(--cam-space-4, 16px)", flexWrap: "wrap" }}>
            <div style={{ display: "flex", alignItems: "center", gap: "var(--cam-space-2, 8px)", flex: 1, minWidth: 260 }}>
              {!headingShown && (
                // A heading, not a <span>: in Tableau view this is the only
                // thing on the screen that says what the table counts, and
                // one table now fills a screen of its own. Guided view below,
                // the classic grids and the project's activities table all
                // draw it from TableQuestionHeading, so the four agree.
                <TableQuestionHeading
                  code={definition.paperCode}
                  text={tableHeadingText(definition, locale)}
                />
              )}
            </div>

            <CoherenceChip tableFieldId={tableFieldId} />
          </div>
        </div>
      ) : phoneCards && phoneHeading && !headingShown ? null : (
        <div style={{ display: "flex", flexDirection: "column", gap: 6, marginBottom: 8 }}>
          {phoneHeading && !headingShown ? (
            // Phone: the question block, then the status lines — drawn by
            // the category card itself when it shows the table.
            phoneCards ? null : (
              <div style={{ display: "flex", flexDirection: "column", alignItems: "flex-start", gap: 8 }}>
                <QuestionBlock question={tableHeadingText(definition, locale)} meta={phoneHeading.tableOf} />
                {phoneExtras}
              </div>
            )
          ) : (
            <div style={{ display: "flex", alignItems: "baseline", justifyContent: "space-between", gap: 12 }}>
              {!headingShown && (
                <TableQuestionHeading
                  code={definition.paperCode}
                  text={tableHeadingText(definition, locale)}
                />
              )}
              <CoherenceChip tableFieldId={tableFieldId} />
            </div>
          )}
        </div>
      )}

      {/* ── Horizontal CSP Selector Tabs (Mode Tableur only; e.g. S22Q03 4D) ── */}
      {viewMode === "grid" && isMultiCsp && definition.type === "fixed-matrix" && definition.cspSlices && definition.cspSlices.length > 0 && (
        <div
          ref={setCspTabsEl}
          role="tablist"
          aria-label={t("cspTabs")}
          style={{
            display: "flex",
            alignItems: "center",
            gap: 6,
            borderBottom: "1px solid var(--cam-border)",
            padding: "6px 0",
            overflowX: "auto",
            background: "var(--cam-surface)",
          }}
        >
          {definition.cspSlices.map((cspKey) => {
            const isActive = activeCsp === cspKey;
            const labelObj = CSP_ROW_LABELS[cspKey] ?? { fr: cspKey, en: cspKey };
            return (
              <button
                key={cspKey}
                role="tab"
                type="button"
                aria-selected={isActive}
                onClick={() => setSelectedCsp(cspKey)}
                className="cam-hoverable"
                style={{
                  padding: "6px 14px",
                  fontSize: "var(--cam-font-size-xs, 0.8125rem)",
                  fontWeight: "var(--cam-font-weight-bold)",
                  borderRadius: "var(--cam-radius-sm) var(--cam-radius-sm) 0 0",
                  borderBottom: "2px solid",
                  borderColor: isActive ? "var(--cam-green)" : "transparent",
                  color: isActive ? "var(--cam-green)" : "var(--cam-text-muted)",
                  background: isActive ? "var(--cam-success-bg)" : "transparent",
                  boxShadow: isActive ? "var(--cam-shadow-sm, 0 1px 2px rgba(20, 30, 20, 0.04))" : "none",
                  cursor: "pointer",
                  whiteSpace: "nowrap",
                  transition: "all 0.15s ease",
                }}
              >
                {localized(labelObj, locale)}
              </button>
            );
          })}
        </div>
      )}

      {/* ── Active Renderer ── */}
      {viewMode === "grid" ? (
        <div ref={setFrameEl} className="w-full" style={{ maxWidth: TABLE_MAX_WIDTH_PX }}>
          {grandTotalColumns.length > 0 && (
            <div style={{ display: "flex", justifyContent: "flex-end", marginBottom: "var(--cam-space-2, 8px)" }}>
              <button
                type="button"
                aria-expanded={showCalculatedTotals}
                onClick={() => setTotalsView({ definitionId: definition.id, expanded: !showCalculatedTotals })}
                className="cam-button cam-button-secondary cam-button-sm"
              >
                {showCalculatedTotals ? gridT("hideCalculatedTotals") : gridT("showCalculatedTotals")}
              </button>
            </div>
          )}
          {useBlockTabs && activeBlock && (
            <BlockTabs
              blocks={editableBlocks}
              pinnedBlocks={pinnedBlocks}
              activeIdx={clampedBlockIdx}
              fillState={blockFillState}
              locale={locale}
              onSelect={(idx) => goToBlock(idx, false)}
            />
          )}
          <StatisticalGridRenderer
            definition={gridDefinition}
            data={data}
            onChange={handleCellChange}
            // A pasted block, a recopied cell or a zeroed row is one change
            // and one recalculation, not a write per cell.
            onBatchChange={handleBatchChange}
            columnSliced={useBlockTabs}
            disabled={disabled}
            onAdvanceTable={gridAdvance}
            onPreviousTable={gridPrevious}
            autoFocusFirstCell={autoFocusFirstCell || focusAfterBlockSwitch}
            tableFieldId={tableFieldId}
            missingFieldKeys={missingFieldKeys}
          />
          {useBlockTabs && activeBlock && (
            <div
              style={{
                display: "flex",
                alignItems: "center",
                gap: "var(--cam-space-2, 8px)",
                marginTop: "var(--cam-space-2, 8px)",
                fontSize: "var(--cam-font-size-xs, 0.8125rem)",
                color: "var(--cam-text-muted)",
              }}
            >
              {/* No Previous / Next block buttons: the tabs above switch blocks,
                  and a second Previous / Next pair beside the wizard's own
                  made the page's navigation ambiguous. */}
              <span style={{ flex: 1 }}>
                {t("blockCounter", { current: clampedBlockIdx + 1, total: editableBlocks.length })}
              </span>
            </div>
          )}
        </div>
      ) : (
        <GuidedStatisticalEntry
          definition={effectiveDefinition}
          data={data}
          onChange={handleCellChange}
          onBatchChange={handleBatchChange}
          disabled={disabled}
          onOpenScope={onOpenScope}
          onAdvanceTable={handleGuidedAdvance}
          missingFieldKeys={missingFieldKeys}
          missingJump={missingJump}
          phoneHeader={
            phoneCards && phoneHeading && !headingShown
              ? {
                  question: tableHeadingText(definition, locale),
                  tableOf: phoneHeading.tableOf,
                  next: phoneHeading.next,
                  extras: phoneExtras,
                }
              : undefined
          }
          cspStep={cspStep}
        />
      )}
    </div>
  );
}

function BlockTabs({
  blocks,
  pinnedBlocks,
  activeIdx,
  fillState,
  locale,
  onSelect,
}: {
  blocks: ColumnBlock[];
  pinnedBlocks: ColumnBlock[];
  activeIdx: number;
  fillState: (block: ColumnBlock) => "empty" | "partial" | "complete";
  locale: "fr" | "en";
  onSelect: (idx: number) => void;
}) {
  const t = useTranslations("modernJobs.adaptive");
  return (
    <div
      role="tablist"
      aria-label={t("blocksAria")}
      style={{
        display: "flex",
        alignItems: "flex-end",
        gap: 4,
        overflowX: "auto",
        // This opaque strip is a layer of its own, snapped to whole device
        // pixels, so at a fractional scale (125%) it lands on the frame's
        // 1px top border and erases it across the whole width — with or
        // without a margin between them (owner, 2026-10-22). So the strip
        // draws the table's top edge itself: it overlaps the frame by that
        // 1px and paints the line over its own bottom row, above the tabs.
        background: "var(--cam-surface)",
        paddingTop: 4,
        marginBottom: -1,
      }}
    >
      <span
        aria-hidden="true"
        style={{
          position: "absolute",
          left: 0,
          right: 0,
          bottom: 0,
          height: 1,
          background: "var(--cam-table-frame)",
          zIndex: 1,
          pointerEvents: "none",
        }}
      />
      {blocks.map((block, idx) => {
        const isActive = idx === activeIdx;
        const state = fillState(block);
        const stateLabel =
          state === "complete"
            ? t("blockComplete")
            : state === "partial"
              ? t("blockPartial")
              : t("blockEmpty");
        return (
          <button
            key={block.key}
            type="button"
            role="tab"
            aria-selected={isActive}
            aria-label={`${localized(block.title, locale)} (${stateLabel})`}
            onClick={() => onSelect(idx)}
            className="cam-hoverable"
            style={{
              display: "inline-flex",
              alignItems: "center",
              gap: 6,
              padding: "7px 14px",
              fontSize: "var(--cam-font-size-xs, 0.8125rem)",
              fontWeight: "var(--cam-font-weight-semibold)",
              fontFamily: "var(--cam-font-sans)",
              whiteSpace: "nowrap",
              cursor: "pointer",
              // The block's fill state in colour, active or not, so which sex
              // is done and which is still to fill shows at a glance (owner,
              // 2026-10-22): green complete, amber begun, grey not begun.
              // The active block is the one with the frame's outline.
              color:
                state === "complete"
                  ? "var(--cam-success)"
                  : state === "partial"
                    ? "var(--cam-warning)"
                    : isActive
                      ? "var(--cam-text)"
                      : "var(--cam-text-muted)",
              background:
                state === "complete"
                  ? "var(--cam-success-bg)"
                  : state === "partial"
                    ? "var(--cam-warning-bg)"
                    : isActive
                      ? "var(--cam-surface)"
                      : "transparent",
              borderStyle: "solid",
              borderWidth: 1,
              borderTopColor: isActive ? "var(--cam-table-frame)" : "transparent",
              borderLeftColor: isActive ? "var(--cam-table-frame)" : "transparent",
              borderRightColor: isActive ? "var(--cam-table-frame)" : "transparent",
              borderBottomColor: "transparent",
              borderRadius: "var(--cam-radius-sm) var(--cam-radius-sm) 0 0",
            }}
          >
            <span
              aria-hidden="true"
              style={{
                width: 14,
                height: 14,
                borderRadius: "var(--cam-radius-full, 9999px)",
                display: "inline-flex",
                alignItems: "center",
                justifyContent: "center",
                fontSize: "var(--cam-font-size-4xs)",
                color: "var(--cam-white)",
                border: "1px solid",
                borderColor:
                  state === "complete"
                    ? "var(--cam-success)"
                    : state === "partial"
                      ? "var(--cam-warning)"
                      : "var(--cam-border-strong)",
                background:
                  state === "complete"
                    ? "var(--cam-success)"
                    : state === "partial"
                      ? "linear-gradient(90deg, var(--cam-warning) 50%, transparent 50%)"
                      : "transparent",
              }}
            >
              {state === "complete" ? "✓" : ""}
            </span>
            {localized(block.title, locale)}
          </button>
        );
      })}
      {pinnedBlocks.map((block) => (
        <span
          key={block.key}
          style={{
            padding: "7px 10px",
            fontSize: "var(--cam-font-size-xs, 0.8125rem)",
            fontStyle: "italic",
            color: "var(--cam-text-muted)",
            whiteSpace: "nowrap",
          }}
        >
          {localized(block.title, locale)} ({t("calculated")})
        </span>
      ))}
    </div>
  );
}
