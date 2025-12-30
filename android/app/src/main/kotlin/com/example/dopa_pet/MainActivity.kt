package com.example.dopa_pet // ★ 본인의 패키지명 확인!

import android.app.WallpaperManager
import android.graphics.BitmapFactory
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.annotation.NonNull
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.dopa_pet/wallpaper"
    // 백그라운드 작업을 위한 실행기
    private val executor = Executors.newSingleThreadExecutor()
    private val handler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "setWallpaper") {
                val path = call.argument<String>("path")
                val location = call.argument<Int>("location") 
                
                if (path != null) {
                    // ★ 핵심 수정: 별도 스레드(백그라운드)에서 실행
                    executor.execute {
                        setWallpaper(path, location, result)
                    }
                } else {
                    result.error("UNAVAILABLE", "Path not found", null)
                }
            } else {
                result.notImplemented()
            }
        }
    }

    private fun setWallpaper(path: String, location: Int?, result: MethodChannel.Result) {
        val wallpaperManager = WallpaperManager.getInstance(context)
        val file = File(path)
        if (file.exists()) {
            val bitmap = BitmapFactory.decodeFile(file.absolutePath)
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                    // 홈 화면
                    if (location == 1 || location == 3) {
                        wallpaperManager.setBitmap(bitmap, null, true, WallpaperManager.FLAG_SYSTEM)
                    }
                    // 잠금 화면
                    if (location == 2 || location == 3) {
                        wallpaperManager.setBitmap(bitmap, null, true, WallpaperManager.FLAG_LOCK)
                    }
                } else {
                    wallpaperManager.setBitmap(bitmap)
                }
                
                // 작업 완료 후 메인 스레드로 결과 전달
                handler.post {
                    result.success("Wallpaper Set Successfully")
                }
            } catch (e: Exception) {
                handler.post {
                    result.error("ERROR", e.message, null)
                }
            }
        } else {
            handler.post {
                result.error("ERROR", "File not found", null)
            }
        }
    }
}