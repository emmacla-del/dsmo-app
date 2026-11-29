import { renderWithProviders, screen, navigationMock, act, within } from "@/test/render";
import { afterEach, test } from "node:test";
import assert from "node:assert/strict";
import HomeLayout from "./layout";
import { respondentTabFor } from "@/components/home/RespondentTabBar";
import {
  activeQuarterQueryOptions,
  meQueryOptions,
  myCompanyQueryOptions,
  mySubmissionsQueryOptions,
  unreadNotificationCountQueryOptions,
} from "@/lib/shared-queries";

// Owner, 2026-11-28: below 900px an approved respondent moves between pages
// with a bottom tab bar (Accueil, Mes enquêtes, Messages, Établissement) in
// place of the « Menu » drawer, as in the Flutter respondent area; help and
// sign-out sit at the foot of Établissement. The CSS shows the bar at that
// width only, so these tests read what is rendered, not what is visible.

const approved = { id: "u1", email: "acme@example.cm", role: "COMPANY", status: "ACTIVE" };
const pending = { ...approved, status: "PENDING_APPROVAL" };

afterEach(() => localStorage.clear());

async function renderAt(pathname: string, user: typeof approved, unread = 0) {
  localStorage.setItem("camleap.access_token", "test-token");
  const ui = (
    <HomeLayout>
      <p>page</p>
    </HomeLayout>
  );
  // renderWithProviders resets the mocked path: set it after, then re-render.
  const { rerender } = renderWithProviders(ui, {
      queryData: [
        [meQueryOptions.queryKey, user],
        [myCompanyQueryOptions.queryKey, { name: "ACME SARL", entityType: "ENTERPRISE" }],
        [activeQuarterQueryOptions.queryKey, { code: "QUARTERLY_2026_T4_001", isOpen: true }],
        [
          mySubmissionsQueryOptions.queryKey,
          { dsmo: [], onefop: [{ id: "o1", status: "DRAFT", quarterCode: "QUARTERLY_2026_T4_001" }] },
        ],
        [unreadNotificationCountQueryOptions.queryKey, { count: unread }],
      ],
    });
  navigationMock.pathname = pathname;
  rerender(ui);
  await act(() => new Promise((resolve) => setTimeout(resolve, 20)));
}

test("an approved respondent gets the four tabs, the page's own marked current", async () => {
  await renderAt("/home/messages", approved, 2);
  const bar = screen.getByRole("navigation", { name: "Navigation principale" });
  const links = within(bar).getAllByRole("link");
  assert.deepEqual(
    links.map((a) => a.getAttribute("href")),
    ["/home", "/home/declarations", "/home/messages", "/home/etablissement"],
  );
  assert.ok(within(bar).getByText("Établissement"));
  const current = links.filter((a) => a.getAttribute("aria-current") === "page");
  assert.equal(current.length, 1);
  assert.equal(current[0].getAttribute("href"), "/home/messages");
  // The draft is a survey to complete; the unread count is read out, not shown.
  assert.match(links[1].textContent ?? "", /1 enquête à traiter/);
  assert.match(links[2].textContent ?? "", /2 messages non lus/);
  // The menu button is marked for the CSS to hide beside the tabs.
  assert.ok(document.querySelector(".cam-home-menu-button.is-tabbed"));
});

test("a registration awaiting approval keeps the drawer and gets no tabs", async () => {
  await renderAt("/home/inscription-en-attente", pending);
  assert.equal(screen.queryByRole("navigation", { name: "Navigation principale" }), null);
  assert.equal(document.querySelector(".cam-home-menu-button.is-tabbed"), null);
});

test("help and sign-out sit at the foot of Établissement, and nowhere else", async () => {
  await renderAt("/home/etablissement", approved);
  const foot = document.querySelector(".cam-home-account-foot") as HTMLElement;
  assert.ok(foot, "no account foot on Établissement");
  assert.equal(within(foot).getByRole("link", { name: "Ouvrir l'aide" }).getAttribute("href"), "/home/aide");
  assert.ok(within(foot).getByRole("button", { name: "Se déconnecter" }));
});

test("the account foot is not on the other tabs", async () => {
  await renderAt("/home/declarations", approved);
  assert.equal(document.querySelector(".cam-home-account-foot"), null);
});

test("Aide belongs to the Établissement tab", () => {
  assert.equal(respondentTabFor("/home"), "home");
  assert.equal(respondentTabFor("/home/declarations"), "declarations");
  assert.equal(respondentTabFor("/home/declarations/new"), "declarations");
  assert.equal(respondentTabFor("/home/messages"), "messages");
  assert.equal(respondentTabFor("/home/etablissement"), "etablissement");
  assert.equal(respondentTabFor("/home/aide"), "etablissement");
});
