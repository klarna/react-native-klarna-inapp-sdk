package com.klarna.mobile.sdk.reactnative.payments;

import static com.klarna.mobile.sdk.reactnative.payments.KlarnaPaymentViewManager.COMMAND_AUTHORIZE;
import static com.klarna.mobile.sdk.reactnative.payments.KlarnaPaymentViewManager.COMMAND_FINALIZE;
import static com.klarna.mobile.sdk.reactnative.payments.KlarnaPaymentViewManager.COMMAND_INITIALIZE;
import static com.klarna.mobile.sdk.reactnative.payments.KlarnaPaymentViewManager.COMMAND_LOAD;
import static com.klarna.mobile.sdk.reactnative.payments.KlarnaPaymentViewManager.COMMAND_LOAD_PAYMENT_REVIEW;
import static com.klarna.mobile.sdk.reactnative.payments.KlarnaPaymentViewManager.COMMAND_REAUTHORIZE;

import android.content.Context;

import com.facebook.react.bridge.Arguments;
import com.facebook.react.bridge.JavaOnlyArray;
import com.facebook.react.bridge.JavaOnlyMap;
import com.facebook.react.bridge.ReadableArray;
import com.facebook.react.bridge.ReadableMap;
import com.facebook.react.uimanager.ThemedReactContext;
import com.facebook.react.uimanager.UIManagerHelper;
import com.facebook.react.uimanager.events.EventDispatcher;
import com.klarna.mobile.sdk.api.payments.KlarnaPaymentView;
import com.klarna.mobile.sdk.api.payments.KlarnaPaymentsSDKError;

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

import java.util.Arrays;
import java.util.Collections;
import java.util.HashSet;
import java.util.Map;

@RunWith(RobolectricTestRunner.class)
public class KlarnaPaymentViewManagerTest {

    private static final int VIEW_TAG = 7;

    private MockedStatic<Arguments> mockedStaticArguments;
    private MockedStatic<UIManagerHelper> mockedStaticUiManagerHelper;
    private MockedConstruction<PaymentViewWrapper> mockedWrapperConstruction;
    private KlarnaPaymentViewManager manager;
    private ThemedReactContext viewContext;
    private EventDispatcher eventDispatcher;
    private KlarnaPaymentView paymentView;
    private PaymentViewWrapper wrapper;

    @Before
    public void setup() {
        manager = new KlarnaPaymentViewManager();
        viewContext = Mockito.mock(ThemedReactContext.class);
        eventDispatcher = Mockito.mock(EventDispatcher.class);
        paymentView = Mockito.mock(KlarnaPaymentView.class);

        mockedStaticArguments = Mockito.mockStatic(Arguments.class);
        Mockito.when(Arguments.createArray())
                .thenAnswer(invocation -> new JavaOnlyArray());
        Mockito.when(Arguments.createMap())
                .thenAnswer(invocation -> new JavaOnlyMap());

        mockedStaticUiManagerHelper = Mockito.mockStatic(UIManagerHelper.class);
        mockedStaticUiManagerHelper.when(() -> UIManagerHelper.getEventDispatcherForReactTag(Mockito.eq(viewContext), Mockito.eq(VIEW_TAG)))
                .thenReturn(eventDispatcher);

        // A real wrapper creates a native KlarnaPaymentView, so the mock only keeps its context, like a real view.
        mockedWrapperConstruction = Mockito.mockConstruction(PaymentViewWrapper.class, (mock, context) -> {
            Mockito.when(mock.getContext()).thenReturn((Context) context.arguments().get(0));
            Mockito.when(mock.getId()).thenReturn(VIEW_TAG);
            mock.paymentView = paymentView;
        });
        wrapper = manager.createViewInstance(viewContext);
    }

    @After
    public void teardown() {
        mockedWrapperConstruction.close();
        mockedStaticUiManagerHelper.close();
        mockedStaticArguments.close();
    }

    private KlarnaPaymentEvent dispatchedEvent() {
        ArgumentCaptor<KlarnaPaymentEvent> captor = ArgumentCaptor.forClass(KlarnaPaymentEvent.class);
        Mockito.verify(eventDispatcher).dispatchEvent(captor.capture());
        Assert.assertEquals(VIEW_TAG, captor.getValue().getViewTag());
        return captor.getValue();
    }

    private void assertEmptyEvent(String eventName) {
        KlarnaPaymentEvent event = dispatchedEvent();
        Assert.assertEquals(eventName, event.getEventName());
        Assert.assertEquals(new JavaOnlyMap(), event.getEventData());
    }

    @Test
    public void testReactClassName() {
        Assert.assertEquals("RNKlarnaPaymentView", manager.getName());
        Assert.assertEquals("RNKlarnaPaymentView", KlarnaPaymentViewManager.REACT_CLASS);
    }

    @Test
    public void testExportedEvents() {
        Map<String, Object> events = manager.getExportedCustomDirectEventTypeConstants();

        Assert.assertNotNull(events);
        Assert.assertEquals(new HashSet<>(Arrays.asList(
                "onInitialized",
                "onLoaded",
                "onLoadedPaymentReview",
                "onAuthorized",
                "onReauthorized",
                "onFinalized",
                "onError",
                "onResized"
        )), events.keySet());
        for (Map.Entry<String, Object> event : events.entrySet()) {
            Assert.assertEquals(Collections.singletonMap("registrationName", event.getKey()), event.getValue());
        }
    }

    /* -- Props -- */

    @Test
    public void testSetCategory() {
        manager.setCategory(wrapper, "testCategory");
        Mockito.verify(paymentView).setCategory("testCategory");
    }

    @Test
    public void testSetCategoryChangesTheCategory() {
        Mockito.when(paymentView.getCategory()).thenReturn("oldCategory");

        manager.setCategory(wrapper, "newCategory");

        Mockito.verify(paymentView).setCategory("newCategory");
    }

    @Test
    public void testSetCategoryIgnoresTheSameCategory() {
        Mockito.when(paymentView.getCategory()).thenReturn("testCategory");

        manager.setCategory(wrapper, "testCategory");

        Mockito.verify(paymentView, Mockito.never()).setCategory(Mockito.any());
    }

    @Test
    public void testSetCategoryClearsTheCategoryWhenEmpty() {
        Mockito.when(paymentView.getCategory()).thenReturn("testCategory");

        manager.setCategory(wrapper, "");

        Mockito.verify(paymentView).setCategory(null);
    }

    @Test
    public void testSetCategoryClearsTheCategoryWhenNull() {
        Mockito.when(paymentView.getCategory()).thenReturn("testCategory");

        manager.setCategory(wrapper, null);

        Mockito.verify(paymentView).setCategory(null);
    }

    @Test
    public void testSetCategoryIgnoresEmptyWhenNoCategoryIsSet() {
        Mockito.when(paymentView.getCategory()).thenReturn(null);

        manager.setCategory(wrapper, "");

        Mockito.verify(paymentView, Mockito.never()).setCategory(Mockito.any());
    }

    @Test
    public void testSetReturnUrl() {
        manager.setReturnUrl(wrapper, "testReturnUrl://");
        Mockito.verify(paymentView).setReturnURL("testReturnUrl://");
    }

    @Test
    public void testSetReturnUrlIgnoresTheSameReturnUrl() {
        Mockito.when(paymentView.getReturnURL()).thenReturn("testReturnUrl://");

        manager.setReturnUrl(wrapper, "testReturnUrl://");

        Mockito.verify(paymentView, Mockito.never()).setReturnURL(Mockito.any());
    }

    /* -- Commands -- */

    @Test
    public void testReceiveCommandInitialize() {
        final JavaOnlyArray args = new JavaOnlyArray();
        args.pushString("testToken");
        args.pushString("testReturnUrl");
        manager.receiveCommand(wrapper, COMMAND_INITIALIZE, args);
        Mockito.verify(paymentView).initialize("testToken", "testReturnUrl");
    }

    @Test
    public void testReceiveCommandInitializeWithoutReturnUrl() {
        manager.receiveCommand(wrapper, COMMAND_INITIALIZE, JavaOnlyArray.of("testToken"));
        manager.receiveCommand(wrapper, COMMAND_INITIALIZE, JavaOnlyArray.of("testToken", ""));

        Mockito.verify(paymentView, Mockito.times(2)).initialize("testToken", null);
    }

    @Test
    public void testReceiveCommandInitializeWithoutArgs() {
        manager.receiveCommand(wrapper, COMMAND_INITIALIZE, null);
        manager.receiveCommand(wrapper, COMMAND_INITIALIZE, new JavaOnlyArray());

        Mockito.verify(paymentView, Mockito.never()).initialize(Mockito.any(), Mockito.any());
    }

    @Test
    public void testReceiveCommandLoad() {
        manager.receiveCommand(wrapper, COMMAND_LOAD, null);
        Mockito.verify(wrapper, Mockito.times(1)).load(null);

        final JavaOnlyArray args = new JavaOnlyArray();
        args.pushString("testSessionData");
        manager.receiveCommand(wrapper, COMMAND_LOAD, args);
        Mockito.verify(wrapper, Mockito.times(1)).load("testSessionData");
    }

    @Test
    public void testReceiveCommandLoadPaymentReview() {
        manager.receiveCommand(wrapper, COMMAND_LOAD_PAYMENT_REVIEW, null);
        Mockito.verify(paymentView, Mockito.times(1)).loadPaymentReview();
    }

    @Test
    public void testReceiveCommandAuthorize() {
        manager.receiveCommand(wrapper, COMMAND_AUTHORIZE, null);
        Mockito.verify(paymentView, Mockito.times(1)).authorize(true, null);

        final JavaOnlyArray args = new JavaOnlyArray();
        args.pushBoolean(false);
        args.pushString("testSessionData");
        manager.receiveCommand(wrapper, COMMAND_AUTHORIZE, args);
        Mockito.verify(paymentView, Mockito.times(1)).authorize(false, "testSessionData");
    }

    @Test
    public void testReceiveCommandAuthorizeWithoutSessionData() {
        manager.receiveCommand(wrapper, COMMAND_AUTHORIZE, JavaOnlyArray.of(false));
        Mockito.verify(paymentView, Mockito.times(1)).authorize(false, null);
    }

    @Test
    public void testReceiveCommandReauthorize() {
        manager.receiveCommand(wrapper, COMMAND_REAUTHORIZE, null);
        Mockito.verify(paymentView, Mockito.times(1)).reauthorize(null);

        final JavaOnlyArray args = new JavaOnlyArray();
        args.pushString("testSessionData");
        manager.receiveCommand(wrapper, COMMAND_REAUTHORIZE, args);
        Mockito.verify(paymentView, Mockito.times(1)).reauthorize("testSessionData");
    }

    @Test
    public void testReceiveCommandFinalize() {
        manager.receiveCommand(wrapper, COMMAND_FINALIZE, null);
        Mockito.verify(paymentView, Mockito.times(1)).finalize(null);

        final JavaOnlyArray args = new JavaOnlyArray();
        args.pushString("testSessionData");
        manager.receiveCommand(wrapper, COMMAND_FINALIZE, args);
        Mockito.verify(paymentView, Mockito.times(1)).finalize("testSessionData");
    }

    @Test
    public void testReceiveCommandsSendEmptySessionDataAsNull() {
        manager.receiveCommand(wrapper, COMMAND_LOAD, JavaOnlyArray.of(""));
        manager.receiveCommand(wrapper, COMMAND_AUTHORIZE, JavaOnlyArray.of(true, ""));
        manager.receiveCommand(wrapper, COMMAND_REAUTHORIZE, JavaOnlyArray.of(""));
        manager.receiveCommand(wrapper, COMMAND_FINALIZE, JavaOnlyArray.of(""));

        Mockito.verify(wrapper).load(null);
        Mockito.verify(paymentView).authorize(true, null);
        Mockito.verify(paymentView).reauthorize(null);
        Mockito.verify(paymentView).finalize(null);
    }

    @Test
    public void testReceiveUnknownCommandDoesNothing() {
        manager.receiveCommand(wrapper, "unknown", JavaOnlyArray.of("testSessionData"));

        Mockito.verify(wrapper, Mockito.never()).load(Mockito.any());
        Mockito.verifyNoInteractions(paymentView);
    }

    /* -- Events -- */

    @Test
    public void testOnInitializedSendsEvent() {
        manager.onInitialized(paymentView);

        Mockito.verify(wrapper).requestLayout();
        assertEmptyEvent("onInitialized");
    }

    @Test
    public void testOnLoadedSendsEvent() {
        manager.onLoaded(paymentView);

        Mockito.verify(wrapper).requestLayout();
        assertEmptyEvent("onLoaded");
    }

    @Test
    public void testOnLoadPaymentReviewSendsEvent() {
        manager.onLoadPaymentReview(paymentView, true);

        Mockito.verify(wrapper).requestLayout();
        assertEmptyEvent("onLoadedPaymentReview");
    }

    @Test
    public void testOnAuthorizedSendsEvent() {
        manager.onAuthorized(paymentView, true, "testToken", true);

        Mockito.verify(wrapper).requestLayout();
        KlarnaPaymentEvent event = dispatchedEvent();
        Assert.assertEquals("onAuthorized", event.getEventName());
        ReadableMap data = event.getEventData();
        Assert.assertTrue(data.getBoolean("approved"));
        Assert.assertEquals("testToken", data.getString("authToken"));
        Assert.assertTrue(data.getBoolean("finalizeRequired"));
    }

    @Test
    public void testOnAuthorizedSendsNullValues() {
        manager.onAuthorized(paymentView, false, null, null);

        ReadableMap data = dispatchedEvent().getEventData();
        Assert.assertFalse(data.getBoolean("approved"));
        Assert.assertTrue(data.isNull("authToken"));
        Assert.assertTrue(data.isNull("finalizeRequired"));
    }

    @Test
    public void testOnReauthorizedSendsEvent() {
        manager.onReauthorized(paymentView, true, "testToken");

        Mockito.verify(wrapper).requestLayout();
        KlarnaPaymentEvent event = dispatchedEvent();
        Assert.assertEquals("onReauthorized", event.getEventName());
        Assert.assertEquals(JavaOnlyMap.of("approved", true, "authToken", "testToken"), event.getEventData());
    }

    @Test
    public void testOnFinalizedSendsEvent() {
        manager.onFinalized(paymentView, false, null);

        Mockito.verify(wrapper).requestLayout();
        KlarnaPaymentEvent event = dispatchedEvent();
        Assert.assertEquals("onFinalized", event.getEventName());
        Assert.assertEquals(JavaOnlyMap.of("approved", false, "authToken", null), event.getEventData());
    }

    @Test
    public void testOnErrorOccurredSendsEvent() {
        KlarnaPaymentsSDKError error = new KlarnaPaymentsSDKError(
                "testName", "testMessage", true, "testAction", null, "testSessionId");

        manager.onErrorOccurred(paymentView, error);

        Mockito.verify(wrapper).requestLayout();
        KlarnaPaymentEvent event = dispatchedEvent();
        Assert.assertEquals("onError", event.getEventName());
        Assert.assertEquals(manager.buildErrorMap(error), event.getEventData().getMap("error"));
    }

    @Test
    public void testOnResizedSendsTheHeightAsString() {
        manager.onResized(wrapper, 120);

        Mockito.verify(wrapper, Mockito.never()).requestLayout();
        KlarnaPaymentEvent event = dispatchedEvent();
        Assert.assertEquals("onResized", event.getEventName());
        Assert.assertEquals(JavaOnlyMap.of("height", "120"), event.getEventData());
    }

    @Test
    public void testEventsForAnUnknownPaymentViewAreDropped() {
        KlarnaPaymentView otherPaymentView = Mockito.mock(KlarnaPaymentView.class);

        manager.onLoaded(otherPaymentView);

        Mockito.verify(wrapper, Mockito.never()).requestLayout();
        Mockito.verifyNoInteractions(eventDispatcher);
    }

    @Test
    public void testEventsAreDroppedWithoutAnEventDispatcher() {
        mockedStaticUiManagerHelper.when(() -> UIManagerHelper.getEventDispatcherForReactTag(Mockito.any(), Mockito.anyInt()))
                .thenReturn(null);

        manager.onLoaded(paymentView);

        Mockito.verifyNoInteractions(eventDispatcher);
    }

    @Test
    public void testEventsAreSentThroughTheViewsOwnReactContext() {
        // On the old architecture, RN keeps view managers across JS reloads, so each view must use
        // the React context it was created with.
        EventDispatcher otherEventDispatcher = Mockito.mock(EventDispatcher.class);
        mockedStaticUiManagerHelper.when(() -> UIManagerHelper.getEventDispatcherForReactTag(Mockito.any(), Mockito.anyInt()))
                .thenReturn(otherEventDispatcher);
        mockedStaticUiManagerHelper.when(() -> UIManagerHelper.getEventDispatcherForReactTag(Mockito.eq(viewContext), Mockito.anyInt()))
                .thenReturn(eventDispatcher);

        manager.onInitialized(paymentView);

        Assert.assertEquals("onInitialized", dispatchedEvent().getEventName());
        Mockito.verifyNoInteractions(otherEventDispatcher);
    }

    /* -- Error map -- */

    @Test
    public void testErrorMapFieldsAndValues() {
        KlarnaPaymentsSDKError error = new KlarnaPaymentsSDKError(
                "testName",
                "testMessage",
                false,
                "testAction",
                Collections.singletonList("testInvalidField"),
                "testSessionId"
        );

        ReadableMap map = manager.buildErrorMap(error);

        Assert.assertEquals("testName", map.getString("name"));
        Assert.assertEquals("testMessage", map.getString("message"));
        Assert.assertFalse(map.getBoolean("isFatal"));
        Assert.assertEquals("testAction", map.getString("action"));

        ReadableArray invalidFields = map.getArray("invalidFields");
        Assert.assertNotNull(invalidFields);
        Assert.assertEquals(1, invalidFields.size());
        Assert.assertEquals("testInvalidField", invalidFields.getString(0));

        Assert.assertEquals("testSessionId", map.getString("sessionId"));
    }

    @Test
    public void testErrorMapWithoutOptionalValues() {
        KlarnaPaymentsSDKError error = new KlarnaPaymentsSDKError(
                "testName", "testMessage", true, null, null, null);

        ReadableMap map = manager.buildErrorMap(error);

        Assert.assertTrue(map.getBoolean("isFatal"));
        Assert.assertTrue(map.isNull("action"));
        Assert.assertTrue(map.isNull("sessionId"));
        ReadableArray invalidFields = map.getArray("invalidFields");
        Assert.assertNotNull(invalidFields);
        Assert.assertEquals(0, invalidFields.size());
    }
}
