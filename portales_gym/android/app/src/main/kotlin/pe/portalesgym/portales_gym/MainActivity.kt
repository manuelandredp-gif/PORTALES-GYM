package pe.portalesgym.portales_gym

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.content.Intent
import android.net.Uri
import android.content.ActivityNotFoundException

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pe.portalesgym/external_tutorial")
            .setMethodCallHandler { call, result ->
                if (call.method != "open") { result.notImplemented(); return@setMethodCallHandler }
                val uri = (call.arguments as? String)?.let { Uri.parse(it) }
                val valid = uri != null && uri.scheme == "https" && uri.port == -1 &&
                    uri.userInfo == null && ((uri.host in setOf("www.youtube.com", "youtube.com") &&
                    uri.path == "/watch" && uri.getQueryParameter("v")?.matches(Regex("[A-Za-z0-9_-]{11}")) == true) ||
                    (uri.host == "youtu.be" && uri.pathSegments.size == 1 && uri.pathSegments[0].matches(Regex("[A-Za-z0-9_-]{11}"))))
                if (!valid) { result.success(false); return@setMethodCallHandler }
                try { startActivity(Intent(Intent.ACTION_VIEW, uri)); result.success(true) }
                catch (_: ActivityNotFoundException) { result.success(false) }
                catch (_: SecurityException) { result.success(false) }
            }
    }
}
