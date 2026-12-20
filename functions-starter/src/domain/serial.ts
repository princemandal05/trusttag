const MAX_SERIAL_LENGTH = 40;
const MAX_PATTERN_LENGTH = 100;
// Zero-width characters, byte order mark, and all whitespace.
const STRIP = /[\u200B-\u200D\uFEFF\s]/g;

export function normaliseSerial(raw: string): string {
  return raw.replace(STRIP, '').toUpperCase();
}

/** Returns false for empty, too long, or when the stored pattern is invalid or too large. Never throws. */
export function matchesSerialFormat(rawSerial: string, pattern: string): boolean {
  const serial = normaliseSerial(rawSerial);
  if (serial.length === 0 || serial.length > MAX_SERIAL_LENGTH) return false;
  if (pattern.length === 0 || pattern.length > MAX_PATTERN_LENGTH) return false;
  try {
    return new RegExp(pattern).test(serial);
  } catch {
    return false;
  }
}

/** Document id for the serial registry: one document per manufacturer and serial. */
export function serialRegistryId(manufacturerId: string, rawSerial: string): string {
  return `${manufacturerId}__${normaliseSerial(rawSerial)}`;
}
