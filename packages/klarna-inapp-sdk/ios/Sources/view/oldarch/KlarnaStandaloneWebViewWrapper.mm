#if !RCT_NEW_ARCH_ENABLED

#import "../KlarnaStandaloneWebViewWrapper.h"
#import "../KlarnaStandaloneWebViewLoadOptions.h"
#import "../KlarnaStandaloneWebViewCookies.h"
#import "../../common/RNMobileSDKUtils.h"

#import <KlarnaMobileSDK/KlarnaMobileSDK.h>
#import <KlarnaMobileSDK/KlarnaMobileSDK-Swift.h>
#import <React/RCTLog.h>

@interface KlarnaStandaloneWebViewWrapper () <KlarnaStandaloneWebViewDelegate, KlarnaEventHandler>

typedef void (^WebViewOperation)(WKWebView *);

@property (nonatomic, strong) KlarnaStandaloneWebView* klarnaStandaloneWebView;
@property (nonatomic, strong, nullable) KlarnaStandaloneWebViewLoadOptions *firstLoadOptions;
@property (nonatomic, strong, nullable) NSURL *firstLoadURL;
@property (nonatomic, assign) BOOL isRestartingWithoutHeaders;
// Whether onLoadStart was sent for the current navigation: at commit, or just before the error when the load fails first.
@property (nonatomic, assign) BOOL hasSentLoadStart;
// Set while a load waits on shared cookies; any later load, stop, or history command clears or replaces it.
@property (nonatomic, strong, nullable) NSObject *pendingLoad;
// Cookies stored through setCookies since the last load; that load's shared cookie copy must not overwrite them.
@property (nonatomic, strong) NSArray<NSHTTPCookie *> *storedCookies;
// The stored cookies that replace same-name cookies; the shared cookie copy must not bring those back.
@property (nonatomic, strong) NSArray<NSHTTPCookie *> *replacingCookies;

@end

@implementation KlarnaStandaloneWebViewWrapper

// The property name in KlarnaStandaloneWebView that we want to observe for changes
NSString * const PROPERTY_NAME_ESTIMATED_PROGRESS = @"estimatedProgress";

- (id)init {
    self = [super init];
    if (self) {
        _bounces = YES;
    }
    return self;
}

-(void)dealloc {
    @try {
        [self.klarnaStandaloneWebView removeObserver:self forKeyPath:PROPERTY_NAME_ESTIMATED_PROGRESS context:nil];
    } @catch(NSException *exception) {
        RCTLog(@"Could not remove the progress observer: %@", exception);
    }
}

- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    if ([keyPath isEqualToString:PROPERTY_NAME_ESTIMATED_PROGRESS]) {
        // newProgress is a value in range [0..1].
        NSNumber * newProgress = [change objectForKey:NSKeyValueChangeNewKey];
        // We need to convert it to an int value in range [0..100]
        int progress = (int) (newProgress.doubleValue * 100);
        [self sendLoadProgressEvent:self.klarnaStandaloneWebView progress:progress];
    } else {
        [super observeValueForKeyPath:keyPath ofObject:object change:change context:context];
    }
}

- (void)sendLoadProgressEvent:(KlarnaStandaloneWebView * _Nonnull)webView progress:(int)progress {
    if (!self.onLoadProgress) {
        RCTLog(@"Missing 'onProgressChange' callback prop.");
        return;
    }
    NSMutableDictionary<NSString *, id> *event = [self webViewDict:webView];
    [event addEntriesFromDictionary:@{
          @"progress": [NSNumber numberWithDouble: progress] // could use self.klarnaStandaloneWebView.estimatedProgress
        }];

    self.onLoadProgress(@{@"progressEvent": event});

}

#pragma mark - React Native Overrides

- (void)setReturnUrl:(NSString *)returnUrl {
    _returnUrl = returnUrl;
    if (returnUrl.length > 0) {
        if (self.klarnaStandaloneWebView == nil) {
            [self initializeKlarnaStandaloneWebView];
        } else {
            self.klarnaStandaloneWebView.returnURL = [NSURL URLWithString:self.returnUrl];
        }
    }
}

- (void)setTheme:(NSString *)theme {
    _theme = theme;
    [self applyTheme];
}

// Stored, because React Native can set bounces before returnUrl, while there is no web view to apply it to.
- (void)setBounces:(BOOL)bounces {
    _bounces = bounces;
    [self applyBounces];
}

- (void)applyBounces {
    BOOL bounces = self.bounces;
    WebViewOperation setBounces = ^(WKWebView *webView) {
        webView.scrollView.bounces = bounces;
    };
    [self applyOperationToWebViews:setBounces];
}

- (KlarnaStandaloneWebView *)createKlarnaStandaloneWebView {
    return [[KlarnaStandaloneWebView alloc] initWithReturnURL:[NSURL URLWithString:self.returnUrl]];
}

- (void)initializeKlarnaStandaloneWebView {
    self.klarnaStandaloneWebView = [self createKlarnaStandaloneWebView];
    self.klarnaStandaloneWebView.delegate = self;
    self.klarnaStandaloneWebView.eventHandler = self;
    [self.klarnaStandaloneWebView addObserver:self forKeyPath:PROPERTY_NAME_ESTIMATED_PROGRESS options:NSKeyValueObservingOptionNew context:nil];
    [self applyTheme];

    self.klarnaStandaloneWebView.translatesAutoresizingMaskIntoConstraints = NO;

    [self addSubview:self.klarnaStandaloneWebView];
    [self setWebViewBackgroundToTransparent];
    [self applyBounces];

    [NSLayoutConstraint activateConstraints:[[NSArray alloc] initWithObjects:
                                             [self.klarnaStandaloneWebView.topAnchor constraintEqualToAnchor:self.topAnchor],
                                             [self.klarnaStandaloneWebView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
                                             [self.klarnaStandaloneWebView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
                                             [self.klarnaStandaloneWebView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor], nil
                                            ]];
}

- (void)applyTheme {
    if ([self.theme isEqualToString:@"light"]) {
        self.klarnaStandaloneWebView.theme = KlarnaThemeLight;
    } else if ([self.theme isEqualToString:@"dark"]) {
        self.klarnaStandaloneWebView.theme = KlarnaThemeDark;
    } else if ([self.theme isEqualToString:@"automatic"]) {
        self.klarnaStandaloneWebView.theme = KlarnaThemeAutomatic;
    }
}

- (void)setWebViewBackgroundToTransparent {
    for (UIView *subview in self.klarnaStandaloneWebView.subviews) {
        if ([subview isKindOfClass:[WKWebView class]]) {
            WKWebView *webView = (WKWebView *) subview;
            webView.backgroundColor = [UIColor clearColor];
            webView.opaque = NO;
            webView.scrollView.backgroundColor = [UIColor clearColor];
        }
    }
}

- (void)layoutSubviews {
    [super layoutSubviews];
    self.klarnaStandaloneWebView.frame = self.bounds;
    [self.klarnaStandaloneWebView layoutSubviews];
}

#pragma mark - Klarna Standalone Web View Methods

- (void)load:(nonnull NSString *)url optionsJson:(nullable NSString *)optionsJson {
    NSURL *urlToLoad = [NSURL URLWithString:url];
    if (!([urlToLoad scheme] && [urlToLoad host] && urlToLoad)) {
        [self sendLoadError:url description:[NSString stringWithFormat:@"KlarnaStandaloneWebView: load() needs a URL with a scheme and a host (%@).", url]];
        return;
    }
    // The web view is only created once returnUrl is set, so there is nothing to load the URL in yet.
    if (self.klarnaStandaloneWebView == nil) {
        [self sendLoadError:url description:@"KlarnaStandaloneWebView: load() was called before returnUrl was set."];
        return;
    }
    KlarnaStandaloneWebViewLoadOptions *options = [KlarnaStandaloneWebViewLoadOptions optionsWithJsonString:optionsJson];
    NSObject *pendingLoad = [NSObject new];
    self.pendingLoad = pendingLoad;
    // Only the cookies supplied for this load are protected, so later loads pick up newer shared cookies.
    NSArray<NSHTTPCookie *> *cookiesForThisLoad = self.storedCookies ?: @[];
    NSArray<NSHTTPCookie *> *replacingForThisLoad = self.replacingCookies ?: @[];
    self.storedCookies = nil;
    self.replacingCookies = nil;
    if (self.sharedCookiesEnabled) {
        if (@available(iOS 11.0, *)) {
            NSArray<NSHTTPCookie *> *sharedCookies = [KlarnaStandaloneWebViewCookies
                cookies:[KlarnaStandaloneWebViewCookies
                    cookies:NSHTTPCookieStorage.sharedHTTPCookieStorage.cookies ?: @[]
                    notReplacedBy:cookiesForThisLoad]
                notConflictingWith:replacingForThisLoad];
            [KlarnaStandaloneWebViewCookies setCookies:sharedCookies inStore:WKWebsiteDataStore.defaultDataStore.httpCookieStore completion:^{
                if (self.pendingLoad == pendingLoad) {
                    self.pendingLoad = nil;
                    [self startLoadingURL:urlToLoad options:options];
                }
            }];
            return;
        }
    }
    [self startLoadingURL:urlToLoad options:options];
}

// Sent as onError only, since no navigation started, with code -1 as JS uses for an invalid source.
- (void)sendLoadError:(NSString *)url description:(NSString *)description {
    if (!self.onError) {
        RCTLog(@"Missing 'onError' callback prop.");
        return;
    }
    NSMutableDictionary<NSString *, id> *event = [self webViewDict:self.klarnaStandaloneWebView];
    [event addEntriesFromDictionary:@{
        @"url": url ?: @"",
        @"loading": @NO,
        @"code": @(-1),
        @"description": description,
    }];
    self.onError(@{@"error": event});
}

// Installs the redirect protection for this load only when it actually starts.
- (void)startLoadingURL:(NSURL *)url options:(KlarnaStandaloneWebViewLoadOptions *)options {
    self.firstLoadOptions = options.headers.count > 0 ? options : nil;
    self.firstLoadURL = url;
    if (options.headers.count == 0) {
        [self.klarnaStandaloneWebView loadURL:url];
    } else {
        [self.klarnaStandaloneWebView loadURLRequest:[options requestWithURL:url]];
    }
}

- (void)goForward {
    self.pendingLoad = nil;
    [self.klarnaStandaloneWebView goForward];
}

- (void)goBack {
    self.pendingLoad = nil;
    [self.klarnaStandaloneWebView goBack];
}

- (void)reload {
    self.pendingLoad = nil;
    [self.klarnaStandaloneWebView reload];
}

- (void)stopLoading {
    self.pendingLoad = nil;
    self.firstLoadOptions = nil;
    [self.klarnaStandaloneWebView stopLoading];
}

- (void)setCookies:(NSInteger)requestId cookiesJson:(nonnull NSString *)cookiesJson {
    NSString *error = nil;
    NSArray<NSHTTPCookie *> *replacing = nil;
    NSArray<NSHTTPCookie *> *cookies = [KlarnaStandaloneWebViewCookies cookiesFromJsonString:cookiesJson replacing:&replacing error:&error];
    if (cookies == nil) {
        [self sendSetCookiesResult:requestId error:error];
        return;
    }
    // WKHTTPCookieStore needs iOS 11, so older versions reject the call instead of crashing.
    if (@available(iOS 11.0, *)) {
        // The web view uses the default data store, since this wrapper never turns cachingEnabled off.
        self.storedCookies = [[KlarnaStandaloneWebViewCookies cookies:self.storedCookies ?: @[] notReplacedBy:cookies] arrayByAddingObjectsFromArray:cookies];
        self.replacingCookies = [(self.replacingCookies ?: @[]) arrayByAddingObjectsFromArray:replacing];
        [KlarnaStandaloneWebViewCookies setCookies:cookies replacing:replacing inStore:WKWebsiteDataStore.defaultDataStore.httpCookieStore completion:^{
            [self sendSetCookiesResult:requestId error:nil];
        }];
    } else {
        [self sendSetCookiesResult:requestId error:@"setCookies requires iOS 11 or later."];
    }
}

- (void)sendSetCookiesResult:(NSInteger)requestId error:(nullable NSString *)error {
    if (!self.onSetCookiesResult) {
        RCTLog(@"Missing 'onSetCookiesResult' callback prop.");
        return;
    }
    self.onSetCookiesResult(@{
        @"setCookiesResult": @{
            @"requestId": @(requestId),
            @"error": error ?: @""
        }
    });
}

#pragma mark - KlarnaStandaloneWebViewDelegate methods

- (void)klarnaStandaloneWebView:(KlarnaStandaloneWebView * _Nonnull)webView didStartProvisionalNavigation:(WKNavigation * _Nonnull)navigation {
    self.hasSentLoadStart = NO;
}

- (void)klarnaStandaloneWebView:(KlarnaStandaloneWebView * _Nonnull)webView didCommit:(WKNavigation * _Nonnull)navigation {
    [self sendLoadStartEvent:[self webViewDict:webView]];
}

// A load that fails before it commits never sent onLoadStart.
- (void)sendLoadStartForFailedLoad:(KlarnaStandaloneWebView * _Nonnull)webView error:(NSError * _Nonnull)error {
    if (self.hasSentLoadStart) {
        return;
    }
    NSMutableDictionary<NSString *, id> *event = [self webViewDict:webView];
    event[@"url"] = [RNMSDKNavigationErrorUtil urlStringForWebViewURL:webView.url error:error];
    event[@"loading"] = @YES;
    [self sendLoadStartEvent:event];
}

- (void)sendLoadStartEvent:(NSDictionary<NSString *, id> *)event {
    self.hasSentLoadStart = YES;
    if (!self.onLoadStart) {
        RCTLog(@"Missing 'onLoadStart' callback prop.");
        return;
    }
    self.onLoadStart(@{@"navigationEvent": event});
}

- (void)klarnaStandaloneWebView:(KlarnaStandaloneWebView * _Nonnull)webView didFinish:(WKNavigation * _Nonnull)navigation {
    // The load headers only apply to the initial navigation, so later navigations are left alone.
    self.firstLoadOptions = nil;
    NSMutableDictionary<NSString *, id> *event = [self webViewDict:webView];
    event[@"loading"] = @NO;
    [self sendLoadEndEvent:event];
}

- (void)sendLoadEndEvent:(NSDictionary<NSString *, id> *)event {
    if (!self.onLoadEnd) {
        RCTLog(@"Missing 'onLoadEnd' callback prop.");
        return;
    }
    self.onLoadEnd(@{@"navigationEvent": event});
}

- (void)sendLoadEndForFailedLoad:(KlarnaStandaloneWebView * _Nonnull)webView error:(NSError * _Nonnull)error {
    NSMutableDictionary<NSString *, id> *event = [self webViewDict:webView];
    event[@"url"] = [RNMSDKNavigationErrorUtil urlStringForWebViewURL:webView.url error:error];
    event[@"loading"] = @NO;
    [self sendLoadEndEvent:event];
}

- (void)klarnaStandaloneWebView:(KlarnaStandaloneWebView * _Nonnull)webView decidePolicyFor:(WKNavigationAction * _Nonnull)navigationAction decisionHandler:(void (^ _Nonnull)(WKNavigationActionPolicy))decisionHandler {
    // WebKit forwards load headers to main-frame redirects on other origins, so such a redirect is restarted without them.
    if (navigationAction.targetFrame.isMainFrame && [self.firstLoadOptions isCarriedByRequest:navigationAction.request toAnotherOriginThan:self.firstLoadURL]) {
        decisionHandler(WKNavigationActionPolicyCancel);
        NSURLRequest *request = [self.firstLoadOptions requestByRemovingHeadersFromRequest:navigationAction.request];
        self.firstLoadOptions = nil;
        self.isRestartingWithoutHeaders = YES;
        [webView loadURLRequest:request];
        return;
    }
    decisionHandler(WKNavigationActionPolicyAllow);
}

- (void)klarnaStandaloneWebView:(KlarnaStandaloneWebView * _Nonnull)webView didFailProvisionalNavigation:(WKNavigation * _Nonnull)navigation withError:(NSError * _Nonnull)error {
    // Cancelling a redirect to restart it without the load headers is not a failure either.
    if (self.isRestartingWithoutHeaders && [error.domain isEqualToString:@"WebKitErrorDomain"] && error.code == KlarnaWebKitErrorFrameLoadInterrupted) {
        self.isRestartingWithoutHeaders = NO;
        return;
    }
    // A cancelled navigation is not a failure. WebKit reports NSURLErrorCancelled for a
    // deliberate stopLoading, for redirects, and when a new load starts before the previous
    // one finished, so reporting it as onError would send false errors to integrators.
    if ([error.domain isEqualToString:NSURLErrorDomain] && error.code == NSURLErrorCancelled) {
        return;
    }
    self.firstLoadOptions = nil;
    [self sendLoadStartForFailedLoad:webView error:error];

    if (self.onError) {
        self.onError(@{@"error": [self errorDict:webView error:error]});
    } else {
        RCTLog(@"Missing 'onError' callback prop.");
    }
    [self sendLoadEndForFailedLoad:webView error:error];
}

- (void)klarnaStandaloneWebView:(KlarnaStandaloneWebView * _Nonnull)webView didFail:(WKNavigation * _Nonnull)navigation withError:(NSError * _Nonnull)error {
    // A cancelled navigation is not a failure. WebKit reports NSURLErrorCancelled for a
    // deliberate stopLoading, for redirects, and when a new load starts before the previous
    // one finished, so reporting it as onError would send false errors to integrators.
    if ([error.domain isEqualToString:NSURLErrorDomain] && error.code == NSURLErrorCancelled) {
        return;
    }
    self.firstLoadOptions = nil;
    [self sendLoadStartForFailedLoad:webView error:error];

    if (self.onError) {
        self.onError(@{@"error": [self errorDict:webView error:error]});
    } else {
        RCTLog(@"Missing 'onError' callback prop.");
    }
    [self sendLoadEndForFailedLoad:webView error:error];
}

- (void)klarnaStandaloneWebViewWebContentProcessDidTerminate:(KlarnaStandaloneWebView * _Nonnull)webView {
    if (!self.onContentProcessDidTerminate) {
        RCTLog(@"Missing 'onContentProcessDidTerminate' callback prop.");
        return;
    }
    self.onContentProcessDidTerminate(@{@"contentProcessDidTerminateEvent": [self webViewDict:webView]});
}

#pragma mark - KlarnaEventHandler methods

- (void)klarnaComponent:(id <KlarnaComponent> _Nonnull)klarnaComponent dispatchedEvent:(KlarnaProductEvent * _Nonnull)event {
    if (!self.onKlarnaMessage) {
        RCTLog(@"Missing 'onKlarnaMessage' callback prop.");
        return;
    }

    self.onKlarnaMessage(@{
        @"klarnaMessageEvent": @{
            @"action": event.action,
            @"params": [self serializeDictionaryToJsonString: [event getParams]]
        }
    });
}

- (void)klarnaComponent:(id <KlarnaComponent> _Nonnull)klarnaComponent encounteredError:(KlarnaError * _Nonnull)error {
    // Not used as of now
}

#pragma mark - Events

- (NSString *)serializeDictionaryToJsonString:(NSDictionary<NSString *, id<NSCoding>> *)dictionary {
    if (!dictionary) {
        RCTLog(@"Dictionary is nil");
        return @"{}";
    }

    NSError *error;
    NSData *jsonData = [NSJSONSerialization dataWithJSONObject:dictionary options:NSJSONWritingPrettyPrinted error:&error];

    if (!jsonData) {
        return @"{}";
    } else {
        NSString *jsonString = [[NSString alloc] initWithData:jsonData encoding:NSUTF8StringEncoding];
        return jsonString;
    }
}

- (NSMutableDictionary<NSString *, id> *)webViewDict:(KlarnaStandaloneWebView * _Nullable)webView {
    NSDictionary *event = @{
        @"url": webView.url.absoluteString ?: @"",
        @"title": webView.title ?: @"",
        @"loading" : @(webView.isLoading),
        @"canGoBack": @(webView.canGoBack),
        @"canGoForward" : @(webView.canGoForward)
      };
    return [[NSMutableDictionary alloc] initWithDictionary: event];
}

- (NSMutableDictionary<NSString *, id> *)errorDict:(KlarnaStandaloneWebView * _Nonnull)webView error:(NSError * _Nonnull)error {
    NSMutableDictionary<NSString *, id> *event = [self webViewDict:webView];
    [event addEntriesFromDictionary:@{
            @"url": [RNMSDKNavigationErrorUtil urlStringForWebViewURL:webView.url error:error],
            @"loading": @NO,
            @"code": @(error.code),
            @"description": error.localizedDescription ?: @"",
        }];
    return event;
}

- (void)applyOperationToWebViews:(WebViewOperation)operation {
    for (UIView *subView in self.klarnaStandaloneWebView.subviews) {
        if ([subView isKindOfClass:[WKWebView class]]) {
            WKWebView *webView = (WKWebView *) subView;
            operation(webView);
        }
    }
}

@end

#endif
