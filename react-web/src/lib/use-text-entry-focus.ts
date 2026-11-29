"use client";

import { useEffect, useState, type RefObject } from "react";

/** Input types that bring up no on-screen keyboard. */
const NO_KEYBOARD_INPUTS = new Set([
  "button",
  "checkbox",
  "color",
  "file",
  "hidden",
  "image",
  "radio",
  "range",
  "reset",
  "submit",
]);

/**
 * Whether focusing this element brings up the on-screen keyboard: a text-like
 * input, a textarea or an editable region. A select, a radio or a checkbox
 * does not, so the wizard's chrome stays where it is for them.
 */
export function isTextEntry(el: Element | null): boolean {
  if (!el) return false;
  if (el instanceof HTMLTextAreaElement) return !el.readOnly && !el.disabled;
  if (el instanceof HTMLInputElement) {
    return !NO_KEYBOARD_INPUTS.has(el.type) && !el.readOnly && !el.disabled;
  }
  return el instanceof HTMLElement && el.isContentEditable === true;
}

/**
 * True while a text field inside `root` has focus, that is while a phone's
 * keyboard is up for it. The mobile browsers do not report the keyboard
 * itself reliably, and the field's focus is what brings it up.
 */
export function useTextEntryFocus(root: RefObject<HTMLElement | null>): boolean {
  const [typing, setTyping] = useState(false);
  useEffect(() => {
    // The scope is read when focus moves, not here: a ref set by a later
    // effect of the same component is still empty when this one runs.
    const read = () => {
      const scope = root.current;
      const active = document.activeElement;
      // A mouse as the main pointer means no on-screen keyboard: a narrow
      // desktop window keeps its chrome pinned, or the Continuer bar would
      // jump away from under the pointer as soon as a box is clicked
      // (2026-11-29).
      const mouse =
        typeof window.matchMedia === "function" && window.matchMedia("(pointer: fine)").matches;
      setTyping(!mouse && !!scope && !!active && scope.contains(active) && isTextEntry(active));
    };
    // focusout fires before the next field's focusin: read after both, so
    // moving from one field to the next does not drop the chrome back in.
    const onFocusOut = () => setTimeout(read, 0);
    document.addEventListener("focusin", read);
    document.addEventListener("focusout", onFocusOut);
    read();
    return () => {
      document.removeEventListener("focusin", read);
      document.removeEventListener("focusout", onFocusOut);
    };
  }, [root]);
  return typing;
}
