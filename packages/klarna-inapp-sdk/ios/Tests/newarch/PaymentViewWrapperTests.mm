#import <XCTest/XCTest.h>

#if RCT_NEW_ARCH_ENABLED
#import <OCMock/OCMock.h>
#import <KlarnaMobileSDK/KlarnaMobileSDK.h>
#import <KlarnaMobileSDK/KlarnaMobileSDK-Swift.h>

#import <react/renderer/components/RNKlarnaMobileSDK/EventEmitters.h>
#import <react/renderer/components/RNKlarnaMobileSDK/Props.h>

#import "../../Sources/view/PaymentViewWrapper.h"

using namespace facebook::react;

@interface PaymentViewWrapper () <KlarnaPaymentEventListener>

// Expose private properties and methods for testing
@property (nonatomic, strong) KlarnaPaymentView *actualPaymentView;
- (KlarnaPaymentView *)createActualPaymentView;

@end

// The view to hand out when the next wrapper creates its payment view. The wrapper creates it
// in its initializer, before a test could set anything on the wrapper itself.
static id PaymentViewToCreate = nil;

// The real SDK view can't be used in unit tests. This subclass records each creation and hands
// out a mock view instead, so the rest of the real initializer still runs.
@interface TestablePaymentViewWrapper : PaymentViewWrapper

@property (nonatomic, strong, nullable) id attachedPaymentView;
@property (nonatomic, assign) NSInteger createCount;
@property (nonatomic, assign) BOOL addedPaymentView;

- (KlarnaPaymentView *)realCreateActualPaymentView;

@end

@implementation TestablePaymentViewWrapper

- (KlarnaPaymentView *)actualPaymentView {
    return self.attachedPaymentView;
}

- (void)setActualPaymentView:(KlarnaPaymentView *)actualPaymentView {
    self.attachedPaymentView = actualPaymentView;
}

- (KlarnaPaymentView *)createActualPaymentView {
    self.createCount++;
    return PaymentViewToCreate;
}

- (KlarnaPaymentView *)realCreateActualPaymentView {
    return [super createActualPaymentView];
}

- (void)addSubview:(UIView *)view {
    // A mock can't join a real view hierarchy.
    if (view == PaymentViewToCreate) {
        self.addedPaymentView = YES;
    } else {
        [super addSubview:view];
    }
}

@end

static Props::Shared MakeProps(const std::string &category, const std::string &returnUrl = "") {
    auto props = std::make_shared<RNKlarnaPaymentViewProps>();
    props->category = category;
    props->returnUrl = returnUrl;
    return props;
}

@interface PaymentViewWrapperNewArchTests : XCTestCase

@property (nonatomic, strong) TestablePaymentViewWrapper *wrapper;
@property (nonatomic, strong) id paymentView;

@end

@implementation PaymentViewWrapperNewArchTests

- (void)setUp {
    self.paymentView = OCMClassMock([KlarnaPaymentView class]);
    PaymentViewToCreate = self.paymentView;
    self.wrapper = [[TestablePaymentViewWrapper alloc] initWithFrame:CGRectZero];
}

- (void)tearDown {
    self.wrapper.attachedPaymentView = nil;
    self.wrapper = nil;
    PaymentViewToCreate = nil;
    [self.paymentView stopMocking];
    self.paymentView = nil;
}

- (void)updateProps:(Props::Shared)props {
    [self.wrapper updateProps:props oldProps:[self.wrapper props]];
}

- (void)attachEventEmitter {
    [self.wrapper updateEventEmitter:std::make_shared<RNKlarnaPaymentViewEventEmitter>(nullptr, EventDispatcher::Weak{})];
}

#pragma mark - Creation

- (void)test_init_createsThePaymentViewOnce {
    XCTAssertEqual(self.wrapper.createCount, 1);
    XCTAssertEqual(self.wrapper.actualPaymentView, self.paymentView);
    XCTAssertTrue(self.wrapper.addedPaymentView);
    OCMVerify([self.paymentView setTranslatesAutoresizingMaskIntoConstraints:NO]);
}

- (void)test_createActualPaymentView_hasNoCategoryAndListensToTheWrapper {
    // GIVEN
    // Reuses the class mock from setUp: a second class mock of the same class could interfere with it.
    OCMStub([self.paymentView alloc]).andReturn(self.paymentView);
    OCMStub([self.paymentView initWithCategory:OCMOCK_ANY eventListener:OCMOCK_ANY]).andReturn(self.paymentView);
    TestablePaymentViewWrapper *wrapper = self.wrapper;

    // WHEN
    KlarnaPaymentView *created = [wrapper realCreateActualPaymentView];

    // THEN
    XCTAssertEqual(created, self.paymentView);
    OCMVerify((void)[self.paymentView initWithCategory:[OCMArg isNil] eventListener:[OCMArg checkWithBlock:^BOOL(id listener) {
        return listener == wrapper;
    }]]);
}

- (void)test_propChanges_doNotCreateAnotherPaymentView {
    // WHEN
    [self updateProps:MakeProps("pay_now", "returnUrl://")];
    [self updateProps:MakeProps("pay_later", "otherReturnUrl://")];
    [self updateProps:MakeProps("")];

    // THEN
    XCTAssertEqual(self.wrapper.createCount, 1);
}

- (void)test_layoutSubviews_sizesThePaymentViewToTheWrapper {
    // GIVEN
    self.wrapper.frame = CGRectMake(0, 0, 320, 200);

    // WHEN
    [self.wrapper layoutSubviews];

    // THEN
    OCMVerify([self.paymentView setFrame:CGRectMake(0, 0, 320, 200)]);
    OCMVerify([self.paymentView layoutSubviews]);
}

#pragma mark - Category

- (void)test_category_isSetOnThePaymentView {
    // WHEN
    [self updateProps:MakeProps("pay_later")];

    // THEN
    OCMVerify([self.paymentView setCategory:@"pay_later"]);
}

- (void)test_category_isNotSetWhenNoneIsGiven {
    // WHEN
    [self updateProps:MakeProps("", "returnUrl://")];

    // THEN
    OCMVerify(never(), [self.paymentView setCategory:OCMOCK_ANY]);
}

- (void)test_category_changeIsSetOnThePaymentView {
    // GIVEN
    [self updateProps:MakeProps("pay_now")];

    // WHEN
    [self updateProps:MakeProps("pay_later")];

    // THEN
    OCMVerify([self.paymentView setCategory:@"pay_later"]);
}

- (void)test_category_isClearedWhenEmpty {
    // GIVEN
    [self updateProps:MakeProps("pay_later")];

    // WHEN
    [self updateProps:MakeProps("")];

    // THEN
    OCMVerify([self.paymentView setCategory:[OCMArg isNil]]);
}

- (void)test_category_isNotSetAgainWhenUnchanged {
    // WHEN
    [self updateProps:MakeProps("pay_later", "returnUrl://")];
    [self updateProps:MakeProps("pay_later", "otherReturnUrl://")];

    // THEN
    OCMVerify(times(1), [self.paymentView setCategory:OCMOCK_ANY]);
}

#pragma mark - Return URL

- (void)test_returnUrl_isSetOnThePaymentView {
    // WHEN
    [self updateProps:MakeProps("", "returnUrl://")];

    // THEN
    OCMVerify([self.paymentView setReturnURL:[NSURL URLWithString:@"returnUrl://"]]);
}

- (void)test_returnUrl_isClearedWhenEmpty {
    // GIVEN
    [self updateProps:MakeProps("", "returnUrl://")];

    // WHEN
    [self updateProps:MakeProps("")];

    // THEN
    OCMVerify([self.paymentView setReturnURL:[OCMArg isNil]]);
}

- (void)test_returnUrl_isNotSetAgainWhenUnchanged {
    // WHEN
    [self updateProps:MakeProps("pay_now", "returnUrl://")];
    [self updateProps:MakeProps("pay_later", "returnUrl://")];

    // THEN
    OCMVerify(times(1), [self.paymentView setReturnURL:OCMOCK_ANY]);
}

#pragma mark - Commands

- (void)test_initialize_withReturnUrl {
    // WHEN
    [self.wrapper handleCommand:@"initialize" args:@[@"token", @"returnUrl://"]];

    // THEN
    OCMVerify([self.paymentView initializeWithClientToken:@"token" returnUrl:[NSURL URLWithString:@"returnUrl://"]]);
}

- (void)test_initialize_withoutReturnUrl {
    // WHEN
    [self.wrapper handleCommand:@"initialize" args:@[@"token", @""]];

    // THEN
    OCMVerify([self.paymentView initializeWithClientToken:@"token"]);
    OCMVerify(never(), [self.paymentView initializeWithClientToken:OCMOCK_ANY returnUrl:OCMOCK_ANY]);
}

- (void)test_load {
    // WHEN
    [self.wrapper handleCommand:@"load" args:@[@"sessionData"]];

    // THEN
    OCMVerify([self.paymentView loadWithJsonData:@"sessionData"]);
}

- (void)test_loadPaymentReview {
    // WHEN
    [self.wrapper handleCommand:@"loadPaymentReview" args:@[]];

    // THEN
    OCMVerify([self.paymentView loadPaymentReview]);
}

- (void)test_authorize {
    // WHEN
    [self.wrapper handleCommand:@"authorize" args:@[@NO, @"sessionData"]];

    // THEN
    OCMVerify([self.paymentView authorizeWithAutoFinalize:NO jsonData:@"sessionData"]);
}

- (void)test_reauthorize {
    // WHEN
    [self.wrapper handleCommand:@"reauthorize" args:@[@"sessionData"]];

    // THEN
    OCMVerify([self.paymentView reauthorizeWithJsonData:@"sessionData"]);
}

- (void)test_finalize {
    // WHEN
    [self.wrapper handleCommand:@"finalize" args:@[@"sessionData"]];

    // THEN
    OCMVerify([self.paymentView finaliseWithJsonData:@"sessionData"]);
}

- (void)test_commands_reachThePaymentViewWithoutACategory {
    // GIVEN
    [self updateProps:MakeProps("")];

    // WHEN
    [self.wrapper handleCommand:@"initialize" args:@[@"token", @""]];
    [self.wrapper handleCommand:@"load" args:@[@"sessionData"]];

    // THEN
    OCMVerify([self.paymentView initializeWithClientToken:@"token"]);
    OCMVerify([self.paymentView loadWithJsonData:@"sessionData"]);
}

- (void)test_commands_sendEmptySessionDataAsNil {
    // WHEN
    [self.wrapper handleCommand:@"load" args:@[@""]];
    [self.wrapper handleCommand:@"authorize" args:@[@YES, @""]];
    [self.wrapper handleCommand:@"reauthorize" args:@[@""]];
    [self.wrapper handleCommand:@"finalize" args:@[@""]];

    // THEN
    OCMVerify([self.paymentView loadWithJsonData:[OCMArg isNil]]);
    OCMVerify([self.paymentView authorizeWithAutoFinalize:YES jsonData:[OCMArg isNil]]);
    OCMVerify([self.paymentView reauthorizeWithJsonData:[OCMArg isNil]]);
    OCMVerify([self.paymentView finaliseWithJsonData:[OCMArg isNil]]);
}

#pragma mark - Events

// A Fabric event emitter drops every event without an event dispatcher, and this wrapper
// doesn't log what it sends, so these tests can only check that sending doesn't crash:
// without an emitter, and with one, where each payload is built from nil SDK values.

- (void)sendEveryEvent {
    KlarnaPaymentError *error = OCMClassMock([KlarnaPaymentError class]);
    OCMStub([error action]).andReturn(nil);
    OCMStub([error message]).andReturn(nil);
    OCMStub([error name]).andReturn(nil);
    TestablePaymentViewWrapper *wrapper = self.wrapper;
    [wrapper klarnaInitializedWithPaymentView:self.paymentView];
    [wrapper klarnaLoadedWithPaymentView:self.paymentView];
    [wrapper klarnaLoadedPaymentReviewWithPaymentView:self.paymentView];
    [wrapper klarnaAuthorizedWithPaymentView:self.paymentView approved:YES authToken:nil finalizeRequired:NO];
    [wrapper klarnaReauthorizedWithPaymentView:self.paymentView approved:YES authToken:nil];
    [wrapper klarnaFinalizedWithPaymentView:self.paymentView approved:YES authToken:nil];
    [wrapper klarnaFailedInPaymentView:self.paymentView withError:error];
    [wrapper klarnaResizedWithPaymentView:self.paymentView to:120.5];
}

- (void)test_events_withoutAnEventEmitter_doNotCrash {
    XCTAssertNoThrow([self sendEveryEvent]);
}

- (void)test_events_withAnEventEmitter_buildPayloadsFromNilValues {
    // GIVEN
    [self attachEventEmitter];

    // WHEN / THEN
    XCTAssertNoThrow([self sendEveryEvent]);
}

@end
#endif // RCT_NEW_ARCH_ENABLED
