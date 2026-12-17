#import <XCTest/XCTest.h>

#if !RCT_NEW_ARCH_ENABLED
#import <OCMock/OCMock.h>
#import <React/RCTComponent.h>
#import <KlarnaMobileSDK/KlarnaMobileSDK.h>
#import <KlarnaMobileSDK/KlarnaMobileSDK-Swift.h>
#import "../../Sources/view/PaymentViewWrapper.h"

@interface PaymentViewWrapper () <KlarnaPaymentEventListener>

// Expose private properties for testing
@property (nonatomic, strong) KlarnaPaymentView* actualPaymentView;

@end

@interface PaymentViewWrapperTests : XCTestCase

// Partial mock of the wrapper. Typed `id`, so use a typed local for dot syntax.
@property (nonatomic, strong) id wrapper;
// The object behind the partial mock. The wrapper passes this one to the SDK as `self`.
@property (nonatomic, strong) PaymentViewWrapper *realWrapper;
@property (nonatomic, strong) id paymentView;

@end

@implementation PaymentViewWrapperTests

- (void)setUp {
    self.paymentView = OCMClassMock([KlarnaPaymentView class]);
    self.wrapper = [self wrapperCreatingPaymentView:self.paymentView];
}

- (void)tearDown {
    [self.paymentView stopMocking];
    self.wrapper = nil;
    self.realWrapper = nil;
    self.paymentView = nil;
}

- (id)wrapperCreatingPaymentView:(id)paymentView {
    // Runs the real initializer and stubs only what it can't do in tests: creating the SDK
    // view, storing the mock in the property (storing a class mock in a property of a
    // partial mock crashes the test runner) and adding the mock to the view hierarchy.
    OCMStub([paymentView alloc]).andReturn(paymentView);
    OCMStub([paymentView initWithCategory:OCMOCK_ANY eventListener:OCMOCK_ANY]).andReturn(paymentView);

    PaymentViewWrapper *wrapper = [PaymentViewWrapper alloc];
    id partialMock = OCMPartialMock(wrapper);
    __block KlarnaPaymentView *storedPaymentView = nil;
    OCMStub([partialMock setActualPaymentView:OCMOCK_ANY]).andDo(^(NSInvocation *invocation) {
        __unsafe_unretained KlarnaPaymentView *value = nil;
        [invocation getArgument:&value atIndex:2];
        storedPaymentView = value;
    });
    OCMStub([partialMock actualPaymentView]).andDo(^(NSInvocation *invocation) {
        [invocation setReturnValue:&storedPaymentView];
    });
    OCMStub([partialMock addSubview:OCMOCK_ANY]);
    wrapper = [wrapper init];
    self.realWrapper = wrapper;
    return partialMock;
}

- (KlarnaPaymentError *)errorWithAction:(NSString *)action {
    KlarnaPaymentError *error = OCMClassMock([KlarnaPaymentError class]);
    OCMStub([error action]).andReturn(action);
    OCMStub([error isFatal]).andReturn(YES);
    OCMStub([error message]).andReturn(@"errorMessage");
    OCMStub([error name]).andReturn(@"errorName");
    return error;
}

#pragma mark - Creation

- (void)test_init_createsThePaymentViewWithoutACategory {
    PaymentViewWrapper *realWrapper = self.realWrapper;
    OCMVerify([self.paymentView initWithCategory:[OCMArg isNil] eventListener:[OCMArg checkWithBlock:^BOOL(id listener) {
        return listener == realWrapper;
    }]]);
    OCMVerify([self.paymentView setTranslatesAutoresizingMaskIntoConstraints:NO]);
    OCMVerify([self.wrapper addSubview:self.paymentView]);
    XCTAssertEqual(((PaymentViewWrapper *)self.wrapper).actualPaymentView, self.paymentView);
}

- (void)test_propChanges_doNotCreateAnotherPaymentView {
    // WHEN
    [self.wrapper setCategory:@"pay_now"];
    [self.wrapper setCategory:@"pay_later"];
    [self.wrapper setReturnUrl:@"returnUrl://"];

    // THEN
    OCMVerify(times(1), [self.paymentView initWithCategory:OCMOCK_ANY eventListener:OCMOCK_ANY]);
    OCMVerify(times(1), [self.wrapper addSubview:OCMOCK_ANY]);
}

- (void)test_layoutSubviews_sizesThePaymentViewToTheWrapper {
    // GIVEN
    PaymentViewWrapper *wrapper = self.wrapper;
    wrapper.frame = CGRectMake(0, 0, 320, 200);

    // WHEN
    [wrapper layoutSubviews];

    // THEN
    OCMVerify([self.paymentView setFrame:CGRectMake(0, 0, 320, 200)]);
    OCMVerify([self.paymentView layoutSubviews]);
}

#pragma mark - Props

- (void)test_setCategory_setsTheCategoryOnThePaymentView {
    // WHEN
    [self.wrapper setCategory:@"pay_later"];

    // THEN
    OCMVerify([self.paymentView setCategory:@"pay_later"]);
    XCTAssertEqualObjects(((PaymentViewWrapper *)self.wrapper).category, @"pay_later");
}

- (void)test_setCategory_clearsTheCategoryWhenEmpty {
    // GIVEN
    [self.wrapper setCategory:@"pay_later"];

    // WHEN
    [self.wrapper setCategory:@""];

    // THEN
    OCMVerify([self.paymentView setCategory:[OCMArg isNil]]);
}

- (void)test_setCategory_clearsTheCategoryWhenNil {
    // GIVEN
    [self.wrapper setCategory:@"pay_later"];

    // WHEN
    [self.wrapper setCategory:nil];

    // THEN
    OCMVerify([self.paymentView setCategory:[OCMArg isNil]]);
}

- (void)test_setReturnUrl_setsTheReturnUrlOnThePaymentView {
    // WHEN
    [self.wrapper setReturnUrl:@"returnUrl://"];

    // THEN
    OCMVerify([self.paymentView setReturnURL:[NSURL URLWithString:@"returnUrl://"]]);
}

- (void)test_setReturnUrl_ignoresAnEmptyReturnUrl {
    // WHEN
    [self.wrapper setReturnUrl:@""];

    // THEN
    OCMVerify(never(), [self.paymentView setReturnURL:OCMOCK_ANY]);
}

#pragma mark - Commands

- (void)test_initialize_withReturnUrl {
    // WHEN
    [self.wrapper initializePaymentViewWithClientToken:@"token" withReturnUrl:@"returnUrl://"];

    // THEN
    OCMVerify([self.paymentView initializeWithClientToken:@"token" returnUrl:[NSURL URLWithString:@"returnUrl://"]]);
}

- (void)test_initialize_withoutReturnUrl {
    // WHEN
    [self.wrapper initializePaymentViewWithClientToken:@"token" withReturnUrl:@""];

    // THEN
    OCMVerify([self.paymentView initializeWithClientToken:@"token"]);
    OCMVerify(never(), [self.paymentView initializeWithClientToken:OCMOCK_ANY returnUrl:OCMOCK_ANY]);
}

- (void)test_load {
    // WHEN
    [self.wrapper loadPaymentViewWithSessionData:@"sessionData"];

    // THEN
    OCMVerify([self.paymentView loadWithJsonData:@"sessionData"]);
}

- (void)test_loadPaymentReview {
    // WHEN
    [self.wrapper loadPaymentReview];

    // THEN
    OCMVerify([self.paymentView loadPaymentReview]);
}

- (void)test_authorize {
    // WHEN
    [self.wrapper authorizePaymentViewWithAutoFinalize:NO sessionData:@"sessionData"];

    // THEN
    OCMVerify([self.paymentView authorizeWithAutoFinalize:NO jsonData:@"sessionData"]);
}

- (void)test_reauthorize {
    // WHEN
    [self.wrapper reauthorizePaymentViewWithSessionData:@"sessionData"];

    // THEN
    OCMVerify([self.paymentView reauthorizeWithJsonData:@"sessionData"]);
}

- (void)test_finalize {
    // WHEN
    [self.wrapper finalizePaymentViewWithSessionData:@"sessionData"];

    // THEN
    OCMVerify([self.paymentView finaliseWithJsonData:@"sessionData"]);
}

- (void)test_commands_sendEmptySessionDataAsNil {
    // WHEN
    [self.wrapper loadPaymentViewWithSessionData:@""];
    [self.wrapper authorizePaymentViewWithAutoFinalize:YES sessionData:@""];
    [self.wrapper reauthorizePaymentViewWithSessionData:@""];
    [self.wrapper finalizePaymentViewWithSessionData:@""];

    // THEN
    OCMVerify([self.paymentView loadWithJsonData:[OCMArg isNil]]);
    OCMVerify([self.paymentView authorizeWithAutoFinalize:YES jsonData:[OCMArg isNil]]);
    OCMVerify([self.paymentView reauthorizeWithJsonData:[OCMArg isNil]]);
    OCMVerify([self.paymentView finaliseWithJsonData:[OCMArg isNil]]);
}

#pragma mark - Events

- (void)test_onInitialized_onLoaded_onLoadedPaymentReview_sendEmptyBodies {
    // GIVEN
    PaymentViewWrapper *wrapper = self.wrapper;
    NSMutableArray<NSString *> *received = [NSMutableArray new];
    wrapper.onInitialized = ^(NSDictionary *body) {
        XCTAssertEqualObjects(body, @{});
        [received addObject:@"onInitialized"];
    };
    wrapper.onLoaded = ^(NSDictionary *body) {
        XCTAssertEqualObjects(body, @{});
        [received addObject:@"onLoaded"];
    };
    wrapper.onLoadedPaymentReview = ^(NSDictionary *body) {
        XCTAssertEqualObjects(body, @{});
        [received addObject:@"onLoadedPaymentReview"];
    };

    // WHEN
    [wrapper klarnaInitializedWithPaymentView:self.paymentView];
    [wrapper klarnaLoadedWithPaymentView:self.paymentView];
    [wrapper klarnaLoadedPaymentReviewWithPaymentView:self.paymentView];

    // THEN
    XCTAssertEqualObjects(received, (@[@"onInitialized", @"onLoaded", @"onLoadedPaymentReview"]));
}

- (void)test_onAuthorized {
    // GIVEN
    PaymentViewWrapper *wrapper = self.wrapper;
    __block NSDictionary *receivedBody = nil;
    wrapper.onAuthorized = ^(NSDictionary *body) { receivedBody = body; };

    // WHEN
    [wrapper klarnaAuthorizedWithPaymentView:self.paymentView approved:YES authToken:@"authToken" finalizeRequired:YES];

    // THEN
    XCTAssertEqualObjects(receivedBody, (@{@"approved": @YES, @"authToken": @"authToken", @"finalizeRequired": @YES}));
}

- (void)test_onAuthorized_sendsNullWithoutAuthToken {
    // GIVEN
    PaymentViewWrapper *wrapper = self.wrapper;
    __block NSDictionary *receivedBody = nil;
    wrapper.onAuthorized = ^(NSDictionary *body) { receivedBody = body; };

    // WHEN
    [wrapper klarnaAuthorizedWithPaymentView:self.paymentView approved:NO authToken:nil finalizeRequired:NO];

    // THEN
    XCTAssertEqualObjects(receivedBody, (@{@"approved": @NO, @"authToken": NSNull.null, @"finalizeRequired": @NO}));
}

- (void)test_onReauthorized {
    // GIVEN
    PaymentViewWrapper *wrapper = self.wrapper;
    __block NSDictionary *receivedBody = nil;
    wrapper.onReauthorized = ^(NSDictionary *body) { receivedBody = body; };

    // WHEN
    [wrapper klarnaReauthorizedWithPaymentView:self.paymentView approved:YES authToken:@"authToken"];

    // THEN
    XCTAssertEqualObjects(receivedBody, (@{@"approved": @YES, @"authToken": @"authToken"}));
}

- (void)test_onFinalized_sendsNullWithoutAuthToken {
    // GIVEN
    PaymentViewWrapper *wrapper = self.wrapper;
    __block NSDictionary *receivedBody = nil;
    wrapper.onFinalized = ^(NSDictionary *body) { receivedBody = body; };

    // WHEN
    [wrapper klarnaFinalizedWithPaymentView:self.paymentView approved:NO authToken:nil];

    // THEN
    XCTAssertEqualObjects(receivedBody, (@{@"approved": @NO, @"authToken": NSNull.null}));
}

- (void)test_onError {
    // GIVEN
    PaymentViewWrapper *wrapper = self.wrapper;
    __block NSDictionary *receivedBody = nil;
    wrapper.onError = ^(NSDictionary *body) { receivedBody = body; };

    // WHEN
    [wrapper klarnaFailedInPaymentView:self.paymentView withError:[self errorWithAction:@"load"]];

    // THEN
    XCTAssertEqualObjects(receivedBody, (@{@"error": @{
        @"action": @"load",
        @"isFatal": @YES,
        @"message": @"errorMessage",
        @"name": @"errorName"
    }}));
}

- (void)test_onError_sendsAnEmptyActionWithoutAction {
    // GIVEN
    PaymentViewWrapper *wrapper = self.wrapper;
    __block NSDictionary *receivedBody = nil;
    wrapper.onError = ^(NSDictionary *body) { receivedBody = body; };

    // WHEN
    [wrapper klarnaFailedInPaymentView:self.paymentView withError:[self errorWithAction:nil]];

    // THEN
    XCTAssertEqualObjects(receivedBody[@"error"][@"action"], @"");
}

- (void)test_onResized_sendsTheHeightAsString {
    // GIVEN
    PaymentViewWrapper *wrapper = self.wrapper;
    __block NSDictionary *receivedBody = nil;
    wrapper.onResized = ^(NSDictionary *body) { receivedBody = body; };

    // WHEN
    [wrapper klarnaResizedWithPaymentView:self.paymentView to:120.5];

    // THEN
    XCTAssertEqualObjects(receivedBody, (@{@"height": @"120.5"}));
}

- (void)test_events_withoutCallbacks_doNotCrash {
    // GIVEN
    PaymentViewWrapper *wrapper = self.wrapper;

    // WHEN / THEN
    XCTAssertNoThrow([wrapper klarnaInitializedWithPaymentView:self.paymentView]);
    XCTAssertNoThrow([wrapper klarnaLoadedWithPaymentView:self.paymentView]);
    XCTAssertNoThrow([wrapper klarnaLoadedPaymentReviewWithPaymentView:self.paymentView]);
    XCTAssertNoThrow([wrapper klarnaAuthorizedWithPaymentView:self.paymentView approved:YES authToken:nil finalizeRequired:NO]);
    XCTAssertNoThrow([wrapper klarnaReauthorizedWithPaymentView:self.paymentView approved:YES authToken:nil]);
    XCTAssertNoThrow([wrapper klarnaFinalizedWithPaymentView:self.paymentView approved:YES authToken:nil]);
    XCTAssertNoThrow([wrapper klarnaFailedInPaymentView:self.paymentView withError:[self errorWithAction:nil]]);
    XCTAssertNoThrow([wrapper klarnaResizedWithPaymentView:self.paymentView to:100]);
}

@end
#endif // !RCT_NEW_ARCH_ENABLED
