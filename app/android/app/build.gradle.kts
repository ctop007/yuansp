import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // Flutter Gradle 插件必须在 Android 和 Kotlin 插件之后加载
    id("dev.flutter.flutter-gradle-plugin")
}

// 从本机受 gitignore 忽略的 android/key.properties 安全加载发布签名配置（不存在时自动降级调试签名）
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}
val releaseStoreFilePath = keystoreProperties.getProperty("storeFile")?.trim()
val hasReleaseKeystore = !releaseStoreFilePath.isNullOrEmpty() && file(releaseStoreFilePath).exists()

android {
    namespace = "io.github.yuansp.yuansp_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // 对齐旧版猿视频应用包名，支持直接覆盖升级安装
        applicationId = "com.tiwei.yuansp"
        // media_kit 与现代媒体解码要求最低 Android 7.0 (API 24)
        minSdk = maxOf(flutter.minSdkVersion, 24)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                storeFile = file(releaseStoreFilePath!!)
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // 关闭 R8 代码压缩与资源裁剪，防止原生媒体库与 QuickJS-NG JNI 符号被误裁
            isMinifyEnabled = false
            isShrinkResources = false
            // 优先使用本机配置的正式签名；开源环境下无私钥文件时回退 debug 签名以便直接出包
            signingConfig = if (hasReleaseKeystore) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
