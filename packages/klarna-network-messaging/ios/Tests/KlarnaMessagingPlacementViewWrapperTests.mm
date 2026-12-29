#import <XCTest/XCTest.h>

#if RCT_NEW_ARCH_ENABLED
#import <react/renderer/components/KlarnaNetworkMessagingSpec/Props.h>
#import <react/renderer/graphics/Color.h>

#if __has_include(<react_native_klarna_network_messaging/react_native_klarna_network_messaging-Swift.h>)
#import <react_native_klarna_network_messaging/react_native_klarna_network_messaging-Swift.h>
#else
#import "react_native_klarna_network_messaging-Swift.h"
#endif

#import "../Sources/view/KlarnaMessagingPlacementViewWrapper.h"

using namespace facebook::react;

@interface KlarnaMessagingPlacementViewWrapper ()

// Expose private properties for testing
@property (nonatomic, strong, nullable) UIView *placementView;
@property (nonatomic, strong) KlarnaMessagingHeightObserver *heightObserver;

@end

// Records the heights the wrapper's height observer reports.
@interface HeightRecorder : NSObject <KlarnaMessagingHeightDelegate>

@property (nonatomic, strong) NSMutableArray<NSNumber *> *heights;

@end

@implementation HeightRecorder

- (instancetype)init {
    self = [super init];
    if (self) {
        _heights = [NSMutableArray array];
    }
    return self;
}

- (void)placementViewDidUpdateHeight:(CGFloat)height {
    [self.heights addObject:@(height)];
}

@end

@interface KlarnaMessagingPlacementViewWrapperTests : XCTestCase

@property (nonatomic, strong) KlarnaMessagingPlacementViewWrapper *wrapper;
@property (nonatomic, strong) HeightRecorder *recorder;

@end

@implementation KlarnaMessagingPlacementViewWrapperTests

- (void)setUp {
    [super setUp];
    self.wrapper = [[KlarnaMessagingPlacementViewWrapper alloc] initWithFrame:CGRectMake(0, 0, 320, 60)];
    self.recorder = [[HeightRecorder alloc] init];
    self.wrapper.heightObserver.delegate = self.recorder;
}

- (void)tearDown {
    [self.wrapper.heightObserver stopObserving];
    self.wrapper = nil;
    self.recorder = nil;
    [super tearDown];
}

#pragma mark - prepareForRecycle

- (void)test_prepareForRecycle_removesThePlacementView {
    UIView *placementView = [self attachPlacementViewOfHeight:50];

    [self.wrapper prepareForRecycle];

    XCTAssertNil(self.wrapper.placementView);
    XCTAssertNil(placementView.superview);
}

- (void)test_prepareForRecycle_stopsObservingHeight {
    UIView *placementView = [self attachPlacementViewOfHeight:50];
    [self.wrapper.heightObserver observe:placementView];
    [self.wrapper.heightObserver checkAndReportHeight];
    XCTAssertEqual(self.recorder.heights.count, 1u, @"the observer reports while it is observing");

    [self.wrapper prepareForRecycle];
    placementView.frame = CGRectMake(0, 0, 320, 120);
    [self.wrapper.heightObserver checkAndReportHeight];

    XCTAssertEqual(self.recorder.heights.count, 1u, @"a recycled view must not keep reporting");
}

// Fabric reuses the view for a new component instance and keeps its stored props. Without a
// reset the same props would not recreate the placement view, the height observer would dedupe
// against the previous mount and JS would never receive onResized.
- (void)test_afterRecycling_samePropsRecreateThePlacementView {
    auto props = [self validProps];
    [self.wrapper updateProps:props oldProps:self.wrapper.props];

    // A placement view that already exists survives unchanged props.
    UIView *existing = [self attachPlacementViewOfHeight:50];
    [self.wrapper updateProps:props oldProps:self.wrapper.props];
    XCTAssertEqualObjects(self.wrapper.placementView, existing, @"unchanged props must not recreate");

    // Recreating always tears down the current placement view first, whether or not the SDK
    // instance can be resolved, so its removal shows that a recreation ran.
    [self.wrapper prepareForRecycle];
    UIView *afterRecycle = [self attachPlacementViewOfHeight:50];
    [self.wrapper updateProps:props oldProps:self.wrapper.props];

    XCTAssertNil(afterRecycle.superview, @"the same props after recycling must recreate");
    XCTAssertNil(self.wrapper.placementView);
}

#pragma mark - Style props

// Recreating always tears down the current placement view first, whether or not the SDK instance
// can be resolved, so its removal shows that a recreation ran.
- (BOOL)updateRecreatesFrom:(Props::Shared)oldProps to:(Props::Shared)newProps {
    [self.wrapper updateProps:oldProps oldProps:self.wrapper.props];
    UIView *existing = [self attachPlacementViewOfHeight:50];
    [self.wrapper updateProps:newProps oldProps:self.wrapper.props];
    return existing.superview == nil;
}

- (void)test_eachStylePropChange_recreatesThePlacementView {
    auto base = [self validProps];
    NSArray<NSString *> *names = @[@"textAlignment", @"badgeAlignment", @"fontFamily", @"fontSize", @"textColor"];
    for (NSString *name in names) {
        auto changed = std::make_shared<RNKlarnaMessagingPlacementViewProps>(
            *std::static_pointer_cast<const RNKlarnaMessagingPlacementViewProps>(base));
        if ([name isEqualToString:@"textAlignment"]) changed->textAlignment = "center";
        if ([name isEqualToString:@"badgeAlignment"]) changed->badgeAlignment = "end";
        if ([name isEqualToString:@"fontFamily"]) changed->fontFamily = "Courier";
        if ([name isEqualToString:@"fontSize"]) changed->fontSize = 18;
        if ([name isEqualToString:@"textColor"]) changed->textColor = colorFromRGBA(255, 0, 0, 255);

        XCTAssertTrue([self updateRecreatesFrom:base to:changed], @"a %@ change must recreate", name);
    }
}

- (void)test_unchangedStyleProps_doNotRecreate {
    auto styled = [self styledProps];
    XCTAssertFalse([self updateRecreatesFrom:styled to:[self styledProps]]);
}

- (void)test_textSizeChange_recreatesWhenAFontIsSet {
    [self.wrapper updateProps:[self styledProps] oldProps:self.wrapper.props];
    UIView *existing = [self attachPlacementViewOfHeight:50];

    [self postTextSizeChange];

    XCTAssertNil(existing.superview);
}

- (void)test_textSizeChange_recreatesWhenOnlyAFontSizeIsSet {
    auto props = std::make_shared<RNKlarnaMessagingPlacementViewProps>(
        *std::static_pointer_cast<const RNKlarnaMessagingPlacementViewProps>([self validProps]));
    props->fontSize = 16;
    [self.wrapper updateProps:props oldProps:self.wrapper.props];
    UIView *existing = [self attachPlacementViewOfHeight:50];

    [self postTextSizeChange];

    XCTAssertNil(existing.superview);
}

- (void)test_textSizeChange_doesNotRecreateWithoutAFont {
    auto props = std::make_shared<RNKlarnaMessagingPlacementViewProps>(
        *std::static_pointer_cast<const RNKlarnaMessagingPlacementViewProps>([self validProps]));
    props->textAlignment = "center";
    props->textColor = colorFromRGBA(0, 0, 255, 255);
    [self.wrapper updateProps:props oldProps:self.wrapper.props];
    UIView *existing = [self attachPlacementViewOfHeight:50];

    [self postTextSizeChange];

    XCTAssertNotNil(existing.superview);
}

- (void)test_textSizeChange_afterRecyclingDoesNotRecreate {
    [self.wrapper updateProps:[self styledProps] oldProps:self.wrapper.props];
    [self.wrapper prepareForRecycle];
    UIView *existing = [self attachPlacementViewOfHeight:50];

    [self postTextSizeChange];

    XCTAssertNotNil(existing.superview);
}

- (void)test_prepareForRecycle_resetsTheScaledFontFlag {
    [self.wrapper updateProps:[self styledProps] oldProps:self.wrapper.props];
    XCTAssertTrue([[self.wrapper valueForKey:@"usesScaledFont"] boolValue]);

    [self.wrapper prepareForRecycle];

    XCTAssertFalse([[self.wrapper valueForKey:@"usesScaledFont"] boolValue]);
}

#pragma mark - Helpers

- (void)postTextSizeChange {
    [[NSNotificationCenter defaultCenter] postNotificationName:UIContentSizeCategoryDidChangeNotification object:nil];
    // The observer runs on the main queue; let it drain.
    [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
}

- (Props::Shared)styledProps {
    auto props = std::make_shared<RNKlarnaMessagingPlacementViewProps>(
        *std::static_pointer_cast<const RNKlarnaMessagingPlacementViewProps>([self validProps]));
    props->textAlignment = "center";
    props->badgeAlignment = "startOfText";
    props->fontFamily = "Courier";
    props->fontSize = 18;
    props->textColor = colorFromRGBA(51, 102, 153, 255);
    return props;
}


- (UIView *)attachPlacementViewOfHeight:(CGFloat)height {
    UIView *placementView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, height)];
    [self.wrapper addSubview:placementView];
    self.wrapper.placementView = placementView;
    return placementView;
}

- (Props::Shared)validProps {
    auto props = std::make_shared<RNKlarnaMessagingPlacementViewProps>();
    props->instanceId = "test-instance";
    props->placementType = "CreditPromotionBadge";
    props->theme = "light";
    props->amount = "1000";
    props->currency = "GBP";
    return props;
}

@end

#endif
