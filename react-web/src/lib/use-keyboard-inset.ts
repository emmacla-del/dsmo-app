"use client";

import { useEffect, useState } from "react";

/** The keyboard takes more than this off the visible height. */
const KEYBOARD_MIN_PX = 150;

/**
 * Whether the on-screen keyboard is up, and where the visible page ends
 * above it (phone-wizard-phase1.md E). Read from `window.visualViewport`:
 * its height drops by the keyboard's, whether the page is resized
 * (interactive-widget=resizes-content, Chrome) or covered (Safari). Never
 * open where a mouse is the main pointer: no on-screen keyboard there.
 */
export function useKeyboardInset(): { open: boolean; bottom: number } {
  const [state, setState] = useState({ open: false, bottom: 0 });
  useEffect(() => {
    const vv = typeof window !== "undefined" ? window.visualViewport : null;
    if (!vv) return;
    const mouse = typeof window.matchMedia === "function" && window.matchMedia("(pointer: fine)").matches;
    if (mouse) return;
    let full = vv.height;
    let width = vv.width;
    const update = () => {
      // Turning the phone starts a new reference height.
      if (Math.abs(vv.width - width) > 1) {
        width = vv.width;
        full = vv.height;
      }
      full = Math.max(full, vv.height);
      setState({ open: full - vv.height > KEYBOARD_MIN_PX, bottom: vv.offsetTop + vv.height });
    };
    update();
    vv.addEventListener("resize", update);
    vv.addEventListener("scroll", update);
    return () => {
      vv.removeEventListener("resize", update);
      vv.removeEventListener("scroll", update);
    };
  }, []);
  return state;
}
