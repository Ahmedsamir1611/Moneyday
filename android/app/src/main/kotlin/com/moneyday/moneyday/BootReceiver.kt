package com.moneyday.moneyday

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * The phone restarted. If automation was on before it did, the reader comes
 * back without him opening the app.
 *
 * This is also the one place Android 14 lets a dataSync service start from the
 * background: a broadcast the system itself sends. The service refuses to start
 * when the app is not exempt from battery optimisation, and the page says so.
 */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        if (action != Intent.ACTION_BOOT_COMPLETED &&
            action != Intent.ACTION_MY_PACKAGE_REPLACED &&
            action != "android.intent.action.QUICKBOOT_POWERON" &&
            action != "com.htc.intent.action.QUICKBOOT_POWERON"
        ) return
        if (!SmsService.isArmed(context)) return
        SmsService.start(context)
    }
}
