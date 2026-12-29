package com.klarna.mobile.sdk.reactnative.klarnanetwork.messaging

import android.view.Choreographer
import android.widget.FrameLayout
import com.facebook.react.bridge.Arguments
import com.facebook.react.bridge.JavaOnlyMap
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.mockito.MockedStatic
import org.mockito.Mockito

class KlarnaMessagingPlacementViewManagerTest {

    private lateinit var manager: KlarnaMessagingPlacementViewManager
    private lateinit var mockedArguments: MockedStatic<Arguments>
    private lateinit var mockedChoreographer: MockedStatic<Choreographer>
    private lateinit var choreographer: Choreographer

    @Before
    fun setUp() {
        manager = KlarnaMessagingPlacementViewManager()
        mockedArguments = Mockito.mockStatic(Arguments::class.java)
        mockedArguments.`when`<JavaOnlyMap> { Arguments.createMap() }
            .thenAnswer { JavaOnlyMap() }
        // Prop setters schedule a recreate on the next frame. The frame never
        // runs here, so the tests only see what the setters stored.
        choreographer = Mockito.mock(Choreographer::class.java)
        mockedChoreographer = Mockito.mockStatic(Choreographer::class.java)
        mockedChoreographer.`when`<Choreographer> { Choreographer.getInstance() }
            .thenReturn(choreographer)
    }

    @After
    fun tearDown() {
        mockedChoreographer.close()
        mockedArguments.close()
    }

    // MARK: - getName

    @Test
    fun getName_returnsCorrectReactClass() {
        assertEquals("RNKlarnaMessagingPlacementView", manager.name)
    }

    // MARK: - onDropViewInstance

    // If React Native recycles the view, the next mount must start without the
    // previous placement still attached.
    @Test
    fun onDropViewInstance_removesAllChildren() {
        val view = Mockito.mock(FrameLayout::class.java)

        manager.onDropViewInstance(view)

        Mockito.verify(view).removeAllViews()
    }

    @Test
    fun onDropViewInstance_clearsStyleProps() {
        val view = Mockito.mock(FrameLayout::class.java)
        manager.setFontFamily(view, "Pacifico")

        manager.onDropViewInstance(view)

        assertNull(manager.viewToStyle[view])
    }

    // MARK: - Style props

    @Test
    fun styleSetters_storeEveryValue() {
        val view = Mockito.mock(FrameLayout::class.java)

        manager.setTextAlignment(view, "center")
        manager.setBadgeAlignment(view, "startOfText")
        manager.setFontFamily(view, "Pacifico")
        manager.setFontSize(view, 16f)
        manager.setTextColor(view, 0xFF336699.toInt())

        assertEquals(
            StyleProps(
                textAlignment = "center",
                badgeAlignment = "startOfText",
                fontFamily = "Pacifico",
                fontSize = 16f,
                textColor = 0xFF336699.toInt(),
            ),
            manager.viewToStyle[view]
        )
    }

    @Test
    fun styleSetter_keepsTheOtherValues() {
        val view = Mockito.mock(FrameLayout::class.java)
        manager.setFontFamily(view, "Pacifico")
        manager.setFontSize(view, 16f)

        manager.setFontSize(view, 20f)

        assertEquals(StyleProps(fontFamily = "Pacifico", fontSize = 20f), manager.viewToStyle[view])
    }

    @Test
    fun styleSetters_withNull_clearTheValue() {
        val view = Mockito.mock(FrameLayout::class.java)
        manager.setTextAlignment(view, "end")
        manager.setTextColor(view, 0xFF000000.toInt())

        manager.setTextAlignment(view, null)
        manager.setTextColor(view, null)

        assertEquals(StyleProps(), manager.viewToStyle[view])
    }

    @Test
    fun styleProps_areKeptPerView() {
        val first = Mockito.mock(FrameLayout::class.java)
        val second = Mockito.mock(FrameLayout::class.java)

        manager.setFontFamily(first, "Pacifico")
        manager.setFontFamily(second, "Roboto")

        assertEquals("Pacifico", manager.viewToStyle[first]?.fontFamily)
        assertEquals("Roboto", manager.viewToStyle[second]?.fontFamily)
    }

    @Test
    fun styleSetters_scheduleOneRecreatePerFrame() {
        val view = Mockito.mock(FrameLayout::class.java)

        manager.setTextAlignment(view, "center")
        manager.setBadgeAlignment(view, "end")
        manager.setFontFamily(view, "Pacifico")
        manager.setFontSize(view, 16f)
        manager.setTextColor(view, 0xFF336699.toInt())

        Mockito.verify(choreographer, Mockito.times(1)).postFrameCallback(Mockito.any())
    }

    @Test
    fun eachStyleSetter_schedulesARecreate() {
        val setters = listOf<(FrameLayout) -> Unit>(
            { manager.setTextAlignment(it, "center") },
            { manager.setBadgeAlignment(it, "end") },
            { manager.setFontFamily(it, "Pacifico") },
            { manager.setFontSize(it, 16f) },
            { manager.setTextColor(it, 0xFF336699.toInt()) },
        )

        setters.forEach { it(Mockito.mock(FrameLayout::class.java)) }

        Mockito.verify(choreographer, Mockito.times(setters.size)).postFrameCallback(Mockito.any())
    }

    // MARK: - getExportedCustomDirectEventTypeConstants

    @Test
    fun eventConstants_containsOnError() {
        val constants = manager.exportedCustomDirectEventTypeConstants
        assertNotNull(constants)
        assertTrue(constants!!.containsKey("onError"))
    }

    @Test
    fun eventConstants_containsOnResized() {
        val constants = manager.exportedCustomDirectEventTypeConstants
        assertNotNull(constants)
        assertTrue(constants!!.containsKey("onResized"))
    }

    @Test
    fun eventConstants_onErrorRegistrationName() {
        val constants = manager.exportedCustomDirectEventTypeConstants!!
        @Suppress("UNCHECKED_CAST")
        val onError = constants["onError"] as Map<String, Any>
        assertEquals("onError", onError["registrationName"])
    }

    @Test
    fun eventConstants_onResizedRegistrationName() {
        val constants = manager.exportedCustomDirectEventTypeConstants!!
        @Suppress("UNCHECKED_CAST")
        val onResized = constants["onResized"] as Map<String, Any>
        assertEquals("onResized", onResized["registrationName"])
    }

    @Test
    fun eventConstants_hasExactlyTwoEntries() {
        val constants = manager.exportedCustomDirectEventTypeConstants!!
        assertEquals(2, constants.size)
    }
}
