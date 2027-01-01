import type { MResult } from '#/models/common';

export namespace TwoFactorApi {
  /** Maps AuthenticationCodeDto. */
  export interface AuthenticationCode {
    /** URI otpauth:// dùng để tạo mã QR. */
    otpAuth: string;
    /** Khóa nhập tay, backend đã chia nhóm 4 ký tự. */
    sharedKey: string;
  }

  /** Maps MfaInputDto. */
  export interface UpdateInput {
    enable: boolean;
    verificationCode: string;
  }

  export type AuthenticationCodeResult = MResult<AuthenticationCode>;
  export type MutationResult = MResult<unknown>;
}
