import { afterEach, describe, expect, it, vi } from 'vitest';

import { resolveApiUrl } from './api-url';

vi.mock('@vben/hooks', () => ({
  useAppConfig: () => ({ apiURL: 'https://api.example.com' }),
}));

afterEach(() => vi.unstubAllEnvs());

describe('resolveApiUrl', () => {
  it('uses the alternate API only for the configured admin origin', () => {
    vi.stubEnv('VITE_ALT_ADMIN_ORIGIN', 'https://admin.example.org');
    vi.stubEnv('VITE_ALT_API_URL', 'https://api.example.org');

    expect(resolveApiUrl('https://admin.example.org')).toBe(
      'https://api.example.org',
    );
    for (const origin of [
      'https://admin.example.com',
      'http://localhost:8000',
      'https://admin.example.org.other.com',
      'https://admin-dev.example.org',
    ]) {
      expect(resolveApiUrl(origin)).toBe('https://api.example.com');
    }
  });

  it('keeps the default API when the alternate URL is missing', () => {
    vi.stubEnv('VITE_ALT_ADMIN_ORIGIN', 'https://admin.example.org');
    vi.stubEnv('VITE_ALT_API_URL', '');
    expect(resolveApiUrl('https://admin.example.org')).toBe(
      'https://api.example.com',
    );
  });
});
