/**
 * Whole days from today to a campaign's deadline, counted on the calendar in
 * the viewer's time zone: 0 on the last day, null once it has passed or when
 * the deadline is unknown or unreadable (owner, 2026-11-28, as in the Flutter
 * home). `now` is injectable so a test does not depend on the day it runs.
 */
export function daysLeftToFile(deadline: string | null | undefined, now: Date = new Date()): number | null {
  if (!deadline) return null;
  const due = new Date(deadline);
  if (Number.isNaN(due.getTime())) return null;
  const startOf = (d: Date) => Date.UTC(d.getFullYear(), d.getMonth(), d.getDate());
  const days = Math.round((startOf(due) - startOf(now)) / 86_400_000);
  return days >= 0 ? days : null;
}
