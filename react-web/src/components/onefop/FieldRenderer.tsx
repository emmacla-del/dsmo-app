"use client";

import { useLocale, useTranslations } from "next-intl";
import type { FormData, OnefopField } from "@/lib/onefop-schema";
import { localized } from "@/lib/onefop-schema";
import { questionCodeText, splitQuestionCode } from "@/lib/question-code";
import { AnyTableRenderer } from "./AnyTableRenderer";
import { FieldControl } from "./FieldControl";
import { isFromAccount, useAccountPrefill } from "@/lib/account-prefill";
import { QuestionField, questionErrorStyle, questionLabelStyle } from "./QuestionField";
import { CoherenceFieldNote } from "./coherence/Coherence";
import { InfoTooltip } from "./ui/InfoTooltip";
import { CodedLabel } from "./ui/QuestionCode";
import { OptionalSuffix } from "./ui/OptionalSuffix";
import { getModernJobsTooltip } from "./modern-jobs-tooltips";
import { ConditionalTable } from "@/components/modern-jobs/conditional/ConditionalTable";
import { tableHasGateway } from "@/components/modern-jobs/conditional/gateway-catalog";

import { extractCleanErrorMessage } from "@/lib/onefop-validation";
import { ppFieldLabel, ppNatureKindOf } from "@/lib/pp-nature-wording";

/** Question text: the --cam-question-* tokens every respondent form shares
 *  (15px medium); answers are --cam-answer-size (14px), hints 12px. */
const labelStyle = questionLabelStyle;

const wrapperStyle: React.CSSProperties = {
  marginBottom: "var(--cam-form-gap)",
};

const hintStyle: React.CSSProperties = {
  fontSize: "var(--cam-microcopy-size)",
  color: "var(--cam-text-muted)",
  margin: "var(--cam-space-1) 0 0",
};

const selectAllHintStyle: React.CSSProperties = {
  fontSize: "var(--cam-microcopy-size)",
  color: "var(--cam-text-muted)",
  fontStyle: "italic",
  margin: "0 0 var(--cam-space-2)",
};

const errorTextStyle: React.CSSProperties = {
  ...questionErrorStyle,
  margin: "var(--cam-space-1, 4px) 0 0",
};

const secondaryLabelStyle: React.CSSProperties = {
  display: "block",
  fontSize: "var(--cam-font-size-sm)",
  fontWeight: "var(--cam-font-weight-medium)",
  color: "var(--cam-text-muted)",
  marginTop: 2,
};

/** Strips a schema hint's own bilingual lead-in ("Ex:"/"Ex :"/"E.g."/"E.g:")
 * so Section 0 can show one consistent "Exemple :" / "Example:" prefix instead
 * of doubling up ("Exemple : E.g. Jean Dupont"). The French hints
 * use a colon ("Ex:"); the English ones don't ("E.g. Jean Dupont") — the
 * colon is optional in both so both lead-ins actually match. Schema content
 * itself is untouched — this only affects how the string is displayed. */
function stripExampleLeadIn(text: string): string {
  return text.replace(/^\s*(ex\.?|e\.g\.?)\s*:?\s*/i, "");
}

interface FieldRendererProps {
  field: OnefopField;
  value: unknown;
  // Full flat form-data map — only tables need this (a table's cells live
  // as many separate keys in the same shared map, not under field.id
  // itself); every other field type only ever reads its own `value`.
  data: FormData;
  onChange: (fieldId: string, value: unknown) => void;
  /** Parent section's id — determines whether the official paper question
   * code prefixes the label (see fieldDisplayLabel/isSimpleSection). */
  sectionId: string;
  /** Entity type being declared (enterprise, projectProgram, administration, etc.) */
  entityType?: string;
  /** Tighter spacing for a field rendered inside a paired 2-per-row slot
   * (see pairShortFields in SectionRenderer.tsx) — same control, just no
   * bottom margin of its own since the row itself carries that. */
  noBottomMargin?: boolean;
  /** Caps the input's width (e.g. a 4-digit year) without narrowing the
   * question label above it, so short inputs never force the label to wrap. */
  controlMaxWidth?: number;
  /** This field's current validation message, if any — the field-level
   * half of the error-summary pattern (the wizard's validation summary card is the
   * top-of-form half). Undefined/omitted renders the field exactly as
   * before this existed. */
  errorMessage?: string;
  /** Called on blur — Section 0 uses this to reveal `errorMessage` only
   * once the user has actually left the field (see SectionRenderer). */
  onFieldTouch?: (fieldId: string) => void;
  onAdvanceTable?: () => void;
  onPreviousTable?: () => void;
  autoFocusFirstCell?: boolean;
  onOpenScope?: () => void;
  entryMode?: "grid" | "guided";
  /** False when the section shows one shared Tableau/Guidé switch instead of one per table. */
  showTableModeToggle?: boolean;
  onEntryModeChange?: (mode: "grid" | "guided") => void;
  attemptedContinue?: boolean;
}

/**
 * Block layout for Simple/Wizard mode: label (+ legend for radio/checkbox
 * groups) above the control, hint text below. The control itself — every
 * type switch — lives in FieldControl, shared with Tableur mode's dense row
 * layout, so the two presentation modes never duplicate that logic.
 */
export function FieldRenderer({
  field,
  value,
  data,
  onChange,
  sectionId,
  entityType,
  noBottomMargin = false,
  controlMaxWidth,
  errorMessage,
  onFieldTouch,
  onAdvanceTable,
  onPreviousTable,
  autoFocusFirstCell,
  onOpenScope,
  entryMode,
  showTableModeToggle = true,
  onEntryModeChange,
  attemptedContinue = false,
}: FieldRendererProps) {
  const t = useTranslations();
  const locale = (useLocale() as "fr" | "en") || "fr";
  // Respondent Identification (Section 0): a restrained government-
  // declaration treatment for its label/required-marker/hint — every other
  // section keeps the exact rendering below unchanged. See SectionRenderer's
  // matching section0 branch for the card treatment.
  const isRespondentSection = sectionId === "section0";
  const accountPrefill = useAccountPrefill();

  // S0Q02 names the organisation the respondent works in. ModernJobsWizard
  // (the only renderer of Section 0) passes the schema entity key; without
  // it the generic "établissement" wording stays.
  const resolvedEntityType = entityType;

  const respondentFunctionLabels: Record<string, { fr: string; en: string }> = {
    projectProgram: { fr: "Fonction / Titre dans le projet", en: "Function / Title in the project" },
    administration: { fr: "Fonction / Titre dans l'administration", en: "Function / Title in the administration" },
    ong: { fr: "Fonction / Titre dans l'ONG", en: "Function / Title in the NGO" },
    cooperative: { fr: "Fonction / Titre dans la coopérative", en: "Function / Title in the cooperative" },
    ctd: { fr: "Fonction / Titre dans la collectivité", en: "Function / Title in the local authority" },
  };

  /**
   * Section 0's two example values, per form. Each form already had a label of
   * its own and then the enterprise's examples underneath — « ex. Directeur
   * des Ressources Humaines » and « ex. contact@entreprise.com » — so a
   * commune's respondent was given a DRH as the example of their own job
   * title. Same five keys as respondentFunctionLabels above; the enterprise
   * keeps the unsuffixed pair, which is its own wording.
   */
  const respondentPlaceholderSuffix: Record<string, string> = {
    projectProgram: "Project",
    administration: "Administration",
    ong: "Ong",
    cooperative: "Cooperative",
    ctd: "Ctd",
  };

  const respondentLabels: Record<string, { fr: string; en: string }> = {
    S0Q01: { fr: "Nom et prénom(s) du répondant", en: "Respondent's full name" },
    S0Q02:
      (resolvedEntityType ? respondentFunctionLabels[resolvedEntityType] : undefined) ?? {
        fr: "Fonction / Titre dans l'établissement",
        en: "Function / Title in the establishment",
      },
    S0Q03_TEL1: { fr: "Numéro de téléphone principal", en: "Primary phone number" },
    S0Q03_TEL2: { fr: "Numéro de téléphone secondaire", en: "Secondary phone number" },
    S0Q03_EMAIL: { fr: "Adresse email professionnelle", en: "Professional email address" },
  };

  // The project form names the body PP_S1Q01 says this is — « Nom du
  // programme », « Fonction / Titre dans la structure » (pp-nature-wording.ts).
  const ppLabel =
    resolvedEntityType === "projectProgram"
      ? ppFieldLabel(field.id, ppNatureKindOf(data), locale)
      : null;
  const rawLabel =
    ppLabel ??
    (isRespondentSection
      ? (respondentLabels[field.id]?.[locale] ?? localized(field.label, locale))
      : localized(field.label, locale));
  // A question shows its form number as a badge when it has one (see
  // CodedLabel); an internal code such as S0Q01 is never shown (§8).
  // `label` stays plain text for aria-labels, by the same rule.
  const coded = splitQuestionCode(field.paperCode, rawLabel);
  const label = questionCodeText(coded.code, coded.text);
  const secondaryLabel = isRespondentSection ? null : null;
  const rawHint = localized(field.hint, locale);
  const hint = isRespondentSection && rawHint
    ? t("fieldRenderer.exampleHint", { example: stripExampleLeadIn(rawHint) })
    : rawHint;
  // Side-by-side fields (noBottomMargin) lay out on the parent grid's rows via
  // CSS subgrid — label / control / messages — so the inputs of a row always
  // line up even when one question wraps onto two lines or shows an error.
  const ownWrapperStyle: React.CSSProperties = noBottomMargin
    ? { display: "grid", gridTemplateRows: "subgrid", gridRow: "span 3", rowGap: 0, marginBottom: 0, minWidth: 0 }
    : wrapperStyle;
  const hasError = !!errorMessage;
  const cleanMessage = hasError ? extractCleanErrorMessage(errorMessage) : "";
  const errorId = hasError ? `${field.id}-error` : undefined;

  // Tables governed by the preliminary quiz appear only after its "Oui"
  // (ConditionalTable). Project/Program tables and other ungated matrices
  // render directly.
  if (field.type === "table" || field.type === "repeating_table") {
    const gated = tableHasGateway(field);
    const table = (
      <AnyTableRenderer
        field={field}
        data={data}
        onChange={onChange}
        followUp={gated}
        onAdvanceTable={onAdvanceTable}
        onPreviousTable={onPreviousTable}
        autoFocusFirstCell={autoFocusFirstCell}
        onOpenScope={onOpenScope}
        mode={entryMode}
        showModeToggle={showTableModeToggle}
        onModeChange={onEntryModeChange}
        attemptedContinue={attemptedContinue}
      />
    );
    if (!gated) return table;
    return (
      <ConditionalTable
        tableField={field}
        data={data}
        onChange={onChange}
        locale={locale}
        errorMessage={errorMessage}
        onOpenScope={onOpenScope}
      >
        {table}
      </ConditionalTable>
    );
  }

  // By field id and form, never by paper code: every form numbers its
  // Section 1 questions S1Q01, S1Q10, S1Q11, so a paper-code fallback served
  // the enterprise's definitions on whatever question carried the same
  // number elsewhere (see modern-jobs-tooltips.ts).
  const tooltip = getModernJobsTooltip(field.id, resolvedEntityType);
  const tooltipText = tooltip ? (locale === "en" ? tooltip.en : tooltip.fr) : null;

  // Radio/checkbox fields are never in a short-pairable pair (see
  // isShortPairable in SectionRenderer.tsx — only text/number/email/tel
  // qualify), so noBottomMargin never applies to either branch below;
  // both keep their original fixed zero margin.
  if (field.type === "radio" && field.options) {
    return (
      <fieldset style={{ ...wrapperStyle, border: "none", padding: 0, margin: 0 }}>
        <legend style={{ ...labelStyle, display: "flex", alignItems: "center", gap: 6, flexWrap: "wrap" }}>
          <span><CodedLabel code={coded.code} text={coded.text} /></span>
          <OptionalSuffix field={field} />
          {tooltip && <InfoTooltip content={tooltipText ?? tooltip.fr} />}
        </legend>
        <FieldControl field={field} value={value} onChange={onChange} hasError={hasError} locale={locale} />
        {hasError && (
          <p id={errorId} role="alert" className="cam-field-error" style={errorTextStyle}>
            {cleanMessage}
          </p>
        )}
        {hint && <p style={hintStyle}>{hint}</p>}
      </fieldset>
    );
  }

  // Grouped like radio (a <fieldset>/<legend>, not a single labeled
  // control) since a checkbox field is several controls, not one — mirrors
  // CheckboxGroupField's own "Select all that apply" helper text
  // (onefop_form_widgets.dart).
  if (field.type === "checkbox" && field.options) {
    return (
      <fieldset style={{ ...wrapperStyle, border: "none", padding: 0, margin: 0 }}>
        <legend style={{ ...labelStyle, display: "flex", alignItems: "center", gap: 6, flexWrap: "wrap" }}>
          <span><CodedLabel code={coded.code} text={coded.text} /></span>
          <OptionalSuffix field={field} />
          {tooltip && <InfoTooltip content={tooltipText ?? tooltip.fr} ariaLabel={label} />}
        </legend>
        <p style={selectAllHintStyle}>{t("fieldRenderer.selectAllApply")}</p>
        <FieldControl field={field} value={value} onChange={onChange} hasError={hasError} locale={locale} />
        {hasError && (
          <p id={errorId} role="alert" className="cam-field-error" style={errorTextStyle}>
            {cleanMessage}
          </p>
        )}
        {hint && <p style={hintStyle}>{hint}</p>}
      </fieldset>
    );
  }

  const isRespondentTel = isRespondentSection && field.type === "tel";
  const fromAccount = isRespondentSection && isFromAccount(field.id, value, accountPrefill);

  const computedPlaceholder = (() => {
    if (isRespondentSection) {
      if (field.id === "S0Q01") return t("fieldRenderer.placeholderName");
      // A programme's or a supervised structure's respondent gets their own
      // example, not a project coordinator's.
      const ppKind = resolvedEntityType === "projectProgram" ? ppNatureKindOf(data) : null;
      const suffix =
        ppKind === "programme"
          ? "Programme"
          : ppKind === "structure"
            ? "Structure"
            : (resolvedEntityType && respondentPlaceholderSuffix[resolvedEntityType]) || "";
      if (field.id === "S0Q02") return t(`fieldRenderer.placeholderJobTitle${suffix}`);
      if (field.id === "S0Q03_TEL1") return t("fieldRenderer.example", { example: "677 12 34 56" });
      if (field.id === "S0Q03_TEL2") return t("fieldRenderer.example", { example: "699 12 34 56" });
      if (field.id === "S0Q03_EMAIL") return t(`fieldRenderer.placeholderEmail${suffix}`);
    }
    if (rawHint) {
      const stripped = stripExampleLeadIn(rawHint);
      return t("fieldRenderer.example", { example: stripped });
    }
    const idLower = field.id.toLowerCase();
    if (idLower.includes("name") || idLower.includes("nom")) return t("fieldRenderer.placeholderName");
    if (idLower.includes("function") || idLower.includes("fonction") || idLower.includes("title") || idLower.includes("titre")) {
      return t("fieldRenderer.placeholderJobTitle");
    }
    if ((idLower.includes("sec") || idLower.includes("2")) && (idLower.includes("phone") || idLower.includes("tel"))) return t("fieldRenderer.example", { example: "699 12 34 56" });
    if (idLower.includes("phone") || idLower.includes("tel")) return t("fieldRenderer.example", { example: "677 12 34 56" });
    if (idLower.includes("email") || idLower.includes("mail")) return t("fieldRenderer.placeholderEmail");
    return undefined;
  })();

  return (
    <QuestionField
      fieldId={field.id}
      wrapperStyle={ownWrapperStyle}
      labelWrapperStyle={{ marginBottom: "var(--cam-space-2, 8px)", alignSelf: noBottomMargin ? "end" : undefined }}
      labelStyle={{ ...labelStyle, marginBottom: 0, display: "inline" }}
      label={
        <>
          <span><CodedLabel code={coded.code} text={coded.text} /></span>
          <OptionalSuffix field={field} />
          {tooltip && (
            <span style={{ display: "inline-flex", verticalAlign: "middle", marginLeft: 6 }}>
              <InfoTooltip content={tooltipText ?? tooltip.fr} ariaLabel={label} />
            </span>
          )}
        </>
      }
      labelBelow={secondaryLabel && secondaryLabel !== label ? <span style={secondaryLabelStyle}>{secondaryLabel}</span> : undefined}
      errorId={errorId}
      errorMessage={hasError ? cleanMessage : undefined}
      errorStyle={errorTextStyle}
      messageWrapperStyle={noBottomMargin ? { contain: "inline-size" } : undefined}
      afterControl={(
        <>
          {/* Phones only (globals.css): a respondent's phone number is typed
              without +237, and a value still as the account gave it says so
              (owner, 2026-11-29, phone-wizard-phase1.md screen B). */}
          {isRespondentTel && <p className="cam-phone-only cam-tel-helper">{t("phoneWizard.telHelper")}</p>}
          {fromAccount && <span className="cam-phone-only cam-prefill-pill">{t("phoneWizard.fromAccount")}</span>}
          {/* In a side-by-side row, messages wrap to the column instead of widening it. */}
          {!isRespondentSection && hint && !/^\s*(ex\.?|e\.g\.?)\s*:?\s/i.test(hint) && <p style={hintStyle}>{hint}</p>}
          <CoherenceFieldNote fieldId={field.id} />
        </>
      )}
    >
      <div
        className={isRespondentTel ? "cam-tel-field" : undefined}
        style={controlMaxWidth ? { width: controlMaxWidth, maxWidth: "100%" } : undefined}
      >
        {isRespondentTel && (
          <span className="cam-phone-only cam-tel-prefix" aria-hidden="true">
            <svg width="18" height="12" viewBox="0 0 18 12">
              <rect width="6" height="12" fill="var(--cam-flag-green)" />
              <rect x="6" width="6" height="12" fill="var(--cam-flag-red)" />
              <rect x="12" width="6" height="12" fill="var(--cam-flag-yellow)" />
            </svg>
            +237
          </span>
        )}
        <FieldControl
          locale={locale}
          field={field}
          value={value}
          onChange={onChange}
          placeholder={computedPlaceholder}
          hasError={hasError}
          onFieldTouch={onFieldTouch}
        />
      </div>
    </QuestionField>
  );
}
