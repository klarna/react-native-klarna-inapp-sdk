#import <XCTest/XCTest.h>

#if RCT_NEW_ARCH_ENABLED
#import <OCMock/OCMock.h>
#import <KlarnaMobileSDK/KlarnaMobileSDK.h>
#import <KlarnaMobileSDK/KlarnaMobileSDK-Swift.h>

#import <react/renderer/components/RNKlarnaMobileSDK/EventEmitters.h>
#import <react/renderer/components/RNKlarnaMobileSDK/Props.h>

#import "../../Sources/view/KlarnaExpressCheckoutViewWrapper.h"

using namespace facebook::react;

// KlarnaExpressCheckoutHelper and KlarnaExpressCheckoutButtonDelegateProxy are Swift classes
// in the SDK pod, and the test target can't import its generated Swift header. The helper is
// looked up by its runtime name, its class method is declared here, and the proxy's handler
// closures are read with KVC.
@interface NSObject (KlarnaExpressCheckoutHelperForTests)
+ (nullable UIView *)createButtonWithSessionType:(nullable NSString *)sessionType
                                        clientId:(nullable NSString *)clientId
                                     clientToken:(nullable NSString *)clientToken
                                          locale:(nullable NSString *)locale
                                       returnUrl:(NSString *)returnUrl
                                        delegate:(id)delegate
                                           theme:(nullable NSString *)theme
                                           shape:(nullable NSString *)shape
                                     buttonStyle:(nullable NSString *)buttonStyle
                                    autoFinalize:(BOOL)autoFinalize
                          collectShippingAddress:(BOOL)collectShippingAddress
                                     sessionData:(nullable NSString *)sessionData
                                     environment:(nullable NSString *)environment
                                          region:(nullable NSString *)region;
@end

@interface KlarnaExpressCheckoutViewWrapper ()

// Expose private properties for testing
@property (nonatomic, strong) KlarnaExpressCheckoutButton *expressCheckoutButton;
@property (nonatomic, strong) id delegateProxy;
@property (nonatomic, assign) BOOL isButtonCreated;
@property (nonatomic, assign) BOOL hasReceivedProps;

@end

// Stands in for the SDK button, which can't be created in unit tests. A real view, so the
// wrapper's subview and layout code runs for real. It reports a height like the real button.
@interface FakeExpressCheckoutButton : UIView
@end

@implementation FakeExpressCheckoutButton

- (CGSize)intrinsicContentSize {
    return CGSizeMake(UIViewNoIntrinsicMetric, 48);
}

@end

static std::shared_ptr<RNKlarnaExpressCheckoutViewProps> MakeProps() {
    auto props = std::make_shared<RNKlarnaExpressCheckoutViewProps>();
    props->sessionType = "clientToken";
    props->clientId = "";
    props->clientToken = "client-token";
    props->locale = "sv-SE";
    props->environment = "playground";
    props->region = "eu";
    props->returnUrl = "returnUrl://";
    props->theme = "dark";
    props->shape = "pill";
    props->buttonStyle = "outlined";
    props->autoFinalize = false;
    props->collectShippingAddress = true;
    props->sessionData = "{}";
    return props;
}

@interface KlarnaExpressCheckoutViewWrapperNewArchTests : XCTestCase

@property (nonatomic, strong) KlarnaExpressCheckoutViewWrapper *wrapper;
@property (nonatomic, strong) id helperMock;
// Every button the mocked helper created, in order.
@property (nonatomic, strong) NSMutableArray<UIView *> *createdButtons;
// When YES, the mocked helper returns nil, as the SDK does when it can't create a button.
@property (nonatomic, assign) BOOL helperReturnsNil;

@end

@implementation KlarnaExpressCheckoutViewWrapperNewArchTests

- (void)setUp {
    self.createdButtons = [NSMutableArray array];
    Class helperClass = NSClassFromString(@"react_native_klarna_inapp_sdk.KlarnaExpressCheckoutHelper");
    XCTAssertNotNil(helperClass);
    self.helperMock = OCMClassMock(helperClass);
    __weak __typeof(self) weakSelf = self;
    OCMStub([self.helperMock createButtonWithSessionType:OCMOCK_ANY
                                                clientId:OCMOCK_ANY
                                             clientToken:OCMOCK_ANY
                                                  locale:OCMOCK_ANY
                                               returnUrl:OCMOCK_ANY
                                                delegate:OCMOCK_ANY
                                                   theme:OCMOCK_ANY
                                                   shape:OCMOCK_ANY
                                             buttonStyle:OCMOCK_ANY
                                            autoFinalize:NO
                                  collectShippingAddress:NO
                                             sessionData:OCMOCK_ANY
                                             environment:OCMOCK_ANY
                                                  region:OCMOCK_ANY])
        .ignoringNonObjectArgs()
        .andDo(^(NSInvocation *invocation) {
            __unsafe_unretained UIView *button = nil;
            if (!weakSelf.helperReturnsNil) {
                UIView *created = [[FakeExpressCheckoutButton alloc] initWithFrame:CGRectZero];
                [weakSelf.createdButtons addObject:created];
                button = created;
            }
            [invocation setReturnValue:&button];
        });
    self.wrapper = [[KlarnaExpressCheckoutViewWrapper alloc] initWithFrame:CGRectZero];
}

- (void)tearDown {
    [self.helperMock stopMocking];
    self.helperMock = nil;
    self.wrapper = nil;
    self.createdButtons = nil;
}

- (void)updateProps:(Props::Shared)props {
    [self.wrapper updateProps:props oldProps:[self.wrapper props]];
}

- (void)attachEventEmitter {
    [self.wrapper updateEventEmitter:std::make_shared<RNKlarnaExpressCheckoutViewEventEmitter>(nullptr, EventDispatcher::Weak{})];
}

- (void)verifyButtonCreatedTimes:(NSUInteger)times {
    XCTAssertEqual(self.createdButtons.count, times);
}

- (void)runMainQueue {
    // The wrapper sends its resize event from an async block on the main queue.
    XCTestExpectation *drained = [self expectationWithDescription:@"main queue drained"];
    dispatch_async(dispatch_get_main_queue(), ^{
        [drained fulfill];
    });
    [self waitForExpectations:@[drained] timeout:1];
}

- (void (^)(NSDictionary *))authorizedHandler {
    return [self.wrapper.delegateProxy valueForKey:@"onAuthorizedHandler"];
}

- (void (^)(NSString *, NSString *, BOOL))errorHandler {
    return [self.wrapper.delegateProxy valueForKey:@"onErrorHandler"];
}

#pragma mark - Initial State

- (void)test_init_hasNoButtonAndATransparentBackground {
    XCTAssertNil(self.wrapper.expressCheckoutButton);
    XCTAssertFalse(self.wrapper.isButtonCreated);
    XCTAssertFalse(self.wrapper.hasReceivedProps);
    XCTAssertEqualObjects(self.wrapper.backgroundColor, [UIColor clearColor]);
    [self verifyButtonCreatedTimes:0];
}

- (void)test_init_setsUpTheDelegateProxyHandlers {
    XCTAssertNotNil(self.wrapper.delegateProxy);
    XCTAssertNotNil([self authorizedHandler]);
    XCTAssertNotNil([self errorHandler]);
}

#pragma mark - Button Creation

- (void)test_updateProps_createsTheButtonFromAllProps {
    // GIVEN
    KlarnaExpressCheckoutViewWrapper *wrapper = self.wrapper;

    // WHEN
    [self updateProps:MakeProps()];

    // THEN
    OCMVerify([self.helperMock createButtonWithSessionType:@"clientToken"
                                                  clientId:@""
                                               clientToken:@"client-token"
                                                    locale:@"sv-SE"
                                                 returnUrl:@"returnUrl://"
                                                  delegate:[OCMArg checkWithBlock:^BOOL(id delegate) {
                                                      return delegate == wrapper.delegateProxy;
                                                  }]
                                                     theme:@"dark"
                                                     shape:@"pill"
                                               buttonStyle:@"outlined"
                                              autoFinalize:NO
                                    collectShippingAddress:YES
                                               sessionData:@"{}"
                                               environment:@"playground"
                                                    region:@"eu"]);
    XCTAssertTrue(self.wrapper.hasReceivedProps);
}

- (void)test_updateProps_passesTheBooleanPropsThrough {
    // GIVEN
    auto props = MakeProps();
    props->autoFinalize = true;
    props->collectShippingAddress = false;

    // WHEN
    [self updateProps:props];

    // THEN
    OCMVerify([self.helperMock createButtonWithSessionType:OCMOCK_ANY
                                                  clientId:OCMOCK_ANY
                                               clientToken:OCMOCK_ANY
                                                    locale:OCMOCK_ANY
                                                 returnUrl:OCMOCK_ANY
                                                  delegate:OCMOCK_ANY
                                                     theme:OCMOCK_ANY
                                                     shape:OCMOCK_ANY
                                               buttonStyle:OCMOCK_ANY
                                              autoFinalize:YES
                                    collectShippingAddress:NO
                                               sessionData:OCMOCK_ANY
                                               environment:OCMOCK_ANY
                                                    region:OCMOCK_ANY]);
}

- (void)test_updateProps_addsTheButtonFillingTheWrapper {
    // GIVEN
    self.wrapper.frame = CGRectMake(0, 0, 320, 48);

    // WHEN
    [self updateProps:MakeProps()];
    [self.wrapper layoutIfNeeded];

    // THEN
    UIView *button = self.createdButtons.firstObject;
    XCTAssertEqual(button.superview, self.wrapper);
    XCTAssertEqual((UIView *)self.wrapper.expressCheckoutButton, button);
    XCTAssertFalse(button.translatesAutoresizingMaskIntoConstraints);
    XCTAssertTrue(CGRectEqualToRect(button.frame, self.wrapper.bounds));
    XCTAssertTrue(self.wrapper.isButtonCreated);
}

- (void)test_updateProps_replacesTheButtonOnEveryChange {
    // GIVEN
    [self updateProps:MakeProps()];
    UIView *firstButton = self.createdButtons.firstObject;
    auto changedProps = MakeProps();
    changedProps->theme = "light";

    // WHEN
    [self updateProps:changedProps];

    // THEN
    [self verifyButtonCreatedTimes:2];
    XCTAssertNil(firstButton.superview);
    XCTAssertEqual(self.createdButtons.lastObject.superview, self.wrapper);
    XCTAssertEqual(self.wrapper.subviews.count, 1u);
}

- (void)test_updateProps_withoutAButtonFromTheSdk_addsNothingAndRetriesNextTime {
    // GIVEN
    self.helperReturnsNil = YES;

    // WHEN
    [self updateProps:MakeProps()];

    // THEN
    XCTAssertNil(self.wrapper.expressCheckoutButton);
    XCTAssertFalse(self.wrapper.isButtonCreated);
    XCTAssertEqual(self.wrapper.subviews.count, 0u);

    // WHEN
    self.helperReturnsNil = NO;
    [self updateProps:MakeProps()];

    // THEN
    [self verifyButtonCreatedTimes:1];
    XCTAssertTrue(self.wrapper.isButtonCreated);
}

#pragma mark - Recycling

- (void)test_prepareForRecycle_removesTheButton {
    // GIVEN
    [self updateProps:MakeProps()];
    UIView *button = self.createdButtons.firstObject;

    // WHEN
    [self.wrapper prepareForRecycle];

    // THEN
    XCTAssertNil(button.superview);
    XCTAssertNil(self.wrapper.expressCheckoutButton);
    XCTAssertFalse(self.wrapper.isButtonCreated);
    XCTAssertFalse(self.wrapper.hasReceivedProps);
}

- (void)test_prepareForRecycle_doesNotRebuildFromThePreviousPropsInAWindow {
    // GIVEN
    [self updateProps:MakeProps()];
    [self.wrapper prepareForRecycle];
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 320, 480)];

    // WHEN
    [window addSubview:self.wrapper];

    // THEN
    [self verifyButtonCreatedTimes:1];
    XCTAssertNil(self.wrapper.expressCheckoutButton);
}

#pragma mark - Window Changes

- (void)test_leavingTheWindow_removesTheButton {
    // GIVEN
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 320, 480)];
    [window addSubview:self.wrapper];
    [self updateProps:MakeProps()];
    UIView *button = self.createdButtons.firstObject;

    // WHEN
    [self.wrapper removeFromSuperview];

    // THEN
    XCTAssertNil(button.superview);
    XCTAssertNil(self.wrapper.expressCheckoutButton);
    XCTAssertFalse(self.wrapper.isButtonCreated);
}

- (void)test_returningToTheWindow_rebuildsTheButtonFromTheStoredProps {
    // GIVEN
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 320, 480)];
    [window addSubview:self.wrapper];
    [self updateProps:MakeProps()];
    [self.wrapper removeFromSuperview];

    // WHEN
    [window addSubview:self.wrapper];

    // THEN
    [self verifyButtonCreatedTimes:2];
    XCTAssertEqual(self.createdButtons.lastObject.superview, self.wrapper);
    OCMVerify(times(2), [self.helperMock createButtonWithSessionType:@"clientToken"
                                                            clientId:@""
                                                         clientToken:@"client-token"
                                                              locale:@"sv-SE"
                                                           returnUrl:@"returnUrl://"
                                                            delegate:OCMOCK_ANY
                                                               theme:@"dark"
                                                               shape:@"pill"
                                                         buttonStyle:@"outlined"
                                                        autoFinalize:NO
                                              collectShippingAddress:YES
                                                         sessionData:@"{}"
                                                         environment:@"playground"
                                                              region:@"eu"]);
}

- (void)test_enteringAWindowBeforeProps_createsNoButton {
    // GIVEN
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 320, 480)];

    // WHEN
    [window addSubview:self.wrapper];

    // THEN
    [self verifyButtonCreatedTimes:0];
}

- (void)test_movingWithinTheWindow_keepsTheExistingButton {
    // GIVEN
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 320, 480)];
    UIView *container = [[UIView alloc] initWithFrame:window.bounds];
    [window addSubview:container];
    [window addSubview:self.wrapper];
    [self updateProps:MakeProps()];

    // WHEN
    [container addSubview:self.wrapper];

    // THEN
    [self verifyButtonCreatedTimes:1];
    XCTAssertEqual(self.createdButtons.firstObject.superview, self.wrapper);
}

#pragma mark - Events

// A Fabric event emitter drops every event without an event dispatcher, and this wrapper
// doesn't log what it sends, so these tests can only check that sending doesn't crash:
// without an emitter, and with one, where each payload is actually built.

- (NSDictionary *)fullAuthorizationResponse {
    return @{
        @"showForm": @YES,
        @"approved": @YES,
        @"finalizedRequired": @NO,
        @"clientToken": @"client-token",
        @"authorizationToken": @"authorization-token",
        @"sessionId": @"session-id",
        @"collectedShippingAddress": @"",
        @"merchantReference1": @"reference-1",
        @"merchantReference2": @"reference-2",
        @"paymentMethodCategories": @[@"pay_now", @"pay_later"],
    };
}

- (void)test_onAuthorized_withoutAnEventEmitter_doesNotCrash {
    XCTAssertNoThrow([self authorizedHandler]([self fullAuthorizationResponse]));
}

- (void)test_onAuthorized_withAnEventEmitter_buildsThePayload {
    // GIVEN
    [self attachEventEmitter];

    // WHEN / THEN
    XCTAssertNoThrow([self authorizedHandler]([self fullAuthorizationResponse]));
}

- (void)test_onAuthorized_withMissingAndWrongTypedValues_doesNotCrash {
    // GIVEN
    [self attachEventEmitter];

    // WHEN / THEN
    XCTAssertNoThrow([self authorizedHandler](@{}));
    XCTAssertNoThrow([self authorizedHandler](@{
        @"clientToken": [NSNull null],
        @"sessionId": @42,
        @"paymentMethodCategories": [NSNull null],
    }));
}

- (void)test_onError_doesNotCrashWithOrWithoutAnEventEmitter {
    XCTAssertNoThrow([self errorHandler](@"InvalidClientId", @"failed", YES));

    [self attachEventEmitter];
    XCTAssertNoThrow([self errorHandler](@"InvalidClientId", @"failed", YES));
}

- (void)test_handlers_afterTheWrapperIsGone_doNotCrash {
    // GIVEN
    void (^authorized)(NSDictionary *) = [self authorizedHandler];
    void (^error)(NSString *, NSString *, BOOL) = [self errorHandler];

    // WHEN
    self.wrapper = nil;

    // THEN
    XCTAssertNoThrow(authorized([self fullAuthorizationResponse]));
    XCTAssertNoThrow(error(@"InvalidClientId", @"failed", YES));
}

- (void)test_resizeAfterCreation_withAnEventEmitter_doesNotCrash {
    // GIVEN
    [self attachEventEmitter];

    // WHEN
    [self updateProps:MakeProps()];

    // THEN
    XCTAssertNoThrow([self runMainQueue]);
}

- (void)test_resizeAfterCreation_whenTheWrapperIsGone_doesNotCrash {
    // GIVEN
    [self attachEventEmitter];
    [self updateProps:MakeProps()];

    // WHEN
    self.wrapper = nil;

    // THEN
    XCTAssertNoThrow([self runMainQueue]);
}

@end
#endif // RCT_NEW_ARCH_ENABLED
