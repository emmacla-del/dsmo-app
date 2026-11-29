import { test } from "node:test";
import assert from "node:assert/strict";
import { openCorrection } from "./open-correction";

const Q = "QUARTERLY_2026_T4_001";

test("a campaign file in correction is open, without a reason when the list gives none", () => {
  assert.deepEqual(openCorrection([{ status: "CORRECTION_REQUESTED", quarterCode: Q }], Q), { reason: null });
});

test("the reason is kept when the list carries it", () => {
  assert.deepEqual(
    openCorrection([{ status: "CORRECTION_REQUESTED", quarterCode: Q, rejectionReason: "  Tableau vide. " }], Q),
    { reason: "Tableau vide." },
  );
});

test("a newer file pending or endorsed closes it", () => {
  for (const status of ["PENDING_REVIEW", "APPROVED"]) {
    assert.equal(
      openCorrection([{ status: "CORRECTION_REQUESTED", quarterCode: Q }, { status, quarterCode: Q }], Q),
      null,
    );
  }
});

test("another campaign's correction, or no list, is none", () => {
  assert.equal(openCorrection([{ status: "CORRECTION_REQUESTED", quarterCode: "OTHER" }], Q), null);
  assert.equal(openCorrection(undefined, Q), null);
  assert.equal(openCorrection([{ status: "CORRECTION_REQUESTED", quarterCode: Q }], undefined), null);
});
