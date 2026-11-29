"use client";

import React from "react";
import type { FormData, OnefopField } from "@/lib/onefop-schema";
import { localized } from "@/lib/onefop-schema";
import { quizQuestionForTable } from "@/components/modern-jobs/scope/QuizSemantics";
import {
  S21Q01_ADMIN_GATEWAY_COPY,
  canonicalGatewayId,
  getGatewayCopy,
  resolveTableStatusFieldId,
} from "./gateway-catalog";

import { extractCleanErrorMessage } from "@/lib/onefop-validation";
import { TableErrorContext, TableInstructionContext } from "@/components/onefop/table/TableQuestionHeading";

export { isCompanionHiddenByGateway, resolveTableStatusFieldId } from "./gateway-catalog";

export interface ConditionalTableProps {
  tableField: OnefopField;
  data: FormData;
  onChange: (fieldId: string, value: unknown) => void;
  locale?: "fr" | "en";
  errorMessage?: string;
  /** Opens the preliminary quiz, where the respondent says whether the event occurred. */
  onOpenScope?: () => void;
  children: React.ReactNode;
}

/**
 * Whether the preliminary quiz decides this table. Administration's staff
 * census (S21Q01) shares a paper code with the quiz's "applications" table
 * but is always filled, so the quiz never governs it.
 */
function isQuizGovernedTable(tableField: OnefopField): boolean {
  if (getGatewayCopy(tableField) === S21Q01_ADMIN_GATEWAY_COPY) return false;
  return quizQuestionForTable(canonicalGatewayId(tableField.id)) !== null;
}

/**
 * A statistical table whose applicability comes from the preliminary quiz.
 * The respondent never chooses a status here: the quiz writes "REPORTED"
 * (Oui) or "NONE" (Non — the system records zeros). A table the quiz said
 * "Non" to is not shown; one it has not answered yet sends the respondent to
 * the quiz instead of offering a side door around it. Tables the quiz does
 * not govern are always shown. A "NOT_APPLICABLE" left in an old draft is no
 * longer a respondent answer and is treated as unanswered.
 */
export function ConditionalTable({
  tableField,
  data,
  locale = "fr",
  errorMessage,
  onOpenScope,
  children,
}: ConditionalTableProps) {
  const catalog = getGatewayCopy(tableField);
  const status = data[resolveTableStatusFieldId(tableField, data)];
  const followUp = catalog ? localized(catalog.followUp, locale) : null;

  if (status === "NONE") return null;

  // No rule or spacing of its own: the section's chunk card already rules
  // one table off from the next, and the two together drew two lines and
  // some 100px between tables (owner, 2026-10-22).
  const frameStyle: React.CSSProperties = {};
  const cleanError = errorMessage ? extractCleanErrorMessage(errorMessage) : null;
  const errorBox = cleanError && (
    <div
      role="alert"
      className="cam-table-error-top"
      style={{
        padding: "8px 12px",
        marginBottom: 12,
        borderRadius: "var(--cam-radius-sm, 4px)",
        background: "var(--cam-error-bg)",
        border: "1px solid var(--cam-error-border)",
        color: "var(--cam-error)",
        fontSize: "var(--cam-font-size-xs)",
        fontWeight: 600,
      }}
    >
      {cleanError}
    </div>
  );

  if (status === "REPORTED" || !isQuizGovernedTable(tableField)) {
    return (
      <div className="cam-conditional-table" style={frameStyle}>
        {/* Hidden on a phone in Guidé, where the table draws it under its
            name (globals.css, TableErrorContext). */}
        {errorBox}
        {/* The instruction is an ⓘ on the table's question
            (TableQuestionHeading), not a line above it. */}
        <TableInstructionContext.Provider value={followUp}>
          <TableErrorContext.Provider value={cleanError}>{children}</TableErrorContext.Provider>
        </TableInstructionContext.Provider>
      </div>
    );
  }

  const question = catalog ? localized(catalog.question, locale) : null;
  return (
    <div style={frameStyle}>
      {question && (
        <p style={{ fontSize: "var(--cam-font-size-sm)", fontWeight: 600, color: "var(--cam-text)", margin: "0 0 8px", lineHeight: 1.4 }}>
          {question}
        </p>
      )}
      {errorBox}
      <p style={{ fontSize: "var(--cam-font-size-xs)", color: "var(--cam-text-muted)", margin: "0 0 12px", lineHeight: 1.5 }}>
        {locale === "en"
          ? "Answer this question in the preliminary questionnaire first: the table appears if the answer is Yes."
          : "Répondez d'abord à cette question dans le questionnaire préliminaire : le tableau s'affiche si la réponse est Oui."}
      </p>
      {onOpenScope && (
        <button
          type="button"
          onClick={onOpenScope}
          style={{
            background: "var(--cam-surface)",
            border: "1px solid var(--cam-border)",
            borderRadius: "var(--cam-radius-sm, 4px)",
            padding: "8px 18px",
            fontSize: "var(--cam-font-size-xs)",
            fontWeight: 600,
            color: "var(--cam-green)",
            cursor: "pointer",
          }}
        >
          {locale === "en" ? "Open the preliminary questionnaire" : "Ouvrir le questionnaire préliminaire"}
        </button>
      )}
    </div>
  );
}
