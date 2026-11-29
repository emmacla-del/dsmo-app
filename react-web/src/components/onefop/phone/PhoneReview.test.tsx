import { renderWithProviders, screen, within } from "@/test/render";
import { test } from "node:test";
import assert from "node:assert/strict";
import { PhoneReview, type PhoneReviewRow } from "./PhoneReview";

// « Vérifier et déposer » on a phone (owner, 2026-11-29,
// docs/design/phone-wizard-phase1.md J).

function review(over: Partial<Parameters<typeof PhoneReview>[0]> = {}, opened: string[] = []) {
  const rows: PhoneReviewRow[] = [
    { key: "s0", title: "Identification du répondant", missing: 0, onComplete: () => opened.push("s0") },
    { key: "s2", title: "Emploi et travail", missing: 3, onComplete: () => opened.push("s2") },
  ];
  return renderWithProviders(
    <PhoneReview
      remaining={3}
      rows={rows}
      summaryId="sum"
      summaryTitleId="sum-title"
      onSubmit={() => opened.push("submit")}
      onPreviewPdf={() => opened.push("pdf")}
      {...over}
    />,
  );
}

test("the summary says how many answers are left, and a complete step says so", () => {
  review();
  assert.ok(screen.getByRole("heading", { name: "Encore 3 réponses" }));
  assert.ok(screen.getByText("Complétez-les, puis vous pourrez déposer."));
  const steps = screen.getByRole("list", { name: /étapes/i });
  assert.ok(within(steps).getByText("Complet"));
  assert.ok(within(steps).getByText("3 réponses à compléter"));
});

test("« Compléter » opens that step's first missing cell, and only a step with gaps has one", async () => {
  const opened: string[] = [];
  const { user } = review({}, opened);
  const links = screen.getAllByRole("button", { name: /Compléter/ });
  assert.equal(links.length, 1);
  await user.click(links[0]);
  assert.deepEqual(opened, ["s2"]);
});

test("filing is never disabled while answers are missing; the eye opens the official copy", async () => {
  const opened: string[] = [];
  const { user } = review({}, opened);
  const file = screen.getByRole("button", { name: "Déposer le questionnaire" });
  assert.equal((file as HTMLButtonElement).disabled, false);
  await user.click(file);
  await user.click(screen.getByRole("button", { name: "Voir la copie officielle (PDF)" }));
  assert.deepEqual(opened, ["submit", "pdf"]);
});

test("nothing left: the summary turns complete", () => {
  review({ remaining: 0, rows: [{ key: "s0", title: "Identification", missing: 0, onComplete: () => {} }] });
  assert.ok(screen.getByRole("heading", { name: "Tout est complet" }));
  assert.equal(document.getElementById("sum")?.getAttribute("data-state"), "complete");
});

test("a file sent back for correction is filed again with « Renvoyer au MINEFOP »", () => {
  review({ correction: true });
  assert.ok(screen.getByRole("button", { name: "Renvoyer au MINEFOP" }));
});
