package com.dayooni.dayooni_app

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val channelName = "com.dayooni.dayooni_app/widget"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            channelName
        ).setMethodCallHandler { call, _ ->
            if (call.method == "updateWidget") {
                val args = call.arguments as? Map<String, String> ?: emptyMap()
                args.forEach { (key, value) ->
                    WidgetData.save(applicationContext, key, value)
                }
                WidgetData.updateWidget(applicationContext)
            }
        }
    }
}
