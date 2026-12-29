import type { KlarnaAcquiringConfig } from './KlarnaAcquiringConfig';

export interface KlarnaConfiguration {
  clientId: string;
  appReturnUrl: string;
  accountId?: string;
  locale?: string;
  klarnaNetworkSessionToken?: string;
  acquiringConfig?: KlarnaAcquiringConfig;
}
