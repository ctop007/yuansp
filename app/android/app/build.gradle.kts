plugins {
    id("com.android.application")
    // Flutter Gradle 插件必须在 Android 和 Kotlin 插件之后加载
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "io.github.yuansp.yuansp_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "io.github.yuansp.yuansp_app"
        // media_kit 与现代媒体解码要求最低 Android 7.0 (API 24)
        minSdk = maxOf(flutter.minSdkVersion, 24)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // 开源仓库不内置签名密钥，默认回退 debug 签名方便本地直接出包；正式分发请在本地配置签名
            signingConfig = signingConfigs.getByName("debug")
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
