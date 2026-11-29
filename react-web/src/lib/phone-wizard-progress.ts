// The phone questionnaire's overview (owner, 2026-11-29,
// phone-wizard-phase1.md screen A): which steps are done, which one is in
// hand, and where « Reprendre » goes.

import { QUIZ_ISSUE_FIELD_ID } from "./onefop-validation";
import { locateIssue, type IssueOwnerField } from "./wizard-navigation";
import { stepOrdinal, type WizardStep } from "./wizard-rail-gate";
import type { SectionProgressStatus } from "./section-progress";

/** Where « Reprendre » (and the review's « Corriger ») lands. */
export type ResumeTarget<F> =
  | { kind: "quiz" }
  | { kind: "section"; index: number; issueFieldId?: string; field?: F }
  | { kind: "review" };

/**
 * The first unanswered or refused cell of the declaration, in the order the
 * respondent meets it (the quiz sitting after its section): its step, and
 * the issue to bring into view. Nothing left to answer: the review.
 */
export function resumeTarget<F extends IssueOwnerField>(
  issues: readonly { fieldId: string }[],
  sections: readonly { fields: readonly F[] }[],
  quizAfterIndex: number | null,
): ResumeTarget<F> {
  let first: { step: WizardStep; issueFieldId?: string; field?: F } | null = null;
  for (const issue of issues) {
    let candidate: { step: WizardStep; issueFieldId?: string; field?: F };
    if (issue.fieldId === QUIZ_ISSUE_FIELD_ID) {
      candidate = { step: { kind: "quiz" } };
    } else {
      const location = locateIssue(sections, issue.fieldId);
      if (!location) continue;
      candidate = {
        step: { kind: "section", index: location.sectionIndex },
        issueFieldId: issue.fieldId,
        field: location.field,
      };
    }
    if (!first || stepOrdinal(candidate.step, quizAfterIndex) < stepOrdinal(first.step, quizAfterIndex)) {
      first = candidate;
    }
  }
  if (!first) return { kind: "review" };
  if (first.step.kind === "quiz") return { kind: "quiz" };
  return { kind: "section", index: first.step.index, issueFieldId: first.issueFieldId, field: first.field };
}

/** A step row of the overview, as drawn. */
export type OverviewRowState = "done" | "current" | "todo" | "error";

/**
 * How a step's row reads: done once complete; the one « Reprendre » opens
 * is current; a step with a wrong value is to correct; the rest to do.
 */
export function overviewRowState(status: SectionProgressStatus, isResumeStep: boolean): OverviewRowState {
  if (isResumeStep) return "current";
  if (status === "complete") return "done";
  if (status === "has-errors") return "error";
  return "todo";
}
