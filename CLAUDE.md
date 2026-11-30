# CAM-LEAP Engineering Constitution

## 1. PROJECT IDENTITY

CAM-LEAP is the Cameroon Labour Market Information System and
Employment Observatory Platform developed for ONEFOP/MINEFOP.

The current platform digitizes two principal reporting streams:

1. ONEFOP statistical questionnaires
2. DSMO manpower declarations

CAM-LEAP is a statistical information system, not merely a generic
CRUD application.

Every engineering decision must therefore preserve:

- statistical integrity
- data traceability
- administrative accountability
- geographic data isolation
- questionnaire semantics
- reliable exports
- official reporting workflows

---

# 2. REPOSITORY ARCHITECTURE

This repository contains three principal application layers.

## Backend

NestJS + TypeScript + Prisma + PostgreSQL.

Primary location:

`src/`

Important domains:

- auth
- questionnaires
- onefop
- dsmo
- analytics
- data-management
- pdf
- campaign
- email
- onefop-schema-validation

Database:

`prisma/schema.prisma`

---

## Modern Web Frontend

Next.js 16 + React 19 + TypeScript.

Location:

`react-web/`

This is the primary modern web frontend and the migration target
from the legacy Flutter Web interface.

---

## Flutter Client

Flutter/Dart application.

Location:

`lib/`

The Flutter application remains important because it contains
the canonical ONEFOP AST/schema compiler.

---

# 3. CANONICAL QUESTIONNAIRE SOURCE

The canonical questionnaire/schema source is:

`lib/core/focus/compiler/onefop_ast.dart`

The generated schema artifacts are:

`assets/schemas/onefop.schema.json`

and

`react-web/public/schemas/onefop.schema.json`

NEVER manually edit the generated JSON schema artifacts.

If questionnaire structure or statistical semantics must change,
inspect and modify the canonical AST source first.

After changing the canonical source, regenerate the schema using
the established project tooling.

---

# 4. LMIS VS OBSERVATORY

CAM-LEAP must preserve the distinction between:

## LMIS

The Labour Market Information System is primarily responsible for:

- data collection
- validation
- storage
- administrative processing
- data preparation
- export

## Observatory

The Observatory operates above the LMIS.

It is responsible for:

- statistical analysis
- indicators
- trends
- forecasting
- labour-market intelligence
- public statistical dissemination

Do not collapse the LMIS and Observatory into one conceptual layer.

---

# 5. STATISTICAL INTEGRITY

Statistical variables are more important than UI convenience.

A developer must NEVER:

- remove a statistical variable merely because its UI is difficult
- change the meaning of a variable without domain review
- alter category definitions casually
- change table dimensions without understanding downstream effects
- replace normalized statistical data with arbitrary JSON storage
- silently change calculation formulas
- change export semantics merely to simplify frontend implementation

When a UI problem conflicts with the questionnaire model:

PREFER improving the UI.

Do not alter statistical semantics unless explicitly authorized.

---

# 6. DATABASE INTEGRITY

ONEFOP statistical tables must remain relationally structured.

Do not introduce generic JSON storage as a replacement for
normalized statistical tables simply because it is easier to implement.

Before modifying Prisma models, inspect:

- questionnaire submission logic
- exports
- PDF generation
- analytics
- existing migrations
- administrative review
- existing tests

Database migrations require explicit architectural review.

---

# 7. COHERENCE RULES

Arithmetic coherence checks are advisory by default.

`onefop-coherence.ts`

and related backend coherence checks must NOT become
submission-blocking merely because an AI agent believes
the data should be mathematically perfect.

Real establishments may have legitimate statistical exceptions.

Coherence warnings should remain distinguishable from
structural validation errors.

A check MAY block when a human owner decides it should, because
it compares breakdowns of the same population that cannot
legitimately disagree. Each such decision is recorded below,
with its date and scope. A check comparing different populations
or reference periods stays advisory until domain review.

Blocking checks currently in force:

- 2026-10-09 — VT cross-table totals (`react-web/src/lib/vt-cross-table.ts`):
  4.1 = 4.2 = 4.5 (learners), 4.5 FI = 4.6, and 8.1 = 8.2 = 8.3 = 8.5
  (trainers), by sex, once both tables are complete. They block
  Suivant and submission in the wizard. The server's 4.2/4.7, 4.2/4.8
  and 4.7/4.10 checks are NOT in this list: they await domain review.
  Since 2026-10-16 the respondent sees them as amber, non-blocking lines
  under those tables (`react-web/src/lib/vt-advisory-coherence.ts`).
  Server-side, coherence flags are stored as non-blocking warnings
  (`src/questionnaires/coherence-anomaly.ts`).
- 2026-10-11 — VT table 5.3 (`react-web/src/lib/vt-infrastructure-check.ts`):
  on each row, "Nombre total de locaux" = Définitif bon état + Définitif
  mauvais état + Provisoire, once all four cells are filled. Basis: the
  official ASFOP 2025-2026 form puts the three columns under one heading,
  "Nombre de locaux selon les matériaux de construction et l'état", and
  its instructions give every room a construction type and every
  permanent room a condition. Blocks Suivant and submission in the
  wizard. The "Espaces temporaires" row follows the same rule only;
  whether it must be counted entirely as Provisoire awaits MINEFOP.
- 2026-10-16 — VT "of which" subsets (`vtSubsetIssues` in
  `react-web/src/lib/onefop-validation.ts`, `checkVtSubsetViolations` in
  `src/questionnaires/questionnaires.service.ts`): 2.1.7 women ≤ total
  specialised trainers (VT2_8 ≤ VT2_7), 2.1.16 lower + upper secondary ≤
  2.1.15 total trainees (VT2_21 + VT2_22 ≤ VT2_19), 2.2.15 women ≤ total
  ICT-trained trainers (VT2_48 ≤ VT2_47). Basis: a part of a count cannot
  exceed the count it belongs to, a hard logical edit, not a comparison of
  two populations. Warned on entry, blocks submission in the wizard and on
  the server. Confirmed by the owner in chat, 2026-10-16.
- 2026-10-16 — VT 6.3 placed leavers ≤ 4.10 leavers (rule 5 of
  `vtSubsetIssues` in `react-web/src/lib/onefop-validation.ts`, rule 5 of
  `checkVtSubsetViolations` in `src/questionnaires/questionnaires.service.ts`):
  for a specialty named in both tables, 6.3 men ≤ 4.10 men and 6.3 women
  ≤ 4.10 women; and the 6.3 total ≤ the 4.10 total. Basis: 6.3 counts the
  leavers of 4.10 who found work, for the same prior year (both labels read
  « pour l'année antérieure »), so it is an "of which" subset of 4.10, not
  a second population. A specialty named in 6.3 but not in 4.10 is not
  compared row by row. Warned on entry, blocks Suivant and submission in
  the wizard and on the server. Confirmed by the owner in chat, 2026-10-16.

Considered for blocking and deliberately left advisory:

- 2026-10-19 — the employer "of which" subsets: recruitment of people with a
  disability and of vulnerable people against the permanent and temporary
  recruitment totals — project 4.5 / 4.6 against 4.3 / 4.4
  (`pp_s4q0{5,6}_total_<status>_<sex>`), and their equivalents on the
  enterprise, cooperative, CTD and NGO forms (S22Q04 / S22Q05 against
  S22Q01 / S22Q02), in `react-web/src/lib/onefop-coherence.ts` and
  `QuestionnairesService.checkCoherence`. They are the class this section
  allows to block — a part of a count cannot exceed the count it belongs to,
  the same logic as the VT subsets above. They stay ADVISORY on purpose: the
  check has been advisory on the four employer forms since before the project
  form had any check at all, and blocking it for projects alone would stop a
  project over an error that waves an enterprise through. Whether the family
  should block is one decision for all five forms; until it is taken, nobody
  should raise one form on its own. Owner's decision in chat, 2026-10-19, on
  adding the project rules. The project's 4.1-versus-S1Q15 check added the
  same day is advisory for the other reason this section gives: it compares
  two reference moments (the permanents counted over the period, and the
  headcount as it stands), so it awaits domain review in any case.

---

# 8. UX PRINCIPLES

CAM-LEAP should feel like a modern government statistical
declaration portal.

Priorities:

1. clarity
2. simplicity
3. low cognitive load
4. accessibility
5. responsiveness
6. statistical usability

Avoid:

- unnecessary cards
- decorative containers
- excessive borders
- unnecessary grey field fills
- excessive visual decoration
- boxed radio/checkbox options
- nested scrollbars
- unnecessarily long instructions
- duplicated headings
- technical codes exposed to respondents

The staff console is the one exception on cards. There the card is the
container: one card per result set, answer section, side panel or history,
never a card inside a card (`docs/standards/admin-layout-spec.md` §8, owner's
decision, 2026-11-06). « Unnecessary cards » still rules out decorative boxes
there, and every card on respondent screens (forms, wizards, Mon espace, the
public portal). §9's rule on radio and checkbox options applies everywhere.

The registration wizard (`/register`) is the second exception (owner's
design, 2026-11-25): on a wide screen it is two white panels on the grey page
ground, the title, progress and steps on the left and the section in hand on
the right; below 1024px the form panel alone, and none on a phone. Nothing
inside them is a card. Short fields may share a row there (`FormRow`'s
`size`), which replaces the one column of 2026-10-10 for that wizard only;
the questionnaires are unchanged.

Phones are the third exception (owner's decision, 2026-11-28): « no cards »
was meant for tables, above all on desktop. Below 600px the respondent
screens use cards (`CamHomeSection` and `CamCardList` in
`lib/ui/cam/cam_home_widgets.dart`): white, 1px border, 12px radius on the
grey page ground, the campaign card with the tricolour on top; and the
phone has a bottom tab bar in place of the menu. Wider screens and every
statistical table stay flat as above. React follows the same rule (owner,
2026-11-28: React is the reference, but for these phone changes Flutter
led): `.cam-home.has-tabs` cards below 600px and `RespondentTabBar` below
900px (`react-web/src/app/globals.css`, `src/components/home/`), and in
the Modern Jobs wizard the « Étape n sur N » card (`WizardPhoneProgress`,
one line since 2026-11-29) and the full-width Précédent/Continuer. Since
2026-11-29 (owner, in chat, revising the decision of 2026-10-12 that kept
it in the page) that bar is pinned to the bottom below 600px, as in
Flutter, and goes back into the page while a text field has focus, as the
masthead does; wider screens keep it in the page. The same day the
masthead became one pinned line below 600px — the survey sentence is not
shown there at all, since the start screen names the survey (owner, same
day, revising its card under the bar) — and lost its tricolour ribbon at every
width (`ModernJobsHeader.tsx`). Also the same day, below 600px only, the
questionnaires' type grows (owner, in chat; desktop keeps the 15 / 14 / 12
of 2026-10-10): question 16px, every answer 16px — typed or an option's
label, every text field included, which also stops a phone zooming in on
focus — and hints, card descriptions and field errors 14px
(`globals.css`, tokens overridden on `[data-mj-root]` and `.vt-wizard`).
Also the same day (owner, in chat), below 600px the Guidé mode shows one
table of a part at a time, headed « Tableau n sur N »; the part's other
tables are not shown at all (owner, same day: no rows for them either),
and Continuer / Précédent move
to the next or previous table before the next or previous part
(`phoneOneTable` in `SectionRenderer.tsx`). Tableau mode and wider screens
still stack a part's tables in one column. In Guidé, at every width, the
table's question is quiet context — 15px, regular, muted — above the cell's
bold question, the one being answered (owner, same day; `globals.css`,
`[data-view-mode="guided"] .cam-table-question`); Tableau keeps it as the
screen's heading. Below 600px the preliminary quiz keeps the sections'
frame (owner, same day): the progress card, reading « Quiz préalable »,
and Précédent/Continuer fixed to the bottom of the screen, where they no
longer move with each question's length; every question opens at the top
of the page, without a scrolling glide (`ScopeConfigurationWizard.tsx`).
Also below 600px (owner, same day, « only the safe ones »): the section's
topic count and keyboard-shortcuts button are hidden, the part heading ends
with « Tableau n sur N » instead of a line of its own, « 0 is a valid
answer » shows on a table's first question only, and « Nombre total » over
a lone box is kept for screen readers only. Then (owner, same day, « Option
2 »): where the part has a heading, that short name — with « Tableau n sur
N » when the part holds several — stands in for the table's long question,
which stays one tap away under an ⓘ (`NamedTableHeading` in
`TableQuestionHeading.tsx`); the cell question below asks it in full for one
group. A part with no heading keeps the long question. The question's
wording is unchanged everywhere else. Under that short name, each on its
own line (owner, same day): first the red « N cases restent à remplir »,
which is no longer drawn above the name and, when tapped, opens the first
question with an empty cell; then the amber anomalies chip, still advisory
(§7) (`TableErrorContext`, `cam-table-error-inline`). Wider screens keep the
message above the table and the chip beside its question. Also below
600px (owner, same day): Continuer on a table's last question goes straight
to the next table, with no « Vérifiez vos réponses » summary of that table
in between; Entrée there closes the keyboard so the pinned bar shows
(`isPhone` in `GuidedStatisticalEntry.tsx`). A table already fully answered
still opens on its summary when returned to; wider screens keep the
summary. Two navigation fixes the same day: the section's errors (the red
« N cases restent à remplir ») are shown only when Continuer tries to leave
the section, not on a step to the next question or table
(`ModernJobsWizard.handleNext`); and the chrome unpins while typing only
where an on-screen keyboard can open — a mouse as the main pointer
(`(pointer: fine)`, `use-text-entry-focus.ts`) keeps the bar pinned, so it
no longer jumps from under the pointer in a narrow desktop window. NOT done, left for a decision: the
« Cadres · 15 à 24 » line above each cell question.

Phone wizard, phase 1 (owner, 2026-11-29; brief
`docs/design/phone-wizard-phase1.md`, built in React first, one step at a
time). Step 1, below 600px, employer and project questionnaires: the wizard
opens on an overview (`PhoneOverview.tsx`) — steps done, the step list (the
preliminary questions listed, not counted; « Vérifier et déposer » locked
until every step is complete), a text-only « Continuer sur ordinateur »
sheet, and « Reprendre » to the first unanswered or refused cell
(`resumeTarget`, `lib/phone-wizard-progress.ts`, the same order as the
review's « Corriger »). A 54px top bar (`PhoneTopBar.tsx`) replaces the
masthead there: ✕ sends what the account lacks and returns to the overview,
as does the phone's or browser's Back; the wordmark, the establishment line
and the PDF button are not shown inside the wizard on phones. Its save chip
REVISES the decision of 2026-10-11 for phones only: « Enregistré » is shown
but never announced; « Hors ligne » (navigator.onLine false, or a save that
could not reach the server) and « Pas enregistré · Réessayer » are
announced; « Enregistrement… » appears only after one second
(`lib/save-chip-state.ts`). « Enregistré » means the answers are kept and no
save to the account has failed — the draft still reaches the account when
the respondent leaves (2026-10-11), not on every answer. The masthead —
wider screens and the training-centre wizard — keeps the 2026-10-11 rule.
Step 2, below 600px, same questionnaires: Section 0 is one card, labels
14/500 over 50px boxes; a value still as the account gave it reads « Repris
de votre compte » (`lib/account-prefill.ts`, display only); a respondent's
phone shows a drawn « +237 » before the box and « 9 chiffres, sans le
+237. » under it — the stored value and `isValidPhone` are unchanged, and
every tel box gets the digits keypad. The preliminary questions: the top
bar reads « Questions préliminaires · thème n sur N », N the themes the form
asks (8 employer, 4 project), plain « Questions préliminaires » on the
answers' review; the theme name (teal 13/600) over the question (22/700) and
« Vos réponses décident des tableaux à remplir… » on the employer quiz;
Oui / Non as 56px choice cards and the follow-ups as chips (§9); Précédent
an arrow alone (named for screen readers) and Continuer naming the next
theme. The project quiz has the count, the cards and the type size, not
the theme line. Questions, quiz scoping, validation and stored keys are unchanged.
Step 3, below 600px, in Guidé: a section with several parts shows them as
topic chips under the top bar (`PhoneTopicChips.tsx`), the part in hand
filled, a finished one ticked, a tap opening it. Each table opens on a
question block (`QuestionBlock` in `TableQuestionHeading.tsx`): « Question »
and « Tableau n sur N », then the table's official question as the heading.
This REPLACES the short-name heading under an ⓘ recorded above
(`NamedTableHeading`, removed): the respondent reads the question asked,
in full. A table whose every question is a count, alone or split by sex,
is entered one category per screen (`isPhoneCardTable`, the phone branch
of `GuidedStatisticalEntry.tsx`): the category's name, the red « N cases
restent à remplir » and the amber chip under it (§7, still advisory), then
one card of its age bands, each a Total and a « dont femmes » box (50px,
the men deduced as before, « dont femmes » closed until there is a total),
and a footer total. S22Q03 is one staff category per screen, its in-scope
diplomas collapsed rows with their total, one open at a time. Continuer
checks every row of the screen and says on each row what is missing; on
the last category it moves to the next table. The bottom bar's button
names what comes next (`lib/phone-next-caption.ts`). Keyboard: every box
has the digits keypad, Entrée goes to the next box and closes the keyboard
on the last; a bar above the keyboard (`KeyboardAccessory.tsx`,
`lib/use-keyboard-inset.ts`) gives ˄ ˅, the cell's name and Suivant /
Terminé, never where a mouse is the main pointer; the top bar shrinks to
44px while typing, and the pinned Continuer bar steps aside as the
masthead does. `interactive-widget=resizes-content` is set on the
/onefop routes only (`src/app/onefop/layout.tsx`). Other table shapes keep
one question per screen. Same write handlers: cell keys, values,
validation and quiz scoping are unchanged.
Step 4, below 600px, the same tables: the table summary is back, as a
matrix (`renderPhoneSummary` in `GuidedStatisticalEntry.tsx`). This
REVISES, for these tables only, the earlier rule that Continuer on a
table's last question skips the « Vérifiez vos réponses » summary: on the
last category Continuer is captioned « Voir le tableau » and opens it;
other table shapes still go straight to the next table. The summary shows
« Complet » when every cell is answered, the question recalled (« Question »
and its text), the table's blocking message and amber chip (§7, still
advisory), and a card with a row per category, a column per age band in
scope and Total, a muted « n F » under each number, a tinted total row,
and « Modifier » on each row back to that category. The numbers scroll
sideways inside the card with the category column fixed. S22Q03's rows are
its staff categories, each summed over the in-scope diplomas, and complete
means every staff category is. The bottom button reads « Valider »,
captioned with the part's next table or « Thème suivant : … »
(`PhoneNextHint` in `lib/phone-next-caption.ts`); it leaves the table as
before. A table already answered opens on this summary. Display only: no
key, value, validation or scoping changes.
Step 5, below 600px, employer and project questionnaires. « Vérifier et
déposer » (`PhoneReview.tsx`): a summary card, amber « Encore n réponses /
Complétez-les, puis vous pourrez déposer. » or green « Tout est complet »;
one row per step (the preliminary questions after their section), « Complet »
or « n réponses à compléter » with « Compléter » to that step's first missing
cell (`handleCorriger` given the step's issues); the period-closed notice and
the advisory list (`CoherenceReviewList`, unchanged, never blocking); a bar
with an eye (the official copy) and « Déposer le questionnaire », never
disabled — with gaps it brings the summary into view, as before. NOT done
from the brief: the certification checkbox, since filing already passes
the legal acknowledgment and the official copy's « Confirmer et
soumettre »; the step rows name no topics; the advisory list keeps its
amber style. Filed (`OnefopSubmissionSuccess`, `compact`): a check,
« Questionnaire déposé », one paragraph on what follows, the establishment,
date and reference, « Télécharger une copie (PDF) » and « Retour à
l'accueil » — the copy is not called a receipt, nothing is claimed before
review (defect 2 stands). Correction (`lib/open-correction.ts`, read in
`WizardShell` from the respondent's own list): when the campaign's file is
CORRECTION_REQUESTED and no newer one is pending or endorsed, the overview
opens on « Le MINEFOP demande une correction » and « Votre questionnaire est
rouvert… », and filing reads « Renvoyer au MINEFOP » (the overview's
primary once every step is complete, and the review's button). The
reviewer's text is NOT shown: `GET /onefop/submissions` does not return
`rejectionReason` (`OnefopService.getSubmissions` maps it out), so, as the
owner decided, the card has no quote; it quotes the text if the API ever
carries it. The home page reads the same missing field, so its correction
text never shows either. No API, status or submission change.
Step 6, small phones and large text (`@media (max-width: 22.5em)` in
`globals.css`: 360px or less at the default text size, and a larger text
setting or the page zoom a phone applies for it brings a wider phone under
it): each row of the category card puts its age band on its own line, then
Total and « dont femmes » side by side, each with a visible label
(`.cam-cat-field-label`, hidden from screen readers since the box's own name
says it in full), 56px boxes in 22px type; the column heads are not drawn
there. Wider phones keep the step 3 row. The card's boxes are no longer
caught by the phone rule that sets every text field to 16px, which had
outranked their own size: they are 18px on every phone, as brief D asks, and
22px on a small one — both above the 16px that stops a phone zooming in. The
summary's sticky first column and the 44px top bar while typing already did
what the brief asks for small phones (steps 3 and 4). Portrait lock is for
Flutter only. Display only: no key, value, validation or scoping change.

---

# 9. FORM CONTROL RULES

Use:

- radio buttons for exactly one choice
- checkboxes for multiple choices
- entire option labels should be clickable

Do not visually enclose radio/checkbox options in unnecessary
cards or decorative containers.

Exception (owner, 2026-11-29, phone-wizard-phase1.md): below 600px, in
the employer and project preliminary questions only, Oui / Non are drawn as
two 56px choice cards and multiple choices as chips. They stay real
radio-group and checkbox controls, the whole card or chip is clickable, and
no other screen or width changes (`.cam-quiz-yesno`, `.cam-quiz-chips` in
`globals.css`).

"Not answered" must be distinguishable from:

- Yes
- No

Do not silently interpret an unanswered value as "No".

---

# 10. PROGRESSIVE DISCLOSURE

Respondents should not be confronted with irrelevant
statistical tables.

Gateway questions and the EventFactInterview mechanism
are intentional parts of the questionnaire UX.

Do not remove gateway logic without understanding its
effect on table applicability and zero-filling.

---

# 11. WIZARD NAVIGATION

The declaration wizard should maintain:

- clear section hierarchy
- visible progress
- one primary action
- predictable previous/next navigation
- appropriate responsive behaviour

There should normally be one primary green action per wizard screen.

---

# 12. DESIGN TOKENS

In React Web, visual values should use the established
CAM-LEAP design-token system.

Primary location:

`react-web/src/app/tokens.css`

How to use those tokens on an administrative screen - the class
vocabulary, the colour, typography and spacing rules, and the
reference page - is specified in:

`docs/standards/ui-grammar.md`

Do not introduce arbitrary colors, spacing systems, typography,
or competing design systems without architectural review.

---

# 13. RESPONSIVE DESIGN

CAM-LEAP must work across:

- desktop
- laptop
- tablet
- mobile

Wide statistical tables may use horizontal scrolling.

Do not create nested scrolling structures unnecessarily.

The sidebar must not create competing internal scroll systems.

---

# 14. AUTHORIZATION

Administrative geographic boundaries are security boundaries.

The following hierarchy is fundamental:

DIVISIONAL
â†’ Department

REGIONAL
â†’ Region

CENTRAL
â†’ National

SUPER ADMIN
â†’ Platform-wide

Never assume that frontend hiding of information is sufficient
for authorization.

Authorization must be enforced server-side.

---

# 15. SECURITY

Current JWT storage in browser storage is recognized as
a security concern.

Do not spontaneously redesign authentication.

Any authentication architecture change must first be reviewed
by the CTO/architecture and security agents.

Potential future direction:

secure httpOnly SameSite cookies with appropriate CSRF protection.

---

# 16. TESTING

Production functionality must be tested.

The React Web application currently has a major testing gap.

Priority areas include:

- onefop-validation.ts
- onefop-coherence.ts
- gateway logic
- AdaptiveStatisticalTable
- draft persistence
- declaration submission
- authentication
- administrative authorization

Do not consider a feature complete merely because it compiles.

---

# 17. GENERATED ARTIFACTS

Before editing any generated artifact, identify its source.

Never manually modify generated files when a canonical source
exists elsewhere.

---

# 18. AI AGENT BEHAVIOUR

AI agents must:

1. inspect before modifying
2. understand dependencies before changing shared code
3. prefer minimal changes
4. avoid unrelated refactoring
5. preserve existing behaviour unless change is intentional
6. explain risky changes
7. run appropriate tests
8. report failures honestly
9. never fabricate successful test results
10. stop and request architectural review when a change crosses
   specialist boundaries
11. run `npm run check:ui-grammar` in `react-web/` after any change
   under `app/admin/**` or `components/admin/**`, and never raise a
   baseline in `scripts/ui-grammar-baseline.json` to make a change
   pass

---

# 19. SPECIALIST DELEGATION

Use the following specialist boundaries.

## ONEFOP Domain Agent

Questionnaire semantics, AST, statistical variables,
coherence, SPSS, statistical exports.

## UX Agent

User experience, information architecture, interaction design,
accessibility, form usability.

## Frontend Agent

Next.js/React implementation.

## Backend Agent

NestJS/API/business logic.

## QA Agent

Testing and regression detection.

## Security Agent

Authentication, authorization, geographic isolation,
security auditing.

## CTO

Architecture, cross-domain decisions, delegation,
integration and final review.

---

# 20. CHANGE DISCIPLINE

Do not make large unrelated changes in a single task.

For every meaningful change:

1. identify affected modules
2. identify risks
3. define the smallest viable change
4. implement
5. test
6. review
7. report

Prefer small, reversible changes.

---

# 21. HUMAN APPROVAL REQUIRED

The following require explicit human review before implementation
or merging:

- database schema changes
- authentication architecture changes
- RBAC changes
- changes to statistical definitions
- changes to questionnaire structure
- changes to canonical AST semantics
- changes affecting official exports
- changes affecting official PDF output
- major infrastructure changes
- deletion of production functionality

These rules exist to protect correctness, not to leave real
defects unfixed. When a rule in this constitution stands in the
way of resolving a genuine issue:

1. name the rule and the issue, and trace the issue to its root;
2. propose the smallest fix and its consequences;
3. proceed once the human owner approves it explicitly in chat;
4. record the decision in the section concerned (as §7 does),
   so later agents do not undo it.

An approval covers the change it was given for. It is not a
standing waiver of the rule.

Approved changes on record:

- 2026-10-15 — official VT PDF ticks radio/checkbox answers
  (`src/services/pdf-data-mapper.service.ts`, `vtChoiceKeys`).
  Issue: answers are stored as the schema option value (the bilingual
  label), but the PDF compared them with short keys, so 1.10, 1.11, 1.13,
  2.1.2, 2.1.14, 2.2.1, 2.2.2, 2.2.8, 2.2.12, 2.2.13, 3.2, 6.1.1, 6.1.3,
  6.2.1 and 9.1 never ticked. Fix: map a stored answer to the PDF option
  at the same position in the schema's option list, the rule the SPSS
  export already uses; an answer matching no option stays unticked. The
  PDF lists must follow the schema order (`pdf-flow.spec.ts` checks it).
  Template and statistical semantics are unchanged.
- 2026-10-15 — dataset v10: 9.1 and 9.2 write-in lines as separate
  variables (`src/data-management/canonical-schema-adapter.service.ts`,
  `LIST_TEXT_SLOTS`). Issue: the five lines of 9.1 « Autre » (VT9_3) and
  9.2 « Perspectives » (VT9_4) were exported as one comma-joined string,
  which analysts could not split. Fix: one A2000 variable per line,
  VT9_3_1..VT9_3_5 and VT9_4_1..VT9_4_5; VT9_3 and VT9_4 are retired in
  the frozen registry (names reserved, never reused);
  DATASET_SCHEMA_VERSION = 10. The questionnaire is unchanged. Analyst
  note: `docs/reference/jeu-de-donnees-onefop-version-10.md`.
- 2026-10-15 — 8.8 named staff list export
  (`src/data-management/spss/vt-roster-export.ts`,
  `POST /data-management/export/vt-roster/{sav,csv,manifest}`).
  Issue: ONEFOP analysts need the staff roster, which the anonymous
  statistical dataset excludes as personal data (`canonical-exclusions.ts`).
  Decision: a separate file, one row per person, joined to the main dataset
  by `submissionId`, with the main export's selection rules (territory,
  eligibility, filters). Access: SUPER_ADMIN and ADMIN_ONEFOP only,
  enforced server-side; regional and divisional roles never receive names.
  Every download is recorded in the export history. The data-protection
  review required by design note §9 was signed off by the owner in chat.
  The anonymous dataset still excludes 8.8.
- 2026-10-15 — VT 7.1.2 asked only when 7.1 = Oui
  (`lib/core/focus/compiler/onefop_ast.dart`, VT7_6).
  Issue: 7.1.2 asks about breaching "ces aspects", the 7.1.1 directives,
  yet was required when 7.1 = Non, when there are no directives. The
  ASFOP 2025-2026 form (p.14) prints no "Si oui" before 7.1.2, but 7.1.1
  and 7.1.3 around it already depend on 7.1 = Oui. Fix: VT7_6 depends on
  VT7_1 = "Oui/ Yes"; when skipped it is unanswered (blank in the export),
  never "Non". Earlier submissions keep the answer they gave.
- 2026-10-16 — official VT PDF 8.8 sex code mapping & empty row rendering (Defect 1)
  (`src/services/pdf-data-mapper.service.ts`, `vtSexKey`, and
  `src/pdf/templates/dynamic/vocationalTraining.hbs`).
  Issue: stored codes "1" (Male) and "2" (Female) were not recognized by
  vtSexKey, and the template defaulted blank/unknown sex to 2, causing empty
  roster rows to print "2 / 2" and men to print as women (sex 2). Fix:
  vtSexKey accepts stored codes "1" and "2", and the template renders blank
  when sex or administrative role is not present. §21 approval granted and
  confirmed on 2026-10-16.
- 2026-10-16 — dataset v11: VT contact details moved to a restricted
  contact file (Defect 3) (`src/data-management/canonical-exclusions.ts`,
  `src/data-management/spss/vt-contact-export.ts`,
  `POST /data-management/export/vt-contact/{sav,csv,manifest}`).
  Issue: the anonymous statistical dataset carried the names, phones and
  emails of 1.15, 1.16 and 2.1.12. Fix: nine variables (VT1_15_NAME,
  VT1_15_TEL1, VT1_15_TEL2, VT1_15_EMAIL, VT1_16_NAME, VT1_16_TEL1,
  VT1_16_TEL2, VT1_16_EMAIL, VT2_12) are excluded from it and retired in
  the frozen registry (names reserved, never reused);
  DATASET_SCHEMA_VERSION = 11. They are exported in a separate file, one
  row per submission, joined by `submissionId`, with the main export's
  selection rules. Access: SUPER_ADMIN and ADMIN_ONEFOP only, enforced
  server-side; every download is recorded. VT1_15_FUNCTION and the sex
  variables stay in the anonymous dataset. Approved by the owner in chat,
  2026-10-16. The questionnaire is unchanged. Analyst note:
  `docs/reference/jeu-de-donnees-onefop-version-11.md`.
- 2026-10-16 — reopen an endorsed file for correction (defect 13)
  (`PATCH /admin/questionnaires/:id/reopen-for-correction`,
  `QuestionnairesService.reopenForCorrection`). Issue: an APPROVED file could
  never be returned, and the respondent's next submit for the period was
  refused with 409. Decision: SUPER_ADMIN and ADMIN_ONEFOP only, enforced
  server-side (route and service); APPROVED files only; a written reason
  (10+ characters) and the reviewer's attestation; refused once the file's
  period is closed. The file becomes CORRECTION_REQUESTED and follows the
  existing correction flow; every reopening is recorded as AUDIT_REOPEN.
  While reopened, the file is out of the validated exports. No schema
  change. Confirmed by the owner in chat, 2026-10-16.
- 2026-10-16 — .sps dictionary wording (defect 21)
  (`src/data-management/canonical-schema-adapter.service.ts`,
  `REGION_NAMES`). Issue: region VALUE LABELS were keyed by codes
  ("LITTORAL") that no record holds, so SPSS applied none; table labels
  carried cell keys ("s4q3_row1"); the header said DSMO. Fix: region labels
  keyed by the stored region names (frozen registry updated with
  `spss:registry --write --accept-value-labels`), unnamed rows and columns
  labelled "Ligne n" / "Colonne n", header "Généré par CAMLEAP". Variable
  names, values, order and DATASET_SCHEMA_VERSION (11) unchanged. Analyst
  note: `docs/reference/jeu-de-donnees-onefop-version-11.md`. Confirmed by
  the owner in chat, 2026-10-16.
- 2026-10-16 — VT 2.2.7 English label (`lib/core/focus/compiler/onefop_ast.dart`):
  "fonctional" corrected to "functional"; both schema artifacts regenerated
  with `flutter test test/tools/export_onefop_schema_test.dart`. Label only:
  id, path and options unchanged. Confirmed by the owner in chat, 2026-10-16.
- 2026-10-16 — SUPERSEDED: a correction request answered by a newer file
  is closed (schema change; migrations `20261022120000_onefop_superseded_status`
  and `20261022120100_onefop_superseded_backfill`). Issue: a resubmission
  after a correction request or a reopening lands as a new file, and the old
  one stayed CORRECTION_REQUESTED forever, in the reviewers' queue, the
  pilotage counts and the respondent's home. Decision: `OnefopStatus`
  gains SUPERSEDED and `OnefopSubmission.supersededById` names the
  replacing file; a final submission closes the period's open correction
  requests (`QuestionnairesService.supersedeCorrections`, AUDIT_SUPERSEDED);
  the backfill closes existing ones. A replaced file is in no list unless
  filtered on, no count, no export (asking for it is refused), never
  statistically eligible (EXCL_SUPERSEDED), and offers no decision. REJECTED
  files are final and untouched; the live-submission index is unchanged.
  Approved by the owner in chat, 2026-10-16.
- 2026-10-17 — campaign-progress sync creates its CampaignSubmission row
  instead of silently skipping it (`QuestionnairesService.submitQuestionnaire`,
  `src/questionnaires/questionnaires.service.ts` ~1515). Issue: the
  pilotage dashboard's coverage rate read 0% with 5 real declarations
  submitted. `_initializeCampaignSubmissions` (`campaign.service.ts`)
  snapshots targeted establishments once, at campaign activation; an
  establishment that registers afterwards — the normal case with rolling
  registration — never gets a row, and the submit-time sync used
  `campaignSubmission.updateMany({ where: { campaignId, companyId } })`,
  which matched nothing for it: no error, no log, the submission just
  never counted. Fix: `upsert`, keyed on the existing
  `@@unique([campaignId, establishmentId])` constraint — create the row if
  missing, update it if present. Same statuses, same best-effort
  try/catch. No schema change; the admin-review transitions (approve/
  reject/requestCorrection) still use `updateMany` deliberately, since a
  reviewer only acts on a submission whose row already exists. Approved
  by the owner in chat, 2026-10-17. Caveat: this only takes effect on the
  next submit — it does not retroactively backfill rows for declarations
  already submitted before this fix deployed, so an already-active
  campaign's dashboard stays wrong for its existing submissions until a
  one-off backfill runs or those establishments resubmit.
- 2026-10-17 — campaign rows re-synced for establishments approved after
  activation (`CampaignService.syncCampaignSubmissions`, called in
  `sendReminders` and for each ACTIVE campaign in the daily 06:00
  `CampaignSchedulerService` run). Issue: the upsert above creates a row
  only at submit, so an establishment approved after activation that had
  not submitted was never reminded and was left out of the coverage and
  completion denominators (dashboard, report and report PDF), which
  overstated them. Fix: re-run `_initializeCampaignSubmissions`, which now
  only adds rows for targeted establishments that have none, and seeds each
  from its non-SUPERSEDED file for the campaign (APPROVED → VALIDATED,
  PENDING_REVIEW → SUBMITTED, DRAFT/CORRECTION_REQUESTED → IN_PROGRESS,
  REJECTED → NOT_STARTED; same mapping as `campaign-review-sync.ts`), so a
  pre-upsert submitter is neither reminded nor counted as not started.
  Existing rows are never changed or removed; a failed sync is logged and
  reminders go to the existing rows. Consequence: coverage and completion
  rates fall to their true value; frozen report snapshots are not rewritten.
  This also does the backfill the caveat above asks for, on the first
  daily run after deploy. No schema change. Approved by the owner in chat,
  2026-10-17.
- 2026-10-17 — pilotage readers may list the active collection campaigns
  (RBAC; `GET /admin/pilotage/campaigns/active`,
  `PilotageService.getActiveCollectionCampaigns`). Issue: `/admin/pilotage`
  found the campaign id with `GET /campaigns` (SUPER_ADMIN, ADMIN_ONEFOP,
  REGIONAL_ADMIN), so DIVISIONAL_ADMIN and CENTRAL_AGENT, who may read the
  coverage figures (`campaigns/:id/returns`, PILOTAGE_READ_ROLES), were told
  coverage was not available to them. Decision: a read route for
  PILOTAGE_READ_ROLES answering only id, code, name, collectionType,
  periodicity, startDate, deadline and status of ACTIVE COLLECTION campaigns;
  no counts, nothing territorial or personal, the same answer for every
  reader. `deadline` is the one in force (the extended deadline when set).
  The dashboard uses it for every role. `GET /campaigns` and its roles are
  unchanged; do not widen them to solve this. No schema change. Approved by
  the owner in chat, 2026-10-17.
- 2026-10-17 — restricted exports fail closed
  (`DataManagementService.recordRestrictedExport`, the four
  `vt-roster/{csv,sav}` and `vt-contact/{csv,sav}` routes). Issue: the 8.8
  roster and VT contact files are allowed on condition that every download
  is recorded (entries above), but the record was best-effort: a failed audit
  write was swallowed and the file still went out. Decision: these four
  routes write the DATA_EXPORT row first and await it; if it cannot be
  written, or the request has no user, the download is refused with 503
  « Le téléchargement n'a pas pu être enregistré ; réessayez dans un
  instant. » and nothing is streamed. Every other export keeps best-effort
  `logExport`, which now logs a failed write. The .sps manifests carry no
  personal data and are unchanged. Approved by the owner in chat, 2026-10-17.
- 2026-10-17 — .sav producer field says CAMLEAP
  (`src/data-management/spss/sav-writer.ts`). Issue: the 60-byte product
  field of every .sav header read "CAM-LEAP"; the platform name is CAMLEAP.
  Fix: "@(#) SPSS DATA FILE CAMLEAP ONEFOP". File metadata only: variables,
  values, labels, order and DATASET_SCHEMA_VERSION unchanged; the golden-digest
  test proves no other byte moved. Approved by the owner in chat, 2026-10-17.
- 2026-10-17 — official PDF footer and registration e-mails say CAMLEAP
  (`src/pdf/onefop-puppeteer.service.ts`, `src/services/pdf-data-mapper.service.ts`,
  the seven `src/pdf/templates/dynamic/*.hbs` fallbacks,
  `src/dsmo/notification.service.ts`). Issue: the footer read « … via la
  plateforme CAM-LEAP » / "… via the CAM-LEAP platform", and the three
  registration e-mails used "CAM-LEAP" in body and subject. Fix: CAMLEAP;
  wording, layout and every other PDF field unchanged.
  `src/common/brand-name.spec.ts` keeps the old spelling out. Approved by the
  owner in chat, 2026-10-17.
- 2026-10-17 — dataset v12 (a): Project/Programme nature, status and
  stopReason stored as the option string (E2E defect B1;
  `QuestionnairesService.mapNature`, `mapProjectStatus`, `mapStopReason`,
  migration `20261023120000_pp_identification_option_strings`). Issue:
  PP_S1Q01, PP_S1Q13 and PP_S1Q14 were persisted as `String(code)` — "1",
  "2" — while the .sps declares their VALUE LABELS on the option strings, so
  SPSS applied none and the analyst read a bare code; their siblings
  PP_S1Q05 and PP_S1Q08 held the option string, two codings in one section.
  `onefop-questionnaire.dto.ts` documented the option-string convention for
  all five; three were never given a mapper, as
  `categorical-wording-drift.spec.ts` recorded. Fix: three label mappers
  beside the existing six, used in the create block, plus a data-only
  migration converting existing rows (no column added, dropped or retyped;
  re-running it changes nothing). Values change for three variables; names,
  widths, order and the dictionary are unchanged, so
  DATASET_SCHEMA_VERSION = 12. The Excel « Motif d'arrêt » column shows the
  label. The questionnaire, the normalizer and the DTO contract are
  unchanged. Analyst note:
  `docs/reference/jeu-de-donnees-onefop-version-12.md`. Approved by the owner
  in chat, 2026-10-17.
- 2026-10-17 — dataset v12 (b): value labels for the Section 2 activity
  columns (E2E defect B2; `src/common/pp-activity-options.ts`,
  `PP_ACTIVITY_VALUE_LABELS` in `canonical-schema-adapter.service.ts`).
  Issue: `PP_S2_ACT_nn_TARGET`, `_SUPPORT` and `_SCOPE` carry codes
  ("1".."6", A254) and the .sps declared no VALUE LABELS for them, so a "2"
  was unreadable without the questionnaire. Fix: the label maps the PDF
  already used move to a shared module and are attached to those three
  columns; registry re-frozen with
  `spss:registry --write --accept-value-labels`. Dictionary only: values,
  names, widths and order unchanged. Caveat: this table is the one
  `AstFieldType.repeatingTable` the compiler never emits, so its options
  exist only in `lib/core/focus/renderers/activities_table.dart` and are
  mirrored by hand in `react-web/src/lib/onefop-activities.ts` and the new
  server module; a change to the Dart list must be carried to both. Approved
  by the owner in chat, 2026-10-17.
- 2026-10-18 — .sps header says how to read a blank text cell (E2E defect
  B11.5; `CanonicalSchemaAdapterService.buildSpssSyntax`). Issue: the run
  reported enterprise companion variables (S4Q02_SLOT*_DESC,
  S4Q02_DOMAIN_*_TEXT, S4Q03_*) exported as "" for a project file « instead
  of the not-applicable code ». Investigation: not a defect in the data. The
  scoping is right (those variables list enterprise/cooperative/CTD/NGO, not
  projectProgram), the blank is the documented v5 convention, and it cannot
  be otherwise — SPSS declares a user-missing value only on a text of at
  most 8 characters, and of the 479 text variables the narrowest is A10
  (widths A10…A2000); `sav-writer.ts` carries missing values for numeric
  variables only. Writing a sentinel such as "-98" would be ordinary data in
  371 columns of a project file: a category in every frequency table, and a
  break for any syntax testing `= ""`. Decision: no value changes. The header
  instead states that a blank text cell does not distinguish « non posée »
  from « sans réponse », says why, and gives the formType recipe
  (`TEMPORARY. / SELECT IF formType = '…'.`), printed only when formType is
  in the file. Dictionary wording only, like defect 21: variable names,
  values, widths, order and DATASET_SCHEMA_VERSION (12) unchanged. Approved
  by the owner in chat, 2026-10-18.
- 2026-10-18 — the reference period is named, not printed as dates
  (`react-web/src/lib/campaign-period.ts`, `inPeriodPhrase`;
  `referencePeriodKind` in `onefop-period-label.ts`). Issue: the AST carries
  « du 1er Janvier 2026 à ce jour » as a placeholder and the React wizard
  replaced it with the round's date range, so some thirty question labels
  read « du 01/10/2026 au 31/12/2026 ». Decision: the placeholder becomes the
  round NAMED — « au cours du trimestre » / "during the quarter", the wording
  the official PDF already uses for the project outcomes column
  (`src/pdf/i18n/{fr,en}.json` projectProgram.outcomes.current) — for every
  form type, with the kind of period read from the round's own code
  (quarter / semester / year) and the date range kept as the fallback when
  that code names no kind. The exact bounds were printed once, on the wizard
  masthead, until 2026-10-22: the owner then dropped them as repeating the
  round's name, and the masthead reads one sentence, « Recensement emplois
  modernes des Entreprises pour le 4e trimestre 2026 »
  (`ModernJobsHeader.tsx`). The wizard no longer prints the bounds anywhere. The project KPI column follows (« Réalisations au cours du
  trimestre »); its two outlook columns still name no year, which is still
  ONEFOP's to answer. The admin file view rewrites from the file's own round
  code, so a reviewer reads the question the respondent answered. No
  statistical semantics, cell key, variable or dataset version change.
  Approved by the owner in chat, 2026-10-18.
- 2026-10-18 — dataset v13: project table 4.6 collects the nature of the
  vulnerability (`lib/core/focus/compiler/onefop_ast.dart`, `ppS4Q06`;
  `QuestionnairesService.buildVulnerableNamedRows`;
  `canonical-schema-adapter.service.ts`; `pdf-data-mapper.service.ts`;
  `react-web/src/components/onefop/tables/resolveGuidedScope.ts`). Issue: the
  printed project form contradicts itself — its row stub reads « Nature de
  vulnérabilité » and its French question asks « selon le statut et la nature
  de la vulnérabilité », but the three rows printed under them are 4.5's CSP
  and its English question is 4.5's line pasted again. The enterprise form's
  identical question (S22Q05), same French wording, prints Déplacés internes
  / Réfugiés / Orphelins, which is what the platform collects for enterprise,
  cooperative, CTD and NGO (FIX-9). Collected by CSP the indicator was
  comparable with no other questionnaire, and the nature of the vulnerability
  — the variable itself — was never collected for projects. Decision: 4.6
  becomes a `vulnerable_named_rows_table` with those three rows; the question
  label is unchanged, since it already asked for this. Cell keys become
  `pp_s4q06_<nature>_<status>_<sex>`; the 18 `pp_s4q06_{cadres,foremen,
  workers}_*` variables are retired in the frozen registry (names reserved,
  never reused) and DATASET_SCHEMA_VERSION = 13. No Prisma migration:
  `VulnerableType` already held DEPLACES_INTERNES, REFUGIES and ORPHELINS,
  and its CSP members stay for rows already stored. A file submitted before
  v13 keeps its answers under the retired names and is blank in the new
  columns: the two are not the same variable, so nothing is converted. 4.5
  (handicap) stays by CSP. The submit-time completeness check asks for the
  cells the wizard writes, the mismatch that refused the enterprise
  submission in C1–C3. Approved by the owner in chat, 2026-10-18. Analyst
  note: `docs/reference/jeu-de-donnees-onefop-version-13.md`.
- 2026-10-19 — project Section 3 is checked, and its two forecast columns are
  not (`missingOutcomeCells` / `validateOutcomesTable` in
  `react-web/src/lib/onefop-validation.ts`). Issue: the outcomes grid
  (`kpi_period_table`, `s3kpi_*`) carries no `_RESPONSE_STATUS` — the paper
  form prints no selector for it — so `isReported` was never true in the
  wizard, and the server's completeness check, which walks the tables marked
  REPORTED, never saw it either. A project could tick an outcome in the
  preliminary questionnaire and file the section blank, refused by nothing.
  Decision: the « Réalisations » figure of every outcome the quiz opened is
  required, and blocks Suivant and submission in the wizard; a row the quiz
  did not open already holds the 0 the quiz wrote for it, and « aucun
  bénéficiaire » zeroes all four, so neither is asked for anything. The two
  outlook columns (`outlook_dec`, `outlook_june`) are NOT required, because
  which December and which June they name is still ONEFOP's to answer (E2E
  2026-10-19): a column whose reference period is undecided cannot be demanded
  of a respondent. They are still checked for a whole, non-negative count when
  one is given. When ONEFOP names those periods, this entry is what to
  revisit. The preliminary questionnaire also reads an outcome from any of its
  three columns, not the realised one alone, so a file carrying only a
  forecast is no longer read as « aucun bénéficiaire » and zeroed (§9).
  Server-side enforcement is deliberately NOT added: that check is driven by
  the REPORTED statuses, and giving this table a synthetic status would put a
  key in the submitted data that the canonical form has no question for — that
  half needs a decision of its own. No schema, cell key, variable or dataset
  version change. Approved by the owner in chat, 2026-10-19.
- 2026-10-19 — a project's type of entity is asked at registration, and the
  project form names that body (schema change; migration
  `20261024120000_company_project_nature`). Issue: PP_S1Q01 read « Nature de
  la structure » though only one of its four answers is a structure, and
  registration offered « Projet ou programme », which a supervised structure
  could not recognise itself in. Decision: the registration option reads
  « Projet, programme ou structure sous-tutelle » and asks « Type d'entité »
  (required for PROJECT_PROGRAM, server-side `@IsIn` on PP_S1Q01's four option
  strings); `Company.projectNature` (nullable) stores that string, and the
  wizard pre-fills PP_S1Q01 from it (`onefop-autofill.ts`), as `ctdType` does
  CTD_S1Q01; the respondent's answer still wins. PP_S1Q01's AST label becomes
  « Type d'entité » / "Type of entity"; id, path, options and stored values are
  unchanged. Once PP_S1Q01 is answered, Sections 0 and 1 name that body
  (`react-web/src/lib/pp-nature-wording.ts`): S0Q02, the Section 0 intro and
  examples, PP_S1Q02 « Nom du programme », PP_S1Q13, the Section 1 heading
  and rail, and the Section 2 rail entry (the identity card under that heading
  reads « Désignation et tutelle », so it does not repeat it); unanswered or « Autres », they
  say « du projet ou du programme ». NOT changed: the official PDF (its
  S1Q01/S1Q02 wording), the Excel « Nature de la structure » column, and
  PP_S1Q01's .sps variable label, held at « Nature de la structure » by
  `EXPORT_LABEL_OVERRIDES` (`src/data-management/spss/export-labels.ts`, E12)
  — « Type d'entité » is formType's label, and sharing it would make the E10
  pass relabel formType in every export. Registrations made before this have
  no value and are asked PP_S1Q01 as before. Approved by the owner in chat,
  2026-10-19. Committed 2026-10-20 on the owner's instruction, after being
  told that the .sps VARIABLE LABELS are read from the AST
  (`labelFr: field.label.fr`), so the same pass's other AST wording edits DO
  change the dictionary: « Milieu de résidence » → « Milieu d'implantation »
  (S1Q03, COOP/CTD/ONG_S1Q04, ADMIN_S1Q03, PP_S1Q05; "Area" → "Area of
  operation"), « Nombre d'employé(s) permanent(s) » / « de poste(s)
  vacant(s) » made plural (CTD_S1Q09–10, ONG_S1Q10–11, PP_S1Q15–16),
  PP_S1Q02 « Nom du projet / programme », PP_S1Q04, PP_S1Q12 « Ministère /
  organisme de tutelle », PP_S1Q13 « Statut du projet / programme ». Variable
  names, values, value labels and DATASET_SCHEMA_VERSION are unchanged
  (`spss:registry` reports no change).
- 2026-10-20 — employer table 2.2.3 (S22Q03, recruitment by diploma) reaches
  the SPSS/CSV dataset (`CanonicalSchemaAdapterService.s22q03Cell`,
  `S22Q03_DIPLOMA_BY_SLUG` in `canonical-schema-adapter.service.ts`). Issue:
  every s22q03_* variable was blank for every employer file (E2E 2026-10-20,
  submission b6bd2eaa). The wizard stores the table by staff category
  (`s22q03_<csp>_<diploma>_<sex>_<age>`, OnefopDiplomaData.cspCategory), the
  dataset carries diploma × sex × age only (`s22q03_bac__gce-al_male_25_34`),
  and the resolver matched neither the category, the diploma code (BAC vs
  bac__gce-al) nor the age band (AGE_25_34 vs 25_34). Fix: a dataset cell is
  the SUM over staff categories of the stored rows for its diploma, sex and
  age band; a total the file did not store is summed from its detail cells; a
  REPORTED table counts an absent cell as 0, a NONE table stays blank (as
  2.2.1 does). Variable names, labels, order, the frozen registry and
  DATASET_SCHEMA_VERSION (13) are unchanged; only values that were wrongly
  blank are filled. The per-category breakdown stays out of the dataset — adding
  it would be a new dataset version and a decision of its own. The official PDF
  and the Excel export already read this table correctly and are unchanged.
  Approved by the owner in chat, 2026-10-20.
- 2026-10-22 — project Section 2 (activities, `PP_S2_ACTIVITIES`) needs at
  least one complete line (`missingActivitiesCells` / `validateActivitiesTable`
  in `react-web/src/lib/onefop-validation.ts`). Issue: the table carries
  `required: false` and no `_RESPONSE_STATUS`, and only a started line was
  checked, so a project could file Section 2 empty. Owner's rule, in chat
  2026-10-22: no table or question of the ONEFOP wizard is optional; the quiz
  hides only the tables it gates, and a table it does not gate is always shown
  and must be answered. Fix: an empty table owes its whole first line; it
  blocks Suivant and submission in the wizard. On the server, a final project
  submission without one line whose six cells are all filled is refused with
  the usual 400 « Informations obligatoires manquantes … / Missing required
  information … », `missingFields: ['projectProgram.activities']`
  (`hasCompleteProjectActivity`, `enforceFinalRequiredFields` in
  `src/questionnaires/questionnaires.service.ts`); drafts are not checked.
  Server enforcement approved by the owner in chat, 2026-10-22. NOT done: a
  quiz question letting a project declare « aucune activité » (written, then
  withdrawn the same day — it needed a status key the canonical form has no
  question for, see the 2026-10-19 entry); the AST's `required` flag. Contact and
  write-in slots (second phones, PO box, website, « Autre (à préciser) »,
  domain/reason lines 2–3) remain optional pending the owner's ruling.

- 2026-10-25 — registration coverage measures the year, not the register
  (`coverageRate` in `src/pilotage/pilotage-coverage.ts`, its three call sites
  in `pilotage.service.ts`). Issue: the rate divided the cumulative
  `registered` stock — every establishment ever registered and still active —
  by the sum of that year's registration-campaign quotas
  (`onefopCampaignIds`, purpose = REGISTRATION). That is a stock over a flow:
  from the second year on, the ratio passed 100 % on registrations the year's
  quota never asked for, every territory settled in the top band whatever it
  had done, and the six attainment bands stopped discriminating. Fix: the
  numerator becomes `registeredInYear`, which the response already carried and
  displayed in its own column. Consequences, stated to the owner before
  approval: every rate on the screen changes, usually downwards; a past year
  re-reads with its own registrations only; and the ranking's band
  distribution moves with it. Nothing is removed — the cumulative stock stays
  in the grid's « Inscrits » column beside the rate, so both readings remain
  available. The quotas themselves, the campaigns folded, the variables, the
  exports and the dataset version are untouched; this is the coverage view's
  ratio alone, and no SPSS, Excel or PDF output reads it. The same numerator
  is used by the `totals` row added in the same pass, so the headline and the
  territory rows cannot disagree. Approved by the owner in chat, 2026-10-25,
  after the trade-off was put to them twice. NOT decided here: whether a
  registration quota is meant as a target for the register's size rather than
  for the year's new registrations — if ONEFOP says it is the former, this
  entry is what to revisit, and the fix would be to change the denominator,
  not to put the stock back in the numerator.

- 2026-10-25 — registration coverage stays period-specific when viewed by
  semester or quarter (`getSemesterCoverage`, `getQuarterCoverage` in
  `src/pilotage/pilotage.service.ts`). Decision: each registration-campaign
  quota applies to its reference quarter; semester coverage sums the selected
  two quarters' quotas and approvals, quarter coverage uses that quarter only,
  and annual coverage folds all four. An annual target must therefore be
  allocated across the corresponding quarterly campaigns, not entered wholly
  against one quarter. The UI explains this in the coverage help. No
  apportionment is inferred, and no formula or stored statistical value
  changes. Approved by the owner in chat, 2026-10-25.

- 2026-10-25 — registration quotas gain an entity-type dimension, at region ×
  type (schema change; migration `20261025140000_campaign_quota_entity_type`).
  Issue: `CampaignQuota` was scoped by territory alone (TERRITORIAL with a
  region and optional department, or the ADMINISTRATION cohort), so the
  coverage view's « Par type d'entité » tab could carry no quota and no rate —
  there was nowhere to store one — and ONEFOP could not state how many
  establishments of a given type a region was expected to register. Decision:
  `entityType OnefopEntityType?` on CampaignQuota, nullable, null meaning a
  quota covering every type, which is what every row written before today is.
  Additive migration (`ADD COLUMN IF NOT EXISTS`), no row rewritten, no figure
  moved. GRAIN: region × type, chosen by the owner in chat over department ×
  type (≈464 cells a quarter) and a national per-type scope; a row carrying
  both a departmentId and an entityType is refused by `parseTargetBody`, not
  by a CHECK, so the grain can widen later without a constraint to drop.
  CONFLICT RULE: a region may be quotaed in exactly one of three ways — one
  all-types region row (REGION), one row per type (the new ENTITY_TYPE mode),
  or department rows (DEPARTMENT). Any two together are MIXED with no target,
  the rule that has always governed the region/department pair, extended to
  the new axis by the same reasoning: the figures measure overlapping
  populations, so a sum would count the same registrations twice. Per-type
  rows DO sum, because the types partition the register — a company has
  exactly one entityType. ADMINISTRATION keeps its cohort row as its quota,
  since classifyBucket counts those respondents in `central` and never in a
  territory; a type nobody quotaed states null, never a target of zero.
  `replaceScoped` now matches stored rows on (department, type) rather than
  department alone — on the old key it would have deleted every per-type row
  but one as unwanted. No statistical variable, export, PDF or dataset version
  changes: this is the quota model and the coverage view's denominator.
  Approved by the owner in chat, 2026-10-25, with the grain chosen explicitly.
  Delivered in three commits the same day: the data layer (c11a14fd), the
  targets editor's third mode, « Par type d'entité », with one input per type
  and a live regional sum (34fb82da), and the coverage type tab's Quota, Écart
  and Taux columns (0ce19047). Two traps the phases turned up, both fixed and
  pinned by tests: `replaceScoped` matched stored rows on departmentId alone,
  which would have deleted every per-type row but one; and the editor's
  `sameEntries` compared on (department, value), so moving a quota from one
  type to another — same total, different split — read as « no change » and
  was dropped on save. Switching a region INTO per-type does NOT spread its
  region total across the types: that split is the writer's judgement, and a
  guessed one would be stored as though they had made it. STILL OPEN: the
  ranking above the grid lists territories only, so a type behind its quota is
  not ranked anywhere; and `entityTypeQuotaNote` (renamed from
  entityTypeNoQuotaNote, which asserted the absence of what the tab now shows)
  is what to revisit if the grain ever widens to department × type.

- 2026-10-25 — a region can hold one registration quota per entity type
  (schema change; migration `20261025150000_campaign_quota_entity_type_unique`).
  Issue: the entry above gave `CampaignQuota` its `entityType` column but left
  `campaign_quotas_territorial_region_uidx` as it was — `UNIQUE ("campaignId",
  "regionId") WHERE "departmentId" IS NULL AND "scopeKind" = 'TERRITORIAL'`.
  Every per-type row carries exactly that shape (TERRITORIAL, a regionId,
  departmentId NULL) and the index does not mention `entityType`, so all of a
  region's per-type rows shared one indexed tuple: the second insert raised
  Postgres 23505 and, because `writeQuotas` runs in a transaction, took the
  whole save with it. « Par type d'entité » could store one type per region and
  no more — the mode was unusable for what it was built for. The 13 unit tests
  did not see it because they reach the table through the mocked `ScopedTable`
  interface, which carries no constraints; `entryKey` and `shapeRegion` both
  key on (region, department, type), so several rows per region is the
  intended shape, not a misuse. Decision: two partial unique indexes replace
  the one — `(campaignId, regionId) WHERE departmentId IS NULL AND entityType
  IS NULL`, which keeps « tous types » to exactly one row as it has always
  been, and `(campaignId, regionId, entityType) WHERE departmentId IS NULL AND
  entityType IS NOT NULL`, which gives each named type a row of its own. NOT a
  single `UNIQUE (campaignId, regionId, entityType)`: Postgres treats NULLs as
  distinct, so that form would admit any number of all-types rows for one
  region — a worse defect than the one being fixed. That a region holds EITHER
  an all-types row OR per-type rows, never both, stays the MIXED rule in
  `assertNoMixedMode`, kept in application code for the same reason the grain
  itself was left to `parseTargetBody`: a CHECK would have to be dropped and
  rewritten when the grain widens. Additive to the data: every row written
  before 2026-10-25 has `entityType` NULL and lands in the first index exactly
  as before, so no row is read, rewritten or moved, and no statistical
  variable, export, PDF or dataset version changes. Verified against the live
  database inside a rolled-back transaction: three types coexist in one
  region, a duplicate type is refused with 23505 on the new index, a second
  all-types row is refused on the old name, department rows are unaffected,
  and nothing persisted. Approved by the owner in chat, 2026-10-25. The write is
  now covered against real Postgres by `src/pilotage/campaign-quota-pg.spec.ts`
  (`npm run test:pg`; opt-in on PG_INTEGRATION=1, every test in a transaction
  that is always rolled back), which is the one thing the mocked `ScopedTable`
  tests cannot do: eight tests drive the real `writeQuotas`, including the mode
  switches and the index refusing a second row for one type. STILL OPEN: the
  save has never run end to end through the editor — the live database holds
  no REGISTRATION campaign, so nothing can be saved against one until ONEFOP
  creates it.

- 2026-10-25 — a group invitation link can carry the post it is for (schema
  change; migration `20261025160000_staff_invitation_link_post`). Issue: the
  sign-up form behind a group link asks an incoming officer to find their own
  service among the 126 nodes of the organigramme and then their post inside
  it — something the administrator who invites them knows and they often do
  not. Decision: `StaffInvitationLink` gains `serviceCode` and `positionType`,
  both nullable `TEXT`, so the administrator fixes the post when creating the
  link and the officer only confirms it. Plain names, like `region` and
  `department` on the same table, which are not foreign keys either: the
  service is validated against the organigramme when the link is made
  (`assertServiceInScope`), not by a constraint here, so the grain of the
  organigramme can change without a constraint to drop. Additive
  (`ADD COLUMN IF NOT EXISTS`), no backfill: every link created before today
  keeps both NULL, which means what it has always meant — the officer chooses
  service and post — so no row is read, rewritten or moved, and no live link
  changes behaviour. That fallback is PERMANENT, not a transition: whether a
  NEW link may still be made with no post is a rule for link creation and is
  enforced there, never settled by migrating old rows. No statistical
  variable, export, PDF or dataset version changes; this is the invitation
  link's payload. Approved by the owner in chat, 2026-10-25. Nothing reads the
  two columns yet: link creation, the wizard and ONEFOP's own posts are
  phases 2 to 4 of `docs/plans/staff-invitation-wizard.md`. STILL OPEN there:
  whether a link may be created with no post at all, and the two ONEFOP
  questions of Phase 4, both of which need the owner.

- 2026-10-25 — an officer signing up through a group link chooses their own
  territory, and the link's territory is its intended scope only (RBAC;
  `StaffInvitationLinkService.signUp` and `resolveSignupTerritory`,
  `src/auth/staff-invitation-link.service.ts`; `GroupSignUpForm`). Issue: the
  link fixed the account's region and department (`region: link.region`), so a
  WhatsApp group covering a delegation could only produce accounts for that
  one territory, and the service's own `requiresRegion` /
  `requiresDepartment` flags — already in the data and already on the wire —
  were ignored by the form. Decision: the FORM asks for the region, and the
  department when the chosen service requires one, and the SERVER stores what
  the officer chose after validating it against the Region and Department
  tables (by id or normalized name, the department within the chosen region).
  The link's own region/department are no longer the account's; the sign-up
  page now labels them « Portée territoriale du lien », not the account's
  territory. This REPLACES the safety line this service used to carry, « the
  territory comes from the link, never from the sign-up request », which is
  why it is recorded here: §14 makes a geographic boundary a security
  boundary, so a later agent must not read the change as drift and undo it.
  RESIDUAL RISK, stated plainly: nothing now confines the choice to the link's
  scope, so a link posted for the Centre delegation can yield a
  REGIONAL_ADMIN request for any region. The only control is approval — the
  account is created PENDING_APPROVAL and inactive, as before — and the
  approver is shown no warning that the chosen territory differs from the
  link's. The role is still the level's and never the holder's, and a group
  link still never produces an ADMIN_ONEFOP. The post is likewise the link's
  when it carries one, and a service or post sent in the request is then
  ignored, not trusted. Also in this pass: the matricule became required at
  sign-up (client and server), since an approver checks it against the
  service's own register; accounts created before today keep none. Approved by
  the owner in chat and recorded in
  `docs/plans/staff-invitation-wizard.md` (Phase 3), 2026-10-25; delivered in
  `f429e41b`, which carried no entry here — this is that entry.
  SINCE SETTLED, 2026-10-26 (`cf0c32a7`): the approver DOES see the link's
  scope. `AuthService.listUsers` carries the scope of the link an account
  came through — read from the sign-up's STAFF_INVITATION_LINK_USED audit
  row, so no column was added to User — and the pending-staff queue names it
  under the territory the officer chose, with a warning when the two differ
  (`invitationScopeMismatch`, `react-web/src/lib/user-directory.ts`). Only
  what the link actually fixed is compared, so a central link (no territory)
  and a regional link (no department) never report a mismatch, and a missing
  audit row or deleted link reports none either. It is a SIGNAL, NOT A BLOCK:
  the officer's choice is still stored as given and the server still does not
  refuse it, which is what the owner approved. STILL NOT decided: whether a
  choice outside a delegation link's own region
  should be refused outright — if ONEFOP wants the link to bound the choice,
  this entry is what to revisit, and the fix is to check `link.region` in
  `resolveSignupTerritory`, not to put the link's territory back in the
  account. A further trap to know: the level, not the service, is what makes
  an account territorial, but the territory is driven by the service's two
  flags. Every DREFOP service currently sets `requiresRegion` and every
  DDEFOP service `requiresDepartment`, so today a delegation sign-up always
  yields one; a delegation service added with those flags off would silently
  produce a REGIONAL_ADMIN or DIVISIONAL_ADMIN with no territory.

- 2026-10-26 — one invitation link for a whole region, serving both delegation
  levels, and the link's territory is the account's again (RBAC;
  `LINK_LEVELS`, `LEVEL_ROLES`, `LEVEL_ROOTS`, `assertServiceInScope`,
  `resolveSignupTerritory` in `src/auth/staff-invitation-link.service.ts`;
  `GroupSignUpForm`, `GroupInvitationLinks`, `staff-invitations.ts`).
  Issue: with the territory self-declared (the entry above), nothing said
  which region a territorial officer belonged to except a sentence typed by
  someone no one had verified, read by a national approver who may never have
  met them — and the register's territorial truth is exactly what the
  platform is for. One link per post per territory was the alternative, and
  it needs 10 links for the regional delegations and 58 for the divisional
  ones. Decision (owner, in chat, 2026-10-26): a fourth level, `territorial`,
  which is one REGION's entire staff. It pins the region, names no post, and
  offers both delegation subtrees — 28 units instead of 127. The holder picks
  their unit; the ROLE follows that unit's `roleMapping` (DREFOP →
  REGIONAL_ADMIN, DDEFOP → DIVISIONAL_ADMIN), bounded by `LEVEL_ROLES` so a
  unit the level does not cover is refused; the region is never asked and
  cannot be contradicted; a divisional unit is then asked for its DIVISION,
  and only the divisions of the link's own region are accepted. That is what
  ties a divisional clerk to their regional delegate's territory.
  WHY THE DATA ALLOWED IT: the organigramme is a template — ONE `DREFOP` node
  with `requiresRegion`, ONE `DDEFOP` node with `requiresRegion` and
  `requiresDepartment`, 17 and 11 services in their subtrees — so a region
  was always a property of the account, not of the service.
  THIS REVERSES, for every link that pins a territory, the 2026-10-25 entry
  above: `resolveSignupTerritory` now takes each half from the link where the
  link has one. That entry named this as the fix to make if ONEFOP wanted the
  link to bound the choice, and it is the fix that was made — not by putting
  the territory back on the account blindly, but by asking the officer only
  for what the link leaves open. What the previous pass built remains in use
  as the branch for a link with NO territory: the national link that creates
  the ten regional delegates themselves, few enough for a national officer to
  check by hand. The approval queue's "link scope" line (cf0c32a7) still
  reads true; on a pinned link the scope and the account's territory are now
  the same by construction.
  The role is no longer the level's alone — it is the unit's, bounded by the
  level — which is why this is recorded as an RBAC decision: a holder who
  picks a DREFOP unit on a territorial link gets authority over the whole
  region, a divisional one over a division. A false claim there is caught by
  the approver, not by the system; nothing in the data ties a person to a
  bureau before their account exists. NOT changed: a group link still never
  produces an ADMIN_ONEFOP; the post is still the link's when it carries one;
  the matricule is still required.
  No schema change: `level` is already a String column, and a territorial
  link stores `serviceCode` and `positionType` NULL — the nullability those
  columns already had.
  STILL OPEN, and the reason this model needs a second half: a delegate
  cannot issue a link. `manageableRolesFor` gives REGIONAL_ADMIN and
  DIVISIONAL_ADMIN nothing, and `staff-scope.ts` records the owner's
  withdrawal of 2026-10-07 — territorial roles "neither create staff accounts
  nor approve them". Until that is revisited, ONEFOP creates one territorial
  link per region (ten), and the delegate forwards it; the region on those
  links is ONEFOP's typing, not a delegate account's own. If the owner lets
  delegates issue links for their own territory — distribution only, never
  approval — the region becomes inherited from an approved account and the
  chain of custody is complete. Also still open: the head-post cardinality
  rule (one DELEGUE_REGIONAL per region, refused at sign-up), and
  `LINK_MAX_USES` (200), which a region-wide link can approach.

- 2026-10-26 — the assisted-registration form asks a regional admin for the
  department, and a fixed territory is read from the account
  (`registrationTerritoryChoice` in `react-web/src/lib/inscriptions.ts`;
  `react-web/src/app/admin/inscriptions/nouvelle/page.tsx`).
  Issue: /admin/inscriptions/nouvelle split on `REGISTRATION_NATIONAL_ROLES`
  alone — a national role picked the region and the department, every other
  level had BOTH locked to its own posting. But `resolveStaffTerritory`
  (`src/territory/territory-resolver.ts`) requires a REGIONAL_ADMIN's own
  department to be NULL. That level therefore saw « — » in a read-only
  department field, an empty arrondissement list keyed on it, and every
  submit refused with « Région, département et arrondissement sont
  obligatoires » — with no control on screen that could fix it. The page is
  in DIRECTORY_ROLES, so a regional delegate could open it and register
  nobody, ever. The note above the fields said « La région et le département
  sont fixés selon votre ressort », which was false for them: their ressort
  fixes a region only.
  NOT AN AUTHORIZATION CHANGE, which is why it was safe to fix without
  widening anything: `assertTerritorialAuthority` (`src/auth/territory.ts`)
  already admits a REGIONAL_ADMIN anywhere in its own region, so the FORM was
  stricter than the server. This removes a client-side block over a boundary
  the server never drew; the server remains the enforcing copy and still
  refuses a department outside the actor's region, on the territory it
  resolves (`resolveAndValidateTerritory`), not on what the body spelled.
  Decision: one helper states what each level may choose — national picks
  both; REGIONAL_ADMIN has its region fixed and picks any department of it;
  DIVISIONAL_ADMIN has both fixed. The scope note follows the fields, with
  `locationScopeNoteRegion` for the regional case.
  RECORDED HERE BECAUSE OF §14: a later agent reading « the department is no
  longer fixed to the admin's posting » must not restore the lock. The lock
  was never the control, and restoring it disables the level again. Four
  tests in `react-web/src/lib/inscriptions.test.ts` pin the three levels and
  the no-role render, with that reason beside them.
  Second defect fixed in the same lines, and the reason the fixed half is no
  longer state: the locked region and department were seeded into
  `useState`, but `useAuthStore` starts at status "loading" with `user` null
  and restores asynchronously, so on a cold load the initialiser — which runs
  on the first render only — kept the empty string for the whole session and
  the prefill a DIVISIONAL_ADMIN was meant to get never appeared. It worked
  only on a client-side navigation inside an already-restored session. A
  fixed region or department is now read from `user` on every render; only
  the chooseable half is state, which also simplified `hasUnsavedChanges`
  and `resetForm`.
  NOT CHANGED: the route and its roles, `assertTerritorialAuthority`,
  `resolveStaffTerritory`, the public registration wizard, and what the form
  sends. No schema, statistical variable, export, PDF or dataset version
  change. Approved by the owner in chat, 2026-10-26.
  STILL OPEN: the fix has not been exercised signed in — there is no staging
  backend, so it rests on the tests and on the server rules it mirrors. And a
  DIVISIONAL_ADMIN whose account carries no department (which
  `resolveStaffTerritory` forbids today, but a legacy row may hold) still
  reads « — » and cannot submit, with nothing on screen saying why; if that
  turns up in the pilot, the fix is to tell the admin their posting is
  incomplete, not to open the field.

- 2026-10-26 — a territory's DELEGATE approves its own staff, and who approved
  is recorded (RBAC and schema change; migration
  `20261026120000_user_approved_by`; `staffApprovalScope`,
  `assertCanApproveRegistration`, `STAFF_LIST_ROLES` in
  `src/auth/staff-scope.ts`; `approverIdentity`, `listUsers` in
  `src/auth/auth.service.ts`; `assertPostIsVacant` in
  `src/auth/service-post.ts`).
  Issue: staff approval was national only, so the single reader of « I am the
  Littoral delegate, matricule M-12345 » was an officer in Yaoundé who had
  never met them and could verify nothing — while the register's territorial
  truth is what the platform exists for. At pilot scale (10 regions × 17
  services, 58 divisions × 11) that reader would also have been the
  bottleneck for several hundred approvals they could not check.
  THE OWNER'S MATRIX, in chat 2026-10-26:
    staff, regional territory    → regional délégué   | national
    staff, divisional territory  → divisional délégué | regional délégué → national
    entity, regional territory   → regional délégué OR regional admin, either suffices | national
    entity, divisional territory → divisional délégué OR divisional admin, either     | regional → national
  KEYED ON THE POST, NOT THE ROLE. Every service of a regional delegation maps
  to REGIONAL_ADMIN, so the délégué and each of their cadres hold the same
  role; a rule written on the role would let any cadre approve their own
  peers, and could not express the matrix's third row at all.
  `staffApprovalScope` reads DELEGUE_REGIONAL / DELEGUE_DEPARTEMENTAL, which
  the organigramme guarantees is one person per territory (`ServicePosition`
  is unique per service, one DREFOP, one DDEFOP). `positionType` therefore
  becomes authorization-bearing: checked first, it has NO write path after an
  account is created (the user mutations are role, territory, suspend,
  activate, delete, two-factor), and it is read from the DATABASE, never from
  the browser-stored token (§15), which may predate a change of post. The one
  door left is `PATCH /users/:id/territory`, national only, which moves a
  delegate's scope with their posting — coherent, and noted here so it is not
  a surprise.
  CONTAINMENT, NOT STRICT TIERS: the regional délégué covers their region AND
  the divisions inside it, reusing `assertTerritorialAuthority`. Without it
  nobody could approve a division's FIRST delegate — the only authority would
  have been the post being filled. Fails closed throughout: a delegate with
  no territory of their own gets nothing, a non-delegate territorial admin
  gets no staff account at all, and an actor with no id gets no scope.
  THIS REVERSES, in this narrower shape, the half of the owner's 2026-10-07
  decision that `staff-scope.ts` records as « neither create staff accounts
  nor approve them ». Approval returns to the délégué; CREATION does not —
  delegates still issue no link, and `manageableRolesFor` still returns [] for
  both territorial roles, so suspend, delete and re-role stay national, each
  route keeping its own USER_ADMIN_ROLES.
  THE ENTITY ROWS NEEDED NO CODE: `approveCompanyRegistration` asks
  `assertTerritorialAuthority` and nothing else — role and territory, no post
  — which is already « either suffices, first to act wins », including a
  regional admin acting inside their own region's divisions. A test pins that
  the company path does not consult the post, so unifying the two guards
  cannot quietly start demanding the délégué's post for a company file.
  SCHEMA: `User.approvedBy`, nullable, self-referencing like `createdBy` with
  ON DELETE SET NULL, written beside `approvedAt` on every approval. Who
  approved is no longer derivable from anything stored — delegate,
  non-delegate admin or national may each have acted — which is why it is
  recorded, and why the entity rows made it essential rather than nice to
  have. No backfill: an account approved before today reads null, stating
  truthfully that the platform did not record it. Classified secret in
  `public-user.ts`. Rejection still records its actor in the audit log only;
  no `rejectedBy` was added.
  THE SINGULAR HEAD POST (`assertPostIsVacant`): every post but « Cadre » has
  one holder per territory, refused with 409 « Ce poste est déjà occupé dans
  ce territoire. » on BOTH paths that put an account on a post — the group
  link's signUp and the one-person invitation's accept, where a token signed
  yesterday may name a post since taken. ACTIVE and PENDING_APPROVAL hold it
  (two people must not queue for one post); REJECTED never did; a suspended
  or inactive account does not block a replacement. Under this entry it is
  not tidiness: it is what stops a second person reaching a délégué's
  approval authority through a link.
  THE QUEUE: `GET /auth/users` carries `STAFF_LIST_ROLES`, so a délégué can
  see what they must approve, scoped by the SAME `staffApprovalScope` — their
  territory forced into the where clause (a `region` in the query is
  overridden, not honoured), the roles they may approve, and nothing at all
  for a territorial admin who is not a délégué. A READ widens and nothing
  else.
  VERIFIED against the live database by `src/auth/staff-signup-pg.spec.ts`
  (`npm run test:pg`, opt-in on PG_INTEGRATION=1, every test in a transaction
  always rolled back): 5 tests drove the real create / signUp / preview,
  proved the live organigramme carries the flags the model assumes (DREFOP
  REGIONAL_ADMIN + requiresRegion; DDEFOP DIVISIONAL_ADMIN + both), that a
  division of another region is refused, that a held head post is refused,
  and — by re-counting users, links and audit rows, then querying the
  sentinel — that nothing persisted. Delivered in `4cbab848` (authority),
  `f6cc404f` (queue), `9906adaa` (singular post) and the spec.
  STILL OPEN:
  (1) no delegate can reach the queue IN THE APP — `nav-profiles.ts` and
  `/admin/utilisateurs` were left alone by instruction, being edited
  elsewhere; that page's toolbar also calls `users/search` and count queries
  still on USER_ADMIN_ROLES, which need scoping or hiding before the hub
  opens to delegates.
  (2) THE ROLE MODEL IS THE REAL RESIDUAL RISK: every cadre of a regional
  delegation is a REGIONAL_ADMIN, so a délégué approving their own staff is
  opening region-wide accounts, and the platform cannot express a read-only
  territorial officer (CENTRAL_AGENT is national). The ceiling is the
  delegate's own territory and every approval is now attributable, but if
  ONEFOP wants regional clerks without regional authority, that is a new role,
  not a change to this entry.
  (3) a vacant délégué post routes its territory's approvals to national —
  the fallback working as designed, which makes vacancies operational.
  (4) delegates still cannot ISSUE links, so the region on a territorial link
  is ONEFOP's typing rather than a delegate account's own; that is the other
  half of 2026-10-07 and is still the owner's to decide.

- 2026-10-27 — Phase 5 team workflow: a dossier has an assignee, and
  correction can be requested in bulk (schema change; migration
  `20261027140000_phase5_submission_assignee`, NOT applied). Issue: the
  registration queue has carried `users.assigneeId` since the B1 rebuild, but
  the dossier queue had none, so two officers reading one pending file could
  not say who was handling it; and a reviewer could only send files back one
  at a time. Decision: `OnefopSubmission.assigneeId`, nullable, with
  `PATCH /admin/questionnaires/:id/assign` (claim, reassign or release),
  `assignedToMe` on the list and its export, and
  `POST /admin/questionnaires/bulk-request-correction`, which only accepts
  PENDING_REVIEW files, a written reason (10+ characters) and the reviewer's
  attestation, and writes one AUDIT_CORRECTION row per file plus an
  AUDIT_BULK_REQUEST_CORRECTION summary. The registration file gains
  `PATCH /auth/users/:id/assign`, `assignedToMe` on
  `GET /auth/company-registrations`, and `assigneeId`, `assigneeName` and
  `hasSubmitted` (a non-DRAFT declaration exists) on each row. An assignee
  must be an active, non-company agent of the module with jurisdiction over
  the record; reassignment is last-write-wins and records the previous holder
  (DOSSIER_ASSIGNED / REGISTRATION_ASSIGNED). Additive and nullable: every row
  written before today reads NULL and nothing is rewritten. No statistical
  variable, export, PDF or dataset version changes — this is administrative
  routing. Approved by the owner in chat, 2026-10-27; the migration was applied to production on 2026-10-27.

- 2026-11-01 — a reviewer may explain an advisory warning from the dossier
  workspace, recorded under a resolution type of its own (schema change;
  migration `20261101120000_anomaly_reviewer_explanation`;
  `ExplainFindingAction` in `react-web/src/components/admin/DossierExplainFinding.tsx`,
  `explainFindingAnomalies` in `react-web/src/lib/dossier-explain.ts`, the
  REVIEWER_EXPLANATION guard in `EligibilityEngineService.resolveAnomaly`).
  Issue: the workspace showed findings but offered no way to assess one, so an
  advisory warning a reviewer had checked stayed open until endorsement and was
  justified there in a sentence about the whole file. The resolve route
  already existed (claim, territory and revision enforced) and only the
  Quality Centre called it. Decision: « Expliquer » on each WARNING finding,
  for the claim holder only, with a written note (10–2,000 characters); every
  stored row of the finding (one per sex) is closed in turn, each call
  expecting the next file revision, and a refusal stops at once. The
  explained warnings stay listed with note, author and date. NOT for
  blocking findings: the server refuses REVIEWER_EXPLANATION on an anomaly
  whose `isBlocking` is true (400, bilingual), so which check blocks (§7) is
  unchanged. CONSEQUENCE, accepted by the owner: an explained warning no
  longer counts as open, so endorsement no longer asks for a justification
  for it — the justification now sits on the finding itself. WHY A NEW TYPE:
  the Quality Centre describes FIELD_INSPECTION as an on-site check by a sworn
  ONEFOP agent; a desk explanation stored under it would have stated, in the
  audit trail, an inspection that never took place. `AnomalyResolutionType`
  gains REVIEWER_EXPLANATION (additive `ADD VALUE`, no row read or
  rewritten); it maps to RESOLVED, never WAIVED; LEGAL_DEROGATION stays
  national-only; the Quality Centre's dialog does not offer the new type. No
  statistical variable, export, PDF or dataset version changes — eligibility
  depends on open BLOCKING anomalies only, which this cannot close. Approved
  by the owner in chat, 2026-11-01, after the FIELD_INSPECTION mapping was
  set aside. Proposal and Part B (observations on answers, not started):
  `docs/plans/dossier-field-observations.md`.

- 2026-11-01 — a pending file's coherence warnings can be re-checked with the
  current rules (schema change; migration `20261101130000_anomaly_rule_recheck`;
  `QuestionnairesService.recheckCoherence` / `recheckPendingCoherence`,
  `POST /admin/questionnaires/:id/coherence/recheck` and
  `POST /admin/questionnaires/coherence/recheck-pending`; « Recalculer les
  contrôles » in the dossier workspace). Issue: a file keeps the warnings
  computed when it was filed. A rule added or corrected since left real gaps
  unrecorded, so nothing asked about them at endorsement, and left false
  warnings open: every employer file filed before the S22Q03 fix of the same
  day carries a diploma warning whose figures agree. Decision (owner, in chat,
  2026-11-01): the re-check recomputes the flags exactly as submission does
  (`previewCoherence`), ADDS an open, non-blocking warning for each rule that
  now fires with no row, and CLOSES each open coherence warning whose rule no
  longer fires as RESOLVED with a new resolution type, `RULE_RECHECK`
  (additive `ADD VALUE`, no row rewritten), resolvedBy null: the system
  closed it, and the history says so (« Clos à la revérification »). SCOPE,
  chosen by the owner: PENDING_REVIEW files only; a decided, corrected or
  superseded file keeps what it was decided on. It touches only coherence
  warnings (`COHERENCE`, `VT_COHERENCE`), never a blocking or completeness
  anomaly, never a rule a reviewer has explained; a rule closed by an earlier
  re-check that fires again is added again. Each change moves the file's
  revision (a decision taken on the old version is refused) and writes
  COHERENCE_RECHECKED with what was added and closed. Who: the per-file route
  is SURVEY_ADMIN_ROLES inside the actor's territory, read-only roles refused
  (`findForDecision`); the all-pending route is the national ONEFOP admins
  only, one file at a time (session pool). `RULE_RECHECK` is refused on the
  resolve route for everyone, a national admin included. Which check blocks
  (§7) is unchanged: re-check warnings are advisory like all coherence
  warnings. No statistical variable, export, PDF or dataset version changes.
  TO DO ONCE after deploy: run `recheck-pending` as a national admin, so the
  files already filed lose their false S22Q03 warnings and gain the warnings
  now due.

- 2026-11-02 — bulk endorsement asks for the justification single endorsement
  asks for (`EligibilityEngineService.executeBulkVisa`; the bulk dialog in
  `react-web/src/app/admin/dossiers/page.tsx`). Issue: endorsing one file with
  open warnings requires a written justification (`QuestionnairesService.approve`),
  but the bulk path checked only blocking anomalies and the claim, and its note
  was optional — the dialog did not even show a field for it — so a warned file
  could be endorsed in a batch with no justification at all. Decision (owner,
  in chat, 2026-11-02, « close it »): the same rule, applied per file. The
  batch's note is the justification; a selected file with open warnings is
  endorsed only when the note is not blank, and is otherwise refused on its own
  with « Une justification est requise pour viser ce dossier : N
  avertissement(s) ouvert(s) », the rest of the batch going through. The
  justification is recorded on each warned file's AUDIT_APPROVE row, as single
  endorsement records it. The dialog shows the field, required when a selected
  file has warnings, and names those files. Which check blocks (§7) is
  unchanged: warnings still never block, they ask for a reason. No schema,
  statistical variable, export, PDF or dataset version change.

- 2026-11-07 — a registration claim can fail (`expectedAssigneeId` on
  `PATCH /auth/users/:id/assign`, `AuthService.assignRegistration`). Issue: the
  2026-10-27 entry made reassignment last-write-wins, so two reviewers pressing
  « Réclamer et ouvrir » both believed they held the file and the first lost it
  silently. Decision: the queue and the review page send who they showed holding
  the file, and the server answers 409 if that has changed. A caller that omits
  the field is still last-write-wins, so reassignment as recorded above is
  unchanged. No schema change. Approved by the owner in chat, 2026-11-07.

- 2026-11-07 — the establishment ID stays as issued after a correction
  (`AuthService.resubmitRegistration`, `CORRECTABLE_COMPANY_FIELDS`). Issue: the
  ID is generated at registration and carries the entity-type prefix and the
  subdivision code, while a declarant may correct both, so a file corrected from
  enterprise to administration keeps its `EN…` ID. Decision: this is accepted.
  The ID is a stable identifier, not a description of the file: read the type
  and territory from the Company row, never from the ID. Do not reissue or
  rewrite an ID on correction. Owner's decision in chat, 2026-11-07, with the
  alternative (reissuing before approval) put to them.

- 2026-11-07 — an "include archived" read now reaches archived records
  (`hasExplicitArchiveState` in `src/common/archive-predicate.ts`). Issue: the
  middleware saw `archivedAt` only at the top of a filter, so every filter that
  states it inside AND or OR also received `archivedAt: null`: the completed
  tab's archived files, the organisations toggle and the registrations export
  never showed one, and `findSubmissionForArchive` could never find an archived
  file, so a file once archived could not be opened or restored. Fix: the
  archive state is read through AND, and through an OR only when every branch
  states it; NOT and relations are not followed, so a doubtful filter still
  hides archived records. A Company's state is its owner's. Consequence: the
  completed tab, which defaults to including archived files, shows them to
  DOSSIER_READ_ROLES inside their territory, and the completed export follows
  the same toggle. Roles, territory checks and the statistical exports are
  unchanged. Approved by the owner in chat, 2026-11-07, after being told that
  archived files would appear in those lists. Not exercised on an archived row:
  the live database holds none.

- 2026-11-07 — the staff dashboard is withdrawn until it is rebuilt
  (`react-web/src/app/admin/pilotage/page.tsx` deleted; the « supervision » hub
  in `_routes.ts`, `nav-profiles.ts`; `role-navigation.ts`; `home/page.tsx`).
  Issue: the owner decided to take the current dashboard out and develop it
  later. Decision: no route, rail entry or /home link remains. Each role now
  starts on the first page its rail offers (`adminHomeFor`): /admin/inscriptions,
  /admin/dossiers for ADMIN_ONEFOP_SUBMISSIONS, /admin/etablissements for
  CENTRAL_AGENT, the journal for AUDITOR; a role with no rail goes to /home.
  /admin/pilotage redirects temporarily to /admin/inscriptions
  (`next.config.ts`), and RequireAdminRole moves on any role refused there.
  CONSEQUENCE: the campaign activity, review-status and registration trend
  charts appear nowhere. KEPT for the
  rebuild: the backend `/admin/pilotage/*` routes, which /admin/cibles, the
  queue badges and others still read; PILOTAGE_READ_ROLES;
  `CampaignActivityTrendChart`, `CampaignReviewStatusChart`,
  `RegistrationTrendChart` and `pilotage-timeline.ts`, now unused; the
  `adminPilotagePage` messages and `cam-dash-*` styles, which other screens
  share. No schema, statistical variable, export, PDF or dataset version
  change. Requested by the owner in chat, 2026-11-07.

- 2026-11-07 — read-only central staff may open /admin/cibles (RBAC;
  `COVERAGE_READ_ROLES` in `react-web/src/lib/roles.ts`, `_routes.ts`,
  `nav-profiles.ts`, `canReadCampaignReturns` / `canReadRegistrationCoverage`
  in `pilotage-targets.ts`, `cibles/page.tsx`). Issue: withdrawing the dashboard
  left CENTRAL_AGENT with no screen for the returns and coverage figures the
  server already lets it read (PILOTAGE_READ_ROLES,
  PILOTAGE_COVERAGE_READ_ROLES). Decision: the « collecte » hub and
  /admin/cibles open to it with two views, Suivi des retours and Couverture.
  Quotas stay hidden and `?vue=relances` falls back to its default view. It
  reads the active campaigns through `campaigns/active`, and `GET /campaigns`
  stays closed to it. Frontend only: no server role, route or query changed,
  so a write is still refused there. Do not widen `canListCampaigns` or
  SURVEY_ROLES to solve a read need of this role. No schema, statistical
  variable, export, PDF or dataset version change. Approved by the owner in
  chat, 2026-11-07.

- 2026-11-08 — a company registration is decided by the officer who holds it
  (RBAC/workflow; `AuthService.assertRegistrationDecidable` and
  `writeRegistrationDecision` in `src/auth/auth.service.ts`;
  `registrationDecisionModel` in `react-web/src/lib/registration-decision.ts`;
  `/admin/inscriptions/[id]`). Issue: approve, reject and request complements
  never read `assigneeId`, and the review page showed its decision buttons
  under « Réclamée par X », so two officers could decide one file; the
  revision check stopped the second only when the first had already
  committed. Decision: a decision on a file another officer holds is refused
  with 409 « Un autre agent a réclamé cette inscription. Reprenez-la pour
  décider. » A decision on a FREE file claims it: the write is conditional on
  the holder it read, and leaves the file assigned to the officer who decided,
  so a colleague who claims in between gets a 409 instead. On a colleague's
  file the page replaces the decision buttons with « Reprendre le dossier », a
  confirmed reassignment through the existing `PATCH /auth/users/:id/assign`
  (with `expectedAssigneeId`), recorded as REGISTRATION_ASSIGNED with the
  previous holder. Staff-account approval is NOT covered: it has no claim. In
  the same pass, R-3 of
  `docs/audit/admin-registration-submission-ux-audit-2026-11-08.md`: when the
  file cannot be approved as it stands (a value marked non-compliant, a value
  left empty, data the ID needs), « Demander des compléments » is the primary
  action, as in the dossier workspace. Not changed: the dossier workspace,
  which still requires an explicit claim, and registration claims, which
  still do not expire (SINCE 2026-11-09 THEY DO: see the entry below). No
  schema, statistical variable, export, PDF or dataset version change.
  Approved by the owner in chat, 2026-11-08.

- 2026-11-09 — a claim has a deadline: 2 hours for a registration, 12 hours
  for a submission, fixed from the claim and running round the clock; past it
  the claim is released and the miss is recorded against the officer (schema
  change; migration `20261109120000_registration_claim_deadline`;
  `src/auth/registration-claim-policy.ts`,
  `src/questionnaires/review-claim-policy.ts`,
  `src/claims/claim-expiry.scheduler.ts`). Issue: registration claims never
  expired, so a file held by an officer who stopped working on it dropped out
  of every colleague's queue with nothing to show it; submission claims lapsed
  after 12 hours WITHOUT ACTIVITY, so saving a progress note kept a file
  indefinitely. Owner's rule, in chat 2026-11-09: colleagues see who holds a
  file; a claimed registration must be treated within 2 hours and a submission
  within 12, after which it returns to the pool automatically; and a reviewer
  who misses the deadline carries a negative signal. Decisions taken with it:
  the clock is FIXED from the claim (nothing short of a decision extends it);
  it runs round the clock, nights and weekends included; the officer may claim
  the file again at once, but every lapse is recorded, so re-claiming never
  hides a miss; the signal is shown to the officer and to their supervisors
  (national admins and the délégué of their territory), never to colleagues.
  Mechanism: `User.registrationClaimedAt` (nullable, additive) holds the claim
  time of a registration; `OnefopSubmission.claimActivityAt` keeps its name but
  now means the claim time — saving progress or resolving a finding no longer
  moves it. Lists read a lapsed claim as free at once (`freeRegistrationWhere`,
  `admin-list-filter.ts`); a sweep every 5 minutes releases it in the database
  and writes `REGISTRATION_CLAIM_EXPIRED` / `DOSSIER_CLAIM_EXPIRED` with
  `previousAssigneeId` and reason `DEADLINE` — those audit rows ARE the
  negative signal, there is no separate table. Only a PENDING_APPROVAL
  registration is on the clock: a file sent back for complements waits on the
  declarant, and its holder gets a fresh 2 hours when it is resubmitted. An
  assisted registration is held by its author from creation, on the same
  clock. A decision by an officer whose claim lapsed is refused with 409
  (`REGISTRATION_CLAIM_LAPSED`); a colleague's lapsed claim reads as a free
  file. Backfill at deploy: a held registration takes the time of its latest
  claim record, else the deploy time, so anything held more than 2 hours is
  released by the first sweep; a held submission with no time gets the deploy
  time. Durations are `ONEFOP_REGISTRATION_CLAIM_HOURS` (2) and
  `ONEFOP_REVIEW_CLAIM_INACTIVITY_HOURS` (12, historical name). No statistical
  variable, export, PDF or dataset version changes; no role changes, and one
  read route added in phase 4 (below).
  Approved by the owner in chat, 2026-11-09. Delivered in four commits the
  same day: (1) the server — deadline, release, record (c2ee6fe8); (2) the
  registration queue's « Réclamées par un collègue » view, with the holder's
  name and « Expire dans … » (amber in the last 30 minutes), and the time left
  on the review page (4068745c); (3) the same view and time left on the
  submission list, from `claimExpiresAt` (13f40059); (4) the signal on screen
  (4998fdf0): the officer's own count over 30 days on their queue
  (`GET /claims/lapses/me`, the caller only), and a « Délais dépassés » column
  on the team page (`claimLapses` on `/audit/actor-summary`), filled for
  national admins and the délégué of the territory — the post read from the
  database, as `staffApprovalScope` does — and null for any other territorial
  admin, who is a colleague. Only releases with reason DEADLINE count; earlier
  INACTIVITY releases are not held against anyone.
  Gaps closed the same day: (a) the national reviewers (ADMIN_ONEFOP,
  ADMIN_ONEFOP_REGISTRATIONS, ADMIN_ONEFOP_SUBMISSIONS), absent from the
  territorial roster, get their own table on the team page for the
  SUPER_ADMIN only (`nationalLapses`) — the one role that manages theirs
  (`manageableRolesFor`); an ADMIN_ONEFOP is their colleague and gets null.
  (b) A claim taken BEFORE the rule cannot have missed it, yet the first sweep
  releases every older claim with reason DEADLINE (it did so on the shared
  database on 2026-11-09 at 03:45 UTC, from a local watch-mode backend: four
  submission claims of 1 and 8 November). Those releases are correct but are
  not misses: a lapse counts only when the claim it ends was taken at or after
  `claimSignalFrom()` (`src/claims/claim-lapses.ts`), by default
  2026-11-10T00:00Z; set ONEFOP_CLAIM_SIGNAL_FROM to the deployment time to
  count from it exactly. What is released and recorded is unchanged.
  Exercised in a browser against the shared database, read-only: the team
  page (lapse column and national table), the submission list's colleagues
  view, the officer's note (absent once the pre-rule releases stopped
  counting). STILL OPEN: the registration queue and review page cannot load
  until the migration adds `registrationClaimedAt`, so they are checked after
  the deploy only.

- 2026-11-09 — registration records and the establishment register have two
  primary destinations, not three (workflow/navigation; owner decision in
  chat). Issue: « Organisations enregistrées » listed ACTIVE + REJECTED
  company/account rows while `/admin/etablissements` listed the same rows plus
  pending accounts, so neither name described a distinct administrative
  object. Decision: `/admin/inscriptions` is one registration-record list;
  PENDING_APPROVAL remains its default claim queue, while
  COMPLEMENTS_REQUESTED, REJECTED and ALL are status filters of the same list.
  `/admin/etablissements` is the approved register only: `User.status=ACTIVE`,
  with `isActive` distinguishing active and suspended accounts. Rejected
  applications never appear in that register. The organisations navigation
  entry and table are removed; old `vue=organisations` URLs redirect by intent,
  team drill-down opens registrations, and coverage drill-down opens the active
  approved register. Archive stays orthogonal and reversible (`archivedAt`,
  `archivedBy`, `archiveReason`): rejected archive/restore is managed from the
  registrations status filter, approved archive/restore from the register's
  explicit include-archived filter. It is exceptional record removal, not a
  rejection, suspension or closure status. Account lifecycle actions move to
  the register. `/companies` gains opt-in `registeredOnly`, `includeArchived`
  and department filters; defaults for other web/Flutter consumers are
  unchanged, and explicit geography is ANDed with the caller's server scope.
  No schema, statistical variable, questionnaire, export, PDF or dataset
  version change.

- 2026-11-09 — survey review and completed decisions use one submission-record
  list (workflow/navigation; owner decision in chat, applying the registration
  table audit to survey submissions). Issue: « Examen des télédéclarations »
  and « Dossiers terminés » queried and rendered the same OnefopSubmission
  records through `GET /admin/questionnaires`, differing only by status set,
  archive default, columns and actions. Decision: `/admin/dossiers` defaults to
  PENDING_REVIEW + CORRECTION_REQUESTED; COMPLETED
  (APPROVED + REJECTED + SUPERSEDED), individual statuses and ALL are filters
  of that same list. The separate completed navigation entry is removed and
  old `vue=completed` URLs migrate with their filters and archive state. Claims,
  waiting signals and bulk decisions remain limited to claimable statuses;
  terminal selections retain decision columns, archive/restore, audit and
  reopen-for-correction (only unarchived APPROVED files and existing roles).
  Archive inclusion is explicit for every status, which also makes archived
  pending/correction records recoverable. Follow-up remains separate because
  it lists establishments without a received campaign file; the quality centre
  remains separate because it lists anomalies. The backend's `view` parameter
  remains only an internal count/archive compatibility contract; status or
  statuses determines list membership. No schema, questionnaire, statistical
  variable, PDF or dataset version change.

---

# 22. DEFAULT OPERATING PRINCIPLE

When uncertain:

DO NOT GUESS.

Inspect the repository.

If the question is statistical, consult the ONEFOP domain rules.

If the question is architectural, consult the CTO.

If the question is UX-related, audit the interface before coding.

If the change affects multiple domains, escalate to the CTO.

CAM-LEAP correctness is more important than coding speed.
