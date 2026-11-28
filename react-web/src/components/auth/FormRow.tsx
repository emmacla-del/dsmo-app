import type { ReactNode } from "react";

// How much of the form's two-column row a field takes (globals.css; owner's
// design, 2026-11-25). On a narrow form every field is the full width.
//
//   half   one column: a person's first and last name
//   short  one column: phone, year, capital, any count
//   medium one column: NIU, CNPS, registration numbers
//   full   both columns: addresses, emails, missions, selects, passwords
//
// The three one-column sizes differ only in what they say about the answer.
export type FieldSize = "half" | "short" | "medium" | "full";

const SIZE_CLASS: Record<FieldSize, string> = {
  half: "field--half",
  short: "field--short",
  medium: "field--medium",
  full: "",
};

// The single label/field layout for the registration wizard's sections.
//
// Layout lives in CSS (.field in globals.css): the label above its control,
// left-aligned, and the hint directly under the control. Two short fields
// share a row where they fit (owner's design, 2026-11-25, replacing the one
// column of 2026-10-10); a right-aligned label column stays ruled out.
// Nothing here measures anything -- no window.innerWidth, no ResizeObserver.
//
// No required marker (owner, 2026-10-15): every field is required unless
// its label says "(facultatif)", so a red star on most labels repeated what
// the exception already tells. Required-ness stays on the control as
// aria-required, which the caller owns since the control is passed in as
// children; `required` is still accepted so call sites say it out loud.
//
// `hint` renders directly under the input, never between the label and the
// control. It is kept for what the respondent needs to answer correctly --
// the shape a number takes, where to find it, what the address is used for
// -- never for a sentence that repeats the label.
//
// Optionality is said in the label, by a muted "(facultatif)" after the
// name (optionalLabel), the one place that is always read.
export function FormRow({
  htmlFor,
  label,
  optionalLabel,
  hint,
  hintId,
  error,
  size = "full",
  labelPrefix,
  labelId,
  gated = false,
  children,
}: {
  // The id of the control this row labels. A row whose label points at
  // nothing is the accessibility bug this component exists to prevent; rows
  // whose control is a group rather than a single element (none today) would
  // pass labelId instead.
  htmlFor?: string;
  label: string;
  required?: boolean;
  // The word for "optional" in the active language; shown after the label
  // in parentheses. Omit on required fields.
  optionalLabel?: string;
  // A status the respondent must read (a department with no arrondissement),
  // or the format or source of the answer.
  hint?: string;
  // The hint's id, for the control's aria-describedby (the caller owns the
  // control, so it owns the reference too).
  hintId?: string;
  // What is wrong with the answer, under the control: missing after
  // Continuer, or in the wrong shape once the field has been left.
  error?: ReactNode;
  //
  // How much of the row the field takes (FieldSize above).
  size?: FieldSize;
  // Decoration before the label text -- the location step's cascade arrow.
  // Decorative only, so the caller is expected to mark it aria-hidden.
  labelPrefix?: ReactNode;
  labelId?: string;
  // True while the field's own precondition is unmet (a cascade select whose
  // parent is still unanswered). Greys the label to match the disabled
  // control, without touching the control's own disabled state.
  gated?: boolean;
  children: ReactNode;
}) {
  return (
    <div className={["field", gated ? "field--gated" : "", SIZE_CLASS[size]].filter(Boolean).join(" ")}>
      <label htmlFor={htmlFor} id={labelId}>
        {labelPrefix}
        {label}
        {optionalLabel && <span className="field-optional-mark"> ({optionalLabel})</span>}
      </label>
      {children}
      {/* While an error shows, it carries the rule; the hint would say it twice. */}
      {hint && !error && (
        <p className="field-hint" id={hintId}>
          {hint}
        </p>
      )}
      {error}
    </div>
  );
}
