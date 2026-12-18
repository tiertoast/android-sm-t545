// SPDX-License-Identifier: Apache-2.0
package org.t545.spen;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.net.LocalSocket;
import android.net.LocalSocketAddress;
import android.util.Log;

import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;

/**
 * Enlarges the logd ring buffers at boot. On a non-debuggable build logd ignores ro.logd.size and
 * persist.logd.size and keeps 256 KiB per buffer, a few minutes on this device. This app runs as
 * the system uid in system_app, which sepolicy allows to send control commands to logd
 * (control_logd), the same "setLogSize" command that `logcat -G` sends.
 */
public class LogBufferReceiver extends BroadcastReceiver {
    private static final String TAG = "T545Logs";

    // log_id_t: main 0, radio 1, events 2, system 3, crash 4, stats 5, security 6, kernel 7
    private static final int[][] SIZES = {
        {0, 8 << 20},
        {2, 1 << 20},
        {3, 4 << 20},
        {4, 1 << 20},
        {7, 4 << 20},
    };

    @Override
    public void onReceive(Context context, Intent intent) {
        final String action = intent.getAction();
        if (!Intent.ACTION_LOCKED_BOOT_COMPLETED.equals(action)
                && !Intent.ACTION_BOOT_COMPLETED.equals(action)) {
            return;
        }
        final PendingResult result = goAsync();
        new Thread(() -> {
            try {
                for (int[] entry : SIZES) {
                    setLogSize(entry[0], entry[1]);
                }
            } finally {
                result.finish();
            }
        }, TAG).start();
    }

    private static void setLogSize(int logId, int bytes) {
        try (LocalSocket socket = new LocalSocket()) {
            socket.connect(new LocalSocketAddress("logd", LocalSocketAddress.Namespace.RESERVED));
            final OutputStream out = socket.getOutputStream();
            out.write(("setLogSize " + logId + " " + bytes + "\0")
                    .getBytes(StandardCharsets.US_ASCII));
            out.flush();
            final InputStream in = socket.getInputStream();
            final byte[] reply = new byte[64];
            final int n = in.read(reply);
            final String answer = n > 0
                    ? new String(reply, 0, n, StandardCharsets.US_ASCII).trim() : "no reply";
            Log.i(TAG, "log " + logId + " -> " + bytes + ": " + answer);
        } catch (IOException e) {
            Log.w(TAG, "setLogSize " + logId + " failed", e);
        }
    }
}
