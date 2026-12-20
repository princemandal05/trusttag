import { addMonthsClamped, daysUntil, toIndiaDate } from './dates';

export interface PlanWindow {
  windowDaysBeforeExpiry: number;
  windowDaysAfterExpiry: number;
}

/** Eligible when today is within [expiry - before, expiry + after] and the warranty is not void. */
export function isRenewalEligible(
  expiresOn: string,
  status: 'active' | 'expired' | 'void',
  plan: PlanWindow,
  now: Date,
): boolean {
  if (status === 'void') return false;
  const daysToExpiry = daysUntil(expiresOn, now); // positive before expiry, negative after
  return daysToExpiry <= plan.windowDaysBeforeExpiry && -daysToExpiry <= plan.windowDaysAfterExpiry;
}

/** Before expiry, extend from the old expiry. After expiry, extend from the renewal date. */
export function renewedExpiry(expiresOn: string, addMonths: number, now: Date): string {
  const base = daysUntil(expiresOn, now) >= 0 ? expiresOn : toIndiaDate(now);
  return addMonthsClamped(base, addMonths);
}
