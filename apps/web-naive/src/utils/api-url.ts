import { useAppConfig } from '@vben/hooks';

// API và SignalR dùng chung host theo trang admin. SSO vẫn dùng issuer chung.
export function resolveApiUrl(origin = window.location.origin): string {
  const { VITE_ALT_ADMIN_ORIGIN, VITE_ALT_API_URL } = import.meta.env;
  if (origin === VITE_ALT_ADMIN_ORIGIN && VITE_ALT_API_URL) {
    return VITE_ALT_API_URL;
  }

  return useAppConfig(import.meta.env, import.meta.env.PROD).apiURL;
}
