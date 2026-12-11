//
//  KlarnaSignInSDK.m
//  RNKlarnaMobileSDK
//
//  Created by Jorge Palacio on 2025-02-20.
//  Copyright © 2025 Facebook. All rights reserved.
//
#ifdef RCT_NEW_ARCH_ENABLED

#import "KlarnaSignInModule.h"
#import "KlarnaSignInModuleImpl.h"

@interface KlarnaSignInModule()

@property (strong, nonatomic) KlarnaSignInModuleImp *signInModule;

@end

@implementation KlarnaSignInModule

RCT_EXPORT_MODULE(RNKlarnaSignIn);

- (id)init {
    self = [super init];
    _signInModule = [KlarnaSignInModuleImp new];
    return self;
}

- (std::shared_ptr<facebook::react::TurboModule>)getTurboModule:(const facebook::react::ObjCTurboModule::InitParams &)params {
    return std::make_shared<facebook::react::NativeKlarnaSignInSpecJSI>(params);
}

- (void)dispose:(NSString *)instanceId
        resolve:(RCTPromiseResolveBlock)resolve
         reject:(RCTPromiseRejectBlock)reject {
    [self.signInModule dispose:instanceId
                      resolver:resolve
                      rejecter:reject];
}

- (void)init:(NSString *)instanceId
 environment:(NSString *)environment
      region:(NSString *)region
   returnUrl:(NSString *)returnUrl
     resolve:(RCTPromiseResolveBlock)resolve
      reject:(RCTPromiseRejectBlock)reject {
    [self.signInModule initWith: instanceId
                    environment: environment
                         region: region
                      returnUrl: returnUrl
                       resolver: resolve
                       rejecter: reject];
}

- (void)signIn:(NSString *)instanceId
      clientId:(NSString *)clientId
         scope:(NSString *)scope
        market:(NSString *)market
        locale:(NSString *)locale
   redirectUrl:(NSString *)redirectUrl
tokenizationId:(NSString *)tokenizationId
      resolve:(RCTPromiseResolveBlock)resolve
      reject:(RCTPromiseRejectBlock)reject {
    [self.signInModule signInWith: instanceId
                         clientId: clientId
                            scope: scope
                           market: market
                           locale: locale
                      redirectUrl: redirectUrl
                   tokenizationId: tokenizationId
                         resolver: resolve
                         rejecter: reject];
}

@end

#endif
