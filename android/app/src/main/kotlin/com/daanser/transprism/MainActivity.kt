package com.daanser.transprism

import android.app.AppOpsManager
import android.app.NotificationManager
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.Process
import android.provider.MediaStore
import android.provider.Settings
import android.util.Log
import androidx.core.app.NotificationManagerCompat
import com.daanser.transprism.widget.MedsWidgetActions
import com.daanser.transprism.widget.MedsWidgetDiag
import com.daanser.transprism.widget.MedsWidgetUpdater
import com.daanser.transprism.widget.MediumMedsWidgetReceiver
import com.daanser.transprism.widget.SmallMedsWidgetReceiver
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream

class MainActivity : FlutterActivity() {

    private companion object {
        const val TAG = "TP-Widget"

        const val CHANNEL_GALLERY = "com.daanser.transprism/gallery_saver"

        /** 桌面用药小组件 → App 的动作通道 */
        const val CHANNEL_WIDGET = "com.daanser.transprism/widget_action"

        /** Dart 主动拉取「冷启动时的待处理动作」 */
        const val M_GET_LAUNCH_ACTION = "getLaunchAction"

        /** Dart 打卡完成后请求刷新桌面卡片 */
        const val M_REFRESH_WIDGETS = "refreshWidgets"

        /** 热启动时由原生主动推送动作给 Dart */
        const val M_ON_WIDGET_ACTION = "onWidgetAction"

        /** Dart 侧「我的 → 添加到主屏幕」请求 pin 小组件（Android 8+） */
        const val M_PIN_WIDGET = "pinMedsWidget"

        /** 查询本机是否支持 requestPinAppWidget（Android 8+ 且 Launcher 实现） */
        const val M_CAN_PIN_WIDGET = "canPinMedsWidget"

        /** 读取「小组件点击是否送达」诊断（澎湃 OS 间歇性点击失效的定性手段） */
        const val M_GET_CLICK_DIAG = "getWidgetClickDiag"

        /** pin 尺寸参数值 */
        const val SIZE_MEDIUM = "medium"
        const val SIZE_SMALL = "small"

        /** OEM 权限通道（多厂商通知渠道 / 自启动 / 后台弹出界面检测与跳转） */
        const val CHANNEL_OEM_PERM = "com.daanser.transprism/oem_permissions"
        const val M_GET_OEM_BRAND = "getOemBrand"
        const val M_IS_MIUI_FAMILY = "isMiuiFamily"
        const val M_CHANNEL_HEALTHY = "isNotificationChannelHealthy"
        const val M_OPEN_CHANNEL_SETTINGS = "openNotificationChannelSettings"
        const val M_OPEN_AUTOSTART = "openAutoStartSettings"
        const val M_BG_POPUP_ALLOWED = "isBackgroundPopupAllowed"
        const val M_OPEN_BG_POPUP = "openBackgroundPopupSettings"

        /**
         * 小米「后台弹出界面」对应的 AppOps op 号。
         * 未在 `AppOpsManager` 中公开，社区实测值为 10021
         * （见小米《后台弹出页面权限管理说明》对应的权限项）。
         */
        const val OP_BACKGROUND_START_ACTIVITY = 10021
    }

    private var widgetChannel: MethodChannel? = null

    /**
     * 冷启动时 MethodChannel 尚未建立，先把动作暂存，
     * 等 Dart 侧 `getLaunchAction` 主动来取（取完即清，避免重复执行）。
     */
    private var pendingWidgetAction: Map<String, String?>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // ── 相册保存（既有实现，行为未改动） ──
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_GALLERY)
            .setMethodCallHandler { call, result ->
                if (call.method == "saveImage") {
                    val filePath = call.argument<String>("filePath")
                    if (filePath != null) {
                        try {
                            saveImageToGallery(filePath)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("SAVE_FAILED", e.message, null)
                        }
                    } else {
                        result.error("INVALID_ARG", "filePath is null", null)
                    }
                } else {
                    result.notImplemented()
                }
            }

        // ── 桌面用药小组件动作（新增） ──
        widgetChannel =
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_WIDGET).apply {
                setMethodCallHandler { call, result ->
                    when (call.method) {
                        M_GET_LAUNCH_ACTION -> {
                            val action = pendingWidgetAction ?: widgetActionFrom(intent)
                            pendingWidgetAction = null
                            result.success(action)
                        }

                        M_REFRESH_WIDGETS -> {
                            // 尾沿去抖：多个触发源（回前台 / 打卡完成）在同一瞬间
                            // 撞车时只渲染一次，且渲染的一定是**最后**那次的库状态。
                            // 详见 MedsWidgetUpdater 的类注释。
                            MedsWidgetUpdater.requestRefresh(applicationContext)
                            result.success(true)
                        }

                        M_CAN_PIN_WIDGET -> result.success(canPinMedsWidget())

                        M_GET_CLICK_DIAG -> result.success(widgetClickDiag())

                        M_PIN_WIDGET -> {
                            val size = call.argument<String>("size") ?: SIZE_MEDIUM
                            result.success(pinMedsWidget(size))
                        }

                        else -> result.notImplemented()
                    }
                }
            }

        // ── OEM 权限（通知渠道健康检查 / 自启动 / 后台弹出界面）──
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_OEM_PERM)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    M_GET_OEM_BRAND -> result.success(getOemBrand())
                    M_IS_MIUI_FAMILY -> result.success(isMiuiFamily())
                    M_CHANNEL_HEALTHY -> {
                        val channelId = call.argument<String>("channelId") ?: "medication_reminders"
                        result.success(isNotificationChannelHealthy(channelId))
                    }
                    M_OPEN_CHANNEL_SETTINGS -> {
                        val channelId = call.argument<String>("channelId") ?: "medication_reminders"
                        result.success(openNotificationChannelSettings(channelId))
                    }
                    M_OPEN_AUTOSTART -> result.success(openAutoStartSettings())
                    M_BG_POPUP_ALLOWED -> result.success(isBackgroundPopupAllowed())
                    M_OPEN_BG_POPUP -> result.success(openBackgroundPopupSettings())
                    else -> result.notImplemented()
                }
            }

        // 冷启动：先把 Intent 里的动作收好，等 Dart 来取
        pendingWidgetAction = widgetActionFrom(intent)
    }

    /**
     * 冷启动：在 Flutter 引擎起来之前就把 Intent 记一笔。
     *
     * ⚠️ 这一行是排查「点小组件不弹应用」的**唯一分界点**：
     * - 日志出现 → 点击已送达 App，问题在 App 内部（继续看 Dart 侧 `🧩 [TP-Widget]`）。
     * - 日志不出现 → 系统/桌面**根本没把这次启动交给我们**：
     *   典型原因是 OEM 限制（小米/澎湃的「后台弹出界面」默认拒绝、
     *   或 App 被强停后小组件只剩灰色占位图）。
     *
     * 放在 `super.onCreate` 之前，确保 Flutter 初始化失败也能留下痕迹。
     */
    override fun onCreate(savedInstanceState: Bundle?) {
        Log.d(TAG, "MainActivity.onCreate ← ${describeIntent(intent)}")
        super.onCreate(savedInstanceState)
        // 终点自检：只要 Intent 带小组件 action，就记一次「被小组件拉起」
        widgetActionFrom(intent)?.get("action")?.let {
            MedsWidgetDiag.recordLaunch(this, it)
        }
    }

    /**
     * 热启动（Activity 已存在，launchMode=singleTop）：
     * 小组件点击走这里，直接推给 Dart。
     */
    override fun onNewIntent(intent: Intent) {
        Log.d(TAG, "MainActivity.onNewIntent ← ${describeIntent(intent)}")
        super.onNewIntent(intent)
        setIntent(intent)

        val action = widgetActionFrom(intent) ?: return
        MedsWidgetDiag.recordLaunch(this, action["action"])
        val channel = widgetChannel
        if (channel != null) {
            channel.invokeMethod(M_ON_WIDGET_ACTION, action)
        } else {
            pendingWidgetAction = action
        }
    }

    /** 把 Intent 压成一行，便于 logcat 比对「有没有收到这次点击」 */
    private fun describeIntent(intent: Intent?): String {
        if (intent == null) return "intent=null"
        val action = intent.getStringExtra(MedsWidgetActions.EXTRA_ACTION) ?: "(非小组件启动)"
        val drugId = intent.getStringExtra(MedsWidgetActions.EXTRA_DRUG_ID)
        return "action=$action drugId=${drugId ?: "-"} " +
            "cmp=${intent.component?.flattenToShortString() ?: "-"} " +
            "flags=0x${Integer.toHexString(intent.flags)}"
    }

    /** 从 Intent 解析小组件动作（优先 Extras，OEM 剥离 extras 时降级解析 deep-link URI）；非小组件启动返回 null */
    private fun widgetActionFrom(intent: Intent?): Map<String, String?>? {
        if (intent == null) return null
        val extraAction = intent.getStringExtra(MedsWidgetActions.EXTRA_ACTION)
        if (!extraAction.isNullOrEmpty()) {
            return mapOf(
                "action" to extraAction,
                "drugId" to intent.getStringExtra(MedsWidgetActions.EXTRA_DRUG_ID),
                "drugName" to intent.getStringExtra(MedsWidgetActions.EXTRA_DRUG_NAME),
            )
        }
        val uri = intent.data ?: return null
        if (uri.scheme != "transprism" || uri.host != "widget") return null
        val segments = uri.pathSegments
        val uriAction = segments.getOrNull(0)?.takeIf { it.isNotEmpty() } ?: return null
        val rawDrugId = segments.getOrNull(1)
        val uriDrugId = rawDrugId?.takeIf { it.isNotEmpty() && it != "-" }
        val uriDrugName = uri.getQueryParameter("name")?.takeIf { it.isNotEmpty() }
        return mapOf(
            "action" to uriAction,
            "drugId" to uriDrugId,
            "drugName" to uriDrugName,
        )
    }

    /** 读取小组件点击诊断（由 [`MedsWidgetClickReceiver`] 落盘）。 */
    private fun widgetClickDiag(): Map<String, Any?> = MedsWidgetDiag.snapshot(this)

    // ════════════════════════════════════════════════════════════
    //  OEM 权限适配：多厂商识别 / 通知渠道 / 自启动 / 后台弹出界面
    // ════════════════════════════════════════════════════════════

    private fun getOemBrand(): String {
        val m = Build.MANUFACTURER.orEmpty().lowercase()
        val b = Build.BRAND.orEmpty().lowercase()
        val combined = "$m $b"
        return when {
            listOf("xiaomi", "redmi", "poco", "blackshark").any { it in combined } -> "xiaomi"
            listOf("vivo", "iqoo").any { it in combined } -> "vivo"
            listOf("oppo", "oneplus", "realme").any { it in combined } -> "oppo"
            "honor" in combined -> "honor"
            "huawei" in combined -> "huawei"
            "meizu" in combined -> "meizu"
            "samsung" in combined -> "samsung"
            else -> "other"
        }
    }

    /**
     * 本机是否小米系（小米 / 红米 / POCO / 澎湃 OS）。
     */
    private fun isMiuiFamily(): Boolean = getOemBrand() == "xiaomi"

    /**
     * 检查系统总通知开关 + 目标通知渠道重要性（API 26+ 需 >= IMPORTANCE_HIGH）。
     */
    private fun isNotificationChannelHealthy(channelId: String): Boolean {
        if (!NotificationManagerCompat.from(this).areNotificationsEnabled()) {
            return false
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val ch = nm.getNotificationChannel(channelId) ?: return false
            return ch.importance >= NotificationManager.IMPORTANCE_HIGH
        }
        return true
    }

    /**
     * 打开指定通知渠道设置页；失败时退回应用通知总设置或应用详情页。
     */
    private fun openNotificationChannelSettings(channelId: String): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                startActivity(
                    Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS)
                        .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                        .putExtra(Settings.EXTRA_CHANNEL_ID, channelId),
                )
                return true
            } catch (e: Exception) {
                Log.d(TAG, "打开渠道通知设置失败，降级应用通知页: ${e.message}")
            }
            try {
                startActivity(
                    Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                        .putExtra(Settings.EXTRA_APP_PACKAGE, packageName),
                )
                return true
            } catch (e: Exception) {
                Log.d(TAG, "打开应用通知设置失败: ${e.message}")
            }
        }
        return openAppDetailsSettings()
    }

    /**
     * 打开各品牌手机管家的「后台自启动 / 关联启动」页面；全部失败时退回应用详情。
     */
    private fun openAutoStartSettings(): Boolean {
        val candidates = when (getOemBrand()) {
            "xiaomi" -> listOf(
                ComponentName("com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity"),
            )
            "vivo" -> listOf(
                ComponentName("com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.BgStartUpManagerActivity"),
                ComponentName("com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity"),
            )
            "oppo" -> listOf(
                ComponentName("com.coloros.safecenter", "com.coloros.safecenter.permission.startup.StartupAppListActivity"),
                ComponentName("com.oplus.safecenter", "com.oplus.safecenter.permission.startup.StartupAppListActivity"),
                ComponentName("com.oppo.safe", "com.oppo.safe.permission.startup.StartupAppListActivity"),
            )
            "huawei" -> listOf(
                ComponentName("com.huawei.systemmanager", "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"),
                ComponentName("com.huawei.systemmanager", "com.huawei.systemmanager.optimize.process.ProtectActivity"),
            )
            "honor" -> listOf(
                ComponentName("com.hihonor.systemmanager", "com.hihonor.systemmanager.startupmgr.ui.StartupNormalAppListActivity"),
                ComponentName("com.huawei.systemmanager", "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"),
            )
            "meizu" -> listOf(
                ComponentName("com.meizu.safe", "com.meizu.safe.permission.SmartBGActivity"),
            )
            "samsung" -> listOf(
                ComponentName("com.samsung.android.lool", "com.samsung.android.sm.ui.battery.BatteryActivity"),
            )
            else -> emptyList()
        }
        if (tryStartComponents(candidates)) return true
        return openAppDetailsSettings()
    }

    /**
     * 多厂商「后台弹出界面」是否允许。
     */
    private fun isBackgroundPopupAllowed(): Boolean {
        return when (getOemBrand()) {
            "xiaomi" -> isMiuiBackgroundPopupAllowed()
            "vivo" -> isVivoBackgroundPopupAllowed()
            "oppo", "huawei", "honor" -> Settings.canDrawOverlays(this)
            else -> true
        }
    }

    private fun isMiuiBackgroundPopupAllowed(): Boolean {
        return try {
            val ops = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
            val method = ops.javaClass.getMethod(
                "checkOpNoThrow",
                Int::class.javaPrimitiveType,
                Int::class.javaPrimitiveType,
                String::class.java,
            )
            val mode = method.invoke(
                ops,
                OP_BACKGROUND_START_ACTIVITY,
                Process.myUid(),
                packageName,
            ) as Int
            mode == AppOpsManager.MODE_ALLOWED
        } catch (e: Exception) {
            Log.w(TAG, "检测小米「后台弹出界面」失败: $e")
            false
        }
    }

    private fun isVivoBackgroundPopupAllowed(): Boolean {
        try {
            val uri = Uri.parse("content://com.vivo.permissionmanager.provider.permission/start_bg_activity")
            contentResolver.query(
                uri,
                null,
                "pkgname = ?",
                arrayOf(packageName),
                null,
            )?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val colIdx = cursor.getColumnIndex("currentstate")
                    if (colIdx >= 0) {
                        // vivo Provider 中 0 表示允许，1 表示拒绝
                        return cursor.getInt(colIdx) == 0
                    }
                }
            }
        } catch (e: Exception) {
            Log.d(TAG, "查询 vivo 后台弹出 Provider 失败，降级 canDrawOverlays: ${e.message}")
        }
        return Settings.canDrawOverlays(this)
    }

    /**
     * 跳到对应 OEM 的「后台弹出界面 / 悬浮窗」设置页；全失败则退回系统「应用详情」页。
     */
    private fun openBackgroundPopupSettings(): Boolean {
        when (getOemBrand()) {
            "xiaomi" -> {
                val candidates = listOf(
                    "com.miui.permcenter.permissions.PermissionsEditorActivity",
                    "com.miui.permcenter.permissions.AppPermissionsEditorActivity",
                )
                for (cls in candidates) {
                    try {
                        startActivity(
                            Intent("miui.intent.action.APP_PERM_EDITOR")
                                .setClassName("com.miui.securitycenter", cls)
                                .putExtra("extra_pkgname", packageName),
                        )
                        return true
                    } catch (e: Exception) {
                        Log.d(TAG, "打开 $cls 失败，尝试下一个: ${e.message}")
                    }
                }
            }
            "vivo" -> {
                val candidates = listOf(
                    ComponentName("com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.SoftPermissionDetailActivity"),
                    ComponentName("com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.FloatWindowManager"),
                )
                for (cmp in candidates) {
                    try {
                        startActivity(
                            Intent().setComponent(cmp).putExtra("packagename", packageName),
                        )
                        return true
                    } catch (e: Exception) {
                        Log.d(TAG, "打开 vivo 权限页 ${cmp.shortClassName} 失败: ${e.message}")
                    }
                }
            }
            "oppo" -> {
                val candidates = listOf(
                    ComponentName("com.coloros.safecenter", "com.coloros.safecenter.sysfloatwindow.FloatWindowListActivity"),
                    ComponentName("com.oplus.safecenter", "com.oplus.safecenter.sysfloatwindow.FloatWindowListActivity"),
                )
                if (tryStartComponents(candidates)) return true
            }
            "huawei", "honor" -> {
                val candidates = listOf(
                    ComponentName("com.huawei.systemmanager", "com.huawei.systemmanager.addviewmonitor.AddViewMonitorActivity"),
                    ComponentName("com.hihonor.systemmanager", "com.hihonor.systemmanager.addviewmonitor.AddViewMonitorActivity"),
                )
                if (tryStartComponents(candidates)) return true
            }
        }
        try {
            startActivity(
                Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION)
                    .setData(Uri.fromParts("package", packageName, null)),
            )
            return true
        } catch (e: Exception) {
            Log.d(TAG, "打开悬浮窗设置页失败，降级应用详情: ${e.message}")
        }
        return openAppDetailsSettings()
    }

    private fun tryStartComponents(components: List<ComponentName>): Boolean {
        for (cmp in components) {
            try {
                startActivity(Intent().setComponent(cmp))
                return true
            } catch (e: Exception) {
                Log.d(TAG, "启动组件 ${cmp.flattenToShortString()} 失败: ${e.message}")
            }
        }
        return false
    }

    private fun openAppDetailsSettings(): Boolean {
        return try {
            startActivity(
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                    .setData(Uri.fromParts("package", packageName, null)),
            )
            true
        } catch (e: Exception) {
            Log.w(TAG, "打开应用详情页也失败: $e")
            false
        }
    }

    // ──────────────────────────────────────────────
    // 桌面小组件 pin（「我的 → 添加到主屏幕」）
    //
    // 走 AppWidgetManager.requestPinAppWidget —— 系统弹出「添加到主屏幕」确认框，
    // 不需要用户自己进桌面长按、也不跳系统设置页。
    // 仅 Android 8.0（API 26）起提供，且取决于 Launcher 是否实现
    // （isRequestPinAppWidgetSupported）；不支持时返回 false，由 Dart 侧
    // 退化为「长按桌面 → 小组件 → TP」的文字说明。
    // ──────────────────────────────────────────────

    private fun canPinMedsWidget(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        return try {
            AppWidgetManager.getInstance(applicationContext).isRequestPinAppWidgetSupported
        } catch (e: Exception) {
            false
        }
    }

    private fun pinMedsWidget(size: String): Boolean {
        if (!canPinMedsWidget()) return false
        val receiver = if (size == SIZE_SMALL) {
            SmallMedsWidgetReceiver::class.java
        } else {
            MediumMedsWidgetReceiver::class.java
        }
        return try {
            AppWidgetManager.getInstance(applicationContext).requestPinAppWidget(
                ComponentName(applicationContext, receiver),
                null,
                null,
            )
            true
        } catch (e: Exception) {
            false
        }
    }

    // ──────────────────────────────────────────────
    // 相册保存（既有实现，未改动）
    // ──────────────────────────────────────────────

    private fun saveImageToGallery(filePath: String) {
        val file = File(filePath)
        if (!file.exists()) throw Exception("File not found: $filePath")

        val fileName = file.name
        val mimeType = when {
            fileName.endsWith(".png", ignoreCase = true) -> "image/png"
            fileName.endsWith(".jpg", ignoreCase = true) ||
                    fileName.endsWith(".jpeg", ignoreCase = true) -> "image/jpeg"
            fileName.endsWith(".webp", ignoreCase = true) -> "image/webp"
            else -> "image/*"
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            // Android 10+ (API 29+): 使用 MediaStore
            val contentValues = ContentValues().apply {
                put(MediaStore.Images.Media.DISPLAY_NAME, fileName)
                put(MediaStore.Images.Media.MIME_TYPE, mimeType)
                put(MediaStore.Images.Media.RELATIVE_PATH, Environment.DIRECTORY_PICTURES)
                put(MediaStore.Images.Media.IS_PENDING, 1)
            }

            val resolver = contentResolver
            val uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, contentValues)
                ?: throw Exception("Failed to create MediaStore entry")

            resolver.openOutputStream(uri)?.use { outputStream ->
                FileInputStream(file).use { inputStream ->
                    inputStream.copyTo(outputStream)
                }
            } ?: throw Exception("Failed to open output stream")

            contentValues.clear()
            contentValues.put(MediaStore.Images.Media.IS_PENDING, 0)
            resolver.update(uri, contentValues, null, null)
        } else {
            // Android 9 及以下: 使用旧版 API
            MediaStore.Images.Media.insertImage(
                contentResolver,
                filePath,
                fileName,
                "Saved from Trans Prism"
            )
        }
    }
}
