import { describe, it, expect } from 'vitest';
import {
  addMonthsClamped, daysUntil, isExpired, isExpiringSoon, toIndiaDate, InvalidDateError, isFutureDate,
} from '../src/domain/dates';

describe('dates', () => {
  it('UT-DATE-01 adds 12 months', () => {
    expect(addMonthsClamped('2026-11-01', 12)).toBe('2027-11-01');
  });
  it('UT-DATE-02 clamps to the end of a shorter month', () => {
    expect(addMonthsClamped('2026-01-31', 1)).toBe('2026-02-28');
  });
  it('UT-DATE-03 handles leap years', () => {
    expect(addMonthsClamped('2024-01-31', 1)).toBe('2024-02-29');
  });
  it('UT-DATE-04 moves 29 Feb to 28 Feb in a non-leap year', () => {
    expect(addMonthsClamped('2024-02-29', 12)).toBe('2025-02-28');
  });
  it('UT-DATE-05 crosses the year boundary', () => {
    expect(addMonthsClamped('2026-12-31', 24)).toBe('2028-12-31');
  });
  it('UT-DATE-06 rejects invalid dates', () => {
    expect(() => addMonthsClamped('2026-02-30', 1)).toThrow(InvalidDateError);
    expect(() => addMonthsClamped('not-a-date', 1)).toThrow(InvalidDateError);
  });
  it('UT-DATE-07 counts zero days on the expiry day', () => {
    expect(daysUntil('2027-11-01', new Date('2027-11-01T05:00:00Z'))).toBe(0);
  });
  it('UT-DATE-08 is not expired on the expiry day in India time', () => {
    expect(isExpired('2027-11-01', new Date('2027-11-01T17:00:00Z'))).toBe(false); // 22:30 IST
  });
  it('UT-DATE-09 is expired the day after', () => {
    expect(isExpired('2027-11-01', new Date('2027-11-01T19:00:00Z'))).toBe(true); // 00:30 IST next day
  });
  it('UT-DATE-10 expiring soon at 30 days but not 31', () => {
    const now = new Date('2027-10-01T06:00:00Z');
    expect(isExpiringSoon('2027-10-31', now)).toBe(true);
    expect(isExpiringSoon('2027-11-01', now)).toBe(false);
  });
  it('UT-DATE-11 uses the India date at the UTC boundary', () => {
    expect(toIndiaDate(new Date('2026-12-04T19:00:00Z'))).toBe('2026-12-05');
  });
  it('flags a purchase date in the future', () => {
    const now = new Date('2026-12-04T06:00:00Z');
    expect(isFutureDate('2026-12-05', now)).toBe(true);
    expect(isFutureDate('2026-12-04', now)).toBe(false);
  });
});
