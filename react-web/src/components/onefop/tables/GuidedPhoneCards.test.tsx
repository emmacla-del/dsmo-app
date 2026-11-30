import { renderWithProviders, screen, act, within } from "@/test/render";
import { afterEach, beforeEach, test } from "node:test";
import assert from "node:assert/strict";
import { useState } from "react";
import { GuidedStatisticalEntry, isPhoneCardTable } from "./GuidedStatisticalEntry";
import { getModernJobsTableDefinition } from "./definitions/modernJobsTableDefinitions";
import { resolveGuidedScope } from "./resolveGuidedScope";
import { GuidedReviewGateContext, type GuidedReviewHandle } from "./GuidedReviewGate";
import { PhoneTopicChips } from "../phone/PhoneTopicChips";
import { QuestionBlock } from "../table/TableQuestionHeading";
import { schemaField } from "@/test/schema";
import { PhoneNextCaptionContext, type PhoneNextHint } from "@/lib/phone-next-caption";
import type { FormData } from "@/lib/onefop-schema";

// Phone, Guidé: entry by category (owner, 2026-11-29,
// docs/design/phone-wizard-phase1.md D and E). Same handlers, keys and
// values as one question per screen; only how the cells are reached changes.

const realMatchMedia = window.matchMedia;
beforeEach(() => {
  window.matchMedia = (query: string) =>
    ({
      matches: query.includes("max-width"),
      media: query,
      onchange: null,
      addListener() {},
      removeListener() {},
      addEventListener() {},
      removeEventListener() {},
      dispatchEvent: () => false,
    }) as MediaQueryList;
});
afterEach(() => {
  window.matchMedia = realMatchMedia;
});

/** Renders a table's phone card over live data, with the wizard's gate. */
function renderCards(fieldId: string, initial: FormData = {}) {
  const field = schemaField("enterprise", fieldId);
  const commits: Array<Record<string, unknown>> = [];
  const handles = new Map<string, GuidedReviewHandle>();
  const hint: { current: PhoneNextHint | null } = { current: null };
  const registry = {
    register: (id: string, h: GuidedReviewHandle) => handles.set(id, h),
    unregister: (id: string) => handles.delete(id),
    getHandles: () => [...handles.values()],
  };
  function Harness() {
    const [data, setData] = useState<FormData>(initial);
    const definition = getModernJobsTableDefinition(field, data);
    assert.ok(definition, `${fieldId} has an adaptive definition`);
    return (
      <GuidedReviewGateContext.Provider value={registry}>
        <PhoneNextCaptionContext.Provider value={(h) => { hint.current = h; }}>
        <GuidedStatisticalEntry
          definition={definition}
          data={data}
          onChange={(key, value) => {
            commits.push({ [key]: value });
            setData((d) => ({ ...d, [key]: value }));
          }}
          onBatchChange={(updates) => {
            commits.push(updates);
            setData((d) => ({ ...d, ...updates }));
          }}
          phoneHeader={{ question: "Question officielle ?", tableOf: "Tableau 1 sur 2", next: "Thème suivant : Départs", extras: null }}
        />
        </PhoneNextCaptionContext.Provider>
      </GuidedReviewGateContext.Provider>
    );
  }
  const result = renderWithProviders(<Harness />);
  const gate = () => [...handles.values()][0];
  return { ...result, commits, gate, field, hint };
}

const stored = (commits: Array<Record<string, unknown>>) =>
  Object.assign({}, ...commits) as Record<string, unknown>;
const inputs = () => Array.from(document.querySelectorAll<HTMLInputElement>(".cam-cat-input"));

test("S23Q01 qualifies for the card; every question is a count split by sex", () => {
  const field = schemaField("enterprise", "S23Q01");
  const def = getModernJobsTableDefinition(field, {});
  assert.ok(def);
  assert.equal(isPhoneCardTable(resolveGuidedScope(def, {}, "fr").questions), true);
  assert.equal(isPhoneCardTable([]), false, "an empty table keeps the usual screen");
});

test("the card shows the question block, the category and its age bands, each a total and « dont femmes »", () => {
  renderCards("S23Q01");
  const block = document.querySelector(".cam-question-block");
  assert.ok(block);
  assert.ok(within(block as HTMLElement).getByText("Question officielle ?"));
  assert.match(block!.textContent ?? "", /Tableau 1 sur 2 · Catégorie 1 sur \d/);
  assert.ok(document.querySelector(".cam-cat-title")?.textContent);
  const rows = document.querySelectorAll(".cam-cat-row");
  assert.ok(rows.length >= 1);
  for (const row of rows) assert.equal(row.querySelectorAll("input").length, 2);
  // « dont femmes » waits for a total.
  assert.equal(inputs()[1].disabled, true);
});

test("each box carries its own label for small phones, hidden from screen readers (the box is named in full)", () => {
  renderCards("S23Q01");
  const row = document.querySelector(".cam-cat-row")!;
  const fields = row.querySelectorAll(".cam-cat-field");
  assert.equal(fields.length, 2);
  const labels = Array.from(fields, (f) => f.querySelector(".cam-cat-field-label"));
  assert.deepEqual(labels.map((l) => l?.textContent), ["Total", "dont femmes"]);
  for (const l of labels) assert.equal(l?.getAttribute("aria-hidden"), "true");
  for (const f of fields) assert.match(f.querySelector("input")?.getAttribute("aria-label") ?? "", /, (total|dont femmes)$/i);
});

test("a total then women writes the same cells, the men deduced and the footer summed", async () => {
  const { user, commits } = renderCards("S23Q01");
  await user.type(inputs()[0], "5");
  assert.equal(inputs()[1].disabled, false);
  await user.type(inputs()[1], "2");
  const values = stored(commits);
  const keys = Object.keys(values);
  assert.ok(keys.length > 0 && keys.every((k) => k.startsWith("s23q01_")), `keys unchanged: ${keys.join(", ")}`);
  assert.ok(Object.values(values).includes(2), "women stored");
  assert.ok(Object.values(values).includes(3), "men deduced");
  assert.ok(screen.getByText("3 hommes déduits"));
  assert.match(document.querySelector(".cam-cat-footer")?.textContent ?? "", /5 · 2 femmes · 3 hommes/);
});

test("Enter moves to the next open box in reading order and closes the keyboard on the last", async () => {
  const { user } = renderCards("S23Q01");
  await user.type(inputs()[0], "4{Enter}");
  assert.equal(document.activeElement, inputs()[1]);
  await user.type(inputs()[1], "1{Enter}");
  const all = inputs();
  if (all.length > 2) assert.equal(document.activeElement, all[2]);
  const last = all[all.length - 1];
  assert.equal(last.getAttribute("enterkeyhint"), "done");
  assert.equal(all[0].getAttribute("inputmode"), "numeric");
});

test("Continuer on an empty card stays, and each empty row says why", () => {
  const { gate } = renderCards("S23Q01");
  let handled = false;
  act(() => {
    handled = gate().advance!();
  });
  assert.equal(handled, true, "the table keeps the step");
  const errors = Array.from(document.querySelectorAll(".cam-cat-error")).filter((p) => p.textContent);
  assert.ok(errors.length > 0);
  assert.equal(errors[0].textContent, "Indiquez un nombre (0 si personne).");
});

test("a filled card moves to the next category, then hands the step back to the section", async () => {
  const { user, gate } = renderCards("S23Q01");
  const first = document.querySelector(".cam-cat-title")?.textContent;
  let guard = 0;
  for (;;) {
    for (const input of inputs().filter((i) => !i.disabled && i.value === "")) await user.type(input, "0");
    let handled = false;
    act(() => {
      handled = gate().advance!();
    });
    if (!handled) break;
    assert.notEqual(document.querySelector(".cam-cat-title")?.textContent, first, "a new category");
    assert.ok(++guard < 10);
  }
  assert.ok(guard >= 1, "at least one more category");
});

test("S22Q03 lists its diplomas, one open at a time", async () => {
  const { user } = renderCards("S22Q03");
  const heads = Array.from(document.querySelectorAll<HTMLButtonElement>(".cam-dip-head"));
  assert.ok(heads.length > 1);
  assert.deepEqual(
    heads.map((h) => h.getAttribute("aria-expanded")),
    ["true", ...heads.slice(1).map(() => "false")],
  );
  await user.click(heads[1]);
  const after = Array.from(document.querySelectorAll<HTMLButtonElement>(".cam-dip-head"));
  assert.equal(after.filter((h) => h.getAttribute("aria-expanded") === "true").length, 1);
  assert.equal(after[1].getAttribute("aria-expanded"), "true");
  assert.equal(document.querySelectorAll(".cam-dip-body").length, 1);
});

test("topic chips mark the topic in hand and open a tapped one", async () => {
  const picked: number[] = [];
  const { user } = renderWithProviders(
    <PhoneTopicChips
      topics={[
        { key: "a", label: "Demandes", state: "done" },
        { key: "b", label: "Recrutements", state: "current" },
        { key: "c", label: "Départs", state: "todo" },
      ]}
      onSelect={(i) => picked.push(i)}
    />,
  );
  const current = screen.getByRole("button", { name: /Recrutements/ });
  assert.equal(current.getAttribute("aria-current"), "step");
  await user.click(screen.getByRole("button", { name: /Départs/ }));
  assert.deepEqual(picked, [2]);
});

test("the question block reads « Question », the question as a heading, and how to answer", () => {
  renderWithProviders(<QuestionBlock question="Combien ?" howTo="Une catégorie à la fois." meta="Tableau 2 sur 3" />);
  assert.ok(screen.getByText("Question"));
  assert.ok(screen.getByRole("heading", { name: /Combien \?/ }));
  assert.ok(screen.getByText("Une catégorie à la fois."));
  assert.ok(screen.getByText("Tableau 2 sur 3"));
});

test("a total typed before its women counts in the footer, without a split it cannot know yet", async () => {
  const { user, commits } = renderCards("S23Q01");
  await user.type(inputs()[0], "4");
  const footer = document.querySelector(".cam-cat-footer")?.textContent ?? "";
  assert.match(footer, /: 4$/, footer);
  assert.doesNotMatch(footer, /femme|homme/);
  assert.equal(document.querySelector(".cam-cat-men"), null, "no men deduced from a blank women box");
  assert.ok(!Object.values(stored(commits)).includes(4), "nothing is stored until women is given");
});

/** Fills every open box of every category with `value`, up to the summary. */
async function fillToSummary(
  user: Awaited<ReturnType<typeof renderCards>>["user"],
  gate: () => GuidedReviewHandle,
  value = "0",
) {
  for (let guard = 0; guard < 10 && !document.querySelector(".cam-sum"); guard++) {
    for (const input of inputs().filter((i) => !i.disabled && i.value === "")) await user.type(input, value);
    for (const input of inputs().filter((i) => !i.disabled && i.value === "")) await user.type(input, "0");
    captions.push(lastHint?.current?.caption ?? null);
    act(() => {
      gate().advance!();
    });
  }
}
const captions: (string | null)[] = [];
let lastHint: { current: PhoneNextHint | null } | null = null;

test("the last category's Continuer reads « Voir le tableau », then opens the summary", async () => {
  const { user, gate, hint } = renderCards("S23Q01");
  lastHint = hint;
  captions.length = 0;
  await fillToSummary(user, gate, "2");
  assert.equal(captions[captions.length - 1], "Voir le tableau", `captions: ${captions.join(" | ")}`);
  const summary = document.querySelector(".cam-sum");
  assert.ok(summary, "the summary is shown");
  assert.ok(within(summary as HTMLElement).getByText("Complet"));
  assert.ok(within(summary as HTMLElement).getByText("Question officielle ?"));
  assert.deepEqual(hint.current, { label: "Valider", caption: "Thème suivant : Départs" });
});

test("on the summary, Valider hands the step to the section", async () => {
  const { user, gate } = renderCards("S23Q01");
  await fillToSummary(user, gate);
  let handled = true;
  act(() => {
    handled = gate().advance!();
  });
  assert.equal(handled, false);
});

test("the summary is a matrix: a row per category, a column per age band and Total, women under each number", async () => {
  const { user, gate } = renderCards("S23Q01");
  await fillToSummary(user, gate, "2");
  const table = document.querySelector(".cam-sum-table") as HTMLTableElement;
  const head = Array.from(table.tHead!.rows[0].cells).map((c) => c.textContent);
  assert.equal(head[0], "Catégorie");
  assert.equal(head[head.length - 1], "Total");
  const bands = head.length - 2;
  const rows = table.tBodies[0].rows;
  assert.ok(rows.length >= 1);
  // Each row's total sums its bands; each band asked 2 people, 0 women.
  const rowTotal = rows[0].cells[rows[0].cells.length - 1].textContent;
  assert.equal(rowTotal, `${2 * bands}0 F`);
  const foot = table.tFoot!.rows[0];
  assert.equal(foot.cells[foot.cells.length - 1].textContent, `${2 * bands * rows.length}0 F`);
});

test("« Modifier » reopens that category's card", async () => {
  const { user, gate } = renderCards("S23Q01");
  await fillToSummary(user, gate);
  const firstRow = document.querySelector(".cam-sum-table tbody th") as HTMLElement;
  const name = firstRow.querySelector(".cam-sum-name")!.textContent;
  await user.click(within(firstRow).getByRole("button", { name: new RegExp(`Modifier`) }));
  assert.equal(document.querySelector(".cam-sum"), null);
  assert.equal(document.querySelector(".cam-cat-title")?.textContent, name);
});

test("a table already answered opens on its summary", async () => {
  const first = renderCards("S23Q01");
  await fillToSummary(first.user, first.gate);
  const data: Record<string, unknown> = {};
  for (const c of first.commits) Object.assign(data, c);
  first.unmount();
  renderCards("S23Q01", data);
  assert.ok(document.querySelector(".cam-sum"));
});
