import { describe, expect, it } from 'vitest';

import { formatDateInput } from './date';

describe('formatDateInput', () => {
  it.each([
    ['11041995', '11-04-1995'],
    ['1', '1'],
    ['110', '11-0'],
    ['11041', '11-04-1'],
    ['11-', '11'],
    ['11-04-199', '11-04-199'],
    ['11/04/1995', '11-04-1995'],
    ['1/4/1995', '01-04-1995'],
    ['110419951', '11-04-1995'],
    ['abc', ''],
  ])('formats %s as %s', (text, expected) => {
    expect(formatDateInput(text)).toBe(expected);
  });
});
