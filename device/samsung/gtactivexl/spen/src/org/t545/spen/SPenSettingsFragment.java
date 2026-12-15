// SPDX-License-Identifier: Apache-2.0
package org.t545.spen;

import android.os.Bundle;
import android.provider.Settings;

import androidx.preference.ListPreference;

import com.android.settingslib.widget.SettingsBasePreferenceFragment;

/** The choice lives in Settings.Secure so the key handler in system_server can read it. */
public class SPenSettingsFragment extends SettingsBasePreferenceFragment {
    private static final String PREF_BUTTON_ACTION = "spen_button_action";

    @Override
    public void onCreatePreferences(Bundle savedInstanceState, String rootKey) {
        setPreferencesFromResource(R.xml.spen_settings, rootKey);

        final ListPreference action = findPreference(PREF_BUTTON_ACTION);
        action.setValue(String.valueOf(Settings.Secure.getInt(
                requireContext().getContentResolver(), SPenSettings.KEY_BUTTON_ACTION,
                SPenSettings.ACTION_APPS)));
        action.setOnPreferenceChangeListener((preference, newValue) ->
                Settings.Secure.putInt(requireContext().getContentResolver(),
                        SPenSettings.KEY_BUTTON_ACTION, Integer.parseInt((String) newValue)));
    }
}
