"use client";

// CAMLEAP and what the name stands for, on every screen with a header, on
// white (owner, 2026-11-25). It replaced the navy official band
// (OfficialBand), which is gone.
//
// The colour wordmark, a thin rule and the full name beside it; under it,
// without the rule, where there is no room. Two sizes: the full one heads the
// sign-in family, the registration wizard and the respondent's space
// (AppMasthead); `compact` is for a bar that also carries tools, the staff
// console and the questionnaire header. The public site keeps its own.

import { useTranslations } from "next-intl";
import styles from "./app-masthead.module.css";

// `shortOnPhone` (the questionnaire, whose header is pinned) drops the full
// name below 600px.
export function CamleapMark({
  compact = false,
  shortOnPhone = false,
}: {
  compact?: boolean;
  shortOnPhone?: boolean;
}) {
  const t = useTranslations("site");
  const className = [styles.mark, compact && styles.markCompact, shortOnPhone && styles.markShort]
    .filter(Boolean)
    .join(" ");
  return (
    <span className={className}>
      {/* eslint-disable-next-line @next/next/no-img-element */}
      <img
        src="/images/camleap-logo.svg"
        alt="CAMLEAP"
        width={213}
        height={30}
        className={styles.logo}
      />
      <span className={styles.name}>{t("platformName")}</span>
    </span>
  );
}
