// The foot of every CAMLEAP header (owner's design, 2026-11-25): a hairline
// that opens with a short tricolour, under the logo. `flush` runs the
// hairline the whole width, for a header with a rail or a scrolling page
// right under it; the header sets --masthead-gutter, where its logo starts.

import styles from "./app-masthead.module.css";

export function MastheadRibbon({ flush = false }: { flush?: boolean }) {
  return <div className={flush ? `${styles.ribbon} ${styles.ribbonFlush}` : styles.ribbon} aria-hidden="true" />;
}
