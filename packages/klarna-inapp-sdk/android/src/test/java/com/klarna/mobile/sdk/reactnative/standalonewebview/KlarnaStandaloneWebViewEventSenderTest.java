package com.klarna.mobile.sdk.reactnative.standalonewebview;

import android.os.SystemClock;

import com.facebook.react.bridge.Arguments;
import com.facebook.react.bridge.JavaOnlyMap;
import com.facebook.react.bridge.ReactContext;
import com.facebook.react.bridge.ReadableMap;
import com.facebook.react.uimanager.UIManagerHelper;
import com.facebook.react.uimanager.events.EventDispatcher;
import com.klarna.mobile.sdk.api.KlarnaProduct;
import com.klarna.mobile.sdk.api.KlarnaProductEvent;
import com.klarna.mobile.sdk.api.standalonewebview.KlarnaStandaloneWebView;

import org.junit.After;
import org.junit.Assert;
import org.junit.Before;
import org.junit.Test;
import org.junit.runner.RunWith;
import org.mockito.ArgumentCaptor;
import org.mockito.MockedStatic;
import org.mockito.Mockito;
import org.mockito.junit.MockitoJUnitRunner;

import java.util.Collections;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.Map;

@RunWith(MockitoJUnitRunner.class)
public class KlarnaStandaloneWebViewEventSenderTest {

    private MockedStatic<UIManagerHelper> mockedStaticUiManagerHelper;
    private MockedStatic<SystemClock> mockedStaticSystemClock;
    private MockedStatic<Arguments> mockedStaticArguments;
    private KlarnaStandaloneWebViewEventSender eventSender;
    private KlarnaStandaloneWebView webView;
    private ReactContext reactContext;
    private EventDispatcher eventDispatcher;

    @Before
    public void setup() {
        // getUrl() is left unstubbed, so it returns null, as it does when the first load fails.
        webView = Mockito.mock(KlarnaStandaloneWebView.class);
        Mockito.when(webView.getTitle()).thenReturn("Failing page");
        Mockito.when(webView.getProgress()).thenReturn(100);
        Mockito.when(webView.canGoBack()).thenReturn(true);
        Mockito.when(webView.canGoForward()).thenReturn(false);

        eventDispatcher = Mockito.mock(EventDispatcher.class);
        Map<KlarnaStandaloneWebView, ReactContext> viewToReactContext = new HashMap<>();
        reactContext = Mockito.mock(ReactContext.class);
        viewToReactContext.put(webView, reactContext);

        eventSender = new KlarnaStandaloneWebViewEventSender(viewToReactContext);

        mockedStaticUiManagerHelper = Mockito.mockStatic(UIManagerHelper.class);
        Mockito.when(UIManagerHelper.getEventDispatcherForReactTag(Mockito.any(), Mockito.anyInt()))
                .thenAnswer(invocation -> eventDispatcher);
        mockedStaticSystemClock = Mockito.mockStatic(SystemClock.class);
        mockedStaticArguments = Mockito.mockStatic(Arguments.class);
        Mockito.when(Arguments.createMap())
                .thenAnswer(invocation -> new JavaOnlyMap());
    }

    @After
    public void teardown() {
        mockedStaticUiManagerHelper.close();
        mockedStaticSystemClock.close();
        mockedStaticArguments.close();
    }

    // --- sendNavigationErrorEvent ---

    @Test
    public void testSendNavigationErrorEventPutsErrorUnderErrorKey() {
        eventSender.sendNavigationErrorEvent(webView, -10, "net::ERR_UNKNOWN_URL_SCHEME", "quince://test");

        ArgumentCaptor<KlarnaStandaloneWebViewEvent> captor = ArgumentCaptor.forClass(KlarnaStandaloneWebViewEvent.class);
        Mockito.verify(eventDispatcher).dispatchEvent(captor.capture());
        KlarnaStandaloneWebViewEvent event = captor.getValue();
        Assert.assertEquals("onError", event.getEventName());

        // The JS side reads the payload from `nativeEvent.error`, the same key iOS uses.
        ReadableMap error = event.getEventData().getMap("error");
        Assert.assertNotNull(error);
        Assert.assertEquals(-10, error.getInt("code"));
        Assert.assertEquals("net::ERR_UNKNOWN_URL_SCHEME", error.getString("description"));
        Assert.assertEquals("quince://test", error.getString("url"));
        Assert.assertEquals("Failing page", error.getString("title"));
        Assert.assertFalse(error.getBoolean("loading"));
        Assert.assertTrue(error.getBoolean("canGoBack"));
        Assert.assertFalse(error.getBoolean("canGoForward"));
    }

    // --- loading ---

    @Test
    public void testErrorIsNotLoadingBeforeTheProgressReaches100() {
        // Lenient, because this event doesn't read the progress.
        Mockito.lenient().when(webView.getProgress()).thenReturn(10);

        eventSender.sendNavigationErrorEvent(webView, -2, "net::ERR_NAME_NOT_RESOLVED", "https://nonexistent.invalid/");

        Assert.assertFalse(sentPayload("error").getBoolean("loading"));
    }

    @Test
    public void testLoadEndIsNotLoadingBeforeTheProgressReaches100() {
        // Lenient, because this event doesn't read the progress.
        Mockito.lenient().when(webView.getProgress()).thenReturn(80);

        eventSender.sendNavigationEvent(webView, KlarnaStandaloneWebViewEvent.Event.ON_LOAD_END, "https://www.klarna.com/");

        Assert.assertFalse(sentPayload("navigationEvent").getBoolean("loading"));
    }

    @Test
    public void testLoadStartIsLoadingWhileTheProgressIsBelow100() {
        Mockito.when(webView.getProgress()).thenReturn(10);

        eventSender.sendNavigationEvent(webView, KlarnaStandaloneWebViewEvent.Event.ON_LOAD_START, "https://www.klarna.com/");

        Assert.assertTrue(sentPayload("navigationEvent").getBoolean("loading"));
    }

    @Test
    public void testProgressIsLoadingUntilItReaches100() {
        Mockito.when(webView.getProgress()).thenReturn(50, 100);

        eventSender.sendLoadProgressEvent(webView, 50);
        eventSender.sendLoadProgressEvent(webView, 100);

        ArgumentCaptor<KlarnaStandaloneWebViewEvent> captor = ArgumentCaptor.forClass(KlarnaStandaloneWebViewEvent.class);
        Mockito.verify(eventDispatcher, Mockito.times(2)).dispatchEvent(captor.capture());
        ReadableMap first = captor.getAllValues().get(0).getEventData().getMap("progressEvent");
        ReadableMap second = captor.getAllValues().get(1).getEventData().getMap("progressEvent");
        Assert.assertEquals(50, first.getDouble("progress"), 0);
        Assert.assertTrue(first.getBoolean("loading"));
        Assert.assertEquals(100, second.getDouble("progress"), 0);
        Assert.assertFalse(second.getBoolean("loading"));
    }

    // --- sendNavigationEvent ---

    @Test
    public void testLoadEndPutsTheWebViewStateUnderNavigationEventKey() {
        Mockito.when(webView.getId()).thenReturn(42);

        eventSender.sendNavigationEvent(webView, KlarnaStandaloneWebViewEvent.Event.ON_LOAD_END, "https://www.klarna.com/");

        KlarnaStandaloneWebViewEvent event = sentEvent();
        Assert.assertEquals("onLoadEnd", event.getEventName());
        Assert.assertEquals(42, event.getViewTag());
        mockedStaticUiManagerHelper.verify(() -> UIManagerHelper.getEventDispatcherForReactTag(reactContext, 42));

        // The JS side reads the payload from `nativeEvent.navigationEvent`.
        ReadableMap navigationEvent = event.getEventData().getMap("navigationEvent");
        Assert.assertEquals("https://www.klarna.com/", navigationEvent.getString("url"));
        Assert.assertEquals("Failing page", navigationEvent.getString("title"));
        Assert.assertTrue(navigationEvent.getBoolean("canGoBack"));
        Assert.assertFalse(navigationEvent.getBoolean("canGoForward"));
    }

    @Test
    public void testNavigationEventWithoutUrlUsesTheWebViewUrl() {
        Mockito.when(webView.getUrl()).thenReturn("https://www.klarna.com/current");

        eventSender.sendNavigationEvent(webView, KlarnaStandaloneWebViewEvent.Event.ON_LOAD_START, null);

        KlarnaStandaloneWebViewEvent event = sentEvent();
        Assert.assertEquals("onLoadStart", event.getEventName());
        Assert.assertEquals("https://www.klarna.com/current", event.getEventData().getMap("navigationEvent").getString("url"));
    }

    // --- sendLoadProgressEvent ---

    @Test
    public void testLoadProgressPutsTheWebViewStateUnderProgressEventKey() {
        Mockito.when(webView.getUrl()).thenReturn("https://www.klarna.com/");

        eventSender.sendLoadProgressEvent(webView, 100);

        KlarnaStandaloneWebViewEvent event = sentEvent();
        Assert.assertEquals("onLoadProgress", event.getEventName());
        ReadableMap progressEvent = event.getEventData().getMap("progressEvent");
        Assert.assertEquals("https://www.klarna.com/", progressEvent.getString("url"));
        Assert.assertEquals("Failing page", progressEvent.getString("title"));
        Assert.assertTrue(progressEvent.getBoolean("canGoBack"));
        Assert.assertFalse(progressEvent.getBoolean("canGoForward"));
    }

    // --- sendKlarnaMessageEvent ---

    @Test
    public void testKlarnaMessageSendsTheActionAndTheParamsAsJson() {
        Map<String, Object> params = new LinkedHashMap<>();
        params.put("amount", 100);
        params.put("currency", "SEK");
        KlarnaProductEvent productEvent = new KlarnaProductEvent("purchaseCompleted", Collections.singleton(KlarnaProduct.KLARNA_CHECKOUT), params, "sessionId");

        eventSender.sendKlarnaMessageEvent(webView, productEvent);

        KlarnaStandaloneWebViewEvent event = sentEvent();
        Assert.assertEquals("onKlarnaMessage", event.getEventName());
        ReadableMap messageEvent = event.getEventData().getMap("klarnaMessageEvent");
        Assert.assertEquals("purchaseCompleted", messageEvent.getString("action"));
        Assert.assertEquals("{\"amount\":100,\"currency\":\"SEK\"}", messageEvent.getString("params"));
    }

    @Test
    public void testKlarnaMessageWithParamsThatCannotBeReadSendsEmptyJson() {
        KlarnaProductEvent productEvent = Mockito.mock(KlarnaProductEvent.class);
        Mockito.when(productEvent.getAction()).thenReturn("purchaseCompleted");
        Mockito.when(productEvent.getParams()).thenThrow(new IllegalStateException("broken params"));

        eventSender.sendKlarnaMessageEvent(webView, productEvent);

        ReadableMap messageEvent = sentPayload("klarnaMessageEvent");
        Assert.assertEquals("purchaseCompleted", messageEvent.getString("action"));
        Assert.assertEquals("{}", messageEvent.getString("params"));
    }

    // --- sendRenderProcessGoneEvent ---

    @Test
    public void testRenderProcessGoneSendsWhetherItCrashed() {
        eventSender.sendRenderProcessGoneEvent(webView, true);

        KlarnaStandaloneWebViewEvent event = sentEvent();
        Assert.assertEquals("onRenderProcessGone", event.getEventName());
        Assert.assertTrue(event.getEventData().getMap("renderProcessGoneEvent").getBoolean("didCrash"));
    }

    // --- sendSetCookiesResultEvent ---

    @Test
    public void testSetCookiesResultSendsTheRequestIdAndTheError() {
        eventSender.sendSetCookiesResultEvent(webView, 7, "Could not store the cookies.");

        KlarnaStandaloneWebViewEvent event = sentEvent();
        Assert.assertEquals("onSetCookiesResult", event.getEventName());
        ReadableMap result = event.getEventData().getMap("setCookiesResult");
        Assert.assertEquals(7, result.getInt("requestId"));
        Assert.assertEquals("Could not store the cookies.", result.getString("error"));
    }

    // --- Views that can't receive events ---

    @Test
    public void testEventsForAViewWithoutReactContextAreNotSent() {
        // A dropped view has no React context left.
        KlarnaStandaloneWebView droppedView = Mockito.mock(KlarnaStandaloneWebView.class);

        eventSender.sendNavigationErrorEvent(droppedView, -2, "net::ERR_NAME_NOT_RESOLVED", "https://nonexistent.invalid/");
        eventSender.sendNavigationErrorEvent(null, -2, "net::ERR_NAME_NOT_RESOLVED", "https://nonexistent.invalid/");

        Mockito.verifyNoInteractions(eventDispatcher);
        mockedStaticUiManagerHelper.verifyNoInteractions();
    }

    @Test
    public void testEventsWithoutEventDispatcherAreDropped() {
        Mockito.when(UIManagerHelper.getEventDispatcherForReactTag(Mockito.any(), Mockito.anyInt())).thenReturn(null);

        eventSender.sendRenderProcessGoneEvent(webView, false);

        Mockito.verifyNoInteractions(eventDispatcher);
    }

    private KlarnaStandaloneWebViewEvent sentEvent() {
        ArgumentCaptor<KlarnaStandaloneWebViewEvent> captor = ArgumentCaptor.forClass(KlarnaStandaloneWebViewEvent.class);
        Mockito.verify(eventDispatcher).dispatchEvent(captor.capture());
        return captor.getValue();
    }

    private ReadableMap sentPayload(String key) {
        return sentEvent().getEventData().getMap(key);
    }
}
