"use client";

import Link from "next/link";
import { useTranslations } from "next-intl";
import type { ReactNode } from "react";

/** The four destinations, in order. « Aide » has no tab: it opens from the
 * foot of Établissement, which stays selected there. */
export const RESPONDENT_TABS = [
  { slug: "home", route: "/home" },
  { slug: "declarations", route: "/home/declarations" },
  { slug: "messages", route: "/home/messages" },
  { slug: "etablissement", route: "/home/etablissement" },
] as const;

export type RespondentTabSlug = (typeof RESPONDENT_TABS)[number]["slug"];

/** Which tab a respondent page belongs to. */
export function respondentTabFor(pathname: string): RespondentTabSlug {
  if (pathname.startsWith("/home/declarations")) return "declarations";
  if (pathname.startsWith("/home/messages")) return "messages";
  if (pathname.startsWith("/home/etablissement") || pathname.startsWith("/home/aide")) {
    return "etablissement";
  }
  return "home";
}

const ICONS: Record<RespondentTabSlug, ReactNode> = {
  home: <path d="M3 10.5 12 3l9 7.5M5 9v11a1 1 0 0 0 1 1h4v-6h4v6h4a1 1 0 0 0 1-1V9" />,
  declarations: (
    <>
      <rect x="5" y="4" width="14" height="17" rx="2" />
      <path d="M9 4V3h6v1M9 10h6M9 14h6M9 18h3" />
    </>
  ),
  messages: <path d="M21 12a8 8 0 0 1-11.6 7.1L4 20l1-4.6A8 8 0 1 1 21 12Z" />,
  etablissement: <path d="M4 21V5a1 1 0 0 1 1-1h9a1 1 0 0 1 1 1v16M15 9h4a1 1 0 0 1 1 1v11M2 21h20M8 8h3M8 12h3M8 16h3" />,
};

interface RespondentTabBarProps {
  pathname: string;
  /** Surveys to complete: a number on « Mes enquêtes ». */
  surveysCount: number;
  /** Unread messages: a dot on « Messages ». */
  unread: number;
}

/**
 * The phone's bottom tab bar (owner, 2026-11-28, as in the Flutter
 * respondent area): Accueil, Mes enquêtes, Messages, Établissement, in place
 * of the « Menu » drawer below 900px. Shown by CSS at that width only.
 */
export function RespondentTabBar({ pathname, surveysCount, unread }: RespondentTabBarProps) {
  const t = useTranslations();
  const current = respondentTabFor(pathname);
  const label: Record<RespondentTabSlug, string> = {
    home: t("homeNav.item.home"),
    declarations: t("homeNav.item.surveys"),
    messages: t("homeNav.item.messages"),
    etablissement: t("homeNav.tab.establishment"),
  };
  return (
    <nav className="cam-home-tabbar" aria-label={t("homeNav.tab.ariaLabel")}>
      {RESPONDENT_TABS.map(({ slug, route }) => {
        const active = slug === current;
        const count = slug === "declarations" ? surveysCount : slug === "messages" ? unread : 0;
        return (
          <Link
            key={slug}
            href={route}
            className="cam-home-tabbar-item"
            aria-current={active ? "page" : undefined}
          >
            <span className="cam-home-tabbar-icon" aria-hidden="true">
              <svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth={active ? 2.25 : 1.75} strokeLinecap="round" strokeLinejoin="round">
                {ICONS[slug]}
              </svg>
              {count > 0 &&
                (slug === "messages" ? (
                  <span className="cam-home-tabbar-dot" />
                ) : (
                  <span className="cam-home-tabbar-badge">{count}</span>
                ))}
            </span>
            <span className="cam-home-tabbar-label">{label[slug]}</span>
            {count > 0 && (
              <span className="cam-home-tabbar-sr">
                {`, ${slug === "messages" ? t("homeNav.tab.unread", { count }) : t("homeNav.tab.toDo", { count })}`}
              </span>
            )}
          </Link>
        );
      })}
    </nav>
  );
}
