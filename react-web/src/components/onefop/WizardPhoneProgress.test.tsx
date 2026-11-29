import { renderWithProviders, screen } from "@/test/render";
import { test } from "node:test";
import assert from "node:assert/strict";
import { WizardPhoneProgress } from "./WizardPhoneProgress";

// Owner, 2026-11-28: on a phone a Modern Jobs section opens under a progress
// card, as in the Flutter wizard — « Étape n sur N », one segment per section,
// and the whole card opens the « Sommaire » sheet.
test("the phone progress card counts steps from 1, colours each section and opens the sheet", () => {
  let opened = 0;
  renderWithProviders(
    <WizardPhoneProgress
      current={2}
      statuses={["complete", "has-errors", "in-progress", "not-started"]}
      sectionName="Section 2. Emplois"
      onOpen={() => { opened += 1; }}
    />,
  );
  const card = screen.getByRole("button", { name: "Étape 3 sur 4, Section 2. Emplois. Ouvrir le sommaire" });
  assert.ok(screen.getByText("Étape 3 sur 4"));
  assert.ok(screen.getByText("Sommaire"));

  const segments = [...document.querySelectorAll(".cam-phone-progress-bar > span")] as HTMLElement[];
  assert.deepEqual(
    segments.map((s) => s.dataset.status),
    ["complete", "has-errors", "current", "not-started"],
  );
  assert.equal(segments[0].style.background, "var(--cam-green)");
  assert.equal(segments[1].style.background, "var(--cam-error)");
  assert.equal(segments[2].style.background, "var(--cam-green-dark)");
  assert.equal(segments[3].style.background, "var(--cam-border)");

  card.click();
  assert.equal(opened, 1);
});
