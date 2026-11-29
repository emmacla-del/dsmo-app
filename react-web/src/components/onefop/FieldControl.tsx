"use client";

import { useTranslations } from "next-intl";
import type { ReactNode } from "react";
import type { OnefopField } from "@/lib/onefop-schema";
import { bilingual, localized, type LocalizedText } from "@/lib/onefop-schema";
import { RadioGroup } from "./form/Radio";
import { CheckboxGroup } from "./form/Checkbox";
import { isOptionalField, isYearField } from "@/lib/onefop-validation";
import { yearOptions } from "@/lib/year-options";

/** What the browser may offer from the respondent's own saved details, so a
 * phone fills them in with one tap. The respondent's own fields only: never
 * the establishment's, and never another person's (VT1_16). 2026-11-29. */
const RESPONDENT_AUTOCOMPLETE: Record<string, string> = {
  S0Q01: "name",
  S0Q02: "organization-title",
  S0Q03_TEL1: "tel-national",
  S0Q03_TEL2: "tel-national",
  S0Q03_EMAIL: "email",
  VT1_15_NAME: "name",
  VT1_15_FUNCTION: "organization-title",
  VT1_15_TEL1: "tel-national",
  VT1_15_EMAIL: "email",
};

/**
 * The bare input control for a non-table field — no label, no wrapper, no
 * hint text. Extracted out of FieldRenderer so both the block layout
 * (Simple/Wizard) and the dense row layout (Tableur) render the exact same
 * type-dispatch logic instead of two copies of it — the presentation
 * modes must not duplicate field behavior, only how it's laid out.
 */
interface FieldControlProps {
  field: OnefopField;
  value: unknown;
  onChange: (fieldId: string, value: unknown) => void;
  placeholder?: string;
  /** Tighter height for dense table-row usage (Tableur mode). */
  compact?: boolean;
  /** True when this field currently has a validation issue — red border +
   * aria-invalid, matching the field-level half of the error-summary
   * pattern (the summary itself is the wizard's validation summary card). */
  hasError?: boolean;
  /** Called on blur, for callers (Section 0's FieldRenderer branch) that
   * defer showing `hasError`/the error message until the field has
   * actually been left once. Wired only on the plain text/tel/email/date
   * input below — every other control type is unaffected. */
  onFieldTouch?: (fieldId: string) => void;
  /** Active language for option labels. When omitted (Tableur's dense
   * official-form view), options keep the bilingual "FR/ EN" rendering. */
  locale?: "fr" | "en";
  describedBy?: string;
  required?: boolean;
  readOnly?: boolean;
  /** Override HTML type for entity-specific text fields that store a date as text. */
  inputType?: "text" | "email" | "tel" | "date" | "number";
  maxWidth?: string;
  textareaRows?: number;
  textareaMinHeight?: number;
  /** Select prompt and decoration can match an entity's established select treatment. */
  selectPlaceholder?: string;
  hideSelectPlaceholder?: boolean;
  decoratedSelect?: boolean;
}

export function FieldControl({
  field,
  value,
  onChange,
  placeholder,
  compact = false,
  hasError = false,
  onFieldTouch,
  locale,
  describedBy,
  required: requiredProp,
  readOnly = false,
  inputType,
  maxWidth,
  textareaRows,
  textareaMinHeight,
  selectPlaceholder,
  hideSelectPlaceholder = false,
  decoratedSelect = false,
}: FieldControlProps) {
  const t = useTranslations();
  // Exposed as aria-required only: the wizard's own validation decides what
  // blocks, so no native `required` (and its browser tooltip) is set.
  const required = requiredProp ?? !isOptionalField(field);
  const optionLabel = (text: LocalizedText | null) => (locale ? localized(text, locale) : bilingual(text));
  // Height, border, radius and type come from .sovereign-text-input /
  // .sovereign-select (globals.css). Only the dense Tableur row overrides.
  const compactStyle: React.CSSProperties | undefined = compact
    ? { height: 30, padding: "0 var(--cam-space-2)", fontSize: "var(--cam-font-size-xs)" }
    : undefined;
  const renderSelect = (options: { value: string; label: ReactNode }[], selected: unknown, emptyText: string) => {
    const select = (
      <select
        id={field.id}
        name={field.id}
        aria-describedby={describedBy}
        aria-invalid={hasError || undefined}
        aria-required={required || undefined}
        aria-readonly={readOnly || undefined}
        className={`sovereign-select ${hasError ? "has-error" : ""}`}
        style={{
          ...compactStyle,
          maxWidth: decoratedSelect ? undefined : maxWidth,
          width: decoratedSelect ? "100%" : undefined,
          paddingRight: decoratedSelect ? "var(--cam-space-6)" : undefined,
          appearance: decoratedSelect ? "none" : undefined,
          WebkitAppearance: decoratedSelect ? "none" : undefined,
          cursor: decoratedSelect ? "pointer" : undefined,
          color: decoratedSelect ? (selected ? "var(--cam-text)" : "var(--cam-text-muted)") : undefined,
        }}
        value={selected == null ? "" : String(selected)}
        onChange={(e) => onChange(field.id, e.target.value)}
        onBlur={onFieldTouch ? () => onFieldTouch(field.id) : undefined}
      >
        <option value="" disabled hidden={hideSelectPlaceholder}>
          {emptyText}
        </option>
        {options.map((option) => (
          <option key={option.value} value={option.value}>
            {option.label}
          </option>
        ))}
      </select>
    );
    if (!decoratedSelect) return select;
    return (
      <div style={{ position: "relative", maxWidth }}>
        {select}
        <span aria-hidden="true" style={{ position: "absolute", right: 14, top: "50%", transform: "translateY(-50%)", pointerEvents: "none", fontSize: "var(--cam-font-size-3xs)", color: "var(--cam-text-muted)" }}>
          {"\u25bc"}
        </span>
      </div>
    );
  };

  if (field.type === "radio" && field.options) {
    if (!compact) {
      // The unboxed VT radio group (CLAUDE.md §9: no boxed options). The
      // old control compared String(value), so a non-string stored value
      // still matches its option here.
      return (
        <RadioGroup
          fieldId={field.id}
          ariaLabel={optionLabel(field.label)}
          options={field.options.map((opt) => ({ value: opt.value, label: optionLabel(opt.label) }))}
          value={value == null ? value : String(value)}
          onChange={onChange}
          layout={field.options.length <= 3 ? "horizontal" : "vertical"}
          invalid={hasError}
          describedBy={describedBy}
          required={required}
        />
      );
    }

    return (
      <div
        id={field.id}
        tabIndex={-1}
        aria-invalid={hasError || undefined}
        style={{
          display: "flex",
          flexWrap: "wrap",
          gap: "var(--cam-space-3)",
          outline: "none",
          borderLeft: hasError ? "3px solid var(--cam-error)" : "3px solid transparent",
          paddingLeft: hasError ? "var(--cam-space-2)" : 0,
        }}
      >
        {field.options.map((opt) => (
          <label
            key={opt.value}
            style={{
              display: "flex",
              alignItems: "center",
              gap: "var(--cam-space-1)",
              fontSize: "var(--cam-answer-size)",
              whiteSpace: "nowrap",
            }}
          >
            <input
              type="radio"
              name={field.id}
              value={opt.value}
              checked={value === opt.value}
              onChange={() => onChange(field.id, opt.value)}
            />
            {optionLabel(opt.label)}
          </label>
        ))}
      </div>
    );
  }

  if (field.type === "checkbox" && field.options) {
    const current = Array.isArray(value) ? (value as unknown[]).map(String) : [];
    if (!compact) {
      // The unboxed VT checkbox group. It reports an empty selection as
      // undefined; the old control stored [], so the adapter keeps [].
      return (
        <CheckboxGroup
          fieldId={field.id}
          ariaLabel={optionLabel(field.label)}
          options={field.options.map((opt) => ({ value: opt.value, label: optionLabel(opt.label) }))}
          value={current}
          onChange={(id, next) => onChange(id, next ?? [])}
          columns={field.options.length > 4 ? 2 : 1}
          describedBy={describedBy}
          invalid={hasError}
        />
      );
    }
    const toggle = (optionValue: string) => {
      const next = current.includes(optionValue)
        ? current.filter((v) => v !== optionValue)
        : [...current, optionValue];
      onChange(field.id, next);
    };
    // Two columns past 4 options, matching CheckboxGroupField's own
    // >4-options-and-wide-enough split — this is a web-only layout (no
    // narrow-viewport concern the way Flutter's mobile/desktop split has),
    // so it's unconditional here rather than measured.
    const twoColumns = field.options.length > 4;
    const renderCheckboxItem = (opt: (typeof field.options)[number]) => (
      <label
        key={opt.value}
        style={{
          display: "flex",
          alignItems: "center",
          gap: "var(--cam-space-2)",
          fontSize: "var(--cam-answer-size)",
          marginBottom: compact ? 2 : "var(--cam-space-2)",
        }}
      >
        <input type="checkbox" checked={current.includes(opt.value)} onChange={() => toggle(opt.value)} />
        {optionLabel(opt.label)}
      </label>
    );
    // Same id/tabIndex-for-jump-to-field reasoning as the radio group above.
    const groupBorderStyle: React.CSSProperties = {
      outline: "none",
      borderLeft: hasError ? "3px solid var(--cam-error)" : "3px solid transparent",
      paddingLeft: hasError ? "var(--cam-space-2)" : 0,
    };
    if (!twoColumns) {
      return (
        <div id={field.id} tabIndex={-1} aria-invalid={hasError || undefined} style={groupBorderStyle}>
          {field.options.map(renderCheckboxItem)}
        </div>
      );
    }
    const mid = Math.ceil(field.options.length / 2);
    return (
      <div
        id={field.id}
        tabIndex={-1}
        aria-invalid={hasError || undefined}
        style={{ ...groupBorderStyle, display: "flex", gap: "var(--cam-space-5)" }}
      >
        <div style={{ flex: 1 }}>{field.options.slice(0, mid).map(renderCheckboxItem)}</div>
        <div style={{ flex: 1 }}>{field.options.slice(mid).map(renderCheckboxItem)}</div>
      </div>
    );
  }

  if (field.type === "select" && field.options) {
    return renderSelect(
      field.options.map((option) => ({ value: option.value, label: optionLabel(option.label) })),
      value,
      selectPlaceholder ?? t("fieldControl.emptySelectionPlaceholder"),
    );
  }

  // A year is picked from the same shared option list in every entity form.
  if (field.type === "number" && isYearField(field)) {
    return renderSelect(
      yearOptions(value).map((year) => ({ value: year, label: year })),
      value,
      selectPlaceholder ?? t("fieldControl.emptySelectionPlaceholder"),
    );
  }

  if (field.type === "textarea") {
    return (
      <textarea
        id={field.id}
        name={field.id}
        placeholder={placeholder}
        aria-describedby={describedBy}
        aria-invalid={hasError || undefined}
        aria-required={required || undefined}
        aria-readonly={readOnly || undefined}
        readOnly={readOnly}
        className={`sovereign-text-input ${hasError ? "has-error" : ""}`}
        rows={textareaRows}
        style={{ ...compactStyle, minHeight: textareaMinHeight ?? (compact ? 30 : 80), maxWidth }}
        value={(value as string) ?? ""}
        onChange={(e) => onChange(field.id, e.target.value)}
        onBlur={onFieldTouch ? () => onFieldTouch(field.id) : undefined}
      />
    );
  }

  const htmlType = inputType ?? (
    field.type === "tel" || field.type === "email" || field.type === "date"
      ? field.type
      : field.type === "number"
        ? "number"
        : "text"
  );
  // Every number field outside the tables is a whole count (workers,
  // vacancies, sites, trainees): a text field with the digits keypad, not
  // type=number, whose phone keypad offers a minus and a decimal point and
  // whose value a scroll wheel changes. Only digits are kept, as type=number
  // already refused anything else (2026-11-29).
  const isCount = htmlType === "number";

  return (
    <input
      id={field.id}
      name={field.id}
      type={isCount ? "text" : htmlType}
      // A phone number is nine digits (isValidPhone): the digits keypad.
      inputMode={isCount || htmlType === "tel" ? "numeric" : undefined}
      pattern={isCount ? "[0-9]*" : undefined}
      autoComplete={RESPONDENT_AUTOCOMPLETE[field.id] ?? (isCount ? "off" : undefined)}
      placeholder={placeholder}
      aria-required={required || undefined}
      aria-invalid={hasError || undefined}
      aria-describedby={describedBy}
      aria-readonly={readOnly || undefined}
      readOnly={readOnly}
      className={`sovereign-text-input ${hasError ? "has-error" : ""}`}
      style={{ ...compactStyle, maxWidth }}
      value={(value as string) ?? ""}
      onChange={(e) => onChange(field.id, isCount ? e.target.value.replace(/\D/g, "") : e.target.value)}
      onBlur={onFieldTouch ? () => onFieldTouch(field.id) : undefined}
    />
  );
}
