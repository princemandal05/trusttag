import { describe, it, expect } from 'vitest';
import { normaliseIndianMobile, maskPhone } from '../src/domain/phone';

describe('phone', () => {
  it('UT-PH-01 accepts 10 digits', () => {
    expect(normaliseIndianMobile('9000000001')).toBe('+919000000001');
  });
  it('UT-PH-02 accepts +91 with spaces', () => {
    expect(normaliseIndianMobile('+91 90000 00001')).toBe('+919000000001');
  });
  it('UT-PH-03 accepts a leading zero', () => {
    expect(normaliseIndianMobile('09000000001')).toBe('+919000000001');
  });
  it('UT-PH-04 rejects short numbers', () => {
    expect(normaliseIndianMobile('12345')).toBeNull();
  });
  it('UT-PH-05 rejects numbers that do not start with 6 to 9', () => {
    expect(normaliseIndianMobile('5000000001')).toBeNull();
  });
  it('UT-PH-06 masks for display', () => {
    expect(maskPhone('+919000000001')).toBe('+91 ******0001');
  });
});
