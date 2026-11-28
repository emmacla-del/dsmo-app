"use client";

import type { MouseEvent, ReactNode } from "react";
import { useTranslations } from "next-intl";
import { AppMasthead } from "@/components/brand/AppMasthead";

// What every page of the sign-in family opens and closes with (sign-in,
// registration, password, e-mail, agent sign-up): the CAMLEAP masthead, and
// at the foot ONEFOP, the owner of the platform, in words
// (docs/standards/brand.md).
export function AuthFrame({
  children,
  onHomeClick,
}: {
  children: ReactNode;
  onHomeClick?: (event: MouseEvent<HTMLAnchorElement>) => void;
}) {
  const t = useTranslations("landingPage");
  return (
    <div className="cam-auth-frame">
      <AppMasthead onHomeClick={onHomeClick} />
      {children}
      <footer className="cam-auth-foot">{t("endorsement")}</footer>
    </div>
  );
}
