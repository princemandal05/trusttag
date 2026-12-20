// Business dates are India calendar dates stored as 'YYYY-MM-DD' strings.
// Every function that depends on "today" takes `now` so tests can fix the clock.

const IST_OFFSET_MINUTES = 330;
const ISO_DATE = /^(\d{4})-(\d{2})-(\d{2})$/;

export class InvalidDateError extends Error {
  readonly code = 'PURCHASE_DATE_INVALID';
  constructor(value: string) {
    super(`Invalid date: ${value}`);
  }
}

function parse(date: string): { y: number; m: number; d: number } {
  const match = ISO_DATE.exec(date);
  if (!match) throw new InvalidDateError(date);
  const y = Number(match[1]);
  const m = Number(match[2]);
  const d = Number(match[3]);
  const check = new Date(Date.UTC(y, m - 1, d));
  if (check.getUTCFullYear() !== y || check.getUTCMonth() !== m - 1 || check.getUTCDate() !== d) {
    throw new InvalidDateError(date);
  }
  return { y, m, d };
}

function format(y: number, m: number, d: number): string {
  return `${String(y).padStart(4, '0')}-${String(m).padStart(2, '0')}-${String(d).padStart(2, '0')}`;
}

function lastDayOfMonth(y: number, m: number): number {
  return new Date(Date.UTC(y, m, 0)).getUTCDate();
}

/** Adds months and clamps to the last day of a shorter month. 2026-01-31 + 1 month = 2026-02-28. */
export function addMonthsClamped(date: string, months: number): string {
  const { y, m, d } = parse(date);
  const total = y * 12 + (m - 1) + months;
  const ny = Math.floor(total / 12);
  const nm = (total % 12) + 1;
  return format(ny, nm, Math.min(d, lastDayOfMonth(ny, nm)));
}

/** The India calendar date for a given instant. */
export function toIndiaDate(now: Date): string {
  const shifted = new Date(now.getTime() + IST_OFFSET_MINUTES * 60_000);
  return shifted.toISOString().slice(0, 10);
}

/** Whole days from today (India date) to the given date. Zero on the day itself. */
export function daysUntil(date: string, now: Date): number {
  const target = parse(date);
  const today = parse(toIndiaDate(now));
  const a = Date.UTC(target.y, target.m - 1, target.d);
  const b = Date.UTC(today.y, today.m - 1, today.d);
  return Math.round((a - b) / 86_400_000);
}

/** A warranty is valid through the end of its expiry date in India time. */
export function isExpired(expiresOn: string, now: Date): boolean {
  return daysUntil(expiresOn, now) < 0;
}

export function isExpiringSoon(expiresOn: string, now: Date, withinDays = 30): boolean {
  const days = daysUntil(expiresOn, now);
  return days >= 0 && days <= withinDays;
}

export function isFutureDate(date: string, now: Date): boolean {
  return daysUntil(date, now) > 0;
}
