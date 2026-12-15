// SPDX-License-Identifier: Apache-2.0
package org.t545.spen;

/** Shared between the settings page (app process) and KeyHandler (system_server). */
final class SPenSettings {
    /** Settings.Secure key holding one of the ACTION_* values, per user. */
    static final String KEY_BUTTON_ACTION = "t545_spen_button_action";

    static final int ACTION_APPS = 0;
    static final int ACTION_SCREENSHOT = 1;
    static final int ACTION_BACK = 2;
    static final int ACTION_HOME = 3;
    static final int ACTION_RECENTS = 4;
    static final int ACTION_NOTIFICATIONS = 5;
    static final int ACTION_ASSISTANT = 6;
    static final int ACTION_PLAY_PAUSE = 7;

    private SPenSettings() {}
}
