#import <XCTest/XCTest.h>

#if RCT_NEW_ARCH_ENABLED
#import <OCMock/OCMock.h>
#import <KlarnaMobileSDK/KlarnaMobileSDK.h>
#import <KlarnaMobileSDK/KlarnaMobileSDK-Swift.h>
#import <React/RCTLog.h>
#import <WebKit/WebKit.h>

#import <react/renderer/components/RNKlarnaMobileSDK/EventEmitters.h>
#import <react/renderer/components/RNKlarnaMobileSDK/Props.h>

#import "../../Sources/view/KlarnaStandaloneWebViewCookies.h"
#import "../../Sources/view/KlarnaStandaloneWebViewLoadOptions.h"
#import "../../Sources/view/KlarnaStandaloneWebViewWrapper.h"

using namespace facebook::react;

@interface KlarnaStandaloneWebViewWrapper () <KlarnaStandaloneWebViewDelegate, KlarnaEventHandler>

// Expose private properties and methods for testing
@property (nonatomic, strong) KlarnaStandaloneWebView *klarnaStandaloneWebView;
@property (nonatomic, strong) NSString *returnUrl;
@property (nonatomic, strong) NSString *theme;
@property (nonatomic, strong, nullable) NSObject *pendingLoad;
@property (nonatomic, strong, nullable) KlarnaStandaloneWebViewLoadOptions *firstLoadOptions;
@property (nonatomic, strong, nullable) NSURL *firstLoadURL;
@property (nonatomic, assign) BOOL isRestartingWithoutHeaders;
@property (nonatomic, assign) BOOL hasSentLoadStart;
- (void)klarnaStandaloneWebView:(KlarnaStandaloneWebView * _Nonnull)webView didStartProvisionalNavigation:(WKNavigation * _Nonnull)navigation;
@property (nonatomic, strong) NSArray<NSHTTPCookie *> *storedCookies;
@property (nonatomic, strong) NSArray<NSHTTPCookie *> *replacingCookies;
@property (nonatomic, assign) BOOL sharedCookiesEnabled;
- (void)klarnaStandaloneWebView:(KlarnaStandaloneWebView * _Nonnull)webView decidePolicyFor:(WKNavigationAction * _Nonnull)navigationAction decisionHandler:(void (^ _Nonnull)(WKNavigationActionPolicy))decisionHandler;
- (KlarnaStandaloneWebView *)createKlarnaStandaloneWebView;
- (void)sendLoadProgressEvent:(int)progress;
- (NSString *)serializeDictionaryToJsonString:(NSDictionary *)dictionary;

@end

// The real SDK view crashes in the test environment. This subclass records each creation
// and hands out a mock view instead, so the rest of the real initializer still runs.
@interface TestableStandaloneWebViewWrapper : KlarnaStandaloneWebViewWrapper

@property (nonatomic, strong, nullable) id webViewToCreate;
@property (nonatomic, strong, nullable) id attachedWebView;
@property (nonatomic, assign) NSInteger createCount;
@property (nonatomic, strong) NSMutableArray<NSNumber *> *sentProgress;
@property (nonatomic, assign) BOOL recordsProgress;

@end

@implementation TestableStandaloneWebViewWrapper

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _sentProgress = [NSMutableArray array];
    }
    return self;
}

- (KlarnaStandaloneWebView *)klarnaStandaloneWebView {
    return self.attachedWebView;
}

- (void)setKlarnaStandaloneWebView:(KlarnaStandaloneWebView *)klarnaStandaloneWebView {
    self.attachedWebView = klarnaStandaloneWebView;
}

- (KlarnaStandaloneWebView *)createKlarnaStandaloneWebView {
    self.createCount++;
    return self.webViewToCreate;
}

- (void)addSubview:(UIView *)view {
    // A mock can't join a real view hierarchy.
    if (view != self.webViewToCreate) {
        [super addSubview:view];
    }
}

- (void)sendLoadProgressEvent:(int)progress {
    if (self.recordsProgress) {
        [self.sentProgress addObject:@(progress)];
    } else {
        [super sendLoadProgressEvent:progress];
    }
}

@end

static Props::Shared MakeProps(const std::string &returnUrl, const std::string &theme = "", bool bounces = true) {
    auto props = std::make_shared<RNKlarnaStandaloneWebViewProps>();
    props->returnUrl = returnUrl;
    props->theme = theme;
    props->bounces = bounces;
    return props;
}

@interface KlarnaStandaloneWebViewWrapperNewArchTests : XCTestCase

@property (nonatomic, strong) TestableStandaloneWebViewWrapper *wrapper;
@property (nonatomic, strong) KlarnaStandaloneWebView *webView;
@property (nonatomic, strong) NSMutableArray<NSString *> *logs;
@property (nonatomic, assign) RCTLogLevel previousLogThreshold;
@property (nonatomic, copy) RCTLogFunction previousLogFunction;

@end

@implementation KlarnaStandaloneWebViewWrapperNewArchTests

- (void)setUp {
    self.webView = OCMClassMock([KlarnaStandaloneWebView class]);
    self.wrapper = [[TestableStandaloneWebViewWrapper alloc] initWithFrame:CGRectZero];
    self.wrapper.webViewToCreate = self.webView;

    // A Fabric event emitter can't be observed in a unit test: without an event dispatcher
    // it drops every event. The wrapper logs each event it sends, so the event tests
    // capture the log to see what was sent.
    self.logs = [NSMutableArray array];
    self.previousLogThreshold = RCTGetLogThreshold();
    self.previousLogFunction = RCTGetLogFunction();
    RCTSetLogThreshold(RCTLogLevelInfo);
    __weak __typeof(self) weakSelf = self;
    RCTSetLogFunction(^(RCTLogLevel level, RCTLogSource source, NSString *fileName, NSNumber *lineNumber, NSString *message) {
        [weakSelf.logs addObject:message];
    });
}

- (void)tearDown {
    RCTSetLogFunction(self.previousLogFunction);
    RCTSetLogThreshold(self.previousLogThreshold);
    // dealloc removes the wrapper as an observer of its view. A mock would record that call
    // and retain the wrapper while it's being deallocated, so the view is detached first.
    self.wrapper.attachedWebView = nil;
    self.wrapper = nil;
    self.webView = nil;
}

#pragma mark - returnUrl Tests

- (void)test_createsViewWhenReturnUrlArrives {
    // WHEN
    [self updateProps:MakeProps("testapp://return")];

    // THEN
    XCTAssertEqual(self.wrapper.createCount, 1);
    XCTAssertEqualObjects(self.wrapper.returnUrl, @"testapp://return");
}

- (void)test_doesNotCreateViewWithEmptyReturnUrl {
    // WHEN
    [self updateProps:MakeProps("")];

    // THEN
    XCTAssertEqual(self.wrapper.createCount, 0);
}

- (void)test_doesNotCreateViewAgainWhenOtherPropsChange {
    // GIVEN
    [self updateProps:MakeProps("testapp://return", "", true)];

    // WHEN
    [self updateProps:MakeProps("testapp://return", "", false)];

    // THEN
    XCTAssertEqual(self.wrapper.createCount, 1);
}

- (void)test_updatesReturnUrlOfExistingView {
    // GIVEN
    [self updateProps:MakeProps("testapp://return")];

    // WHEN
    [self updateProps:MakeProps("testapp://other")];

    // THEN
    XCTAssertEqual(self.wrapper.createCount, 1);
    OCMVerify([self.webView setReturnURL:[NSURL URLWithString:@"testapp://other"]]);
}

#pragma mark - bounces Tests

- (void)test_appliesBouncesToTheWebView {
    // GIVEN
    WKWebView *innerWebView = [[WKWebView alloc] initWithFrame:CGRectZero];
    OCMStub([self.webView subviews]).andReturn(@[innerWebView]);
    [self updateProps:MakeProps("testapp://return", "", true)];
    XCTAssertTrue(innerWebView.scrollView.bounces);

    // WHEN
    [self updateProps:MakeProps("testapp://return", "", false)];

    // THEN
    XCTAssertFalse(innerWebView.scrollView.bounces);
}

#pragma mark - theme Tests

- (void)test_themeArrivingWithFirstReturnUrl_isAppliedToTheCreatedView {
    // The theme is handled while there is no view yet, so only
    // initializeKlarnaStandaloneWebView can apply it to the view it creates.
    // WHEN
    [self updateProps:MakeProps("testapp://return", "dark")];

    // THEN
    XCTAssertEqual(self.wrapper.createCount, 1);
    OCMVerify([self.webView setTheme:KlarnaThemeDark]);
}

- (void)test_lightTheme_setsLightThemeOnView {
    // GIVEN
    [self updateProps:MakeProps("testapp://return")];

    // WHEN
    [self updateProps:MakeProps("testapp://return", "light")];

    // THEN
    OCMVerify([self.webView setTheme:KlarnaThemeLight]);
}

- (void)test_darkTheme_setsDarkThemeOnView {
    // GIVEN
    [self updateProps:MakeProps("testapp://return")];

    // WHEN
    [self updateProps:MakeProps("testapp://return", "dark")];

    // THEN
    OCMVerify([self.webView setTheme:KlarnaThemeDark]);
}

- (void)test_automaticTheme_setsAutomaticThemeOnView {
    // GIVEN
    [self updateProps:MakeProps("testapp://return")];

    // WHEN
    [self updateProps:MakeProps("testapp://return", "automatic")];

    // THEN
    OCMVerify([self.webView setTheme:KlarnaThemeAutomatic]);
}

- (void)test_unknownTheme_keepsCurrentTheme {
    // GIVEN
    [self updateProps:MakeProps("testapp://return")];
    [self rejectAnyTheme];

    // WHEN
    [self updateProps:MakeProps("testapp://return", "unknown")];

    // THEN
    OCMVerifyAll((id)self.webView);
}

- (void)test_emptyTheme_keepsCurrentTheme {
    // JS always sends a theme, light when the prop is not set. An empty value is ignored.
    // GIVEN
    [self updateProps:MakeProps("testapp://return", "dark")];
    [self rejectAnyTheme];

    // WHEN
    [self updateProps:MakeProps("testapp://return", "")];

    // THEN
    OCMVerifyAll((id)self.webView);
}

- (void)test_unchangedTheme_isNotSetAgainWhenOtherPropsChange {
    // GIVEN
    [self updateProps:MakeProps("testapp://return", "dark", true)];
    [self rejectAnyTheme];

    // WHEN
    [self updateProps:MakeProps("testapp://return", "dark", false)];

    // THEN
    OCMVerifyAll((id)self.webView);
}

#pragma mark - Command Tests

- (void)test_load_loadsValidUrl {
    // GIVEN
    [self updateProps:MakeProps("testapp://return")];

    // WHEN
    [self.wrapper load:@"https://www.klarna.com" optionsJson:nil];

    // THEN
    OCMVerify([self.webView loadURL:[NSURL URLWithString:@"https://www.klarna.com"]]);
}

- (void)test_load_reportsAnErrorForUrlWithoutSchemeOrHost {
    // GIVEN
    [self updateProps:MakeProps("testapp://return")];
    [self attachEventEmitter];
    OCMReject([self.webView loadURL:OCMOCK_ANY]);

    // WHEN
    [self.wrapper load:@"www.klarna.com" optionsJson:nil];
    [self.wrapper load:@"mailto:someone@klarna.com" optionsJson:nil];
    [self.wrapper load:@"not a url" optionsJson:nil];
    [self.wrapper load:@"" optionsJson:nil];

    // THEN
    OCMVerifyAll((id)self.webView);
    XCTAssertEqual([self countOfLog:@"Sending onError event"], 4u);
}

- (void)test_load_beforeReturnUrl_reportsAnError {
    // GIVEN
    [self updateProps:MakeProps("")];
    [self attachEventEmitter];

    // WHEN
    [self.wrapper load:@"https://www.klarna.com" optionsJson:nil];

    // THEN
    XCTAssertEqual(self.wrapper.createCount, 0);
    XCTAssertEqual([self countOfLog:@"Sending onError event"], 1u);
    XCTAssertNil(self.wrapper.pendingLoad);
}

- (void)test_load_validUrl_reportsNoError {
    // GIVEN
    [self updateProps:MakeProps("testapp://return")];
    [self attachEventEmitter];

    // WHEN
    [self.wrapper load:@"https://www.klarna.com" optionsJson:nil];

    // THEN
    XCTAssertEqual([self countOfLog:@"Sending onError event"], 0u);
}

- (void)test_load_errorWithoutEventEmitter_doesNotThrow {
    XCTAssertNoThrow([self.wrapper load:@"www.klarna.com" optionsJson:nil]);
    XCTAssertNoThrow([self.wrapper load:@"https://www.klarna.com" optionsJson:nil]);
    XCTAssertEqual([self countOfLog:@"Sending onError event"], 0u);
}

- (void)test_handleCommand_routesEachCommandToItsMethod {
    // GIVEN
    [self updateProps:MakeProps("testapp://return")];

    // WHEN
    [self.wrapper handleCommand:@"load" args:@[@"https://www.klarna.com", @""]];
    [self.wrapper handleCommand:@"goForward" args:@[]];
    [self.wrapper handleCommand:@"goBack" args:@[]];
    [self.wrapper handleCommand:@"reload" args:@[]];
    [self.wrapper handleCommand:@"stopLoading" args:@[]];

    // THEN
    OCMVerify([self.webView loadURL:[NSURL URLWithString:@"https://www.klarna.com"]]);
    OCMVerify([self.webView goForward]);
    OCMVerify([self.webView goBack]);
    OCMVerify([self.webView reload]);
    OCMVerify([self.webView stopLoading]);
}

#pragma mark - onLoadStart / onLoadEnd Tests

- (void)test_didCommit_sendsLoadStart {
    // GIVEN
    [self attachEventEmitter];

    // WHEN
    [self.wrapper klarnaStandaloneWebView:[self webViewWithoutPage] didCommit:OCMClassMock([WKNavigation class])];

    // THEN
    XCTAssertTrue([self.logs containsObject:@"Sending onLoadStart event"]);
}

- (void)test_didFinish_sendsLoadEnd {
    // GIVEN
    [self attachEventEmitter];

    // WHEN
    [self.wrapper klarnaStandaloneWebView:[self webViewWithoutPage] didFinish:OCMClassMock([WKNavigation class])];

    // THEN
    XCTAssertTrue([self.logs containsObject:@"Sending onLoadEnd event"]);
}

#pragma mark - onError Tests

- (void)test_didFailProvisionalNavigation_sendsErrorWhenWebViewHasNoUrl {
    // A failed first load leaves the web view without a URL or title; converting those
    // nils to C++ strings must not crash.
    // GIVEN
    [self attachEventEmitter];

    // WHEN
    [self.wrapper klarnaStandaloneWebView:[self webViewWithoutPage]
             didFailProvisionalNavigation:OCMClassMock([WKNavigation class])
                                withError:[self cannotFindHostError]];

    // THEN
    XCTAssertTrue([self.logs containsObject:@"Sending onError event"]);
}

- (void)test_didFail_sendsErrorWhenWebViewHasNoUrl {
    // The native SDK reports failures before anything loads through didFail:.
    // GIVEN
    [self attachEventEmitter];

    // WHEN
    [self.wrapper klarnaStandaloneWebView:[self webViewWithoutPage]
                                  didFail:OCMClassMock([WKNavigation class])
                                withError:[self cannotFindHostError]];

    // THEN
    XCTAssertTrue([self.logs containsObject:@"Sending onError event"]);
}

- (void)test_errors_doNotReadTheLoadingStateOfTheWebView {
    // The event payload can't be observed here, so this checks that onError doesn't take
    // loading from the web view, which can still be loading when an error is reported.
    // GIVEN
    [self updateProps:MakeProps("testapp://return")];
    [self attachEventEmitter];
    OCMReject([self.webView isLoading]);

    // WHEN
    [self.wrapper klarnaStandaloneWebView:self.webView
             didFailProvisionalNavigation:OCMClassMock([WKNavigation class])
                                withError:[self cannotFindHostError]];
    [self.wrapper klarnaStandaloneWebView:self.webView
                                  didFail:OCMClassMock([WKNavigation class])
                                withError:[self cannotFindHostError]];
    [self.wrapper load:@"www.klarna.com" optionsJson:nil];

    // THEN
    OCMVerifyAll((id)self.webView);
    XCTAssertEqual([self countOfLog:@"Sending onError event"], 3u);
}

- (void)test_loadEnd_doesNotReadTheLoadingStateOfTheWebView {
    // The event payload can't be observed here, so this checks that onLoadEnd doesn't take
    // loading from the web view, which can still be loading when the page has finished.
    // GIVEN
    [self updateProps:MakeProps("testapp://return")];
    [self attachEventEmitter];
    OCMReject([self.webView isLoading]);

    // WHEN
    [self.wrapper klarnaStandaloneWebView:self.webView didFinish:OCMClassMock([WKNavigation class])];

    // THEN
    OCMVerifyAll((id)self.webView);
    XCTAssertEqual([self countOfLog:@"Sending onLoadEnd event"], 1u);
}

- (void)test_didFailProvisionalNavigation_ignoresCancelledNavigation {
    // GIVEN
    [self attachEventEmitter];
    NSError *error = [NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorCancelled userInfo:nil];

    // WHEN
    [self.wrapper klarnaStandaloneWebView:[self webViewWithoutPage]
             didFailProvisionalNavigation:OCMClassMock([WKNavigation class])
                                withError:error];

    // THEN
    XCTAssertFalse([self.logs containsObject:@"Sending onError event"]);
}

- (void)test_didFail_ignoresCancelledNavigation {
    // GIVEN
    [self attachEventEmitter];
    NSError *error = [NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorCancelled userInfo:nil];

    // WHEN
    [self.wrapper klarnaStandaloneWebView:[self webViewWithoutPage]
                                  didFail:OCMClassMock([WKNavigation class])
                                withError:error];

    // THEN
    XCTAssertFalse([self.logs containsObject:@"Sending onError event"]);
}

- (void)test_didFinish_retiresLoadOptions {
    // GIVEN
    [self attachEventEmitter];
    self.wrapper.firstLoadOptions = [KlarnaStandaloneWebViewLoadOptions optionsWithJsonString:@"{\"headers\":{\"X-Store\":\"42\"}}"];

    // WHEN
    [self.wrapper klarnaStandaloneWebView:[self webViewWithoutPage] didFinish:OCMClassMock([WKNavigation class])];

    // THEN
    XCTAssertNil(self.wrapper.firstLoadOptions);
}

- (void)test_didFail_retiresLoadOptions {
    // GIVEN
    [self attachEventEmitter];
    self.wrapper.firstLoadOptions = [KlarnaStandaloneWebViewLoadOptions optionsWithJsonString:@"{\"headers\":{\"X-Store\":\"42\"}}"];

    // WHEN
    [self.wrapper klarnaStandaloneWebView:[self webViewWithoutPage] didFail:OCMClassMock([WKNavigation class]) withError:[self cannotFindHostError]];

    // THEN
    XCTAssertNil(self.wrapper.firstLoadOptions);
}

- (void)test_didFailProvisionalNavigation_retiresLoadOptions {
    // GIVEN
    [self attachEventEmitter];
    self.wrapper.firstLoadOptions = [KlarnaStandaloneWebViewLoadOptions optionsWithJsonString:@"{\"headers\":{\"X-Store\":\"42\"}}"];

    // WHEN
    [self.wrapper klarnaStandaloneWebView:[self webViewWithoutPage] didFailProvisionalNavigation:OCMClassMock([WKNavigation class]) withError:[self cannotFindHostError]];

    // THEN
    XCTAssertNil(self.wrapper.firstLoadOptions);
}

- (void)test_cancelledNavigation_keepsLoadOptionsOfTheNewLoad {
    // A cancel of the previous load can arrive after the next load installed its options.
    // GIVEN
    [self attachEventEmitter];
    self.wrapper.firstLoadOptions = [KlarnaStandaloneWebViewLoadOptions optionsWithJsonString:@"{\"headers\":{\"X-Store\":\"42\"}}"];
    NSError *cancelled = [NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorCancelled userInfo:nil];

    // WHEN
    [self.wrapper klarnaStandaloneWebView:[self webViewWithoutPage] didFail:OCMClassMock([WKNavigation class]) withError:cancelled];
    [self.wrapper klarnaStandaloneWebView:[self webViewWithoutPage] didFailProvisionalNavigation:OCMClassMock([WKNavigation class]) withError:cancelled];

    // THEN
    XCTAssertNotNil(self.wrapper.firstLoadOptions);
}

#pragma mark - onLoadProgress Tests

- (void)test_progressChange_isSentAsPercentage {
    // GIVEN
    self.wrapper.recordsProgress = YES;

    // WHEN
    [self.wrapper observeValueForKeyPath:@"estimatedProgress" ofObject:self.webView change:@{NSKeyValueChangeNewKey: @0.0} context:nil];
    [self.wrapper observeValueForKeyPath:@"estimatedProgress" ofObject:self.webView change:@{NSKeyValueChangeNewKey: @0.42} context:nil];
    [self.wrapper observeValueForKeyPath:@"estimatedProgress" ofObject:self.webView change:@{NSKeyValueChangeNewKey: @1.0} context:nil];

    // THEN
    NSArray *expected = @[@0, @42, @100];
    XCTAssertEqualObjects(self.wrapper.sentProgress, expected);
}

- (void)test_sendLoadProgressEvent_sendsLoadProgress {
    // GIVEN
    [self updateProps:MakeProps("testapp://return")];
    [self attachEventEmitter];

    // WHEN
    [self.wrapper sendLoadProgressEvent:50];

    // THEN
    XCTAssertTrue([self.logs containsObject:@"Sending onLoadProgress event"]);
}

#pragma mark - onKlarnaMessage Tests

- (void)test_dispatchedEvent_sendsKlarnaMessage {
    // GIVEN
    [self attachEventEmitter];
    id event = OCMClassMock([KlarnaProductEvent class]);
    OCMStub([event action]).andReturn(@"complete");
    OCMStub([event getParams]).andReturn(@{@"orderId": @"abc"});

    // WHEN
    [self.wrapper klarnaComponent:OCMProtocolMock(@protocol(KlarnaComponent)) dispatchedEvent:event];

    // THEN
    XCTAssertTrue([self.logs containsObject:@"Sending onKlarnaMessage event"]);
}

- (void)test_serializeDictionaryToJsonString_serializesParams {
    // WHEN
    NSString *json = [self.wrapper serializeDictionaryToJsonString:@{@"orderId": @"abc", @"amount": @42}];

    // THEN
    NSDictionary *parsed = [NSJSONSerialization JSONObjectWithData:[json dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil];
    NSDictionary *expected = @{@"orderId": @"abc", @"amount": @42};
    XCTAssertEqualObjects(parsed, expected);
}

- (void)test_serializeDictionaryToJsonString_returnsEmptyObjectForNil {
    XCTAssertEqualObjects([self.wrapper serializeDictionaryToJsonString:nil], @"{}");
}

#pragma mark - onContentProcessDidTerminate Tests

- (void)test_webContentProcessDidTerminate_sendsContentProcessDidTerminate {
    // GIVEN
    [self attachEventEmitter];

    // WHEN
    [self.wrapper klarnaStandaloneWebViewWebContentProcessDidTerminate:[self webViewWithoutPage]];

    // THEN
    XCTAssertTrue([self.logs containsObject:@"Sending onContentProcessDidTerminate event"]);
}

#pragma mark - No Event Emitter Tests

- (void)test_eventsWithoutEventEmitter_doNotThrow {
    // Fabric drops the event emitter when it recycles the view, while a load the view
    // started can still report back.
    KlarnaStandaloneWebView *webView = [self webViewWithoutPage];
    id event = OCMClassMock([KlarnaProductEvent class]);
    OCMStub([event action]).andReturn(@"complete");

    XCTAssertNoThrow([self.wrapper klarnaStandaloneWebView:webView didCommit:OCMClassMock([WKNavigation class])]);
    XCTAssertNoThrow([self.wrapper klarnaStandaloneWebView:webView didFinish:OCMClassMock([WKNavigation class])]);
    XCTAssertNoThrow([self.wrapper klarnaStandaloneWebView:webView didFail:OCMClassMock([WKNavigation class]) withError:[self cannotFindHostError]]);
    XCTAssertNoThrow([self.wrapper sendLoadProgressEvent:50]);
    XCTAssertNoThrow([self.wrapper klarnaComponent:OCMProtocolMock(@protocol(KlarnaComponent)) dispatchedEvent:event]);
    XCTAssertNoThrow([self.wrapper klarnaStandaloneWebViewWebContentProcessDidTerminate:webView]);
    XCTAssertFalse([self.logs containsObject:@"Sending onError event"]);
    XCTAssertFalse([self.logs containsObject:@"Sending onContentProcessDidTerminate event"]);
}

#pragma mark - prepareForRecycle Tests

- (void)test_prepareForRecycle_removesTheWebView {
    // GIVEN
    [self updateProps:MakeProps("testapp://return")];

    // WHEN
    [self.wrapper prepareForRecycle];

    // THEN
    XCTAssertNil(self.wrapper.klarnaStandaloneWebView);
    OCMVerify([self.webView removeFromSuperview]);
}

- (void)test_prepareForRecycle_disconnectsTheWebView {
    // A recycled wrapper stays alive in Fabric's pool, so the web view's weak delegate and event handler
    // and its progress observer would still reach it and report into the next component.
    // GIVEN
    [self updateProps:MakeProps("testapp://return")];

    // WHEN
    [self.wrapper prepareForRecycle];

    // THEN
    OCMVerify([self.webView removeObserver:self.wrapper forKeyPath:@"estimatedProgress" context:nil]);
    OCMVerify([self.webView setDelegate:nil]);
    OCMVerify([self.webView setEventHandler:nil]);
    OCMVerify([self.webView stopLoading]);
}

- (void)test_prepareForRecycle_withoutWebView_doesNotThrow {
    XCTAssertNoThrow([self.wrapper prepareForRecycle]);
    XCTAssertNil(self.wrapper.klarnaStandaloneWebView);
}

- (void)test_afterRecycling_sameReturnUrlCreatesANewWebView {
    // GIVEN
    [self updateProps:MakeProps("testapp://return")];
    [self.wrapper prepareForRecycle];
    KlarnaStandaloneWebView *newWebView = OCMClassMock([KlarnaStandaloneWebView class]);
    self.wrapper.webViewToCreate = newWebView;

    // WHEN
    [self updateProps:MakeProps("testapp://return")];

    // THEN
    XCTAssertEqual(self.wrapper.createCount, 2);
    XCTAssertEqualObjects(self.wrapper.klarnaStandaloneWebView, newWebView);
    XCTAssertEqualObjects(self.wrapper.returnUrl, @"testapp://return");
}

- (void)test_afterRecycling_bouncesIsAppliedToTheNewWebView {
    // GIVEN
    [self updateProps:MakeProps("testapp://return", "", false)];
    [self.wrapper prepareForRecycle];
    WKWebView *innerWebView = [[WKWebView alloc] initWithFrame:CGRectZero];
    id newWebView = OCMClassMock([KlarnaStandaloneWebView class]);
    OCMStub([newWebView subviews]).andReturn(@[innerWebView]);
    self.wrapper.webViewToCreate = newWebView;

    // WHEN
    [self updateProps:MakeProps("testapp://return", "", false)];

    // THEN
    XCTAssertFalse(innerWebView.scrollView.bounces);
}

- (void)test_afterRecycling_sameThemeIsAppliedToTheNewWebView {
    // GIVEN
    [self updateProps:MakeProps("testapp://return", "dark")];
    [self.wrapper prepareForRecycle];
    KlarnaStandaloneWebView *newWebView = OCMClassMock([KlarnaStandaloneWebView class]);
    self.wrapper.webViewToCreate = newWebView;

    // WHEN
    [self updateProps:MakeProps("testapp://return", "dark")];

    // THEN
    OCMVerify([newWebView setTheme:KlarnaThemeDark]);
}

- (void)test_afterRecycling_withoutReturnUrlNoWebViewIsCreated {
    // GIVEN
    [self updateProps:MakeProps("testapp://return")];

    // WHEN
    [self.wrapper prepareForRecycle];
    [self updateProps:MakeProps("")];

    // THEN
    XCTAssertEqual(self.wrapper.createCount, 1);
    XCTAssertNil(self.wrapper.klarnaStandaloneWebView);
}

- (void)test_prepareForRecycle_clearsTheComponentStateButKeepsTheProps {
    // GIVEN
    auto props = std::make_shared<RNKlarnaStandaloneWebViewProps>();
    props->returnUrl = "testapp://return";
    props->theme = "dark";
    props->sharedCookiesEnabled = true;
    props->opacity = 0;
    [self updateProps:props];

    // WHEN
    [self.wrapper prepareForRecycle];

    // THEN
    XCTAssertNil(self.wrapper.returnUrl);
    XCTAssertNil(self.wrapper.theme);
    XCTAssertFalse(self.wrapper.sharedCookiesEnabled);
    // Fabric compares the next component's view props against these, as it does for its own views.
    const auto &recycledProps = *std::static_pointer_cast<RNKlarnaStandaloneWebViewProps const>(self.wrapper.props);
    XCTAssertEqual(recycledProps.opacity, 0);
}

- (void)test_afterRecycling_viewPropsTheNextComponentLeavesOutAreReset {
    // The next component's props are compared against the kept ones, so view props the previous
    // component set must not stay on the reused view.
    // GIVEN
    auto props = std::make_shared<RNKlarnaStandaloneWebViewProps>();
    props->returnUrl = "testapp://return";
    props->opacity = 0;
    props->testId = "previous-webview";
    [self updateProps:props];
    XCTAssertEqual(self.wrapper.layer.opacity, 0);
    [self.wrapper prepareForRecycle];
    self.wrapper.webViewToCreate = OCMClassMock([KlarnaStandaloneWebView class]);

    // WHEN
    [self updateProps:MakeProps("testapp://return")];

    // THEN
    XCTAssertEqual(self.wrapper.layer.opacity, 1);
    XCTAssertNotEqualObjects(self.wrapper.accessibilityIdentifier, @"previous-webview");
}

- (void)test_prepareForRecycle_dropsTheLoadState {
    // GIVEN
    self.wrapper.pendingLoad = [NSObject new];
    self.wrapper.firstLoadOptions = [KlarnaStandaloneWebViewLoadOptions optionsWithJsonString:@"{\"headers\":{\"X-Store\":\"42\"}}"];
    self.wrapper.firstLoadURL = [NSURL URLWithString:@"https://www.example.com/checkout"];
    self.wrapper.isRestartingWithoutHeaders = YES;

    // WHEN
    [self.wrapper prepareForRecycle];

    // THEN
    XCTAssertNil(self.wrapper.pendingLoad);
    XCTAssertNil(self.wrapper.firstLoadOptions);
    XCTAssertNil(self.wrapper.firstLoadURL);
    XCTAssertFalse(self.wrapper.isRestartingWithoutHeaders);
}

- (void)test_prepareForRecycle_dropsTheStoredCookies {
    // GIVEN
    id cookies = OCMClassMock([KlarnaStandaloneWebViewCookies class]);
    OCMStub([cookies setCookies:[OCMArg any] replacing:[OCMArg any] inStore:[OCMArg any] completion:[OCMArg any]]);
    [self.wrapper setCookies:1 cookiesJson:[self cookieJson]];
    XCTAssertEqual(self.wrapper.storedCookies.count, 1u);

    // WHEN
    [self.wrapper prepareForRecycle];

    // THEN
    XCTAssertNil(self.wrapper.storedCookies);
    XCTAssertNil(self.wrapper.replacingCookies);
    [cookies stopMocking];
}

- (void)test_setCookies_sendsTheResultWhenTheCookiesAreStored {
    // GIVEN
    id cookies = OCMClassMock([KlarnaStandaloneWebViewCookies class]);
    __block void (^completion)(void) = nil;
    OCMStub([cookies setCookies:[OCMArg any] replacing:[OCMArg any] inStore:[OCMArg any] completion:[OCMArg checkWithBlock:^BOOL(id block) {
        completion = [block copy];
        return YES;
    }]]);
    [self attachEventEmitter];
    [self.wrapper setCookies:1 cookiesJson:[self cookieJson]];
    XCTAssertFalse([self.logs containsObject:@"Sending onSetCookiesResult event"]);

    // WHEN
    completion();

    // THEN
    XCTAssertTrue([self.logs containsObject:@"Sending onSetCookiesResult event"]);
    [cookies stopMocking];
}

- (void)test_setCookiesResultFromBeforeRecycling_isNotSent {
    // The next component numbers its setCookies requests from 1 again, so a result from before
    // could settle one of its requests.
    // GIVEN
    id cookies = OCMClassMock([KlarnaStandaloneWebViewCookies class]);
    __block void (^completion)(void) = nil;
    OCMStub([cookies setCookies:[OCMArg any] replacing:[OCMArg any] inStore:[OCMArg any] completion:[OCMArg checkWithBlock:^BOOL(id block) {
        completion = [block copy];
        return YES;
    }]]);
    [self attachEventEmitter];
    [self.wrapper setCookies:1 cookiesJson:[self cookieJson]];
    [self.wrapper prepareForRecycle];
    [self attachEventEmitter];

    // WHEN
    completion();

    // THEN
    XCTAssertFalse([self.logs containsObject:@"Sending onSetCookiesResult event"]);
    [cookies stopMocking];
}

#pragma mark - onLoadStart for failed loads Tests

- (void)test_didFailProvisionalNavigation_sendsLoadStartBeforeError {
    // GIVEN
    [self attachEventEmitter];
    KlarnaStandaloneWebView *webView = [self webViewWithoutPage];
    [self.wrapper klarnaStandaloneWebView:webView didStartProvisionalNavigation:OCMClassMock([WKNavigation class])];

    // WHEN
    [self.wrapper klarnaStandaloneWebView:webView didFailProvisionalNavigation:OCMClassMock([WKNavigation class]) withError:[self cannotFindHostError]];

    // THEN
    XCTAssertEqualObjects([self eventLogs], (@[@"Sending onLoadStart event", @"Sending onError event", @"Sending onLoadEnd event"]));
}

- (void)test_didFailBeforeCommit_sendsLoadStartBeforeError {
    // Older versions of the native SDK report failures before anything loads through didFail:.
    // GIVEN
    [self attachEventEmitter];
    KlarnaStandaloneWebView *webView = [self webViewWithoutPage];
    [self.wrapper klarnaStandaloneWebView:webView didStartProvisionalNavigation:OCMClassMock([WKNavigation class])];

    // WHEN
    [self.wrapper klarnaStandaloneWebView:webView didFail:OCMClassMock([WKNavigation class]) withError:[self cannotFindHostError]];

    // THEN
    XCTAssertEqualObjects([self eventLogs], (@[@"Sending onLoadStart event", @"Sending onError event", @"Sending onLoadEnd event"]));
}

- (void)test_didFailAfterCommit_sendsNoSecondLoadStart {
    // GIVEN
    [self attachEventEmitter];
    KlarnaStandaloneWebView *webView = [self webViewWithoutPage];
    [self.wrapper klarnaStandaloneWebView:webView didStartProvisionalNavigation:OCMClassMock([WKNavigation class])];
    [self.wrapper klarnaStandaloneWebView:webView didCommit:OCMClassMock([WKNavigation class])];

    // WHEN
    [self.wrapper klarnaStandaloneWebView:webView didFail:OCMClassMock([WKNavigation class]) withError:[self cannotFindHostError]];

    // THEN
    XCTAssertEqualObjects([self eventLogs], (@[@"Sending onLoadStart event", @"Sending onError event", @"Sending onLoadEnd event"]));
}

- (void)test_failedLoadAfterACommittedPage_sendsLoadStartAgain {
    // GIVEN
    [self attachEventEmitter];
    KlarnaStandaloneWebView *webView = [self webViewWithoutPage];
    [self.wrapper klarnaStandaloneWebView:webView didStartProvisionalNavigation:OCMClassMock([WKNavigation class])];
    [self.wrapper klarnaStandaloneWebView:webView didCommit:OCMClassMock([WKNavigation class])];

    // WHEN
    [self.wrapper klarnaStandaloneWebView:webView didStartProvisionalNavigation:OCMClassMock([WKNavigation class])];
    [self.wrapper klarnaStandaloneWebView:webView didFailProvisionalNavigation:OCMClassMock([WKNavigation class]) withError:[self cannotFindHostError]];

    // THEN
    XCTAssertEqualObjects([self eventLogs], (@[@"Sending onLoadStart event", @"Sending onLoadStart event", @"Sending onError event", @"Sending onLoadEnd event"]));
}

- (void)test_cancelledNavigation_sendsNoLoadStart {
    // GIVEN
    [self attachEventEmitter];
    KlarnaStandaloneWebView *webView = [self webViewWithoutPage];
    NSError *error = [NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorCancelled userInfo:nil];
    [self.wrapper klarnaStandaloneWebView:webView didStartProvisionalNavigation:OCMClassMock([WKNavigation class])];

    // WHEN
    [self.wrapper klarnaStandaloneWebView:webView didFailProvisionalNavigation:OCMClassMock([WKNavigation class]) withError:error];
    [self.wrapper klarnaStandaloneWebView:webView didFail:OCMClassMock([WKNavigation class]) withError:error];

    // THEN
    XCTAssertEqualObjects([self eventLogs], @[]);
}

- (void)test_redirectRestartedWithoutHeaders_sendsNoLoadStart {
    // GIVEN
    [self attachEventEmitter];
    KlarnaStandaloneWebView *webView = [self webViewWithoutPage];
    self.wrapper.isRestartingWithoutHeaders = YES;
    NSError *error = [NSError errorWithDomain:@"WebKitErrorDomain" code:KlarnaWebKitErrorFrameLoadInterrupted userInfo:nil];
    [self.wrapper klarnaStandaloneWebView:webView didStartProvisionalNavigation:OCMClassMock([WKNavigation class])];

    // WHEN
    [self.wrapper klarnaStandaloneWebView:webView didFailProvisionalNavigation:OCMClassMock([WKNavigation class]) withError:error];

    // THEN
    XCTAssertEqualObjects([self eventLogs], @[]);
}

- (void)test_loadErrorFromLoad_sendsNoLoadEnd {
    // A load() that is refused before any navigation starts only reports the error.
    // GIVEN
    [self attachEventEmitter];

    // WHEN
    [self.wrapper load:@"www.klarna.com" optionsJson:nil];

    // THEN
    XCTAssertEqualObjects([self eventLogs], @[@"Sending onError event"]);
}

- (void)test_prepareForRecycle_forgetsTheSentLoadStart {
    // GIVEN
    [self.wrapper klarnaStandaloneWebView:[self webViewWithoutPage] didCommit:OCMClassMock([WKNavigation class])];
    XCTAssertTrue(self.wrapper.hasSentLoadStart);

    // WHEN
    [self.wrapper prepareForRecycle];

    // THEN
    XCTAssertFalse(self.wrapper.hasSentLoadStart);
}

#pragma mark - Missing coverage: load

- (void)test_load_withHeaders_sendsThemWithTheRequest {
    // GIVEN
    [self updateProps:MakeProps("testapp://return")];
    __block NSURLRequest *loaded = nil;
    OCMStub([self.webView loadURLRequest:[OCMArg checkWithBlock:^BOOL(NSURLRequest *request) {
        loaded = request;
        return YES;
    }]]);

    // WHEN
    [self.wrapper load:@"https://www.example.com/checkout" optionsJson:@"{\"headers\":{\"X-Store\":\"42\"}}"];

    // THEN
    XCTAssertEqualObjects(loaded.URL, [NSURL URLWithString:@"https://www.example.com/checkout"]);
    XCTAssertEqualObjects([loaded valueForHTTPHeaderField:@"X-Store"], @"42");
    XCTAssertNotNil(self.wrapper.firstLoadOptions);
    XCTAssertEqualObjects(self.wrapper.firstLoadURL, [NSURL URLWithString:@"https://www.example.com/checkout"]);
}

- (void)test_load_withoutHeaders_installsNoRedirectProtection {
    // GIVEN
    [self updateProps:MakeProps("testapp://return")];
    self.wrapper.firstLoadOptions = [KlarnaStandaloneWebViewLoadOptions optionsWithJsonString:@"{\"headers\":{\"X-Store\":\"42\"}}"];
    OCMReject([self.webView loadURLRequest:OCMOCK_ANY]);

    // WHEN
    [self.wrapper load:@"https://www.klarna.com" optionsJson:@"{}"];

    // THEN
    OCMVerify([self.webView loadURL:[NSURL URLWithString:@"https://www.klarna.com"]]);
    XCTAssertNil(self.wrapper.firstLoadOptions);
    XCTAssertEqualObjects(self.wrapper.firstLoadURL, [NSURL URLWithString:@"https://www.klarna.com"]);
}

- (void)test_load_withSharedCookies_loadsOnceTheCookiesAreCopied {
    // GIVEN
    [self updateProps:[self propsWithSharedCookies]];
    id cookies = OCMClassMock([KlarnaStandaloneWebViewCookies class]);
    __block void (^copied)(void) = nil;
    OCMStub([cookies setCookies:[OCMArg any] inStore:[OCMArg any] completion:[OCMArg checkWithBlock:^BOOL(id block) {
        copied = [block copy];
        return YES;
    }]]);

    // WHEN
    [self.wrapper load:@"https://www.klarna.com" optionsJson:nil];

    // THEN
    XCTAssertNotNil(self.wrapper.pendingLoad);
    OCMVerify(never(), [self.webView loadURL:OCMOCK_ANY]);

    // WHEN
    copied();

    // THEN
    OCMVerify([self.webView loadURL:[NSURL URLWithString:@"https://www.klarna.com"]]);
    XCTAssertNil(self.wrapper.pendingLoad);
    [cookies stopMocking];
}

- (void)test_load_withSharedCookies_copyFinishingAfterRecycling_startsNoLoad {
    // GIVEN
    [self updateProps:[self propsWithSharedCookies]];
    id cookies = OCMClassMock([KlarnaStandaloneWebViewCookies class]);
    __block void (^copied)(void) = nil;
    OCMStub([cookies setCookies:[OCMArg any] inStore:[OCMArg any] completion:[OCMArg checkWithBlock:^BOOL(id block) {
        copied = [block copy];
        return YES;
    }]]);
    [self.wrapper load:@"https://www.klarna.com" optionsJson:nil];
    [self.wrapper prepareForRecycle];
    id newWebView = OCMClassMock([KlarnaStandaloneWebView class]);
    self.wrapper.webViewToCreate = newWebView;
    [self updateProps:MakeProps("testapp://return")];

    // WHEN
    copied();

    // THEN
    OCMVerify(never(), [self.webView loadURL:OCMOCK_ANY]);
    OCMVerify(never(), [newWebView loadURL:OCMOCK_ANY]);
    [cookies stopMocking];
}

- (void)test_load_withSharedCookies_isSupersededByALaterCommand {
    // GIVEN
    [self updateProps:[self propsWithSharedCookies]];
    id cookies = OCMClassMock([KlarnaStandaloneWebViewCookies class]);
    NSMutableArray *copies = [NSMutableArray array];
    OCMStub([cookies setCookies:[OCMArg any] inStore:[OCMArg any] completion:[OCMArg checkWithBlock:^BOOL(id block) {
        [copies addObject:[block copy]];
        return YES;
    }]]);
    [self.wrapper load:@"https://www.klarna.com/first" optionsJson:nil];
    [self.wrapper stopLoading];
    OCMReject([self.webView loadURL:[NSURL URLWithString:@"https://www.klarna.com/first"]]);

    // WHEN
    ((void (^)(void))copies.firstObject)();

    // THEN
    OCMVerifyAll((id)self.webView);
    [cookies stopMocking];
}

- (void)test_load_withSharedCookies_onlyTheLatestLoadStarts {
    // GIVEN
    [self updateProps:[self propsWithSharedCookies]];
    id cookies = OCMClassMock([KlarnaStandaloneWebViewCookies class]);
    NSMutableArray *copies = [NSMutableArray array];
    OCMStub([cookies setCookies:[OCMArg any] inStore:[OCMArg any] completion:[OCMArg checkWithBlock:^BOOL(id block) {
        [copies addObject:[block copy]];
        return YES;
    }]]);
    [self.wrapper load:@"https://www.klarna.com/first" optionsJson:nil];
    [self.wrapper load:@"https://www.klarna.com/second" optionsJson:nil];
    OCMReject([self.webView loadURL:[NSURL URLWithString:@"https://www.klarna.com/first"]]);

    // WHEN
    ((void (^)(void))copies[0])();
    ((void (^)(void))copies[1])();

    // THEN
    OCMVerify([self.webView loadURL:[NSURL URLWithString:@"https://www.klarna.com/second"]]);
    [cookies stopMocking];
}

- (void)test_load_withoutSharedCookies_doesNotCopyThem {
    // GIVEN
    [self updateProps:MakeProps("testapp://return")];
    id cookies = OCMClassMock([KlarnaStandaloneWebViewCookies class]);
    OCMReject([cookies setCookies:[OCMArg any] inStore:[OCMArg any] completion:[OCMArg any]]);

    // WHEN
    [self.wrapper load:@"https://www.klarna.com" optionsJson:nil];

    // THEN
    OCMVerify([self.webView loadURL:[NSURL URLWithString:@"https://www.klarna.com"]]);
    OCMVerifyAll(cookies);
    [cookies stopMocking];
}

- (void)test_stopLoading_dropsThePendingLoadAndItsOptions {
    // GIVEN
    [self updateProps:MakeProps("testapp://return")];
    self.wrapper.pendingLoad = [NSObject new];
    self.wrapper.firstLoadOptions = [KlarnaStandaloneWebViewLoadOptions optionsWithJsonString:@"{\"headers\":{\"X-Store\":\"42\"}}"];

    // WHEN
    [self.wrapper stopLoading];

    // THEN
    XCTAssertNil(self.wrapper.pendingLoad);
    XCTAssertNil(self.wrapper.firstLoadOptions);
    OCMVerify([self.webView stopLoading]);
}

#pragma mark - Missing coverage: redirects

- (void)test_crossOriginMainFrameRedirect_isRestartedWithoutTheHeaders {
    // GIVEN
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    wrapper.firstLoadOptions = [KlarnaStandaloneWebViewLoadOptions optionsWithJsonString:@"{\"headers\":{\"X-Store\":\"42\"}}"];
    wrapper.firstLoadURL = [NSURL URLWithString:@"https://www.example.com/checkout"];
    id action = [self mainFrameActionTo:@"https://pay.other.com/checkout" withHeader:YES];
    id webView = OCMClassMock([KlarnaStandaloneWebView class]);
    __block NSURLRequest *restarted = nil;
    OCMStub([webView loadURLRequest:[OCMArg checkWithBlock:^BOOL(NSURLRequest *request) {
        restarted = request;
        return YES;
    }]]);
    __block WKNavigationActionPolicy policy = WKNavigationActionPolicyAllow;

    // WHEN
    [wrapper klarnaStandaloneWebView:webView decidePolicyFor:action decisionHandler:^(WKNavigationActionPolicy p) { policy = p; }];

    // THEN
    XCTAssertEqual(policy, WKNavigationActionPolicyCancel);
    XCTAssertEqualObjects(restarted.URL, [NSURL URLWithString:@"https://pay.other.com/checkout"]);
    XCTAssertNil([restarted valueForHTTPHeaderField:@"X-Store"]);
    XCTAssertNil(wrapper.firstLoadOptions);
    XCTAssertTrue(wrapper.isRestartingWithoutHeaders);
}

- (void)test_sameOriginMainFrameRedirect_keepsTheHeaders {
    // GIVEN
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    wrapper.firstLoadOptions = [KlarnaStandaloneWebViewLoadOptions optionsWithJsonString:@"{\"headers\":{\"X-Store\":\"42\"}}"];
    wrapper.firstLoadURL = [NSURL URLWithString:@"https://www.example.com/checkout"];
    id action = [self mainFrameActionTo:@"https://www.example.com/checkout/step-2" withHeader:YES];
    id webView = OCMClassMock([KlarnaStandaloneWebView class]);
    OCMReject([webView loadURLRequest:[OCMArg any]]);
    __block WKNavigationActionPolicy policy = WKNavigationActionPolicyCancel;

    // WHEN
    [wrapper klarnaStandaloneWebView:webView decidePolicyFor:action decisionHandler:^(WKNavigationActionPolicy p) { policy = p; }];

    // THEN
    XCTAssertEqual(policy, WKNavigationActionPolicyAllow);
    XCTAssertNotNil(wrapper.firstLoadOptions);
    XCTAssertFalse(wrapper.isRestartingWithoutHeaders);
    OCMVerifyAll(webView);
}

- (void)test_navigationWithoutLoadOptions_isAllowed {
    // GIVEN
    id action = [self mainFrameActionTo:@"https://pay.other.com/checkout" withHeader:NO];
    __block WKNavigationActionPolicy policy = WKNavigationActionPolicyCancel;

    // WHEN
    [self.wrapper klarnaStandaloneWebView:OCMClassMock([KlarnaStandaloneWebView class]) decidePolicyFor:action decisionHandler:^(WKNavigationActionPolicy p) { policy = p; }];

    // THEN
    XCTAssertEqual(policy, WKNavigationActionPolicyAllow);
}

#pragma mark - Missing coverage: setCookies and view setup

- (void)test_setCookies_withInvalidJson_reportsTheErrorWithoutStoringAnything {
    // GIVEN
    [self attachEventEmitter];
    id cookies = OCMPartialMock((id)[KlarnaStandaloneWebViewCookies class]);
    OCMReject([cookies setCookies:[OCMArg any] replacing:[OCMArg any] inStore:[OCMArg any] completion:[OCMArg any]]);

    // WHEN
    [self.wrapper setCookies:3 cookiesJson:@"{not json"];

    // THEN
    XCTAssertEqual([self countOfLog:@"Sending onSetCookiesResult event"], 1u);
    XCTAssertNil(self.wrapper.storedCookies);
    [cookies stopMocking];
}

- (void)test_createdWebView_hasATransparentBackground {
    // GIVEN
    WKWebView *innerWebView = [[WKWebView alloc] initWithFrame:CGRectZero];
    OCMStub([self.webView subviews]).andReturn(@[innerWebView]);

    // WHEN
    [self updateProps:MakeProps("testapp://return")];

    // THEN
    XCTAssertEqualObjects(innerWebView.backgroundColor, [UIColor clearColor]);
    XCTAssertFalse(innerWebView.opaque);
    XCTAssertEqualObjects(innerWebView.scrollView.backgroundColor, [UIColor clearColor]);
}

- (void)test_sharedCookiesEnabled_isStoredFromTheProps {
    // WHEN
    [self updateProps:[self propsWithSharedCookies]];

    // THEN
    XCTAssertTrue(self.wrapper.sharedCookiesEnabled);

    // WHEN
    [self updateProps:MakeProps("testapp://return")];

    // THEN
    XCTAssertFalse(self.wrapper.sharedCookiesEnabled);
}

#pragma mark - Helpers

- (Props::Shared)propsWithSharedCookies {
    auto props = std::make_shared<RNKlarnaStandaloneWebViewProps>();
    props->returnUrl = "testapp://return";
    props->sharedCookiesEnabled = true;
    return props;
}

- (id)mainFrameActionTo:(NSString *)url withHeader:(BOOL)withHeader {
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:url]];
    if (withHeader) {
        [request setValue:@"42" forHTTPHeaderField:@"X-Store"];
    }
    id frame = OCMClassMock([WKFrameInfo class]);
    OCMStub([frame isMainFrame]).andReturn(YES);
    id action = OCMClassMock([WKNavigationAction class]);
    OCMStub([action request]).andReturn(request);
    OCMStub([action targetFrame]).andReturn(frame);
    return action;
}

- (NSArray<NSString *> *)eventLogs {
    return [self.logs filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"SELF BEGINSWITH 'Sending on'"]];
}

- (NSUInteger)countOfLog:(NSString *)message {
    return [self.logs indexesOfObjectsPassingTest:^BOOL(NSString *log, NSUInteger idx, BOOL *stop) {
        return [log isEqualToString:message];
    }].count;
}

- (NSString *)cookieJson {
    return @"[{\"name\":\"session\",\"value\":\"abc\",\"domain\":\"www.example.com\",\"path\":\"/\",\"secure\":true}]";
}

- (void)updateProps:(Props::Shared)props {
    [self.wrapper updateProps:props oldProps:[self.wrapper props]];
}

- (void)attachEventEmitter {
    [self.wrapper updateEventEmitter:std::make_shared<RNKlarnaStandaloneWebViewEventEmitter>(nullptr, EventDispatcher::Weak{})];
}

- (void)rejectAnyTheme {
    OCMReject([self.webView setTheme:KlarnaThemeLight]);
    OCMReject([self.webView setTheme:KlarnaThemeDark]);
    OCMReject([self.webView setTheme:KlarnaThemeAutomatic]);
}

- (KlarnaStandaloneWebView *)webViewWithoutPage {
    id webView = OCMClassMock([KlarnaStandaloneWebView class]);
    OCMStub([webView url]).andReturn(nil);
    OCMStub([webView title]).andReturn(nil);
    return webView;
}

- (NSError *)cannotFindHostError {
    return [NSError errorWithDomain:NSURLErrorDomain
                               code:NSURLErrorCannotFindHost
                           userInfo:@{
        NSURLErrorFailingURLErrorKey: [NSURL URLWithString:@"https://nonexistent.invalid/"],
        NSLocalizedDescriptionKey: @"A server with the specified hostname could not be found.",
    }];
}

#pragma mark - Load Tests

- (void)test_navigationCommandsInvalidateAPendingLoad {
    // goBack, goForward and reload supersede a load that is still copying shared cookies.
    self.wrapper.pendingLoad = [NSObject new];
    [self.wrapper goBack];
    XCTAssertNil(self.wrapper.pendingLoad);

    self.wrapper.pendingLoad = [NSObject new];
    [self.wrapper goForward];
    XCTAssertNil(self.wrapper.pendingLoad);

    self.wrapper.pendingLoad = [NSObject new];
    [self.wrapper reload];
    XCTAssertNil(self.wrapper.pendingLoad);
}

- (void)test_crossOriginSubframeRequestIsNotRestartedAsATopLevelLoad {
    // A subframe request can match the load headers by chance (e.g. Accept-Language) and must be left alone.
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    wrapper.firstLoadOptions = [KlarnaStandaloneWebViewLoadOptions optionsWithJsonString:@"{\"headers\":{\"X-Store\":\"42\"}}"];
    wrapper.firstLoadURL = [NSURL URLWithString:@"https://www.example.com/checkout"];
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"https://ads.example.com/frame"]];
    [request setValue:@"42" forHTTPHeaderField:@"X-Store"];
    id frame = OCMClassMock([WKFrameInfo class]);
    OCMStub([frame isMainFrame]).andReturn(NO);
    id action = OCMClassMock([WKNavigationAction class]);
    OCMStub([action request]).andReturn(request);
    OCMStub([action targetFrame]).andReturn(frame);
    id webView = OCMClassMock([KlarnaStandaloneWebView class]);
    OCMReject([webView loadURLRequest:[OCMArg any]]);
    __block WKNavigationActionPolicy policy = WKNavigationActionPolicyCancel;

    [wrapper klarnaStandaloneWebView:webView decidePolicyFor:action decisionHandler:^(WKNavigationActionPolicy p) { policy = p; }];

    XCTAssertEqual(policy, WKNavigationActionPolicyAllow);
    XCTAssertNotNil(wrapper.firstLoadOptions);
    OCMVerifyAll(webView);
}

@end
#endif // RCT_NEW_ARCH_ENABLED
