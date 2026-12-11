package com.klarna.mobile.sdk.reactnative.signin;

import com.facebook.react.bridge.Promise;
import com.facebook.react.bridge.ReactApplicationContext;
import com.klarna.mobile.sdk.api.signin.KlarnaSignInSDK;

import org.junit.Before;
import org.junit.Test;
import org.junit.runner.RunWith;
import org.mockito.Mockito;
import org.mockito.junit.MockitoJUnitRunner;

import java.lang.reflect.Field;
import java.util.HashMap;

import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.nullable;

@RunWith(MockitoJUnitRunner.class)
public class KlarnaSignInModuleImplTest {

    private static final String INSTANCE_ID = "instance-id";

    private KlarnaSignInModuleImpl module;
    private KlarnaSignInSDK sdkInstance;
    private Promise promise;

    @SuppressWarnings("unchecked")
    @Before
    public void setup() throws Exception {
        module = new KlarnaSignInModuleImpl(Mockito.mock(ReactApplicationContext.class));
        sdkInstance = Mockito.mock(KlarnaSignInSDK.class);
        promise = Mockito.mock(Promise.class);

        Field field = KlarnaSignInModuleImpl.class.getDeclaredField("signInSDKMap");
        field.setAccessible(true);
        HashMap<String, KlarnaSignInData> map = (HashMap<String, KlarnaSignInData>) field.get(module);
        map.put(INSTANCE_ID, new KlarnaSignInData(INSTANCE_ID, sdkInstance));
    }

    @Test
    public void signIn_withNullRedirectUrl_callsTheSignInWithoutRedirectUrl() {
        module.signIn(INSTANCE_ID, "client", "openid", "SE", "en-SE", null, "tok-123", promise);

        Mockito.verify(sdkInstance).signIn("client", "openid", "SE", "en-SE", "tok-123");
        Mockito.verify(sdkInstance, Mockito.never()).signIn(
                anyString(), anyString(), anyString(), nullable(String.class), nullable(String.class), anyString());
        Mockito.verifyNoInteractions(promise);
    }

    @Test
    public void signIn_withRedirectUrl_callsTheSignInWithRedirectUrl() {
        module.signIn(INSTANCE_ID, "client", "openid", "SE", "en-SE", "my-app://redirect", null, promise);

        Mockito.verify(sdkInstance).signIn("client", "openid", "SE", "en-SE", null, "my-app://redirect");
        Mockito.verify(sdkInstance, Mockito.never()).signIn(
                anyString(), anyString(), anyString(), nullable(String.class), nullable(String.class));
        Mockito.verifyNoInteractions(promise);
    }

    @Test
    public void signIn_withUnknownInstance_rejects() {
        module.signIn("unknown", "client", "openid", "SE", "en-SE", "my-app://redirect", null, promise);

        Mockito.verify(promise).reject(Mockito.eq(KlarnaSignInModuleImpl.SIGN_IN_SDK_NOT_INITIALIZED), anyString());
        Mockito.verifyNoInteractions(sdkInstance);
    }
}
