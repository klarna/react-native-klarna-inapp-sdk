#import <XCTest/XCTest.h>

#if !RCT_NEW_ARCH_ENABLED
#import <OCMock/OCMock.h>
#import <KlarnaMobileSDK/KlarnaMobileSDK.h>
#import <KlarnaMobileSDK/KlarnaMobileSDK-Swift.h>
#import <React/RCTLog.h>

#import "../../Sources/view/KlarnaStandaloneWebViewWrapper.h"
#import "../../Sources/view/KlarnaStandaloneWebViewLoadOptions.h"
#import "../../Sources/view/KlarnaStandaloneWebViewCookies.h"

@interface KlarnaStandaloneWebViewWrapper () <KlarnaStandaloneWebViewDelegate, KlarnaEventHandler>

// Expose private properties and methods for testing
@property (nonatomic, strong) KlarnaStandaloneWebView* klarnaStandaloneWebView;
@property (nonatomic, strong, nullable) NSObject *pendingLoad;
@property (nonatomic, strong, nullable) KlarnaStandaloneWebViewLoadOptions *firstLoadOptions;
@property (nonatomic, strong, nullable) NSURL *firstLoadURL;
@property (nonatomic, assign) BOOL isRestartingWithoutHeaders;
@property (nonatomic, strong) NSArray<NSHTTPCookie *> *storedCookies;
- (NSString *)serializeDictionaryToJsonString:(NSDictionary *)dictionary;
- (void)klarnaStandaloneWebView:(KlarnaStandaloneWebView * _Nonnull)webView didStartProvisionalNavigation:(WKNavigation * _Nonnull)navigation;
- (void)klarnaStandaloneWebView:(KlarnaStandaloneWebView * _Nonnull)webView decidePolicyFor:(WKNavigationAction * _Nonnull)navigationAction decisionHandler:(void (^ _Nonnull)(WKNavigationActionPolicy))decisionHandler;
- (void) initializeKlarnaStandaloneWebView;
- (KlarnaStandaloneWebView *) createKlarnaStandaloneWebView;

@end

@interface KlarnaStandaloneWebViewWrapperTests : XCTestCase

@property (nonatomic, strong) id wrapper;

@end

@implementation KlarnaStandaloneWebViewWrapperTests

- (void)setUp {
    // Create wrapper with a partial mock, stubbing initializeKlarnaStandaloneWebView
    // to prevent the real SDK from being instantiated (it crashes in test env).
    KlarnaStandaloneWebViewWrapper *wrapper = [KlarnaStandaloneWebViewWrapper alloc];
    id partialMock = OCMPartialMock(wrapper);
    OCMStub([partialMock initializeKlarnaStandaloneWebView]);
    [wrapper init];
    self.wrapper = partialMock;
}

- (void)tearDown {
    self.wrapper = nil;
}

#pragma mark - Deferred Initialization Tests

- (void)test_doesNotInitializeViewOnInit {
    // KlarnaStandaloneWebView requires returnURL in its designated initializer
    // (init(frame:) is unavailable). The wrapper defers creation until returnUrl
    // is delivered as a React Native prop.
    OCMReject([self.wrapper initializeKlarnaStandaloneWebView]);

    KlarnaStandaloneWebViewWrapper *freshWrapper = [KlarnaStandaloneWebViewWrapper alloc];
    id freshMock = OCMPartialMock(freshWrapper);
    OCMStub([freshMock initializeKlarnaStandaloneWebView]);
    [freshWrapper init];

    OCMVerifyAll(freshMock);
    XCTAssertNil(((KlarnaStandaloneWebViewWrapper *)freshMock).klarnaStandaloneWebView);
}

- (void)test_initializesViewWhenReturnUrlIsSet {
    // The native view is created once a valid returnUrl arrives from React Native.
    // WHEN
    [self.wrapper setReturnUrl:@"testapp://return"];

    // THEN
    OCMVerify([self.wrapper initializeKlarnaStandaloneWebView]);
}

- (void)test_doesNotInitializeViewWithEmptyReturnUrl {
    // An empty returnUrl should not trigger initialization — the SDK requires
    // a valid URL in initWithReturnURL:.
    // WHEN
    [self.wrapper setReturnUrl:@""];

    // THEN
    XCTAssertNil(((KlarnaStandaloneWebViewWrapper *)self.wrapper).klarnaStandaloneWebView);
}

- (void)test_doesNotInitializeViewWithNilReturnUrl {
    // A nil returnUrl should not trigger initialization.
    // WHEN
    [self.wrapper setReturnUrl:nil];

    // THEN
    XCTAssertNil(((KlarnaStandaloneWebViewWrapper *)self.wrapper).klarnaStandaloneWebView);
}

#pragma mark - Prop Ordering Tests

- (void)test_bouncesSetBeforeReturnUrl_isAppliedWhenViewIsCreated {
    // React Native does not guarantee prop ordering, and in practice it sets bounces
    // before returnUrl, while the native view doesn't exist yet.
    // GIVEN
    WKWebView *innerWebView = [[WKWebView alloc] initWithFrame:CGRectZero];
    KlarnaStandaloneWebViewWrapper *wrapper = [self wrapperCreatingWebViewWithSubview:innerWebView];
    XCTAssertNoThrow([wrapper setBounces:NO]);

    // WHEN
    [wrapper setReturnUrl:@"testapp://return"];

    // THEN
    XCTAssertFalse(innerWebView.scrollView.bounces);
}

- (void)test_bouncesDefaultsToYes {
    // GIVEN
    WKWebView *innerWebView = [[WKWebView alloc] initWithFrame:CGRectZero];
    innerWebView.scrollView.bounces = NO;
    KlarnaStandaloneWebViewWrapper *wrapper = [self wrapperCreatingWebViewWithSubview:innerWebView];
    XCTAssertTrue(wrapper.bounces);

    // WHEN
    [wrapper setReturnUrl:@"testapp://return"];

    // THEN
    XCTAssertTrue(innerWebView.scrollView.bounces);
}

- (void)test_navigationCommandsInvalidateAPendingLoad {
    // goBack, goForward and reload supersede a load that is still copying shared cookies.
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;

    wrapper.pendingLoad = [NSObject new];
    [wrapper goBack];
    XCTAssertNil(wrapper.pendingLoad);

    wrapper.pendingLoad = [NSObject new];
    [wrapper goForward];
    XCTAssertNil(wrapper.pendingLoad);

    wrapper.pendingLoad = [NSObject new];
    [wrapper reload];
    XCTAssertNil(wrapper.pendingLoad);
}

- (void)test_bouncesSetAfterReturnUrl_isAppliedToTheView {
    // GIVEN
    WKWebView *innerWebView = [[WKWebView alloc] initWithFrame:CGRectZero];
    KlarnaStandaloneWebViewWrapper *wrapper = [self wrapperCreatingWebViewWithSubview:innerWebView];
    [wrapper setReturnUrl:@"testapp://return"];

    // WHEN
    [wrapper setBounces:NO];

    // THEN
    XCTAssertFalse(innerWebView.scrollView.bounces);
    XCTAssertFalse(wrapper.bounces);

    // WHEN
    [wrapper setBounces:YES];

    // THEN
    XCTAssertTrue(innerWebView.scrollView.bounces);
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

#pragma mark - Theme Tests

- (void)test_setTheme_storesValue {
    // GIVEN
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;

    // WHEN
    [wrapper setTheme:@"dark"];

    // THEN
    XCTAssertEqualObjects(wrapper.theme, @"dark");
}

- (void)test_setTheme_light_setsLightThemeOnView {
    // GIVEN
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    KlarnaStandaloneWebView *webView = [self attachMockWebView];

    // WHEN
    [wrapper setTheme:@"light"];

    // THEN
    OCMVerify([webView setTheme:KlarnaThemeLight]);
}

- (void)test_setTheme_dark_setsDarkThemeOnView {
    // GIVEN
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    KlarnaStandaloneWebView *webView = [self attachMockWebView];

    // WHEN
    [wrapper setTheme:@"dark"];

    // THEN
    OCMVerify([webView setTheme:KlarnaThemeDark]);
}

- (void)test_setTheme_automatic_setsAutomaticThemeOnView {
    // GIVEN
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    KlarnaStandaloneWebView *webView = [self attachMockWebView];

    // WHEN
    [wrapper setTheme:@"automatic"];

    // THEN
    OCMVerify([webView setTheme:KlarnaThemeAutomatic]);
}

- (void)test_setTheme_empty_keepsDefaultTheme {
    // JS always sends a theme, light when the prop is not set. An empty value is ignored.
    // GIVEN
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    KlarnaStandaloneWebView *webView = [self attachMockWebView];
    OCMReject([webView setTheme:KlarnaThemeLight]);
    OCMReject([webView setTheme:KlarnaThemeDark]);
    OCMReject([webView setTheme:KlarnaThemeAutomatic]);

    // WHEN
    [wrapper setTheme:@""];

    // THEN
    OCMVerifyAll((id)webView);
}

- (void)test_setTheme_unknown_keepsDefaultTheme {
    // GIVEN
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    KlarnaStandaloneWebView *webView = [self attachMockWebView];
    OCMReject([webView setTheme:KlarnaThemeLight]);
    OCMReject([webView setTheme:KlarnaThemeDark]);
    OCMReject([webView setTheme:KlarnaThemeAutomatic]);

    // WHEN
    [wrapper setTheme:@"unknown"];

    // THEN
    OCMVerifyAll((id)webView);
}

- (void)test_themeSetBeforeReturnUrl_isAppliedWhenViewIsCreated {
    // React Native does not guarantee prop ordering, so the theme can arrive before
    // returnUrl, while there is no native view yet. Only initializeKlarnaStandaloneWebView
    // can then apply it to the view it creates.
    // GIVEN
    KlarnaStandaloneWebView *webView = OCMClassMock([KlarnaStandaloneWebView class]);
    KlarnaStandaloneWebViewWrapper *wrapper = [self wrapperCreatingWebView:webView];
    XCTAssertNoThrow([wrapper setTheme:@"dark"]);

    // WHEN
    [wrapper setReturnUrl:@"testapp://return"];

    // THEN
    OCMVerify([webView setTheme:KlarnaThemeDark]);
}

#pragma mark - load Tests

- (void)test_load_reportsAnErrorForUrlWithoutSchemeOrHost {
    // GIVEN
    id webView = OCMClassMock([KlarnaStandaloneWebView class]);
    OCMStub([webView title]).andReturn(@"Klarna");
    OCMStub([webView canGoBack]).andReturn(YES);
    // A refused load is reported as not loading, even while the current page still is.
    OCMStub([webView isLoading]).andReturn(YES);
    OCMStub([self.wrapper klarnaStandaloneWebView]).andReturn(webView);
    OCMReject([webView loadURL:OCMOCK_ANY]);
    NSMutableArray<NSDictionary *> *payloads = [NSMutableArray array];
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    wrapper.onError = ^(NSDictionary *body) { [payloads addObject:body[@"error"]]; };

    // WHEN
    [wrapper load:@"www.klarna.com" optionsJson:nil];
    [wrapper load:@"mailto:someone@klarna.com" optionsJson:nil];
    [wrapper load:@"not a url" optionsJson:nil];
    [wrapper load:@"" optionsJson:nil];

    // THEN
    OCMVerifyAll(webView);
    XCTAssertEqual(payloads.count, 4u);
    NSDictionary *payload = payloads.firstObject;
    XCTAssertEqualObjects(payload[@"url"], @"www.klarna.com");
    XCTAssertEqualObjects(payload[@"code"], @(-1));
    XCTAssertEqualObjects(payload[@"description"], @"KlarnaStandaloneWebView: load() needs a URL with a scheme and a host (www.klarna.com).");
    XCTAssertEqualObjects(payload[@"title"], @"Klarna");
    XCTAssertEqualObjects(payload[@"canGoBack"], @YES);
    XCTAssertEqualObjects(payload[@"canGoForward"], @NO);
    XCTAssertEqualObjects(payload[@"loading"], @NO);
}

- (void)test_load_beforeReturnUrl_reportsAnError {
    // GIVEN
    __block NSDictionary *payload = nil;
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    wrapper.onError = ^(NSDictionary *body) { payload = body[@"error"]; };

    // WHEN
    [wrapper load:@"https://www.klarna.com" optionsJson:nil];

    // THEN
    XCTAssertEqualObjects(payload[@"url"], @"https://www.klarna.com");
    XCTAssertEqualObjects(payload[@"code"], @(-1));
    XCTAssertEqualObjects(payload[@"description"], @"KlarnaStandaloneWebView: load() was called before returnUrl was set.");
    XCTAssertEqualObjects(payload[@"title"], @"");
    XCTAssertEqualObjects(payload[@"loading"], @NO);
    XCTAssertEqualObjects(payload[@"canGoBack"], @NO);
    XCTAssertEqualObjects(payload[@"canGoForward"], @NO);
    XCTAssertNil(wrapper.pendingLoad);
}

- (void)test_load_validUrl_loadsWithoutError {
    // GIVEN
    id webView = OCMClassMock([KlarnaStandaloneWebView class]);
    OCMStub([self.wrapper klarnaStandaloneWebView]).andReturn(webView);
    __block BOOL called = NO;
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    wrapper.onError = ^(NSDictionary *body) { called = YES; };

    // WHEN
    [wrapper load:@"https://www.klarna.com" optionsJson:nil];

    // THEN
    OCMVerify([webView loadURL:[NSURL URLWithString:@"https://www.klarna.com"]]);
    XCTAssertFalse(called);
}

- (void)test_load_errorWithoutOnError_doesNotThrow {
    XCTAssertNoThrow([self.wrapper load:@"www.klarna.com" optionsJson:nil]);
    XCTAssertNoThrow([self.wrapper load:@"https://www.klarna.com" optionsJson:nil]);
}

#pragma mark - onError Tests

- (void)test_didFailProvisionalNavigation_sendsFailingUrlWhenWebViewHasNoUrl {
    // WHEN
    NSDictionary *payload = [self onErrorPayloadForFailure:^(KlarnaStandaloneWebViewWrapper *wrapper, id webView, NSError *error) {
        [wrapper klarnaStandaloneWebView:webView didFailProvisionalNavigation:OCMClassMock([WKNavigation class]) withError:error];
    }];

    // THEN
    [self assertErrorPayload:payload];
}

- (void)test_didFail_sendsErrorDictionaryWhenWebViewHasNoUrl {
    // The native SDK reports failures before anything loads through didFail:.
    // WHEN
    NSDictionary *payload = [self onErrorPayloadForFailure:^(KlarnaStandaloneWebViewWrapper *wrapper, id webView, NSError *error) {
        [wrapper klarnaStandaloneWebView:webView didFail:OCMClassMock([WKNavigation class]) withError:error];
    }];

    // THEN
    [self assertErrorPayload:payload];
}

- (void)test_navigationError_isNotLoadingWhileAnotherLoadIs {
    // GIVEN
    __block NSDictionary *payload = nil;
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    wrapper.onError = ^(NSDictionary *body) { payload = body[@"error"]; };
    id webView = OCMClassMock([KlarnaStandaloneWebView class]);
    OCMStub([webView isLoading]).andReturn(YES);

    // WHEN
    [wrapper klarnaStandaloneWebView:webView didFail:OCMClassMock([WKNavigation class]) withError:[self cannotFindHostError]];

    // THEN
    XCTAssertEqualObjects(payload[@"loading"], @NO);
}

- (void)test_didFail_ignoresCancelledNavigation {
    // GIVEN
    __block BOOL called = NO;
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    wrapper.onError = ^(NSDictionary *body) { called = YES; };
    NSError *error = [NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorCancelled userInfo:nil];

    // WHEN
    [wrapper klarnaStandaloneWebView:OCMClassMock([KlarnaStandaloneWebView class]) didFail:OCMClassMock([WKNavigation class]) withError:error];

    // THEN
    XCTAssertFalse(called);
}

- (void)test_didFailProvisionalNavigation_ignoresCancelledNavigation {
    // GIVEN
    __block BOOL called = NO;
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    wrapper.onError = ^(NSDictionary *body) { called = YES; };
    NSError *error = [NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorCancelled userInfo:nil];

    // WHEN
    [wrapper klarnaStandaloneWebView:OCMClassMock([KlarnaStandaloneWebView class]) didFailProvisionalNavigation:OCMClassMock([WKNavigation class]) withError:error];

    // THEN
    XCTAssertFalse(called);
}

- (void)test_didFinish_retiresLoadOptions {
    // GIVEN
    ((KlarnaStandaloneWebViewWrapper *)self.wrapper).firstLoadOptions = [KlarnaStandaloneWebViewLoadOptions optionsWithJsonString:@"{\"headers\":{\"X-Store\":\"42\"}}"];

    // WHEN
    [self.wrapper klarnaStandaloneWebView:OCMClassMock([KlarnaStandaloneWebView class]) didFinish:OCMClassMock([WKNavigation class])];

    // THEN
    XCTAssertNil(((KlarnaStandaloneWebViewWrapper *)self.wrapper).firstLoadOptions);
}

- (void)test_didFail_retiresLoadOptions {
    // GIVEN
    ((KlarnaStandaloneWebViewWrapper *)self.wrapper).firstLoadOptions = [KlarnaStandaloneWebViewLoadOptions optionsWithJsonString:@"{\"headers\":{\"X-Store\":\"42\"}}"];

    // WHEN
    [self.wrapper klarnaStandaloneWebView:OCMClassMock([KlarnaStandaloneWebView class]) didFail:OCMClassMock([WKNavigation class]) withError:[NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorNotConnectedToInternet userInfo:nil]];

    // THEN
    XCTAssertNil(((KlarnaStandaloneWebViewWrapper *)self.wrapper).firstLoadOptions);
}

- (void)test_didFailProvisionalNavigation_retiresLoadOptions {
    // GIVEN
    ((KlarnaStandaloneWebViewWrapper *)self.wrapper).firstLoadOptions = [KlarnaStandaloneWebViewLoadOptions optionsWithJsonString:@"{\"headers\":{\"X-Store\":\"42\"}}"];

    // WHEN
    [self.wrapper klarnaStandaloneWebView:OCMClassMock([KlarnaStandaloneWebView class]) didFailProvisionalNavigation:OCMClassMock([WKNavigation class]) withError:[NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorNotConnectedToInternet userInfo:nil]];

    // THEN
    XCTAssertNil(((KlarnaStandaloneWebViewWrapper *)self.wrapper).firstLoadOptions);
}

- (void)test_cancelledNavigation_keepsLoadOptionsOfTheNewLoad {
    // A cancel of the previous load can arrive after the next load installed its options.
    // GIVEN
    ((KlarnaStandaloneWebViewWrapper *)self.wrapper).firstLoadOptions = [KlarnaStandaloneWebViewLoadOptions optionsWithJsonString:@"{\"headers\":{\"X-Store\":\"42\"}}"];
    NSError *cancelled = [NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorCancelled userInfo:nil];

    // WHEN
    [self.wrapper klarnaStandaloneWebView:OCMClassMock([KlarnaStandaloneWebView class]) didFail:OCMClassMock([WKNavigation class]) withError:cancelled];
    [self.wrapper klarnaStandaloneWebView:OCMClassMock([KlarnaStandaloneWebView class]) didFailProvisionalNavigation:OCMClassMock([WKNavigation class]) withError:cancelled];

    // THEN
    XCTAssertNotNil(((KlarnaStandaloneWebViewWrapper *)self.wrapper).firstLoadOptions);
}

#pragma mark - onLoadStart for failed loads Tests

- (void)test_didFailProvisionalNavigation_sendsLoadStartBeforeError {
    // GIVEN
    NSMutableArray<NSString *> *events = [NSMutableArray array];
    NSDictionary *loadStart = nil;
    KlarnaStandaloneWebViewWrapper *wrapper = [self wrapperRecordingEvents:events loadStart:&loadStart];
    id webView = [self webViewWithoutPage];
    [wrapper klarnaStandaloneWebView:webView didStartProvisionalNavigation:OCMClassMock([WKNavigation class])];

    // WHEN
    [wrapper klarnaStandaloneWebView:webView didFailProvisionalNavigation:OCMClassMock([WKNavigation class]) withError:[self cannotFindHostError]];

    // THEN
    XCTAssertEqualObjects(events, (@[@"onLoadStart", @"onError", @"onLoadEnd"]));
    XCTAssertEqualObjects(loadStart[@"url"], @"https://nonexistent.invalid/");
    XCTAssertEqualObjects(loadStart[@"loading"], @YES);
    XCTAssertEqualObjects(loadStart[@"title"], @"");
    XCTAssertEqualObjects(loadStart[@"canGoBack"], @NO);
    XCTAssertEqualObjects(loadStart[@"canGoForward"], @NO);
}

- (void)test_didFailBeforeCommit_sendsLoadStartBeforeError {
    // Older versions of the native SDK report failures before anything loads through didFail:.
    // GIVEN
    NSMutableArray<NSString *> *events = [NSMutableArray array];
    NSDictionary *loadStart = nil;
    KlarnaStandaloneWebViewWrapper *wrapper = [self wrapperRecordingEvents:events loadStart:&loadStart];
    id webView = [self webViewWithoutPage];
    [wrapper klarnaStandaloneWebView:webView didStartProvisionalNavigation:OCMClassMock([WKNavigation class])];

    // WHEN
    [wrapper klarnaStandaloneWebView:webView didFail:OCMClassMock([WKNavigation class]) withError:[self cannotFindHostError]];

    // THEN
    XCTAssertEqualObjects(events, (@[@"onLoadStart", @"onError", @"onLoadEnd"]));
    XCTAssertEqualObjects(loadStart[@"url"], @"https://nonexistent.invalid/");
}

- (void)test_didFailAfterCommit_sendsNoSecondLoadStart {
    // GIVEN
    NSMutableArray<NSString *> *events = [NSMutableArray array];
    NSDictionary *loadStart = nil;
    KlarnaStandaloneWebViewWrapper *wrapper = [self wrapperRecordingEvents:events loadStart:&loadStart];
    id webView = [self webViewWithoutPage];
    [wrapper klarnaStandaloneWebView:webView didStartProvisionalNavigation:OCMClassMock([WKNavigation class])];
    [wrapper klarnaStandaloneWebView:webView didCommit:OCMClassMock([WKNavigation class])];

    // WHEN
    [wrapper klarnaStandaloneWebView:webView didFail:OCMClassMock([WKNavigation class]) withError:[self cannotFindHostError]];

    // THEN
    XCTAssertEqualObjects(events, (@[@"onLoadStart", @"onError", @"onLoadEnd"]));
}

- (void)test_failedLoadAfterACommittedPage_sendsLoadStartAgain {
    // GIVEN
    NSMutableArray<NSString *> *events = [NSMutableArray array];
    NSDictionary *loadStart = nil;
    KlarnaStandaloneWebViewWrapper *wrapper = [self wrapperRecordingEvents:events loadStart:&loadStart];
    id webView = [self webViewWithoutPage];
    [wrapper klarnaStandaloneWebView:webView didStartProvisionalNavigation:OCMClassMock([WKNavigation class])];
    [wrapper klarnaStandaloneWebView:webView didCommit:OCMClassMock([WKNavigation class])];

    // WHEN
    [wrapper klarnaStandaloneWebView:webView didStartProvisionalNavigation:OCMClassMock([WKNavigation class])];
    [wrapper klarnaStandaloneWebView:webView didFailProvisionalNavigation:OCMClassMock([WKNavigation class]) withError:[self cannotFindHostError]];

    // THEN
    XCTAssertEqualObjects(events, (@[@"onLoadStart", @"onLoadStart", @"onError", @"onLoadEnd"]));
}

- (void)test_failedLoad_sendsLoadEndWithTheFailingUrl {
    // GIVEN
    __block NSDictionary *loadEnd = nil;
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    wrapper.onLoadEnd = ^(NSDictionary *body) { loadEnd = body[@"navigationEvent"]; };
    id webView = OCMClassMock([KlarnaStandaloneWebView class]);
    OCMStub([webView url]).andReturn([NSURL URLWithString:@"https://www.klarna.com/"]);
    OCMStub([webView title]).andReturn(@"Klarna");
    OCMStub([webView isLoading]).andReturn(YES);
    OCMStub([webView canGoBack]).andReturn(YES);

    // WHEN
    [wrapper klarnaStandaloneWebView:webView didFailProvisionalNavigation:OCMClassMock([WKNavigation class]) withError:[self cannotFindHostError]];

    // THEN
    XCTAssertEqualObjects(loadEnd[@"url"], @"https://nonexistent.invalid/");
    XCTAssertEqualObjects(loadEnd[@"loading"], @NO);
    XCTAssertEqualObjects(loadEnd[@"title"], @"Klarna");
    XCTAssertEqualObjects(loadEnd[@"canGoBack"], @YES);
}

- (void)test_failedLoadWithoutErrorCallback_stillSendsLoadEnd {
    // GIVEN
    __block BOOL ended = NO;
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    wrapper.onLoadEnd = ^(NSDictionary *body) { ended = YES; };

    // WHEN
    [wrapper klarnaStandaloneWebView:[self webViewWithoutPage] didFail:OCMClassMock([WKNavigation class]) withError:[self cannotFindHostError]];

    // THEN
    XCTAssertTrue(ended);
}

- (void)test_loadErrorFromLoad_sendsNoLoadEnd {
    // A load() that is refused before any navigation starts only reports the error.
    // GIVEN
    NSMutableArray<NSString *> *events = [NSMutableArray array];
    NSDictionary *loadStart = nil;
    KlarnaStandaloneWebViewWrapper *wrapper = [self wrapperRecordingEvents:events loadStart:&loadStart];

    // WHEN
    [wrapper load:@"www.klarna.com" optionsJson:nil];

    // THEN
    XCTAssertEqualObjects(events, @[@"onError"]);
}

- (void)test_cancelledNavigation_sendsNoLoadStart {
    // GIVEN
    NSMutableArray<NSString *> *events = [NSMutableArray array];
    NSDictionary *loadStart = nil;
    KlarnaStandaloneWebViewWrapper *wrapper = [self wrapperRecordingEvents:events loadStart:&loadStart];
    id webView = [self webViewWithoutPage];
    NSError *error = [NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorCancelled userInfo:nil];
    [wrapper klarnaStandaloneWebView:webView didStartProvisionalNavigation:OCMClassMock([WKNavigation class])];

    // WHEN
    [wrapper klarnaStandaloneWebView:webView didFailProvisionalNavigation:OCMClassMock([WKNavigation class]) withError:error];
    [wrapper klarnaStandaloneWebView:webView didFail:OCMClassMock([WKNavigation class]) withError:error];

    // THEN
    XCTAssertEqualObjects(events, @[]);
}

- (void)test_redirectRestartedWithoutHeaders_sendsNoLoadStart {
    // GIVEN
    NSMutableArray<NSString *> *events = [NSMutableArray array];
    NSDictionary *loadStart = nil;
    KlarnaStandaloneWebViewWrapper *wrapper = [self wrapperRecordingEvents:events loadStart:&loadStart];
    id webView = [self webViewWithoutPage];
    wrapper.isRestartingWithoutHeaders = YES;
    NSError *error = [NSError errorWithDomain:@"WebKitErrorDomain" code:KlarnaWebKitErrorFrameLoadInterrupted userInfo:nil];
    [wrapper klarnaStandaloneWebView:webView didStartProvisionalNavigation:OCMClassMock([WKNavigation class])];

    // WHEN
    [wrapper klarnaStandaloneWebView:webView didFailProvisionalNavigation:OCMClassMock([WKNavigation class]) withError:error];

    // THEN
    XCTAssertEqualObjects(events, @[]);
}

#pragma mark - Missing coverage: returnUrl

- (void)test_secondReturnUrl_updatesTheExistingView {
    // GIVEN
    id webView = OCMClassMock([KlarnaStandaloneWebView class]);
    KlarnaStandaloneWebViewWrapper *wrapper = [self wrapperCreatingWebView:webView];
    [wrapper setReturnUrl:@"testapp://return"];

    // WHEN
    [wrapper setReturnUrl:@"testapp://other"];

    // THEN
    OCMVerify(times(1), [(id)wrapper createKlarnaStandaloneWebView]);
    OCMVerify([webView setReturnURL:[NSURL URLWithString:@"testapp://other"]]);
    XCTAssertEqualObjects(wrapper.returnUrl, @"testapp://other");
}

- (void)test_createdWebView_isConnectedToTheWrapper {
    // GIVEN
    id webView = OCMClassMock([KlarnaStandaloneWebView class]);
    KlarnaStandaloneWebViewWrapper *wrapper = [self wrapperCreatingWebView:webView];

    // WHEN
    [wrapper setReturnUrl:@"testapp://return"];

    // THEN
    // The wrapper passes its real self, not the partial mock the test holds.
    OCMVerify([webView setDelegate:[OCMArg isNotNil]]);
    OCMVerify([webView setEventHandler:[OCMArg isNotNil]]);
    OCMVerify([webView addObserver:[OCMArg isNotNil] forKeyPath:@"estimatedProgress" options:NSKeyValueObservingOptionNew context:nil]);
}

- (void)test_createdWebView_hasATransparentBackground {
    // GIVEN
    WKWebView *innerWebView = [[WKWebView alloc] initWithFrame:CGRectZero];
    KlarnaStandaloneWebViewWrapper *wrapper = [self wrapperCreatingWebViewWithSubview:innerWebView];

    // WHEN
    [wrapper setReturnUrl:@"testapp://return"];

    // THEN
    XCTAssertEqualObjects(innerWebView.backgroundColor, [UIColor clearColor]);
    XCTAssertFalse(innerWebView.opaque);
    XCTAssertEqualObjects(innerWebView.scrollView.backgroundColor, [UIColor clearColor]);
}

#pragma mark - Missing coverage: commands

- (void)test_navigationCommandsAreSentToTheView {
    // GIVEN
    KlarnaStandaloneWebView *webView = [self attachedWebView];
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;

    // WHEN
    [wrapper goBack];
    [wrapper goForward];
    [wrapper reload];
    [wrapper stopLoading];

    // THEN
    OCMVerify([webView goBack]);
    OCMVerify([webView goForward]);
    OCMVerify([webView reload]);
    OCMVerify([webView stopLoading]);
}

- (void)test_stopLoading_dropsThePendingLoadAndItsOptions {
    // GIVEN
    [self attachedWebView];
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    wrapper.pendingLoad = [NSObject new];
    wrapper.firstLoadOptions = [KlarnaStandaloneWebViewLoadOptions optionsWithJsonString:@"{\"headers\":{\"X-Store\":\"42\"}}"];

    // WHEN
    [wrapper stopLoading];

    // THEN
    XCTAssertNil(wrapper.pendingLoad);
    XCTAssertNil(wrapper.firstLoadOptions);
}

- (void)test_load_withHeaders_sendsThemWithTheRequest {
    // GIVEN
    id webView = [self attachedWebView];
    __block NSURLRequest *loaded = nil;
    OCMStub([webView loadURLRequest:[OCMArg checkWithBlock:^BOOL(NSURLRequest *request) {
        loaded = request;
        return YES;
    }]]);
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;

    // WHEN
    [wrapper load:@"https://www.example.com/checkout" optionsJson:@"{\"headers\":{\"X-Store\":\"42\"}}"];

    // THEN
    XCTAssertEqualObjects(loaded.URL, [NSURL URLWithString:@"https://www.example.com/checkout"]);
    XCTAssertEqualObjects([loaded valueForHTTPHeaderField:@"X-Store"], @"42");
    XCTAssertNotNil(wrapper.firstLoadOptions);
    XCTAssertEqualObjects(wrapper.firstLoadURL, [NSURL URLWithString:@"https://www.example.com/checkout"]);
}

- (void)test_load_withoutHeaders_installsNoRedirectProtection {
    // GIVEN
    id webView = [self attachedWebView];
    OCMReject([webView loadURLRequest:OCMOCK_ANY]);
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    wrapper.firstLoadOptions = [KlarnaStandaloneWebViewLoadOptions optionsWithJsonString:@"{\"headers\":{\"X-Store\":\"42\"}}"];

    // WHEN
    [wrapper load:@"https://www.klarna.com" optionsJson:@"{}"];

    // THEN
    OCMVerify([webView loadURL:[NSURL URLWithString:@"https://www.klarna.com"]]);
    XCTAssertNil(wrapper.firstLoadOptions);
}

- (void)test_load_withSharedCookies_loadsOnceTheCookiesAreCopied {
    // GIVEN
    id webView = [self attachedWebView];
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    wrapper.sharedCookiesEnabled = YES;
    id cookies = OCMClassMock([KlarnaStandaloneWebViewCookies class]);
    __block void (^copied)(void) = nil;
    OCMStub([cookies setCookies:[OCMArg any] inStore:[OCMArg any] completion:[OCMArg checkWithBlock:^BOOL(id block) {
        copied = [block copy];
        return YES;
    }]]);

    // WHEN
    [wrapper load:@"https://www.klarna.com" optionsJson:nil];

    // THEN
    XCTAssertNotNil(wrapper.pendingLoad);
    OCMVerify(never(), [webView loadURL:OCMOCK_ANY]);

    // WHEN
    copied();

    // THEN
    OCMVerify([webView loadURL:[NSURL URLWithString:@"https://www.klarna.com"]]);
    XCTAssertNil(wrapper.pendingLoad);
    [cookies stopMocking];
}

- (void)test_load_withSharedCookies_onlyTheLatestLoadStarts {
    // GIVEN
    id webView = [self attachedWebView];
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    wrapper.sharedCookiesEnabled = YES;
    id cookies = OCMClassMock([KlarnaStandaloneWebViewCookies class]);
    NSMutableArray *copies = [NSMutableArray array];
    OCMStub([cookies setCookies:[OCMArg any] inStore:[OCMArg any] completion:[OCMArg checkWithBlock:^BOOL(id block) {
        [copies addObject:[block copy]];
        return YES;
    }]]);
    [wrapper load:@"https://www.klarna.com/first" optionsJson:nil];
    [wrapper load:@"https://www.klarna.com/second" optionsJson:nil];

    // WHEN
    ((void (^)(void))copies[0])();
    ((void (^)(void))copies[1])();

    // THEN
    OCMVerify(never(), [webView loadURL:[NSURL URLWithString:@"https://www.klarna.com/first"]]);
    OCMVerify([webView loadURL:[NSURL URLWithString:@"https://www.klarna.com/second"]]);
    [cookies stopMocking];
}

- (void)test_load_withSharedCookies_isCancelledByStopLoading {
    // GIVEN
    id webView = [self attachedWebView];
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    wrapper.sharedCookiesEnabled = YES;
    id cookies = OCMClassMock([KlarnaStandaloneWebViewCookies class]);
    __block void (^copied)(void) = nil;
    OCMStub([cookies setCookies:[OCMArg any] inStore:[OCMArg any] completion:[OCMArg checkWithBlock:^BOOL(id block) {
        copied = [block copy];
        return YES;
    }]]);
    [wrapper load:@"https://www.klarna.com" optionsJson:nil];
    [wrapper stopLoading];

    // WHEN
    copied();

    // THEN
    OCMVerify(never(), [webView loadURL:OCMOCK_ANY]);
    [cookies stopMocking];
}

#pragma mark - Missing coverage: redirects

- (void)test_crossOriginMainFrameRedirect_isRestartedWithoutTheHeaders {
    // GIVEN
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    wrapper.firstLoadOptions = [KlarnaStandaloneWebViewLoadOptions optionsWithJsonString:@"{\"headers\":{\"X-Store\":\"42\"}}"];
    wrapper.firstLoadURL = [NSURL URLWithString:@"https://www.example.com/checkout"];
    id action = [self mainFrameActionTo:@"https://pay.other.com/checkout"];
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
    id action = [self mainFrameActionTo:@"https://www.example.com/checkout/step-2"];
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

#pragma mark - Missing coverage: events

- (void)test_didCommit_sendsLoadStartWithThePageState {
    // GIVEN
    __block NSDictionary *payload = nil;
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    wrapper.onLoadStart = ^(NSDictionary *body) { payload = body[@"navigationEvent"]; };

    // WHEN
    [wrapper klarnaStandaloneWebView:[self webViewWithPage] didCommit:OCMClassMock([WKNavigation class])];

    // THEN
    [self assertPageStatePayload:payload loading:YES];
}

- (void)test_didFinish_sendsLoadEndWithThePageState {
    // GIVEN
    __block NSDictionary *payload = nil;
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    wrapper.onLoadEnd = ^(NSDictionary *body) { payload = body[@"navigationEvent"]; };

    // WHEN
    // The web view still reports isLoading, as WebKit can when the page starts another load.
    [wrapper klarnaStandaloneWebView:[self webViewWithPage] didFinish:OCMClassMock([WKNavigation class])];

    // THEN
    [self assertPageStatePayload:payload loading:NO];
}

- (void)test_progressChange_isSentAsPercentage {
    // GIVEN
    id webView = [self webViewWithPage];
    OCMStub([self.wrapper klarnaStandaloneWebView]).andReturn(webView);
    NSMutableArray<NSDictionary *> *payloads = [NSMutableArray array];
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    wrapper.onLoadProgress = ^(NSDictionary *body) { [payloads addObject:body[@"progressEvent"]]; };

    // WHEN
    [wrapper observeValueForKeyPath:@"estimatedProgress" ofObject:webView change:@{NSKeyValueChangeNewKey: @0.0} context:nil];
    [wrapper observeValueForKeyPath:@"estimatedProgress" ofObject:webView change:@{NSKeyValueChangeNewKey: @0.42} context:nil];
    [wrapper observeValueForKeyPath:@"estimatedProgress" ofObject:webView change:@{NSKeyValueChangeNewKey: @1.0} context:nil];

    // THEN
    XCTAssertEqualObjects([payloads valueForKey:@"progress"], (@[@0, @42, @100]));
    [self assertPageStatePayload:payloads.lastObject loading:YES];
}

- (void)test_dispatchedEvent_sendsKlarnaMessageWithItsParams {
    // GIVEN
    __block NSDictionary *payload = nil;
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    wrapper.onKlarnaMessage = ^(NSDictionary *body) { payload = body[@"klarnaMessageEvent"]; };
    id event = OCMClassMock([KlarnaProductEvent class]);
    OCMStub([event action]).andReturn(@"complete");
    OCMStub([event getParams]).andReturn(@{@"orderId": @"123"});

    // WHEN
    [wrapper klarnaComponent:OCMProtocolMock(@protocol(KlarnaComponent)) dispatchedEvent:event];

    // THEN
    XCTAssertEqualObjects(payload[@"action"], @"complete");
    NSDictionary *params = [NSJSONSerialization JSONObjectWithData:[payload[@"params"] dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil];
    XCTAssertEqualObjects(params, @{@"orderId": @"123"});
}

- (void)test_webContentProcessDidTerminate_sendsThePageState {
    // GIVEN
    __block NSDictionary *payload = nil;
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    wrapper.onContentProcessDidTerminate = ^(NSDictionary *body) { payload = body[@"contentProcessDidTerminateEvent"]; };

    // WHEN
    [wrapper klarnaStandaloneWebViewWebContentProcessDidTerminate:[self webViewWithPage]];

    // THEN
    [self assertPageStatePayload:payload loading:YES];
}

- (void)test_webContentProcessDidTerminateWithoutCallback_logsTheMissingCallback {
    // GIVEN
    NSMutableArray<NSString *> *logs = [NSMutableArray array];
    RCTLogFunction previousLogFunction = RCTGetLogFunction();
    RCTLogLevel previousLogThreshold = RCTGetLogThreshold();
    RCTSetLogThreshold(RCTLogLevelInfo);
    RCTSetLogFunction(^(RCTLogLevel level, RCTLogSource source, NSString *fileName, NSNumber *lineNumber, NSString *message) {
        [logs addObject:message];
    });
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;

    // WHEN
    XCTAssertNoThrow([wrapper klarnaStandaloneWebViewWebContentProcessDidTerminate:[self webViewWithPage]]);

    // THEN
    RCTSetLogFunction(previousLogFunction);
    RCTSetLogThreshold(previousLogThreshold);
    XCTAssertTrue([logs containsObject:@"Missing 'onContentProcessDidTerminate' callback prop."]);
}

- (void)test_serializeDictionaryToJsonString_returnsEmptyObjectForNil {
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    XCTAssertEqualObjects([wrapper serializeDictionaryToJsonString:nil], @"{}");
}

- (void)test_setCookies_sendsTheResultWhenTheCookiesAreStored {
    // GIVEN
    __block NSDictionary *payload = nil;
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    wrapper.onSetCookiesResult = ^(NSDictionary *body) { payload = body[@"setCookiesResult"]; };
    id cookies = OCMClassMock([KlarnaStandaloneWebViewCookies class]);
    __block void (^stored)(void) = nil;
    OCMStub([cookies setCookies:[OCMArg any] replacing:[OCMArg any] inStore:[OCMArg any] completion:[OCMArg checkWithBlock:^BOOL(id block) {
        stored = [block copy];
        return YES;
    }]]);
    [wrapper setCookies:7 cookiesJson:@"[{\"name\":\"session\",\"value\":\"abc\",\"domain\":\"www.example.com\",\"path\":\"/\",\"secure\":true}]"];
    XCTAssertNil(payload);
    XCTAssertEqual(wrapper.storedCookies.count, 1u);

    // WHEN
    stored();

    // THEN
    XCTAssertEqualObjects(payload[@"requestId"], @7);
    XCTAssertEqualObjects(payload[@"error"], @"");
    [cookies stopMocking];
}

- (void)test_setCookies_withInvalidJson_reportsTheError {
    // GIVEN
    __block NSDictionary *payload = nil;
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    wrapper.onSetCookiesResult = ^(NSDictionary *body) { payload = body[@"setCookiesResult"]; };

    // WHEN
    [wrapper setCookies:3 cookiesJson:@"{not json"];

    // THEN
    XCTAssertEqualObjects(payload[@"requestId"], @3);
    XCTAssertTrue([payload[@"error"] length] > 0);
    XCTAssertNil(wrapper.storedCookies);
}

- (void)test_eventsWithoutCallbacks_doNotThrow {
    // An integrator doesn't have to pass every callback.
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    id webView = [self webViewWithoutPage];
    id event = OCMClassMock([KlarnaProductEvent class]);
    OCMStub([event action]).andReturn(@"complete");

    XCTAssertNoThrow([wrapper klarnaStandaloneWebView:webView didStartProvisionalNavigation:OCMClassMock([WKNavigation class])]);
    XCTAssertNoThrow([wrapper klarnaStandaloneWebView:webView didCommit:OCMClassMock([WKNavigation class])]);
    XCTAssertNoThrow([wrapper klarnaStandaloneWebView:webView didFinish:OCMClassMock([WKNavigation class])]);
    XCTAssertNoThrow([wrapper klarnaStandaloneWebView:webView didFailProvisionalNavigation:OCMClassMock([WKNavigation class]) withError:[self cannotFindHostError]]);
    XCTAssertNoThrow([wrapper klarnaStandaloneWebView:webView didFail:OCMClassMock([WKNavigation class]) withError:[self cannotFindHostError]]);
    XCTAssertNoThrow([wrapper observeValueForKeyPath:@"estimatedProgress" ofObject:webView change:@{NSKeyValueChangeNewKey: @0.5} context:nil]);
    XCTAssertNoThrow([wrapper klarnaComponent:OCMProtocolMock(@protocol(KlarnaComponent)) dispatchedEvent:event]);
    XCTAssertNoThrow([wrapper setCookies:1 cookiesJson:@"{not json"]);
}

#pragma mark - Helpers

- (id)attachedWebView {
    // Stubs the getter instead of storing the mock; see wrapperCreatingWebView.
    id webView = OCMClassMock([KlarnaStandaloneWebView class]);
    OCMStub([self.wrapper klarnaStandaloneWebView]).andReturn(webView);
    return webView;
}

- (id)webViewWithPage {
    id webView = OCMClassMock([KlarnaStandaloneWebView class]);
    OCMStub([webView url]).andReturn([NSURL URLWithString:@"https://www.klarna.com/"]);
    OCMStub([webView title]).andReturn(@"Klarna");
    OCMStub([webView isLoading]).andReturn(YES);
    OCMStub([webView canGoBack]).andReturn(YES);
    OCMStub([webView canGoForward]).andReturn(NO);
    return webView;
}

- (void)assertPageStatePayload:(NSDictionary *)payload loading:(BOOL)loading {
    XCTAssertEqualObjects(payload[@"url"], @"https://www.klarna.com/");
    XCTAssertEqualObjects(payload[@"title"], @"Klarna");
    XCTAssertEqualObjects(payload[@"loading"], @(loading));
    XCTAssertEqualObjects(payload[@"canGoBack"], @YES);
    XCTAssertEqualObjects(payload[@"canGoForward"], @NO);
}

- (id)mainFrameActionTo:(NSString *)url {
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:url]];
    [request setValue:@"42" forHTTPHeaderField:@"X-Store"];
    id frame = OCMClassMock([WKFrameInfo class]);
    OCMStub([frame isMainFrame]).andReturn(YES);
    id action = OCMClassMock([WKNavigationAction class]);
    OCMStub([action request]).andReturn(request);
    OCMStub([action targetFrame]).andReturn(frame);
    return action;
}

- (KlarnaStandaloneWebViewWrapper *)wrapperRecordingEvents:(NSMutableArray<NSString *> *)events loadStart:(NSDictionary * __strong *)loadStart {
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    wrapper.onLoadStart = ^(NSDictionary *body) {
        [events addObject:@"onLoadStart"];
        *loadStart = body[@"navigationEvent"];
    };
    wrapper.onError = ^(NSDictionary *body) { [events addObject:@"onError"]; };
    wrapper.onLoadEnd = ^(NSDictionary *body) { [events addObject:@"onLoadEnd"]; };
    return wrapper;
}

- (NSError *)cannotFindHostError {
    return [NSError errorWithDomain:NSURLErrorDomain
                               code:NSURLErrorCannotFindHost
                           userInfo:@{
        NSURLErrorFailingURLErrorKey: [NSURL URLWithString:@"https://nonexistent.invalid/"],
        NSLocalizedDescriptionKey: @"A server with the specified hostname could not be found.",
    }];
}

- (id)webViewWithoutPage {
    // A web view whose first load failed has no URL and no title.
    id webView = OCMClassMock([KlarnaStandaloneWebView class]);
    OCMStub([webView url]).andReturn(nil);
    OCMStub([webView title]).andReturn(nil);
    return webView;
}

- (KlarnaStandaloneWebView *)attachMockWebView {
    // Stubbing the getter rather than assigning the property: storing a mock in the
    // partial mock's property over-releases it when the test's invocations are freed.
    KlarnaStandaloneWebView *webView = OCMClassMock([KlarnaStandaloneWebView class]);
    OCMStub([self.wrapper klarnaStandaloneWebView]).andReturn(webView);
    return webView;
}

- (id)wrapperCreatingWebViewWithSubview:(UIView *)subview {
    id webView = OCMClassMock([KlarnaStandaloneWebView class]);
    OCMStub([webView subviews]).andReturn(@[subview]);
    return [self wrapperCreatingWebView:webView];
}

- (id)wrapperCreatingWebView:(KlarnaStandaloneWebView *)webView {
    // Runs the real initializer and stubs only what it can't do in tests: creating the SDK
    // view, storing the mock in the property (see attachMockWebView) and adding the mock
    // to the view hierarchy. The getter returns nil until the view is created.
    KlarnaStandaloneWebViewWrapper *wrapper = [KlarnaStandaloneWebViewWrapper alloc];
    id partialMock = OCMPartialMock(wrapper);
    __block KlarnaStandaloneWebView *createdWebView = nil;
    OCMStub([partialMock createKlarnaStandaloneWebView]).andDo(^(NSInvocation *invocation) {
        createdWebView = webView;
        [invocation setReturnValue:&createdWebView];
    });
    OCMStub([partialMock klarnaStandaloneWebView]).andDo(^(NSInvocation *invocation) {
        [invocation setReturnValue:&createdWebView];
    });
    OCMStub([partialMock setKlarnaStandaloneWebView:OCMOCK_ANY]);
    OCMStub([partialMock addSubview:OCMOCK_ANY]);
    [wrapper init];
    return partialMock;
}

- (NSDictionary *)onErrorPayloadForFailure:(void (^)(KlarnaStandaloneWebViewWrapper *wrapper, id webView, NSError *error))failure {
    id webView = [self webViewWithoutPage];
    NSError *error = [self cannotFindHostError];

    __block NSDictionary *payload = nil;
    KlarnaStandaloneWebViewWrapper *wrapper = self.wrapper;
    wrapper.onError = ^(NSDictionary *body) { payload = body[@"error"]; };

    failure(wrapper, webView, error);
    return payload;
}

- (void)assertErrorPayload:(NSDictionary *)payload {
    XCTAssertTrue([payload isKindOfClass:[NSDictionary class]]);
    XCTAssertEqualObjects(payload[@"url"], @"https://nonexistent.invalid/");
    XCTAssertEqualObjects(payload[@"title"], @"");
    XCTAssertEqualObjects(payload[@"code"], @(NSURLErrorCannotFindHost));
    XCTAssertEqualObjects(payload[@"description"], @"A server with the specified hostname could not be found.");
}

@end
#endif // !RCT_NEW_ARCH_ENABLED
