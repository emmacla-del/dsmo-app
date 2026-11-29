"use client";

import { useEffect, useState, type RefObject } from "react";
import { createPortal } from "react-dom";
import { useTranslations } from "next-intl";
import { useKeyboardInset } from "@/lib/use-keyboard-inset";

const BAR_HEIGHT = 52;

/**
 * The bar docked right above the phone's keyboard while a box of the
 * category card has focus (owner, 2026-11-29, phone-wizard-phase1.md E):
 * ˄ ˅ to the previous and next box, the box's name (« 35 ans et plus ·
 * dont femmes »), and « Suivant », which reads « Terminé » on the last box
 * and closes the keyboard without changing screen. Its buttons keep the
 * box focused, so the keyboard stays up between boxes.
 */
export function KeyboardAccessory({ containerRef }: { containerRef: RefObject<HTMLElement | null> }) {
  const t = useTranslations("phoneWizard");
  const keyboard = useKeyboardInset();
  const [focused, setFocused] = useState<HTMLInputElement | null>(null);

  useEffect(() => {
    const read = () => {
      const active = document.activeElement;
      const root = containerRef.current;
      setFocused(
        root && active instanceof HTMLInputElement && active.classList.contains("cam-cat-input") && root.contains(active)
          ? active
          : null,
      );
    };
    const onFocusOut = () => setTimeout(read, 0);
    document.addEventListener("focusin", read);
    document.addEventListener("focusout", onFocusOut);
    read();
    return () => {
      document.removeEventListener("focusin", read);
      document.removeEventListener("focusout", onFocusOut);
    };
  }, [containerRef]);

  if (!keyboard.open || !focused || typeof document === "undefined") return null;
  const inputs = Array.from(
    containerRef.current?.querySelectorAll<HTMLInputElement>(".cam-cat-input:not([disabled])") ?? [],
  );
  const index = inputs.indexOf(focused);
  const isLast = index === inputs.length - 1;
  const move = (to: number) => {
    const target = inputs[to];
    if (!target) return;
    target.focus();
    target.select();
  };
  const keepFocus = (e: React.PointerEvent | React.MouseEvent) => e.preventDefault();

  return createPortal(
    <div
      className="cam-kb-bar"
      role="toolbar"
      aria-label={t("keyboardBar")}
      style={{ top: Math.max(0, keyboard.bottom - BAR_HEIGHT) }}
    >
      <button type="button" className="cam-kb-arrow" aria-label={t("prevCell")} disabled={index <= 0} onPointerDown={keepFocus} onMouseDown={keepFocus} onClick={() => move(index - 1)}>
        <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
          <path d="M6 15l6-6 6 6" />
        </svg>
      </button>
      <button type="button" className="cam-kb-arrow" aria-label={t("nextCell")} disabled={isLast} onPointerDown={keepFocus} onMouseDown={keepFocus} onClick={() => move(index + 1)}>
        <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
          <path d="M6 9l6 6 6-6" />
        </svg>
      </button>
      <span className="cam-kb-name">{focused.dataset.cellName}</span>
      <button
        type="button"
        className="cam-kb-primary"
        onPointerDown={keepFocus}
        onMouseDown={keepFocus}
        onClick={() => (isLast ? focused.blur() : move(index + 1))}
      >
        {isLast ? t("done") : t("next")}
      </button>
    </div>,
    document.body,
  );
}
