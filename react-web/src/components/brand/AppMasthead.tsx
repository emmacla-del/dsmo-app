"use client";

// The masthead of the sign-in family, the registration wizard and the
// respondent's space (owner's design, 2026-11-25): a white row with CAMLEAP
// and its full name on the left and the other language on the right; under
// it a hairline that opens with a short tricolour. The public
// site keeps its own (SiteMasthead: emblem, tabs, sign-in); the staff console
// and the questionnaire put the same CamleapMark in their own bars.

import type { MouseEvent, ReactNode } from "react";
import Link from "next/link";
import { LanguageLink } from "@/components/LanguageLink";
import { CamleapMark } from "./CamleapMark";
import { MastheadRibbon } from "./MastheadRibbon";
import styles from "./app-masthead.module.css";

export function AppMasthead({
  workspace = false,
  onHomeClick,
  children,
}: {
  // Over a side rail: the logo starts on the rail's own padding and the row
  // stays pinned, so the rail under it keeps its full height.
  workspace?: boolean;
  // Lets a form with unsaved answers intercept the way home (the registration
  // wizard asks before leaving); call preventDefault to stay.
  onHomeClick?: (event: MouseEvent<HTMLAnchorElement>) => void;
  // Extra tools after the language link (the respondent's Menu button).
  children?: ReactNode;
}) {
  return (
    <header className={workspace ? `${styles.masthead} ${styles.workspace}` : styles.masthead}>
      <div className={styles.row}>
        <Link href="/" className={styles.home} onClick={onHomeClick}>
          <CamleapMark />
        </Link>
        <div className={styles.tools}>
          <span className={styles.language}>
            <LanguageLink compact />
          </span>
          {children}
        </div>
      </div>
      <MastheadRibbon />
    </header>
  );
}
