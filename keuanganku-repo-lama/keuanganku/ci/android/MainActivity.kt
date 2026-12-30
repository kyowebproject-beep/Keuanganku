package com.kyoweb.keuanganku

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.os.Bundle
import android.util.Base64
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.SecureRandom
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.PBEKeySpec

class MainActivity : FlutterFragmentActivity() {
    private var channel: MethodChannel? = null
    private var add = false
    private val lock by lazy { getSharedPreferences("lock", MODE_PRIVATE) }

    override fun onCreate(savedInstanceState: Bundle?) {
        add = savedInstanceState == null && intent?.getBooleanExtra("add", false) == true
        super.onCreate(savedInstanceState)
        secure()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (intent.getBooleanExtra("add", false)) channel?.invokeMethod("add", null)
    }

    private fun secure() {
        if (lock.contains("hash")) window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        else window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
    }

    private fun hash(pin: String, salt: ByteArray): String {
        val spec = PBEKeySpec(pin.toCharArray(), salt, 20000, 256)
        val bytes = SecretKeyFactory.getInstance("PBKDF2WithHmacSHA1").generateSecret(spec).encoded
        return Base64.encodeToString(bytes, Base64.NO_WRAP)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "keuanganku/native")
        channel!!.setMethodCallHandler { call, result ->
            when (call.method) {
                "hasPin" -> result.success(lock.contains("hash"))
                "setPin" -> {
                    val pin = call.arguments as String?
                    if (pin == null) lock.edit().clear().commit()
                    else {
                        val salt = ByteArray(16).also { SecureRandom().nextBytes(it) }
                        lock.edit().putString("salt", Base64.encodeToString(salt, Base64.NO_WRAP))
                            .putString("hash", hash(pin, salt)).commit()
                    }
                    secure()
                    result.success(null)
                }
                "checkPin" -> {
                    val salt = Base64.decode(lock.getString("salt", ""), Base64.NO_WRAP)
                    result.success(salt.isNotEmpty() && hash(call.arguments as String, salt) == lock.getString("hash", null))
                }
                "widget" -> {
                    val edit = getSharedPreferences("widget", MODE_PRIVATE).edit()
                    for (k in listOf("balance", "spent", "zero", "date")) edit.putString(k, call.argument<String>(k))
                    edit.commit()
                    val manager = AppWidgetManager.getInstance(this)
                    val ids = manager.getAppWidgetIds(ComponentName(this, BalanceWidget::class.java))
                    BalanceWidget.draw(this, manager, ids)
                    result.success(null)
                }
                "takeAdd" -> {
                    result.success(add)
                    add = false
                }
                else -> result.notImplemented()
            }
        }
    }
}
