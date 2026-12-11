#import <XCTest/XCTest.h>
#import <OCMock/OCMock.h>
#import <KlarnaMobileSDK/KlarnaMobileSDK.h>
#import <KlarnaMobileSDK/KlarnaMobileSDK-Swift.h>
#import "../../Sources/signIn/KlarnaSignInModuleImpl.h"
#import "../../Sources/signIn/KlarnaSignInData.h"

@interface KlarnaSignInModuleImplTests : XCTestCase
@property (nonatomic, strong) KlarnaSignInModuleImp *impl;
@end

@implementation KlarnaSignInModuleImplTests

- (void)setUp {
    self.impl = [KlarnaSignInModuleImp new];
}

- (void)tearDown {
    self.impl = nil;
}

#pragma mark - initWith: URL validation

- (void)test_initWith_urlWithNoScheme_callsReject {
    __block BOOL rejectCalled = NO;
    __block NSString *rejectedMessage = nil;

    [self.impl initWith:@"test-id"
           environment:@"production"
                region:@"eu"
             returnUrl:@"not-a-valid-url"
              resolver:^(id result) {}
              rejecter:^(NSString *code, NSString *message, NSError *error) {
                  rejectCalled = YES;
                  rejectedMessage = message;
              }];

    XCTAssertTrue(rejectCalled);
    XCTAssertEqualObjects(rejectedMessage, @"Invalid or null return URL.");
}

- (void)test_initWith_emptyUrl_callsReject {
    __block BOOL rejectCalled = NO;

    [self.impl initWith:@"test-id"
           environment:@"production"
                region:@"eu"
             returnUrl:@""
              resolver:^(id result) {}
              rejecter:^(NSString *code, NSString *message, NSError *error) {
                  rejectCalled = YES;
              }];

    XCTAssertTrue(rejectCalled);
}

- (void)test_initWith_invalidUrl_doesNotCallResolve {
    __block BOOL resolveCalled = NO;

    [self.impl initWith:@"test-id"
           environment:@"production"
                region:@"eu"
             returnUrl:@"not-a-valid-url"
              resolver:^(id result) { resolveCalled = YES; }
              rejecter:^(NSString *code, NSString *message, NSError *error) {}];

    XCTAssertFalse(resolveCalled);
}

#pragma mark - signInWith: instance lookup

- (void)test_signInWith_unknownInstanceId_callsReject {
    __block BOOL rejectCalled = NO;
    __block NSString *rejectedMessage = nil;

    [self.impl signInWith:@"unknown-id"
               clientId:@"client-123"
                  scope:@"openid"
                 market:@"SE"
                 locale:@"en-SE"
            redirectUrl:@"my-app://redirect"
         tokenizationId:@"tok-123"
               resolver:^(id result) {}
               rejecter:^(NSString *code, NSString *message, NSError *error) {
                   rejectCalled = YES;
                   rejectedMessage = message;
               }];

    XCTAssertTrue(rejectCalled);
    XCTAssertTrue([rejectedMessage containsString:@"No instance found"]);
}

- (void)test_signInWith_unknownInstanceId_doesNotCallResolve {
    __block BOOL resolveCalled = NO;

    [self.impl signInWith:@"unknown-id"
               clientId:@"client-123"
                  scope:@"openid"
                 market:@"SE"
                 locale:@"en-SE"
            redirectUrl:@"my-app://redirect"
         tokenizationId:@"tok-123"
               resolver:^(id result) { resolveCalled = YES; }
               rejecter:^(NSString *code, NSString *message, NSError *error) {}];

    XCTAssertFalse(resolveCalled);
}

#pragma mark - signInWith: redirect URL validation

- (void)test_signInWith_redirectUrlWithNoScheme_callsRejectWithInvalidRedirectUrl {
    __block NSError *rejectedError = nil;
    __block BOOL resolveCalled = NO;

    [self.impl initWith:@"redirect-id"
            environment:@"playground"
                 region:@"eu"
              returnUrl:@"my-app://return"
               resolver:^(id result) {}
               rejecter:^(NSString *code, NSString *message, NSError *error) {}];

    if (@available(iOS 13.0, *)) {
        [self.impl signInWith:@"redirect-id"
                     clientId:@"client-123"
                        scope:@"openid"
                       market:@"SE"
                       locale:@"en-SE"
                  redirectUrl:@"not-a-valid-url"
               tokenizationId:nil
                     resolver:^(id result) { resolveCalled = YES; }
                     rejecter:^(NSString *code, NSString *message, NSError *error) {
                         rejectedError = error;
                     }];

        XCTAssertFalse(resolveCalled);
        XCTAssertEqualObjects(rejectedError.userInfo[@"name"], @"KlarnaSignInInvalidRedirectUrl");
        XCTAssertEqualObjects(rejectedError.userInfo[@"isFatal"], @NO);
    }
}

#pragma mark - signInWith: redirect URL forwarding

- (id)partialMockOfSDKInstanceFor:(NSString *)instanceId API_AVAILABLE(ios(13.0)) {
    [self.impl initWith:instanceId
            environment:@"playground"
                 region:@"eu"
              returnUrl:@"my-app://return"
               resolver:^(id result) {}
               rejecter:^(NSString *code, NSString *message, NSError *error) {}];
    NSDictionary<NSString *, KlarnaSignInData *> *instances = [self.impl valueForKey:@"signInSDKs"];
    KlarnaSignInSDK *sdkInstance = instances[instanceId].sdkInstance;
    XCTAssertNotNil(sdkInstance);
    return OCMPartialMock(sdkInstance);
}

- (void)test_signInWith_nilRedirectUrl_callsTheSignInWithoutRedirectUrl {
    if (@available(iOS 13.0, *)) {
        id sdkMock = [self partialMockOfSDKInstanceFor:@"nil-redirect-id"];
        __block BOOL rejectCalled = NO;

        OCMExpect([sdkMock signInClientId:@"client-123"
                                    scope:@"openid"
                                   market:@"SE"
                                   locale:@"en-SE"
                           tokenizationId:@"tok-123"
                      presentationContext:OCMOCK_ANY]);
        OCMReject([sdkMock signInClientId:OCMOCK_ANY
                                    scope:OCMOCK_ANY
                                   market:OCMOCK_ANY
                              redirectUrl:OCMOCK_ANY
                                   locale:OCMOCK_ANY
                           tokenizationId:OCMOCK_ANY
                      presentationContext:OCMOCK_ANY]);

        [self.impl signInWith:@"nil-redirect-id"
                     clientId:@"client-123"
                        scope:@"openid"
                       market:@"SE"
                       locale:@"en-SE"
                  redirectUrl:nil
               tokenizationId:@"tok-123"
                     resolver:^(id result) {}
                     rejecter:^(NSString *code, NSString *message, NSError *error) {
                         rejectCalled = YES;
                     }];

        OCMVerifyAll(sdkMock);
        XCTAssertFalse(rejectCalled);
        [sdkMock stopMocking];
    }
}

- (void)test_signInWith_redirectUrl_callsTheSignInWithRedirectUrl {
    if (@available(iOS 13.0, *)) {
        id sdkMock = [self partialMockOfSDKInstanceFor:@"redirect-forward-id"];
        __block BOOL rejectCalled = NO;

        OCMExpect([sdkMock signInClientId:@"client-123"
                                    scope:@"openid"
                                   market:@"SE"
                              redirectUrl:[NSURL URLWithString:@"my-app://redirect"]
                                   locale:@"en-SE"
                           tokenizationId:OCMOCK_ANY
                      presentationContext:OCMOCK_ANY]);
        OCMReject([sdkMock signInClientId:OCMOCK_ANY
                                    scope:OCMOCK_ANY
                                   market:OCMOCK_ANY
                                   locale:OCMOCK_ANY
                           tokenizationId:OCMOCK_ANY
                      presentationContext:OCMOCK_ANY]);

        [self.impl signInWith:@"redirect-forward-id"
                     clientId:@"client-123"
                        scope:@"openid"
                       market:@"SE"
                       locale:@"en-SE"
                  redirectUrl:@"my-app://redirect"
               tokenizationId:nil
                     resolver:^(id result) {}
                     rejecter:^(NSString *code, NSString *message, NSError *error) {
                         rejectCalled = YES;
                     }];

        OCMVerifyAll(sdkMock);
        XCTAssertFalse(rejectCalled);
        [sdkMock stopMocking];
    }
}

@end
