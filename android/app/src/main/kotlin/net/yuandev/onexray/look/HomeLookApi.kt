package net.yuandev.onexray.look

import android.content.Context
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import net.yuandev.onexray.widget.TrafficWidgetProvider

/** The app's look outside the app: widgets and the launcher icon. */
class HomeLookApi(private val context: Context) : MethodChannel.MethodCallHandler {
    fun attach(messenger: BinaryMessenger) =
        MethodChannel(messenger, "romath/home_look").setMethodCallHandler(this)

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "widgets" -> TrafficWidgetProvider.requestRefresh(context)
            "icon" -> (call.arguments as? String)?.let { LauncherIcons.want(context, it) }
            else -> return result.notImplemented()
        }
        result.success(null)
    }
}
