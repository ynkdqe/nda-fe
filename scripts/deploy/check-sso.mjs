import { setTimeout as delay } from 'node:timers/promises';

const issuer = new URL(process.argv[2]);
if (issuer.protocol !== 'https:') {
  throw new Error('VITE_SSO_AUTHORITY phải dùng HTTPS.');
}

const discovery = new URL('.well-known/openid-configuration', issuer);
// Chờ cert-manager cấp chứng chỉ và BE hoàn tất rollout khi đổi domain.
for (let attempt = 1; attempt <= 12; attempt++) {
  try {
    const response = await fetch(discovery, {
      headers: { Accept: 'application/json' },
      redirect: 'error',
      signal: AbortSignal.timeout(10_000),
    });
    if (!response.ok) throw new Error(`HTTP ${response.status}`);

    const metadata = await response.json();
    if (metadata.issuer !== issuer.href) {
      throw new Error(`Issuer không khớp với ${issuer.href}`);
    }
    for (const key of [
      'authorization_endpoint',
      'token_endpoint',
      'end_session_endpoint',
      'jwks_uri',
    ]) {
      if (new URL(metadata[key]).origin !== issuer.origin) {
        throw new Error(`${key} không thuộc ${issuer.origin}`);
      }
    }
    console.log(`Đã xác nhận issuer SSO ${issuer.href}`);
    break;
  } catch (error) {
    console.error(`Kiểm tra ${discovery} lần ${attempt} thất bại`, error.message);
    if (attempt === 12) throw error;
    await delay(10_000);
  }
}
