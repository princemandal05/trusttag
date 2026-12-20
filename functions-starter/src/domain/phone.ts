/** Normalises an Indian mobile number to E.164 (+91XXXXXXXXXX). Returns null when invalid. */
export function normaliseIndianMobile(raw: string): string | null {
  const digits = raw.replace(/[^\d]/g, '');
  let national: string;
  if (digits.length === 10) national = digits;
  else if (digits.length === 11 && digits.startsWith('0')) national = digits.slice(1);
  else if (digits.length === 12 && digits.startsWith('91')) national = digits.slice(2);
  else return null;
  // Indian mobile numbers start with 6, 7, 8 or 9.
  if (!/^[6-9]\d{9}$/.test(national)) return null;
  return `+91${national}`;
}

/** For display and logs: +91 ******0001. Never log the full number. */
export function maskPhone(e164: string): string {
  const last4 = e164.slice(-4);
  return `+91 ******${last4}`;
}
