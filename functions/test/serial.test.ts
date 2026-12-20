import { describe, it, expect } from 'vitest';
import { normaliseSerial, matchesSerialFormat, serialRegistryId } from '../src/domain/serial';

describe('serial', () => {
  it('UT-SER-01 normalises case and spaces', () => {
    expect(normaliseSerial(' sn-82xx19 ')).toBe('SN-82XX19');
  });
  it('UT-SER-02 removes inner spaces and zero-width characters', () => {
    expect(normaliseSerial('sn 82\u200Bxx 19')).toBe('SN82XX19');
  });
  it('UT-SER-03 matches a valid format', () => {
    expect(matchesSerialFormat('as-123456', '^AS-[0-9]{6}$')).toBe(true);
    expect(matchesSerialFormat('XYZ', '^AS-[0-9]{6}$')).toBe(false);
  });
  it('UT-SER-04 rejects empty and too long serials', () => {
    expect(matchesSerialFormat('   ', '.*')).toBe(false);
    expect(matchesSerialFormat('A'.repeat(41), '.*')).toBe(false);
  });
  it('UT-SER-05 builds a stable registry id', () => {
    expect(serialRegistryId('mfgA', ' as-123456 ')).toBe('mfgA__AS-123456');
  });
  it('UT-SER-06 does not crash on an invalid or huge pattern', () => {
    expect(matchesSerialFormat('ABC', '([')).toBe(false);
    expect(matchesSerialFormat('ABC', 'A'.repeat(101))).toBe(false);
  });
});
