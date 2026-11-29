import { renderWithProviders, screen, act } from "@/test/render";
import { test } from "node:test";
import assert from "node:assert/strict";
import { EventFactInterview } from "./ScopeConfigurationWizard";
import { schemaEntity } from "@/test/schema";

// The preliminary questions on a phone (owner, 2026-11-29,
// phone-wizard-phase1.md screen C): the theme in hand is reported for the
// top bar, Oui / Non stay a radio group and the follow-ups checkboxes.

function quiz(data: Record<string, unknown> = {}) {
  const themes: ({ index: number; total: number } | null)[] = [];
  const view = renderWithProviders(
    <EventFactInterview
      entity={schemaEntity("enterprise")}
      data={data}
      onChange={() => {}}
      onComplete={() => {}}
      onBack={() => {}}
      onThemeChange={(t) => themes.push(t)}
    />,
  );
  return { ...view, themes };
}

test("the quiz reports « thème n sur N » over the themes this form asks", async () => {
  const { themes } = quiz();
  await act(async () => {});
  const last = themes.at(-1);
  assert.ok(last);
  assert.equal(last.index, 1);
  assert.ok(last.total >= 2);
});

test("Oui / Non are still radios, and a theme's follow-ups still checkboxes", async () => {
  const { user } = quiz();
  await act(async () => {});
  const yes = screen.getAllByRole("radio")[0];
  assert.ok(yes.closest(".cam-quiz-yesno"));
  // Oui opens the theme's first follow-up.
  await user.click(yes);
  const boxes = screen.getAllByRole("checkbox");
  assert.ok(boxes.length > 0);
  assert.ok(boxes[0].closest(".cam-quiz-chips"));
});

test("Previous keeps its name when it is drawn as an arrow alone", async () => {
  quiz();
  await act(async () => {});
  assert.ok(screen.getByRole("button", { name: "Précédent" }));
});
