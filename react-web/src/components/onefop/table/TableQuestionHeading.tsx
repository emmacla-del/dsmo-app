"use client";

import { createContext, useContext, type CSSProperties } from "react";
import { useTranslations } from "next-intl";
import { CodedLabel } from "@/components/onefop/ui/QuestionCode";
import { InfoTooltip } from "@/components/onefop/ui/InfoTooltip";

/**
 * The one heading a statistical table gets: the question it asks.
 *
 * Three renderers put a table on a respondent's screen — AdaptiveStatisticalTable
 * (the quiz-gated matrices), TableRenderer (the classic grids: 4.6 and the
 * project's outcomes table among them) and ActivitiesTableRenderer — and each
 * used to draw that question differently: an <h2> at --cam-font-size-lg in one,
 * a small bold <p> in the second (no heading at all for a screen reader), an
 * <h2> styled like the small <p> in the third. On the project form's Section 4
 * the difference showed between two neighbouring tables.
 *
 * All three read this now, so one table's question looks like the next one's.
 * `style` is for the gap below the heading only: the adaptive tables sit in a
 * flex column with its own gap, the other two in a plain block.
 */
export const tableQuestionHeadingStyle: CSSProperties = {
  fontFamily: "var(--cam-font-sans)",
  fontSize: "var(--cam-font-size-lg, 1.125rem)",
  fontWeight: "var(--cam-font-weight-medium)",
  color: "var(--cam-text)",
  lineHeight: 1.35,
  margin: 0,
};

/**
 * How to fill the table in ("Indiquez le nombre … par catégorie, sexe et
 * âge"), set by the gateway that opened it (ConditionalTable). It used to be
 * a bold line of its own between the table's name and its question; it is
 * now an ⓘ at the end of the question (owner, 2026-10-22).
 */
export const TableInstructionContext = createContext<string | null>(null);

/**
 * The table's blocking message after Continuer (« 2 cases restent à remplir »),
 * set by ConditionalTable. On a phone in Guidé it is drawn under the table's
 * short name, with the advisory chip below it, instead of above the name
 * (owner, 2026-11-29); everywhere else ConditionalTable draws it above.
 */
export const TableErrorContext = createContext<string | null>(null);

export function TableQuestionHeading({
  code,
  text,
  style,
}: {
  code: string | null | undefined;
  text: string;
  style?: CSSProperties;
}) {
  const instruction = useContext(TableInstructionContext);
  return (
    <h2 className="cam-table-question" style={{ ...tableQuestionHeadingStyle, ...style }}>
      <CodedLabel code={code} text={text} />
      {instruction && <InfoTooltip content={instruction} />}
    </h2>
  );
}

/**
 * Guidé on a phone: what the section says about the table in hand — the
 * part's name (the topic chips show it) and, when the part holds several
 * tables, « Tableau n sur N ». SectionRenderer provides it; only
 * AdaptiveStatisticalTable's guided view reads it.
 */
export interface PhoneTableHeading {
  name: string;
  tableOf: string | null;
  /** What Valider leads to from the table's summary: the part's next table, or the next topic. */
  next: string | null;
}
export const PhoneTableHeadingContext = createContext<PhoneTableHeading | null>(null);

/**
 * The top of every table screen on a phone (owner, 2026-11-29,
 * phone-wizard-phase1.md « Question block »): « Question », the table's
 * official question in full as the wizard renders it, how to answer, and
 * where the respondent is (« Catégorie 1 sur 3 »). It replaces the short
 * name of the same day (NamedTableHeading): the topic chips above now name
 * the topic. The part's heading over the card is not shown (globals.css,
 * [data-named-heading]).
 */
export function QuestionBlock({
  question,
  howTo,
  meta,
}: {
  question: string;
  howTo?: string | null;
  meta?: string | null;
}) {
  const t = useTranslations("phoneWizard");
  const instruction = useContext(TableInstructionContext);
  return (
    <div className="cam-question-block" data-named-heading="">
      <p className="cam-question-block-top">
        <span className="cam-question-block-kicker">{t("question")}</span>
        {meta && <span className="cam-question-block-meta">{meta}</span>}
      </p>
      <h2 className="cam-question-block-text">
        {question}
        {instruction && <InfoTooltip content={instruction} />}
      </h2>
      {howTo && <p className="cam-question-block-howto">{howTo}</p>}
    </div>
  );
}
