package com.klarna.mobile.sdk.reactnative.common.event;

import com.facebook.react.bridge.WritableMap;

/**
 * Lets tests in other packages read the payload of a {@link ComponentEvent}, which is protected.
 */
public final class ComponentEventData {

    private ComponentEventData() {
    }

    public static WritableMap of(ComponentEvent event) {
        return event.getEventData();
    }
}
