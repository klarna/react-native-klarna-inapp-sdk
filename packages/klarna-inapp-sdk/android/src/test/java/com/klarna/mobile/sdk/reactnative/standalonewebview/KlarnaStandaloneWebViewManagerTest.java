package com.klarna.mobile.sdk.reactnative.standalonewebview;

import android.app.Activity;
import android.net.Uri;
import android.os.Build;
import android.view.View;
import android.webkit.RenderProcessGoneDetail;
import android.webkit.WebResourceError;
import android.webkit.WebResourceRequest;
import android.webkit.WebView;

import com.facebook.react.bridge.Arguments;
import com.facebook.react.bridge.JavaOnlyArray;
import com.facebook.react.bridge.JavaOnlyMap;
import com.facebook.react.uimanager.ThemedReactContext;
import com.facebook.react.uimanager.UIManagerHelper;
import com.facebook.react.uimanager.events.EventDispatcher;
import com.klarna.mobile.sdk.api.KlarnaEventHandler;
import com.klarna.mobile.sdk.api.KlarnaProductEvent;
import com.klarna.mobile.sdk.api.KlarnaTheme;
import com.klarna.mobile.sdk.api.component.KlarnaComponent;
import com.klarna.mobile.sdk.api.standalonewebview.KlarnaStandaloneWebView;
import com.klarna.mobile.sdk.api.standalonewebview.KlarnaStandaloneWebViewClient;

import org.junit.After;
import org.junit.Assert;
import org.junit.Before;
import org.junit.Test;
import org.junit.runner.RunWith;
import org.mockito.ArgumentCaptor;
import org.mockito.MockedConstruction;
import org.mockito.MockedStatic;
import org.mockito.Mockito;
import org.robolectric.RobolectricTestRunner;
import org.robolectric.annotation.Config;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;

@RunWith(RobolectricTestRunner.class)
public class KlarnaStandaloneWebViewManagerTest {

    private static final int VIEW_TAG = 7;
    private static final int ERROR_CODE = -10;
    private static final String ERROR_DESCRIPTION = "net::ERR_UNKNOWN_URL_SCHEME";
    private static final String FAILING_URL = "quince://test";

    private MockedStatic<Arguments> mockedStaticArguments;
    private MockedStatic<UIManagerHelper> mockedStaticUiManagerHelper;
    private MockedConstruction<KlarnaStandaloneWebView> mockedWebViews;
    private final List<List<?>> webViewConstructorArguments = new ArrayList<>();

    private KlarnaStandaloneWebViewManager manager;
    private ThemedReactContext viewContext;
    private Activity viewActivity;
    private EventDispatcher viewEventDispatcher;
    private EventDispatcher otherEventDispatcher;

    private KlarnaStandaloneWebViewEventSender eventSender;
    private KlarnaStandaloneWebViewManager managerWithMockedSender;
    private KlarnaStandaloneWebViewClient webViewClient;
    private KlarnaStandaloneWebView failingWebView;

    @Before
    public void setup() {
        // On the old architecture, RN keeps view managers across JS reloads, so each view must use
        // the React context it was created with.
        manager = new KlarnaStandaloneWebViewManager();

        viewActivity = Mockito.mock(Activity.class);
        viewContext = Mockito.mock(ThemedReactContext.class);
        Mockito.when(viewContext.getCurrentActivity()).thenReturn(viewActivity);

        viewEventDispatcher = Mockito.mock(EventDispatcher.class);
        otherEventDispatcher = Mockito.mock(EventDispatcher.class);
        mockedStaticUiManagerHelper = Mockito.mockStatic(UIManagerHelper.class);
        mockedStaticUiManagerHelper.when(() -> UIManagerHelper.getEventDispatcherForReactTag(Mockito.any(), Mockito.anyInt()))
                .thenReturn(otherEventDispatcher);
        mockedStaticUiManagerHelper.when(() -> UIManagerHelper.getEventDispatcherForReactTag(Mockito.eq(viewContext), Mockito.anyInt()))
                .thenReturn(viewEventDispatcher);

        mockedStaticArguments = Mockito.mockStatic(Arguments.class);
        mockedStaticArguments.when(Arguments::createMap).thenAnswer(invocation -> new JavaOnlyMap());

        // A real KlarnaStandaloneWebView starts the native SDK, so the mocks only record what they were created with.
        mockedWebViews = Mockito.mockConstruction(KlarnaStandaloneWebView.class, (webView, context) -> {
            webViewConstructorArguments.add(context.arguments());
            Mockito.when(webView.getId()).thenReturn(VIEW_TAG);
        });

        // The onReceivedError tests check the sender calls directly, so they use a manager with a mocked sender.
        try (MockedConstruction<KlarnaStandaloneWebViewEventSender> mockedEventSenders = Mockito.mockConstruction(KlarnaStandaloneWebViewEventSender.class)) {
            managerWithMockedSender = new KlarnaStandaloneWebViewManager();
            webViewClient = managerWithMockedSender.klarnaStandaloneWebViewClient;
            eventSender = mockedEventSenders.constructed().get(0);
        }
        failingWebView = Mockito.mock(KlarnaStandaloneWebView.class);
    }

    @After
    public void teardown() {
        mockedWebViews.close();
        mockedStaticArguments.close();
        mockedStaticUiManagerHelper.close();
    }

    @Test
    public void testViewIsCreatedWithTheActivityOfItsOwnReactContext() {
        manager.createViewInstance(viewContext);

        Assert.assertEquals(1, webViewConstructorArguments.size());
        Assert.assertSame(viewActivity, webViewConstructorArguments.get(0).get(0));
    }

    @Test
    public void testViewIsCreatedWithTheReactContextWhenThereIsNoActivity() {
        // The SDK constructor takes a non-null context, so passing a missing Activity would crash.
        Mockito.when(viewContext.getCurrentActivity()).thenReturn(null);

        manager.createViewInstance(viewContext);

        Assert.assertEquals(1, webViewConstructorArguments.size());
        Assert.assertSame(viewContext, webViewConstructorArguments.get(0).get(0));
    }

    @Test
    public void testViewCreatedWithoutAnActivitySendsEventsThroughItsReactContext() {
        Mockito.when(viewContext.getCurrentActivity()).thenReturn(null);
        KlarnaStandaloneWebView webView = manager.createViewInstance(viewContext);

        webViewClientGivenToTheSdk().onPageStarted(webView, "https://example.com", null);

        Mockito.verify(viewEventDispatcher).dispatchEvent(Mockito.any(KlarnaStandaloneWebViewEvent.class));
        Mockito.verifyNoInteractions(otherEventDispatcher);
    }

    @Test
    public void testEventsAreSentThroughTheViewsOwnReactContext() {
        KlarnaStandaloneWebView webView = manager.createViewInstance(viewContext);

        // The SDK reports page loads to the client it was created with.
        webViewClientGivenToTheSdk().onPageStarted(webView, "https://example.com", null);

        ArgumentCaptor<KlarnaStandaloneWebViewEvent> captor = ArgumentCaptor.forClass(KlarnaStandaloneWebViewEvent.class);
        Mockito.verify(viewEventDispatcher).dispatchEvent(captor.capture());
        Assert.assertEquals("onLoadStart", captor.getValue().getEventName());
        Assert.assertEquals(VIEW_TAG, captor.getValue().getViewTag());
        Mockito.verifyNoInteractions(otherEventDispatcher);
    }

    @Test
    public void testEachViewKeepsTheReactContextItWasCreatedWith() {
        // After a JS reload the same manager creates new views with a new context.
        ThemedReactContext reloadedContext = Mockito.mock(ThemedReactContext.class);
        EventDispatcher reloadedEventDispatcher = Mockito.mock(EventDispatcher.class);
        mockedStaticUiManagerHelper.when(() -> UIManagerHelper.getEventDispatcherForReactTag(Mockito.eq(reloadedContext), Mockito.anyInt()))
                .thenReturn(reloadedEventDispatcher);

        KlarnaStandaloneWebView oldWebView = manager.createViewInstance(viewContext);
        KlarnaStandaloneWebView newWebView = manager.createViewInstance(reloadedContext);
        webViewClientGivenToTheSdk().onPageStarted(oldWebView, "https://example.com", null);
        webViewClientGivenToTheSdk().onPageStarted(newWebView, "https://example.com", null);

        Mockito.verify(viewEventDispatcher).dispatchEvent(Mockito.any(KlarnaStandaloneWebViewEvent.class));
        Mockito.verify(reloadedEventDispatcher).dispatchEvent(Mockito.any(KlarnaStandaloneWebViewEvent.class));
        Mockito.verifyNoInteractions(otherEventDispatcher);
    }

    @Test
    public void testEventsAreNotSentAfterTheViewIsDropped() {
        KlarnaStandaloneWebView webView = manager.createViewInstance(viewContext);

        manager.onDropViewInstance(webView);
        webViewClientGivenToTheSdk().onPageStarted(webView, "https://example.com", null);

        Mockito.verifyNoInteractions(viewEventDispatcher, otherEventDispatcher);
    }

    // --- Prop setter: theme ---

    @Test
    public void testSetThemeLight() {
        KlarnaStandaloneWebView webView = Mockito.mock(KlarnaStandaloneWebView.class);
        manager.setTheme(webView, "light");
        Mockito.verify(webView).setTheme(KlarnaTheme.LIGHT);
    }

    @Test
    public void testSetThemeDark() {
        KlarnaStandaloneWebView webView = Mockito.mock(KlarnaStandaloneWebView.class);
        manager.setTheme(webView, "dark");
        Mockito.verify(webView).setTheme(KlarnaTheme.DARK);
    }

    @Test
    public void testSetThemeAutomatic() {
        KlarnaStandaloneWebView webView = Mockito.mock(KlarnaStandaloneWebView.class);
        manager.setTheme(webView, "automatic");
        Mockito.verify(webView).setTheme(KlarnaTheme.AUTOMATIC);
    }

    @Test
    public void testSetThemeEmpty() {
        // JS always sends a theme, light when the prop is not set. An empty value is ignored.
        KlarnaStandaloneWebView webView = Mockito.mock(KlarnaStandaloneWebView.class);
        manager.setTheme(webView, "");
        Mockito.verify(webView, Mockito.never()).setTheme(Mockito.any());
    }

    @Test
    public void testSetThemeUnknown() {
        KlarnaStandaloneWebView webView = Mockito.mock(KlarnaStandaloneWebView.class);
        manager.setTheme(webView, "unknown");
        Mockito.verify(webView, Mockito.never()).setTheme(Mockito.any());
    }

    @Test
    public void testSetThemeNull() {
        KlarnaStandaloneWebView webView = Mockito.mock(KlarnaStandaloneWebView.class);
        manager.setTheme(webView, null);
        Mockito.verify(webView, Mockito.never()).setTheme(Mockito.any());
    }

    // --- onReceivedError ---

    @Test
    @Config(sdk = Build.VERSION_CODES.M)
    public void testMainFrameErrorIsSentOnceFromApi23() {
        WebResourceRequest request = Mockito.mock(WebResourceRequest.class);
        Mockito.when(request.isForMainFrame()).thenReturn(true);
        Mockito.when(request.getUrl()).thenReturn(Uri.parse(FAILING_URL));
        WebResourceError error = Mockito.mock(WebResourceError.class);
        Mockito.when(error.getErrorCode()).thenReturn(ERROR_CODE);
        Mockito.when(error.getDescription()).thenReturn(ERROR_DESCRIPTION);

        // From API 23, WebView reports a main-frame error to both callbacks.
        webViewClient.onReceivedError(failingWebView, request, error);
        webViewClient.onReceivedError(failingWebView, ERROR_CODE, ERROR_DESCRIPTION, FAILING_URL);

        Mockito.verify(eventSender).sendNavigationErrorEvent(failingWebView, ERROR_CODE, ERROR_DESCRIPTION, FAILING_URL);
        Mockito.verifyNoMoreInteractions(eventSender);
    }

    @Test
    @Config(sdk = Build.VERSION_CODES.M)
    public void testMainFrameErrorWithoutRequestUrlIsSentWithoutUrl() {
        // getUrl() is not annotated @NonNull, so a missing URL must not crash the callback.
        WebResourceRequest request = Mockito.mock(WebResourceRequest.class);
        Mockito.when(request.isForMainFrame()).thenReturn(true);
        WebResourceError error = Mockito.mock(WebResourceError.class);
        Mockito.when(error.getErrorCode()).thenReturn(ERROR_CODE);
        Mockito.when(error.getDescription()).thenReturn(ERROR_DESCRIPTION);

        webViewClient.onReceivedError(failingWebView, request, error);

        Mockito.verify(eventSender).sendNavigationErrorEvent(failingWebView, ERROR_CODE, ERROR_DESCRIPTION, null);
        Mockito.verifyNoMoreInteractions(eventSender);
    }

    @Test
    @Config(sdk = Build.VERSION_CODES.LOLLIPOP_MR1)
    public void testErrorIsSentBeforeApi23() {
        // Before API 23, WebView only has the deprecated callback.
        webViewClient.onReceivedError(failingWebView, ERROR_CODE, ERROR_DESCRIPTION, FAILING_URL);

        Mockito.verify(eventSender).sendNavigationErrorEvent(failingWebView, ERROR_CODE, ERROR_DESCRIPTION, FAILING_URL);
        Mockito.verifyNoMoreInteractions(eventSender);
    }

    // --- Prop setter: returnUrl ---

    @Test
    public void testSetReturnUrlSetsANewValue() {
        KlarnaStandaloneWebView webView = Mockito.mock(KlarnaStandaloneWebView.class);
        Mockito.when(webView.getReturnURL()).thenReturn("testapp://old");

        manager.setReturnUrl(webView, "testapp://new");

        Mockito.verify(webView).setReturnURL("testapp://new");
    }

    @Test
    public void testSetReturnUrlSkipsAnUnchangedValue() {
        KlarnaStandaloneWebView webView = Mockito.mock(KlarnaStandaloneWebView.class);
        Mockito.when(webView.getReturnURL()).thenReturn("testapp://return");

        manager.setReturnUrl(webView, "testapp://return");

        Mockito.verify(webView, Mockito.never()).setReturnURL(Mockito.any());
    }

    @Test
    public void testSetReturnUrlNullClearsAnExistingValue() {
        KlarnaStandaloneWebView webView = Mockito.mock(KlarnaStandaloneWebView.class);
        Mockito.when(webView.getReturnURL()).thenReturn("testapp://return");

        manager.setReturnUrl(webView, null);

        Mockito.verify(webView).setReturnURL(null);
    }

    // --- Prop setter: overScrollMode ---

    @Test
    public void testSetOverScrollModeNever() {
        WebView innerWebView = webViewChildOf(Mockito.mock(KlarnaStandaloneWebView.class), "never");
        Mockito.verify(innerWebView).setOverScrollMode(View.OVER_SCROLL_NEVER);
    }

    @Test
    public void testSetOverScrollModeContent() {
        WebView innerWebView = webViewChildOf(Mockito.mock(KlarnaStandaloneWebView.class), "content");
        Mockito.verify(innerWebView).setOverScrollMode(View.OVER_SCROLL_IF_CONTENT_SCROLLS);
    }

    @Test
    public void testSetOverScrollModeAlways() {
        WebView innerWebView = webViewChildOf(Mockito.mock(KlarnaStandaloneWebView.class), "always");
        Mockito.verify(innerWebView).setOverScrollMode(View.OVER_SCROLL_ALWAYS);
    }

    @Test
    public void testSetOverScrollModeUnknownFallsBackToAlways() {
        WebView innerWebView = webViewChildOf(Mockito.mock(KlarnaStandaloneWebView.class), "sometimes");
        Mockito.verify(innerWebView).setOverScrollMode(View.OVER_SCROLL_ALWAYS);
    }

    @Test
    public void testSetOverScrollModeOnlyChangesTheWebViewChildren() {
        KlarnaStandaloneWebView webView = Mockito.mock(KlarnaStandaloneWebView.class);
        View otherChild = Mockito.mock(View.class);
        WebView innerWebView = Mockito.mock(WebView.class);
        Mockito.when(webView.getChildCount()).thenReturn(2);
        Mockito.when(webView.getChildAt(0)).thenReturn(otherChild);
        Mockito.when(webView.getChildAt(1)).thenReturn(innerWebView);

        manager.setOverScrollMode(webView, "never");

        Mockito.verify(innerWebView).setOverScrollMode(View.OVER_SCROLL_NEVER);
        Mockito.verify(otherChild, Mockito.never()).setOverScrollMode(Mockito.anyInt());
    }

    // --- iOS-only props ---

    @Test
    public void testIosOnlyPropsDoNotChangeTheView() {
        KlarnaStandaloneWebView webView = Mockito.mock(KlarnaStandaloneWebView.class);

        manager.setBounces(webView, false);
        manager.setSharedCookiesEnabled(webView, true);

        Mockito.verifyNoInteractions(webView);
    }

    // --- Commands ---

    @Test
    public void testNavigationCommandsAreRoutedToTheView() {
        KlarnaStandaloneWebView webView = Mockito.mock(KlarnaStandaloneWebView.class);

        manager.receiveCommand(webView, KlarnaStandaloneWebViewManager.COMMAND_GO_BACK, JavaOnlyArray.of());
        manager.receiveCommand(webView, KlarnaStandaloneWebViewManager.COMMAND_GO_FORWARD, JavaOnlyArray.of());
        manager.receiveCommand(webView, KlarnaStandaloneWebViewManager.COMMAND_RELOAD, null);
        manager.receiveCommand(webView, KlarnaStandaloneWebViewManager.COMMAND_STOP_LOADING, null);

        Mockito.verify(webView).goBack();
        Mockito.verify(webView).goForward();
        Mockito.verify(webView).reload();
        Mockito.verify(webView).stopLoading();
    }

    @Test
    public void testLoadCommandWithoutArgumentsIsIgnored() {
        KlarnaStandaloneWebView webView = Mockito.mock(KlarnaStandaloneWebView.class);

        manager.receiveCommand(webView, KlarnaStandaloneWebViewManager.COMMAND_LOAD, null);
        manager.receiveCommand(webView, KlarnaStandaloneWebViewManager.COMMAND_LOAD, JavaOnlyArray.of());

        Mockito.verifyNoInteractions(webView);
    }

    @Test
    public void testUnknownCommandIsIgnored() {
        KlarnaStandaloneWebView webView = Mockito.mock(KlarnaStandaloneWebView.class);

        manager.receiveCommand(webView, "unknown", JavaOnlyArray.of("https://example.com"));

        Mockito.verifyNoInteractions(webView);
    }

    // --- SDK callbacks ---

    @Test
    public void testPageStartedSendsLoadStart() {
        webViewClient.onPageStarted(failingWebView, "https://example.com", null);

        Mockito.verify(eventSender).sendNavigationEvent(failingWebView, KlarnaStandaloneWebViewEvent.Event.ON_LOAD_START, "https://example.com");
    }

    @Test
    public void testPageFinishedSendsLoadEnd() {
        webViewClient.onPageFinished(failingWebView, "https://example.com");

        Mockito.verify(eventSender).sendNavigationEvent(failingWebView, KlarnaStandaloneWebViewEvent.Event.ON_LOAD_END, "https://example.com");
    }

    @Test
    public void testProgressChangeSendsLoadProgress() {
        webViewClient.onProgressChanged(failingWebView, 42);

        Mockito.verify(eventSender).sendLoadProgressEvent(failingWebView, 42);
    }

    @Test
    @Config(sdk = Build.VERSION_CODES.O)
    public void testRenderProcessGoneSendsWhetherItCrashed() {
        RenderProcessGoneDetail detail = Mockito.mock(RenderProcessGoneDetail.class);
        Mockito.when(detail.didCrash()).thenReturn(true);

        webViewClient.onRenderProcessGone(failingWebView, detail);

        Mockito.verify(eventSender).sendRenderProcessGoneEvent(failingWebView, true);
    }

    @Test
    @Config(sdk = Build.VERSION_CODES.O)
    public void testRenderProcessGoneWithoutDetailIsSentAsNotCrashed() {
        webViewClient.onRenderProcessGone(failingWebView, null);

        Mockito.verify(eventSender).sendRenderProcessGoneEvent(failingWebView, false);
    }

    @Test
    @Config(sdk = Build.VERSION_CODES.M)
    public void testSubframeErrorIsNotSent() {
        WebResourceRequest request = Mockito.mock(WebResourceRequest.class);
        Mockito.when(request.isForMainFrame()).thenReturn(false);

        webViewClient.onReceivedError(failingWebView, request, Mockito.mock(WebResourceError.class));

        Mockito.verifyNoInteractions(eventSender);
    }

    @Test
    @Config(sdk = Build.VERSION_CODES.M)
    public void testMainFrameCallbackWithoutErrorIsNotSent() {
        WebResourceRequest request = Mockito.mock(WebResourceRequest.class);
        Mockito.when(request.isForMainFrame()).thenReturn(true);

        webViewClient.onReceivedError(failingWebView, request, null);

        Mockito.verifyNoInteractions(eventSender);
    }

    @Test
    public void testKlarnaMessagesFromTheStandaloneWebViewAreSent() {
        KlarnaStandaloneWebView webView = managerWithMockedSender.createViewInstance(viewContext);
        KlarnaProductEvent event = Mockito.mock(KlarnaProductEvent.class);

        eventHandlerGivenToTheSdk().onEvent(webView, event);

        Mockito.verify(eventSender).sendKlarnaMessageEvent(webView, event);
    }

    @Test
    public void testKlarnaMessagesFromOtherComponentsAreIgnored() {
        managerWithMockedSender.createViewInstance(viewContext);

        eventHandlerGivenToTheSdk().onEvent(Mockito.mock(KlarnaComponent.class), Mockito.mock(KlarnaProductEvent.class));

        Mockito.verifyNoInteractions(eventSender);
    }

    // --- Module surface ---

    @Test
    public void testNameMatchesTheJsComponent() {
        Assert.assertEquals("RNKlarnaStandaloneWebView", manager.getName());
    }

    @Test
    public void testEveryEventIsExportedUnderItsOwnName() {
        Map<String, Object> constants = manager.getExportedCustomDirectEventTypeConstants();

        Assert.assertNotNull(constants);
        Assert.assertEquals(KlarnaStandaloneWebViewEvent.Event.values().length, constants.size());
        for (KlarnaStandaloneWebViewEvent.Event event : KlarnaStandaloneWebViewEvent.Event.values()) {
            Assert.assertEquals(event.name, ((Map<?, ?>) constants.get(event.name)).get("registrationName"));
        }
    }

    private WebView webViewChildOf(KlarnaStandaloneWebView webView, String overScrollMode) {
        WebView innerWebView = Mockito.mock(WebView.class);
        Mockito.when(webView.getChildCount()).thenReturn(1);
        Mockito.when(webView.getChildAt(0)).thenReturn(innerWebView);
        manager.setOverScrollMode(webView, overScrollMode);
        return innerWebView;
    }

    private KlarnaEventHandler eventHandlerGivenToTheSdk() {
        for (Object argument : webViewConstructorArguments.get(0)) {
            if (argument instanceof KlarnaEventHandler) {
                return (KlarnaEventHandler) argument;
            }
        }
        throw new AssertionError("No KlarnaEventHandler was passed to KlarnaStandaloneWebView");
    }

    private KlarnaStandaloneWebViewClient webViewClientGivenToTheSdk() {
        for (Object argument : webViewConstructorArguments.get(0)) {
            if (argument instanceof KlarnaStandaloneWebViewClient) {
                return (KlarnaStandaloneWebViewClient) argument;
            }
        }
        throw new AssertionError("No KlarnaStandaloneWebViewClient was passed to KlarnaStandaloneWebView");
    }
}
