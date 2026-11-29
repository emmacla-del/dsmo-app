import { renderWithProviders, screen, act, within } from "@/test/render";
import { afterEach, beforeEach, test } from "node:test";
import assert from "node:assert/strict";
import { PhoneTopBar, type PhoneSaveStatus } from "./PhoneTopBar";
import { PhoneOverview, type OverviewRow } from "./PhoneOverview";
import { WizardShell } from "../WizardShell";
import { schemaEntity } from "@/test/schema";

// The phone questionnaire's top bar and overview (owner, 2026-11-29,
// docs/design/phone-wizard-phase1.md, screen A and §3).

const realWidth = window.innerWidth;
function setWidth(width: number) {
  Object.defineProperty(window, "innerWidth", { configurable: true, writable: true, value: width });
}
beforeEach(() => {
  sessionStorage.clear();
  localStorage.clear();
});
afterEach(() => setWidth(realWidth));

function bar(saveStatus?: PhoneSaveStatus, onClose = () => {}) {
  return renderWithProviders(
    <PhoneTopBar
      stepLine="Étape 3 sur 5"
      title="Emploi et travail"
      statuses={["complete", "complete", "in-progress", "not-started", "not-started"]}
      current={2}
      saveStatus={saveStatus}
      onClose={onClose}
    />,
  );
}
const status = (over: Partial<PhoneSaveStatus> = {}): PhoneSaveStatus => ({
  state: "saved",
  hasUnsavedChanges: false,
  onRetry: () => {},
  ...over,
});
const liveText = () => document.querySelector(".cam-phone-bar [role=status]")?.textContent ?? "";

test("the top bar names the step and closes back to the overview", async () => {
  let closed = 0;
  const { user } = bar(status(), () => { closed++; });
  assert.ok(screen.getByText("Étape 3 sur 5"));
  assert.ok(screen.getByText("Emploi et travail"));
  assert.equal(document.querySelectorAll(".cam-phone-bar-segments > span").length, 5);
  await user.click(screen.getByRole("button", { name: "Quitter et revenir au sommaire" }));
  assert.equal(closed, 1);
});

test("« Enregistré » is shown and not announced", () => {
  bar(status());
  assert.equal(screen.getByTestId("mj-save-chip").textContent, "Enregistré");
  assert.equal(liveText(), "");
});

test("a save the server refused reads « Pas enregistré », is announced, and retries on tap", async () => {
  let retried = 0;
  const { user } = bar(status({ state: "failed", onRetry: () => { retried++; } }));
  assert.match(liveText(), /pas été enregistrées/);
  await user.click(screen.getByRole("button", { name: "Pas enregistré. Réessayer" }));
  assert.equal(retried, 1);
});

test("a save that could not reach the server reads « Hors ligne », once with its banner", () => {
  bar(status({ state: "failed", failedOffline: true }));
  assert.equal(screen.getByTestId("mj-save-chip").textContent, "Hors ligne");
  assert.equal(liveText(), "Hors ligne");
  assert.ok(screen.getByText("Hors ligne : vos réponses sont gardées sur ce téléphone."));
});

test("no network reads « Hors ligne » whatever the last save did", async () => {
  const original = Object.getOwnPropertyDescriptor(Navigator.prototype, "onLine");
  Object.defineProperty(navigator, "onLine", { configurable: true, get: () => false });
  try {
    bar(status());
    await act(async () => {});
    assert.equal(screen.getByTestId("mj-save-chip").textContent, "Hors ligne");
  } finally {
    delete (navigator as unknown as Record<string, unknown>).onLine;
    if (original) Object.defineProperty(Navigator.prototype, "onLine", original);
  }
});

function overview(over: Partial<Parameters<typeof PhoneOverview>[0]> = {}) {
  const rows: OverviewRow[] = [
    { key: "s0", title: "Identification du répondant", statusLine: "Terminé", state: "done", numbered: true, number: 1, onOpen: () => {} },
    { key: "quiz", title: "Questions préliminaires", statusLine: "Terminé", state: "done", numbered: false, onOpen: () => {} },
    { key: "s2", title: "Emploi et travail", statusLine: "En cours", state: "current", numbered: true, number: 2, onOpen: () => {} },
  ];
  return renderWithProviders(
    <PhoneOverview
      establishmentName="Tata"
      periodName="4e trimestre 2026"
      rows={rows}
      done={1}
      total={5}
      segments={["done", "partial", "todo", "todo", "todo"]}
      saveState="saved"
      deadline={new Date(2026, 11, 31)}
      reviewOpen={false}
      onOpenReview={() => {}}
      onResume={() => {}}
      resumeCaption="Emploi et travail"
      onBack={() => {}}
      {...over}
    />,
  );
}

test("the overview counts the steps done and names the deadline", () => {
  overview();
  assert.ok(screen.getByText("Tata · 4e trimestre 2026"));
  assert.ok(screen.getByText("1 sur 5"));
  assert.ok(screen.getByText("étape terminée"));
  assert.ok(screen.getByText(/Tout est enregistré\. Échéance : 31 décembre\./));
  const current = screen.getByRole("button", { current: "step" });
  assert.match(current.textContent ?? "", /Emploi et travail/);
});

test("« Vérifier et déposer » stays shut until every step is complete", () => {
  const { unmount } = overview();
  const locked = screen.getByRole("button", { name: /Vérifier et déposer/ }) as HTMLButtonElement;
  assert.equal(locked.disabled, true);
  assert.match(locked.textContent ?? "", /Quand les 5 étapes sont terminées/);
  unmount();
  overview({ reviewOpen: true });
  assert.equal((screen.getByRole("button", { name: /Vérifier et déposer/ }) as HTMLButtonElement).disabled, false);
});

test("« Reprendre » names where it goes", async () => {
  let resumed = 0;
  const { user } = overview({ onResume: () => { resumed++; } });
  const resume = screen.getByRole("button", { name: /Reprendre/ });
  assert.match(resume.textContent ?? "", /Emploi et travail/);
  await user.click(resume);
  assert.equal(resumed, 1);
});

test("« Continuer sur ordinateur » opens a sheet with text only", async () => {
  const { user } = overview();
  await user.click(screen.getByRole("button", { name: /Continuer sur ordinateur/ }));
  const sheet = screen.getByRole("dialog", { name: "Continuer sur ordinateur" });
  assert.ok(within(sheet).getByText(/votre brouillon vous attend/));
  assert.equal(within(sheet).queryAllByRole("link").length, 0);
});

// ── In the wizard ───────────────────────────────────────────────────────
function wizard() {
  const entity = schemaEntity("enterprise");
  // One answer missing in Section 0, the respondent's identification.
  const issues = [{ fieldId: entity.sections[0].fields[0].id, message: "Champ obligatoire" }] as never;
  return renderWithProviders(<WizardShell entity={entity} data={{}} onChange={() => {}} validationIssues={issues} />, {
    queryData: [[["onefop", "active-quarter"], { code: "QUARTERLY_2026_T4_001", isOpen: true }]],
  });
}

test("on a phone the wizard opens on its overview, without the masthead", async () => {
  setWidth(375);
  wizard();
  await act(async () => {});
  assert.ok(screen.getByTestId("mj-phone-overview"));
  assert.equal(document.querySelector(".cam-masthead"), null);
  // Five steps for an enterprise (Sections 0–4); the quiz is listed, not counted.
  assert.ok(screen.getByText("0 sur 5"));
  assert.ok(screen.getByRole("button", { name: /Questions préliminaires/ }));
});

test("« Reprendre » opens the first unfinished step under the top bar, and ✕ comes back", async () => {
  setWidth(375);
  const { user } = wizard();
  await act(async () => {});
  await user.click(screen.getByRole("button", { name: /Reprendre/ }));
  assert.equal(screen.queryByTestId("mj-phone-overview"), null);
  assert.ok(screen.getByTestId("mj-phone-bar"));
  assert.ok(screen.getByText("Étape 1 sur 5"));
  assert.equal(document.querySelector(".cam-masthead"), null);
  await user.click(screen.getByRole("button", { name: "Quitter et revenir au sommaire" }));
  await act(async () => {});
  assert.ok(screen.getByTestId("mj-phone-overview"));
});

test("a wider screen keeps the masthead and opens on the form", async () => {
  setWidth(1280);
  wizard();
  await act(async () => {});
  assert.equal(screen.queryByTestId("mj-phone-overview"), null);
  assert.equal(screen.queryByTestId("mj-phone-bar"), null);
  assert.ok(document.querySelector(".cam-masthead"));
});
