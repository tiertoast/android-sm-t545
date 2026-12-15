// SPDX-License-Identifier: Apache-2.0
package org.t545.spen;

import static android.view.WindowManager.ScreenshotSource.SCREENSHOT_KEY_OTHER;
import static android.view.WindowManager.TAKE_SCREENSHOT_FULLSCREEN;

import android.content.Context;
import android.hardware.input.InputManager;
import android.media.AudioManager;
import android.os.Handler;
import android.os.Looper;
import android.os.RemoteException;
import android.os.ServiceManager;
import android.os.SystemClock;
import android.os.UserHandle;
import android.provider.Settings;
import android.util.Log;
import android.view.InputDevice;
import android.view.KeyCharacterMap;
import android.view.KeyEvent;

import com.android.internal.os.DeviceKeyHandler;
import com.android.internal.statusbar.IStatusBarService;
import com.android.internal.util.ScreenshotHelper;

/**
 * Loaded by PhoneWindowManager in system_server. The S Pen side button reaches the policy as
 * KEYCODE_STYLUS_BUTTON_PRIMARY (w9019 BTN_STYLUS via Generic.kl). With the default action the
 * event goes on unchanged; otherwise the press and release are consumed and the action runs once.
 */
public class KeyHandler implements DeviceKeyHandler {
    private static final String TAG = "T545SPen";

    private final Context mContext;
    private final Handler mHandler = new Handler(Looper.getMainLooper());
    private ScreenshotHelper mScreenshotHelper;

    public KeyHandler(Context context) {
        mContext = context;
    }

    @Override
    public KeyEvent handleKeyEvent(KeyEvent event) {
        if (event.getKeyCode() != KeyEvent.KEYCODE_STYLUS_BUTTON_PRIMARY) {
            return event;
        }
        final int action = Settings.Secure.getIntForUser(mContext.getContentResolver(),
                SPenSettings.KEY_BUTTON_ACTION, SPenSettings.ACTION_APPS, UserHandle.USER_CURRENT);
        if (action == SPenSettings.ACTION_APPS) {
            return event;
        }
        if (event.getAction() == KeyEvent.ACTION_DOWN && event.getRepeatCount() == 0) {
            // Called on the input dispatcher thread: run the action elsewhere.
            mHandler.post(() -> runAction(action));
        }
        return null;
    }

    private void runAction(int action) {
        try {
            switch (action) {
                case SPenSettings.ACTION_SCREENSHOT:
                    if (mScreenshotHelper == null) {
                        mScreenshotHelper = new ScreenshotHelper(mContext);
                    }
                    mScreenshotHelper.takeScreenshot(TAKE_SCREENSHOT_FULLSCREEN,
                            SCREENSHOT_KEY_OTHER, mHandler, null);
                    break;
                case SPenSettings.ACTION_BACK:
                    injectKey(KeyEvent.KEYCODE_BACK);
                    break;
                case SPenSettings.ACTION_HOME:
                    injectKey(KeyEvent.KEYCODE_HOME);
                    break;
                case SPenSettings.ACTION_RECENTS:
                    injectKey(KeyEvent.KEYCODE_APP_SWITCH);
                    break;
                case SPenSettings.ACTION_NOTIFICATIONS:
                    toggleNotificationPanel();
                    break;
                case SPenSettings.ACTION_ASSISTANT:
                    injectKey(KeyEvent.KEYCODE_ASSIST);
                    break;
                case SPenSettings.ACTION_PLAY_PAUSE:
                    dispatchMediaKey(KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE);
                    break;
                default:
                    Log.w(TAG, "Unknown action " + action);
            }
        } catch (RuntimeException e) {
            Log.w(TAG, "Action " + action + " failed", e);
        }
    }

    // Same as PhoneWindowManager.triggerVirtualKeypress: the injected key goes through the
    // normal policy, so Home, Back, recents and the assistant behave as with the hardware keys.
    private void injectKey(int keyCode) {
        final long now = SystemClock.uptimeMillis();
        final KeyEvent down = new KeyEvent(now, now, KeyEvent.ACTION_DOWN, keyCode, 0, 0,
                KeyCharacterMap.VIRTUAL_KEYBOARD, 0, KeyEvent.FLAG_FROM_SYSTEM,
                InputDevice.SOURCE_KEYBOARD);
        final KeyEvent up = KeyEvent.changeAction(down, KeyEvent.ACTION_UP);
        final InputManager im = mContext.getSystemService(InputManager.class);
        im.injectInputEvent(down, InputManager.INJECT_INPUT_EVENT_MODE_ASYNC);
        im.injectInputEvent(up, InputManager.INJECT_INPUT_EVENT_MODE_ASYNC);
    }

    private void dispatchMediaKey(int keyCode) {
        final long now = SystemClock.uptimeMillis();
        final KeyEvent down = new KeyEvent(now, now, KeyEvent.ACTION_DOWN, keyCode, 0);
        final AudioManager am = mContext.getSystemService(AudioManager.class);
        am.dispatchMediaKeyEvent(down);
        am.dispatchMediaKeyEvent(KeyEvent.changeAction(down, KeyEvent.ACTION_UP));
    }

    private void toggleNotificationPanel() {
        final IStatusBarService statusBar = IStatusBarService.Stub.asInterface(
                ServiceManager.getService(Context.STATUS_BAR_SERVICE));
        if (statusBar == null) {
            return;
        }
        try {
            statusBar.togglePanel();
        } catch (RemoteException e) {
            Log.w(TAG, "togglePanel failed", e);
        }
    }
}
