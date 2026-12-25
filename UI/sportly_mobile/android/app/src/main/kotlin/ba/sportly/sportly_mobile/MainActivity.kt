package ba.sportly.sportly_mobile

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    private val pickPhoto = 501

    private val checkout by lazy { getSharedPreferences("sportly_checkout", MODE_PRIVATE) }
    private var paymentChannel: MethodChannel? = null

    // A deep link can only request a status check, never trigger a charge.
    private fun receiveReturn(intent: Intent?) {
        if (intent?.action != Intent.ACTION_VIEW) return
        val event = when (intent.dataString) {
            "sportly://paypal/return" -> "return"
            "sportly://paypal/cancel" -> "cancel"
            else -> return
        }
        checkout.edit().putString("event", event).apply()
        paymentChannel?.invokeMethod("changed", null)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        receiveReturn(intent)
    }

    private fun setupPayments(engine: FlutterEngine) {
        receiveReturn(intent)
        paymentChannel = MethodChannel(engine.dartExecutor.binaryMessenger, "sportly/paypal").also { channel ->
            channel.setMethodCallHandler { call, result ->
                val owner = call.argument<String>("owner")
                val key = "booking:" + owner
                when (call.method) {
                    "pending" -> result.success(checkout.getInt(key, 0))
                    "event" -> {
                        result.success(checkout.getString("event", null))
                        checkout.edit().remove("event").apply()
                    }
                    "clear" -> {
                        if (checkout.getInt(key, 0) == call.argument<Int>("id")) {
                            checkout.edit().remove(key).apply()
                        }
                        result.success(null)
                    }
                    "open" -> {
                        val url = android.net.Uri.parse(call.argument<String>("url") ?: "")
                        val id = call.argument<Int>("id") ?: 0
                        if (url.scheme != "https" || url.encodedAuthority !in
                            setOf("www.sandbox.paypal.com", "sandbox.paypal.com") || id <= 0 || owner.isNullOrEmpty()) {
                            result.error("invalid", "Neispravna adresa PayPal Sandboxa.", null)
                        } else {
                            try {
                                checkout.edit().putInt(key, id).remove("event").apply()
                                startActivity(Intent(Intent.ACTION_VIEW, url).addCategory(Intent.CATEGORY_BROWSABLE))
                                result.success(null)
                            } catch (e: android.content.ActivityNotFoundException) {
                                result.error("browser", "Na emulatoru nema preglednika za PayPal.", null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        setupPayments(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "sportly/profile")
            .setMethodCallHandler { call, result ->
                when {
                    call.method != "pick" -> result.notImplemented()
                    pending != null -> result.error("busy", "Izbor fotografije je već otvoren.", null)
                    else -> {
                        pending = result
                        val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "image/*"
                            putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("image/jpeg", "image/png"))
                        }
                        try {
                            startActivityForResult(intent, pickPhoto)
                        } catch (ex: android.content.ActivityNotFoundException) {
                            pending = null
                            result.error("missing", "Nema aplikacije za izbor fotografije.", null)
                        }
                    }
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != pickPhoto) return
        val reply = pending ?: return
        pending = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            reply.success(null)
            return
        }
        Thread {
            try {
                val bytes = requireNotNull(contentResolver.openInputStream(uri)).use { input ->
                    val out = ByteArrayOutputStream()
                    val buffer = ByteArray(8192)
                    while (true) {
                        val read = input.read(buffer)
                        if (read < 0) break
                        require(out.size() + read <= 5 * 1024 * 1024)
                        out.write(buffer, 0, read)
                    }
                    out.toByteArray()
                }
                runOnUiThread { reply.success(bytes) }
            } catch (ex: Exception) {
                runOnUiThread { reply.error("file", "Odaberite dostupnu JPEG ili PNG sliku do 5 MB.", null) }
            }
        }.start()
    }
}
