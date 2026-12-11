import type { KlarnaMobileSDKError } from '../types/common/KlarnaMobileSDKError';

/** A promise that rejects with `error`, for validation failures caught before any native call. */
export function rejectWith(error: KlarnaMobileSDKError): Promise<never> {
  return Promise.reject(error);
}
