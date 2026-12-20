import { describe, it, expect } from 'vitest';
import { verificationLevel } from '../src/domain/verification';
import { isRenewalEligible, renewedExpiry } from '../src/domain/eligibility';

const plan = { windowDaysBeforeExpiry: 30, windowDaysAfterExpiry: 60 };

describe('verification level', () => {
  it('UT-VER-01 brand verified when manufacturer is on the platform and retailer is authorised', () => {
    expect(verificationLevel({ source: 'retailer', manufacturerVerifiedOnPlatform: true, retailerAuthorised: true })).toBe('brand_verified');
  });
  it('UT-VER-02 retailer issued otherwise', () => {
    expect(verificationLevel({ source: 'retailer', manufacturerVerifiedOnPlatform: false, retailerAuthorised: true })).toBe('retailer_issued');
  });
  it('UT-VER-03 customer upload', () => {
    expect(verificationLevel({ source: 'customer_upload', manufacturerVerifiedOnPlatform: true, retailerAuthorised: true })).toBe('customer_uploaded');
  });
});

describe('renewal eligibility', () => {
  const expiry = '2027-11-01';
  it('UT-ELG-01 eligible 10 days before expiry', () => {
    expect(isRenewalEligible(expiry, 'active', plan, new Date('2027-10-22T06:00:00Z'))).toBe(true);
  });
  it('UT-ELG-02 not eligible 31 days before expiry', () => {
    expect(isRenewalEligible(expiry, 'active', plan, new Date('2027-10-01T06:00:00Z'))).toBe(false);
  });
  it('UT-ELG-03 not eligible 61 days after expiry', () => {
    expect(isRenewalEligible(expiry, 'expired', plan, new Date('2028-01-01T06:00:00Z'))).toBe(false);
  });
  it('UT-ELG-04 void warranties are never eligible', () => {
    expect(isRenewalEligible(expiry, 'void', plan, new Date('2027-10-22T06:00:00Z'))).toBe(false);
  });
  it('UT-ELG-05 extends from old expiry before expiry, from today after expiry', () => {
    expect(renewedExpiry(expiry, 12, new Date('2027-10-22T06:00:00Z'))).toBe('2028-11-01');
    expect(renewedExpiry(expiry, 12, new Date('2027-11-21T06:00:00Z'))).toBe('2028-11-21');
  });
});
