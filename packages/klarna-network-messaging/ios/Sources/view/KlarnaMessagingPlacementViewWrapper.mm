#import <react/renderer/components/KlarnaNetworkMessagingSpec/ComponentDescriptors.h>
#import <react/renderer/components/KlarnaNetworkMessagingSpec/EventEmitters.h>
#import <react/renderer/components/KlarnaNetworkMessagingSpec/Props.h>
#import <react/renderer/components/KlarnaNetworkMessagingSpec/RCTComponentViewHelpers.h>
#import "KlarnaMessagingPlacementViewWrapper.h"
#import "RCTFabricComponentsPlugins.h"
#import <React/RCTConversions.h>
#import <React/RCTFont.h>

// Framework form resolves under use_frameworks!; quoted form is the headermap fallback for static builds.
#if __has_include(<react_native_klarna_network_messaging/react_native_klarna_network_messaging-Swift.h>)
#import <react_native_klarna_network_messaging/react_native_klarna_network_messaging-Swift.h>
#else
#import "react_native_klarna_network_messaging-Swift.h"
#endif

using namespace facebook::react;

@interface KlarnaMessagingPlacementViewWrapper () <RCTRNKlarnaMessagingPlacementViewViewProtocol, KlarnaMessagingHeightDelegate>

@property (nonatomic, strong) UIView* placementView;
@property (nonatomic, strong) KlarnaMessagingHeightObserver* heightObserver;
@property (nonatomic, strong) id contentSizeObserver;
@property (nonatomic, assign) BOOL usesScaledFont;

@end

@implementation KlarnaMessagingPlacementViewWrapper

#pragma mark - Initialization

- (instancetype)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.clipsToBounds = NO;
        self.heightObserver = [[KlarnaMessagingHeightObserver alloc] initWithDelayIntervals:@[@0.5, @1.5, @3.0]];
        self.heightObserver.delegate = self;
        static const auto defaultProps = std::make_shared<const RNKlarnaMessagingPlacementViewProps>();
        _props = defaultProps;
        // The SDK doesn't re-scale a font scaled with UIFontMetrics when the system text size
        // changes, so the placement is rebuilt with a newly scaled font.
        __weak __typeof(self) weakSelf = self;
        self.contentSizeObserver = [[NSNotificationCenter defaultCenter]
            addObserverForName:UIContentSizeCategoryDidChangeNotification
                        object:nil
                         queue:[NSOperationQueue mainQueue]
                    usingBlock:^(NSNotification *notification) {
            if (weakSelf.usesScaledFont) {
                [weakSelf recreatePlacementView];
            }
        }];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self.contentSizeObserver];
    [self.heightObserver stopObserving];
}

+ (ComponentDescriptorProvider)componentDescriptorProvider
{
    return concreteComponentDescriptorProvider<RNKlarnaMessagingPlacementViewComponentDescriptor>();
}

Class<RCTComponentViewProtocol> RNKlarnaMessagingPlacementViewCls(void)
{
    return KlarnaMessagingPlacementViewWrapper.class;
}

#pragma mark - Props Update

/// Diffs all placement-related props against their previous values and triggers
/// a full view recreation when any of them change. Props are compared before
/// `[super updateProps:…]` stores the new snapshot.
- (void)updateProps:(const facebook::react::Props::Shared &)props oldProps:(const facebook::react::Props::Shared &)oldProps {
    const auto &oldViewProps = *std::static_pointer_cast<RNKlarnaMessagingPlacementViewProps const>(_props);
    const auto &newViewProps = *std::static_pointer_cast<RNKlarnaMessagingPlacementViewProps const>(props);

    BOOL needsRecreate = oldViewProps.instanceId != newViewProps.instanceId
        || oldViewProps.placementType != newViewProps.placementType
        || oldViewProps.theme != newViewProps.theme
        || oldViewProps.amount != newViewProps.amount
        || oldViewProps.currency != newViewProps.currency
        || oldViewProps.textAlignment != newViewProps.textAlignment
        || oldViewProps.badgeAlignment != newViewProps.badgeAlignment
        || oldViewProps.fontFamily != newViewProps.fontFamily
        || oldViewProps.fontSize != newViewProps.fontSize
        || oldViewProps.textColor != newViewProps.textColor;

    [super updateProps:props oldProps:oldProps];

    if (needsRecreate) {
        [self recreatePlacementView];
    }
}

#pragma mark - Placement View Management

/// Tears down any existing SDK placement view and builds a fresh one from the
/// current props. Validates required fields (instanceId, currency, amount), resolves
/// the Klarna instance from the core module, then creates and attaches the new
/// view with an active height observer.
- (void)recreatePlacementView {
    const auto &viewProps = *std::static_pointer_cast<RNKlarnaMessagingPlacementViewProps const>(_props);
    NSString *instanceId = [[NSString alloc] initWithUTF8String:viewProps.instanceId.c_str()];
    NSString *placementType = [[NSString alloc] initWithUTF8String:viewProps.placementType.c_str()];
    NSString *theme = [[NSString alloc] initWithUTF8String:viewProps.theme.c_str()];
    NSString *amount = [[NSString alloc] initWithUTF8String:viewProps.amount.c_str()];
    NSString *currency = [[NSString alloc] initWithUTF8String:viewProps.currency.c_str()];
    NSString *textAlignment = [[NSString alloc] initWithUTF8String:viewProps.textAlignment.c_str()];
    NSString *badgeAlignment = [[NSString alloc] initWithUTF8String:viewProps.badgeAlignment.c_str()];
    NSString *fontFamily = [[NSString alloc] initWithUTF8String:viewProps.fontFamily.c_str()];
    CGFloat fontSize = viewProps.fontSize;
    UIColor *textColor = RCTUIColorFromSharedColor(viewProps.textColor);

    self.usesScaledFont = [KlarnaMessagingPlacementViewFactory usesScaledFontWithFontFamily:fontFamily
                                                                                   fontSize:fontSize];

    if (!instanceId || instanceId.length == 0) {
        return;
    }
    if (!currency || currency.length == 0) {
        return;
    }

    NSNumber *parsedAmountNumber = [KlarnaMessagingPlacementViewHelper parseAmount:amount];
    if (!parsedAmountNumber) {
        return;
    }

    [self.heightObserver stopObserving];
    [self.placementView removeFromSuperview];
    self.placementView = nil;

    id klarnaInstance = [KlarnaMessagingPlacementViewFactory resolveKlarnaWithInstanceId:instanceId];
    if (!klarnaInstance) {
        [self emitErrorWithName:@"NotInitialized"
                        message:@"No Klarna instance found for instanceId. Call Klarna.initialize() first."];
        return;
    }

    long long parsedAmount = parsedAmountNumber.longLongValue;
    UIView *view = [KlarnaMessagingPlacementViewFactory
                    createPlacementViewWithKlarna:klarnaInstance
                    placementType:placementType ?: KlarnaMessagingPlacementViewFactory.defaultPlacementType
                    theme:theme ?: @""
                    amount:parsedAmount
                    currency:currency
                    textAlignment:textAlignment
                    badgeAlignment:badgeAlignment
                    fontFamily:fontFamily
                    fontSize:fontSize
                    textColor:textColor
                    loadFont:^UIFont *(NSString *family, CGFloat size) {
                        // React Native's own lookup, so the name matches the one used in a <Text>
                        // style. It takes a family or a PostScript name and gives the system font
                        // for an unknown name.
                        return [RCTFont updateFont:nil
                                        withFamily:family
                                              size:@(size)
                                            weight:nil
                                             style:nil
                                           variant:nil
                                   scaleMultiplier:1.0];
                    }];

    if (!view) {
        [self emitErrorWithName:@"CreateFailed"
                        message:@"Failed to create KlarnaMessagingPlacementView."];
        return;
    }

    self.placementView = view;
    [KlarnaMessagingPlacementViewHelper addPlacementSubview:view to:self pinWidth:NO];
    [self.heightObserver observe:view];
}

#pragma mark - Event Emission

/// Emits an `onError` Fabric event carrying a `{name, message}` error payload.
- (void)emitErrorWithName:(NSString *)name message:(NSString *)message {
    if (_eventEmitter) {
        auto emitter = std::dynamic_pointer_cast<const RNKlarnaMessagingPlacementViewEventEmitter>(_eventEmitter);
        if (emitter) {
            emitter->onError(RNKlarnaMessagingPlacementViewEventEmitter::OnError{
                .error = {
                    .name = std::string([name UTF8String]),
                    .message = std::string([message UTF8String]),
                }
            });
        }
    }
}

#pragma mark - KlarnaMessagingHeightDelegate

/// Called by `KlarnaMessagingHeightObserver` when the placement content height
/// changes. Emits an `onResized` Fabric event so the JS side can adjust layout.
- (void)placementViewDidUpdateHeight:(CGFloat)height {
    if (_eventEmitter) {
        auto emitter = std::dynamic_pointer_cast<const RNKlarnaMessagingPlacementViewEventEmitter>(_eventEmitter);
        if (emitter) {
            emitter->onResized(RNKlarnaMessagingPlacementViewEventEmitter::OnResized{
                .height = std::string([[[NSNumber numberWithFloat:height] stringValue] UTF8String]),
            });
        }
    }
}

#pragma mark - Recycling

/// Fabric reuses this view for a new React component instance and keeps both the stored
/// props and the SDK placement view from the previous one. With unchanged props
/// `updateProps:` would not recreate the placement view, and the height observer would
/// dedupe against the previous mount's height, so JS (reset to its minimum-height
/// fallback) would never receive `onResized` and a placement taller than the fallback
/// would stay clipped. Tear everything down so the next mount starts from scratch.
- (void)prepareForRecycle {
    [super prepareForRecycle];
    [self.heightObserver stopObserving];
    [self.placementView removeFromSuperview];
    self.placementView = nil;
    self.usesScaledFont = NO;
    static const auto defaultProps = std::make_shared<const RNKlarnaMessagingPlacementViewProps>();
    _props = defaultProps;
}

#pragma mark - Layout

- (void)layoutSubviews {
    [super layoutSubviews];
    [self.heightObserver checkAndReportHeight];
}

@end
