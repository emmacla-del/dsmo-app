// The phone top bar's save chip (owner, 2026-11-29, phone-wizard-phase1.md
// §3). Pure logic — run with `npm test -- save-chip-state`.

import assert from "node:assert/strict";
import test from "node:test";

import { isAnnouncedSaveState, saveChipState } from "./save-chip-state";
import { isNetworkFailure } from "./use-onefop-server-save";

const base = { online: true, serverState: "idle" as const, failedOffline: false, slowSave: false };

test("the answers kept and no failed save read « Enregistré »", () => {
  assert.equal(saveChipState(base), "saved");
  assert.equal(saveChipState({ ...base, serverState: "saved" }), "saved");
});

test("a save shows « Enregistrement… » only once it has run for a second", () => {
  assert.equal(saveChipState({ ...base, serverState: "saving" }), "saved");
  assert.equal(saveChipState({ ...base, serverState: "saving", slowSave: true }), "saving");
});

test("no network, or a save that could not reach the server, reads « Hors ligne »", () => {
  assert.equal(saveChipState({ ...base, online: false }), "offline");
  assert.equal(saveChipState({ ...base, online: false, serverState: "failed" }), "offline");
  assert.equal(saveChipState({ ...base, serverState: "failed", failedOffline: true }), "offline");
});

test("a save the server refused reads « Pas enregistré »", () => {
  assert.equal(saveChipState({ ...base, serverState: "failed" }), "failed");
});

test("only « Hors ligne » and « Pas enregistré » are announced", () => {
  assert.equal(isAnnouncedSaveState("saved"), false);
  assert.equal(isAnnouncedSaveState("saving"), false);
  assert.equal(isAnnouncedSaveState("offline"), true);
  assert.equal(isAnnouncedSaveState("failed"), true);
});

test("a request that never reached the server is a network failure", () => {
  assert.equal(isNetworkFailure({ status: 0, message: "Impossible de joindre le serveur" }), true);
  assert.equal(isNetworkFailure(new TypeError("Failed to fetch")), true);
  assert.equal(isNetworkFailure({ status: 500 }), false);
  assert.equal(isNetworkFailure({ status: 409 }), false);
  assert.equal(isNetworkFailure(new Error("no campaign period to save against")), false);
});
