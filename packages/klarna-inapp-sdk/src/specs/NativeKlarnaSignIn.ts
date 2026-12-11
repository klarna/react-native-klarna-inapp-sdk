import type { TurboModule } from 'react-native';
import { TurboModuleRegistry } from 'react-native';
import { KlarnaProductEvent } from '../types/common/KlarnaProductEvent';

export interface Spec extends TurboModule {
  init(
    instanceId: string,
    environment: string,
    region: string,
    returnUrl: string
  ): Promise<void>;

  dispose(instanceId: string): Promise<void>;

  signIn(
    instanceId: string,
    clientId: string,
    scope: string,
    market: string,
    locale: string,
    redirectUrl: string | null,
    tokenizationId?: string
  ): Promise<KlarnaProductEvent>;
}

export default TurboModuleRegistry.getEnforcing<Spec>('RNKlarnaSignIn');
