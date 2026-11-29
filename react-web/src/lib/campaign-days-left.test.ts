import { test } from "node:test";
import assert from "node:assert/strict";
import { daysLeftToFile } from "./campaign-days-left";

test("days left count calendar days, the last day being 0", () => {
  const now = new Date(2026, 10, 28, 18, 30); // 28 November 2026, evening
  assert.equal(daysLeftToFile(new Date(2026, 11, 31, 12).toISOString(), now), 33);
  assert.equal(daysLeftToFile(new Date(2026, 10, 29, 8).toISOString(), now), 1);
  // Later the same day, or earlier the same day: still the last day.
  assert.equal(daysLeftToFile(new Date(2026, 10, 28, 23, 59).toISOString(), now), 0);
  assert.equal(daysLeftToFile(new Date(2026, 10, 28, 9).toISOString(), now), 0);
});

test("no count once the deadline has passed, or without one", () => {
  const now = new Date(2026, 10, 28, 9);
  assert.equal(daysLeftToFile(new Date(2026, 10, 27, 23).toISOString(), now), null);
  assert.equal(daysLeftToFile(null, now), null);
  assert.equal(daysLeftToFile(undefined, now), null);
  assert.equal(daysLeftToFile("not a date", now), null);
});
