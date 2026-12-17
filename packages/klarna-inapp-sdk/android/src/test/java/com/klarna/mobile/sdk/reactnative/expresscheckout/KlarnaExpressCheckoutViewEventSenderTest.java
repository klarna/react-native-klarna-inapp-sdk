package com.klarna.mobile.sdk.reactnative.expresscheckout;

import android.os.SystemClock;
import android.widget.FrameLayout;

import com.facebook.react.bridge.Arguments;
import com.facebook.react.bridge.JavaOnlyArray;
import com.facebook.react.bridge.JavaOnlyMap;
import com.facebook.react.bridge.ReactContext;
import com.facebook.react.bridge.ReadableMap;
import com.facebook.react.uimanager.UIManagerHelper;
import com.facebook.react.uimanager.events.EventDispatcher;
import com.klarna.mobile.sdk.api.expresscheckout.KlarnaExpressCheckoutButtonAuthorizationResponse;
import com.klarna.mobile.sdk.api.expresscheckout.KlarnaExpressCheckoutError;
import com.klarna.mobile.sdk.reactnative.common.event.ComponentEvent;
import com.klarna.mobile.sdk.reactnative.common.event.ComponentEventData;

import org.junit.After;
import org.junit.Assert;
import org.junit.Before;
import org.junit.Test;
import org.junit.runner.RunWith;
import org.mockito.ArgumentCaptor;
import org.mockito.MockedStatic;
import org.mockito.Mockito;
import org.mockito.junit.MockitoJUnitRunner;

import java.util.Arrays;
import java.util.Collections;
import java.util.HashMap;
import java.util.HashSet;
import java.util.Map;

@RunWith(MockitoJUnitRunner.class)
public class KlarnaExpressCheckoutViewEventSenderTest {

    private static final int VIEW_TAG = 7;

    private MockedStatic<UIManagerHelper> mockedStaticUiManagerHelper;
    private MockedStatic<SystemClock> mockedStaticSystemClock;
    private MockedStatic<Arguments> mockedStaticArguments;
    private KlarnaExpressCheckoutViewEventSender eventSender;
    private FrameLayout view;
    private ReactContext reactContext;
    private EventDispatcher eventDispatcher;

    @Before
    public void setup() {
        reactContext = Mockito.mock(ReactContext.class);
        view = Mockito.mock(FrameLayout.class);
        Mockito.lenient().when(view.getId()).thenReturn(VIEW_TAG);
        Mockito.lenient().when(view.getContext()).thenReturn(reactContext);
        eventDispatcher = Mockito.mock(EventDispatcher.class);

        Map<FrameLayout, EventDispatcher> viewToDispatcher = new HashMap<>();
        viewToDispatcher.put(view, eventDispatcher);
        eventSender = new KlarnaExpressCheckoutViewEventSender(viewToDispatcher);

        // Lenient, because not every test sends an event or an array.
        mockedStaticUiManagerHelper = Mockito.mockStatic(UIManagerHelper.class);
        Mockito.lenient().when(UIManagerHelper.getEventDispatcherForReactTag(reactContext, VIEW_TAG))
                .thenReturn(eventDispatcher);
        // Creating an RN event reads the clock, which plain unit tests don't provide.
        mockedStaticSystemClock = Mockito.mockStatic(SystemClock.class);
        mockedStaticArguments = Mockito.mockStatic(Arguments.class);
        Mockito.lenient().when(Arguments.createMap()).thenAnswer(invocation -> new JavaOnlyMap());
        Mockito.lenient().when(Arguments.createArray()).thenAnswer(invocation -> new JavaOnlyArray());
    }

    @After
    public void teardown() {
        mockedStaticUiManagerHelper.close();
        mockedStaticSystemClock.close();
        mockedStaticArguments.close();
    }

    private ComponentEvent dispatchedEvent() {
        ArgumentCaptor<ComponentEvent> captor = ArgumentCaptor.forClass(ComponentEvent.class);
        Mockito.verify(eventDispatcher).dispatchEvent(captor.capture());
        Assert.assertEquals(VIEW_TAG, captor.getValue().getViewTag());
        return captor.getValue();
    }

    private ReadableMap sentAuthorizationResponse() {
        ComponentEvent event = dispatchedEvent();
        Assert.assertEquals("onAuthorized", event.getEventName());
        ReadableMap response = ComponentEventData.of(event).getMap("authorizationResponse");
        Assert.assertNotNull(response);
        return response;
    }

    private KlarnaExpressCheckoutButtonAuthorizationResponse emptyResponse() {
        // Nullable strings are left unstubbed, so they return null. The list is stubbed, because
        // Mockito returns an empty list, not null, for an unstubbed list.
        KlarnaExpressCheckoutButtonAuthorizationResponse response =
                Mockito.mock(KlarnaExpressCheckoutButtonAuthorizationResponse.class);
        Mockito.when(response.getSessionId()).thenReturn("testSessionId");
        Mockito.lenient().when(response.getPaymentMethodCategories()).thenReturn(null);
        return response;
    }

    @Test
    public void testExportedEvents() {
        Map<String, Object> events = eventSender.getExportedCustomDirectEventTypeConstants();

        Assert.assertEquals(new HashSet<>(Arrays.asList("onAuthorized", "onError", "onResized")), events.keySet());
        for (Map.Entry<String, Object> event : events.entrySet()) {
            Assert.assertEquals(Collections.singletonMap("registrationName", event.getKey()), event.getValue());
        }
    }

    // --- onAuthorized ---

    @Test
    public void testOnAuthorizedSendsTheWholeResponse() {
        KlarnaExpressCheckoutButtonAuthorizationResponse response =
                Mockito.mock(KlarnaExpressCheckoutButtonAuthorizationResponse.class);
        Mockito.when(response.getShowForm()).thenReturn(true);
        Mockito.when(response.getApproved()).thenReturn(true);
        Mockito.when(response.getFinalizeRequired()).thenReturn(true);
        Mockito.when(response.getClientToken()).thenReturn("testClientToken");
        Mockito.when(response.getAuthorizationToken()).thenReturn("testAuthorizationToken");
        Mockito.when(response.getSessionId()).thenReturn("testSessionId");
        Mockito.when(response.getCollectedShippingAddress()).thenReturn("testAddress");
        Mockito.when(response.getMerchantReference1()).thenReturn("testReference1");
        Mockito.when(response.getMerchantReference2()).thenReturn("testReference2");
        Mockito.when(response.getPaymentMethodCategories()).thenReturn(Arrays.asList("pay_now", "pay_later"));

        eventSender.sendOnAuthorizedEvent(view, response);

        Assert.assertEquals(JavaOnlyMap.of(
                "showForm", true,
                "approved", true,
                "finalizedRequired", true,
                "clientToken", "testClientToken",
                "authorizationToken", "testAuthorizationToken",
                "sessionId", "testSessionId",
                "collectedShippingAddress", "testAddress",
                "merchantReference1", "testReference1",
                "merchantReference2", "testReference2",
                "paymentMethodCategories", JavaOnlyArray.of("pay_now", "pay_later")
        ), sentAuthorizationResponse());
    }

    @Test
    public void testOnAuthorizedSendsEmptyStringsForMissingValues() {
        eventSender.sendOnAuthorizedEvent(view, emptyResponse());

        ReadableMap response = sentAuthorizationResponse();
        Assert.assertFalse(response.getBoolean("showForm"));
        Assert.assertFalse(response.getBoolean("approved"));
        Assert.assertFalse(response.getBoolean("finalizedRequired"));
        Assert.assertEquals("", response.getString("clientToken"));
        Assert.assertEquals("", response.getString("authorizationToken"));
        Assert.assertEquals("testSessionId", response.getString("sessionId"));
        Assert.assertEquals("", response.getString("collectedShippingAddress"));
        Assert.assertEquals("", response.getString("merchantReference1"));
        Assert.assertEquals("", response.getString("merchantReference2"));
    }

    @Test
    public void testOnAuthorizedSendsAnEmptyArrayWithoutPaymentMethodCategories() {
        eventSender.sendOnAuthorizedEvent(view, emptyResponse());

        Assert.assertEquals(new JavaOnlyArray(), sentAuthorizationResponse().getArray("paymentMethodCategories"));
    }

    @Test
    public void testOnAuthorizedSendsAnEmptyArrayForEmptyPaymentMethodCategories() {
        KlarnaExpressCheckoutButtonAuthorizationResponse response = emptyResponse();
        Mockito.when(response.getPaymentMethodCategories()).thenReturn(Collections.emptyList());

        eventSender.sendOnAuthorizedEvent(view, response);

        Assert.assertEquals(new JavaOnlyArray(), sentAuthorizationResponse().getArray("paymentMethodCategories"));
    }

    // --- onError ---

    @Test
    public void testOnErrorSendsTheError() {
        KlarnaExpressCheckoutError error = Mockito.mock(KlarnaExpressCheckoutError.class);
        Mockito.when(error.getName()).thenReturn("testName");
        Mockito.when(error.getMessage()).thenReturn("testMessage");
        Mockito.when(error.isFatal()).thenReturn(true);

        eventSender.sendKlarnaExpressCheckoutError(view, error);

        ComponentEvent event = dispatchedEvent();
        Assert.assertEquals("onError", event.getEventName());
        Assert.assertEquals(
                JavaOnlyMap.of("error", JavaOnlyMap.of("name", "testName", "message", "testMessage", "isFatal", true)),
                ComponentEventData.of(event));
    }

    // --- onResized ---

    @Test
    public void testOnResizedSendsTheHeightAsString() {
        eventSender.sendOnResizedEvent(view, 120);

        ComponentEvent event = dispatchedEvent();
        Assert.assertEquals("onResized", event.getEventName());
        Assert.assertEquals(JavaOnlyMap.of("height", "120"), ComponentEventData.of(event));
    }

    // --- views ---

    @Test
    public void testEventsForAnUnknownViewAreDropped() {
        FrameLayout otherView = Mockito.mock(FrameLayout.class);

        eventSender.sendOnResizedEvent(otherView, 120);

        Mockito.verifyNoInteractions(eventDispatcher);
    }
}
