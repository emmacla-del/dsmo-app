// Where the phone overview's « Reprendre » goes (owner, 2026-11-29,
// phone-wizard-phase1.md screen A). Pure logic — run with
// `npm test -- phone-wizard-progress`.

import assert from "node:assert/strict";
import test from "node:test";

import { overviewRowState, resumeTarget } from "./phone-wizard-progress";
import { QUIZ_ISSUE_FIELD_ID } from "./onefop-validation";

// Section 0 and 1 hold questions, the quiz sits after section 1, sections 2
// and 3 hold tables.
const sections = [
  { fields: [{ id: "S0Q01" }, { id: "S0Q02" }] },
  { fields: [{ id: "S1Q01" }] },
  { fields: [{ id: "S21Q01", type: "table" }] },
  { fields: [{ id: "S31Q01", type: "table" }] },
];

test("nothing left to answer: « Reprendre » opens the review", () => {
  assert.deepEqual(resumeTarget([], sections, 1), { kind: "review" });
});

test("« Reprendre » opens the first unfinished cell, in the respondent's order", () => {
  const target = resumeTarget([{ fieldId: "s31q01_cadres_male" }, { fieldId: "s21q01_cadres_female_15_24" }], sections, 1);
  assert.equal(target.kind, "section");
  assert.equal(target.kind === "section" && target.index, 2);
  assert.equal(target.kind === "section" && target.issueFieldId, "s21q01_cadres_female_15_24");
});

test("the quiz comes after its section and before the tables", () => {
  assert.deepEqual(resumeTarget([{ fieldId: "s21q01_cadres_male_15_24" }, { fieldId: QUIZ_ISSUE_FIELD_ID }], sections, 1), {
    kind: "quiz",
  });
  const target = resumeTarget([{ fieldId: QUIZ_ISSUE_FIELD_ID }, { fieldId: "S1Q01" }], sections, 1);
  assert.equal(target.kind === "section" && target.index, 1);
});

test("an issue no section owns is not a place to resume", () => {
  assert.deepEqual(resumeTarget([{ fieldId: "NOWHERE" }], sections, 1), { kind: "review" });
});

test("the row « Reprendre » opens is the current one; the rest read by status", () => {
  assert.equal(overviewRowState("in-progress", true), "current");
  assert.equal(overviewRowState("complete", false), "done");
  assert.equal(overviewRowState("has-errors", false), "error");
  assert.equal(overviewRowState("not-started", false), "todo");
  assert.equal(overviewRowState("in-progress", false), "todo");
});
