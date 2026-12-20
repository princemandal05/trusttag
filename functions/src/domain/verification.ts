export type VerificationLevel = 'brand_verified' | 'retailer_issued' | 'customer_uploaded';

export interface VerificationInput {
  source: 'retailer' | 'customer_upload';
  manufacturerVerifiedOnPlatform: boolean;
  retailerAuthorised: boolean;
}

/** TrustTag never labels a record brand_verified unless the manufacturer is on the platform and approved the retailer. */
export function verificationLevel(input: VerificationInput): VerificationLevel {
  if (input.source === 'customer_upload') return 'customer_uploaded';
  if (input.manufacturerVerifiedOnPlatform && input.retailerAuthorised) return 'brand_verified';
  return 'retailer_issued';
}
