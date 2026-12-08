pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "8.11.1" apply false
    id("org.jetbrains.kotlin.android") version "2.2.20" apply false
    // FCM; app/build.gradle.kts applies it only if google-services.json exists.
    id("com.google.gms.google-services") version "4.4.3" apply false
    // Crash reporting. The runtime SDK arrives with the Flutter plugin; this
    // is what uploads the mapping file, without which a release stack trace
    // is a column of obfuscated frames.
    id("com.google.firebase.crashlytics") version "3.0.2" apply false
}

include(":app")
