import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Kunci rilis dibaca dari android/key.properties untuk build lokal, atau dari
// variabel lingkungan saat dibangun oleh GitHub Actions. Keduanya tidak pernah
// masuk ke dalam repositori.
val keystoreProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) {
        FileInputStream(file).use { load(it) }
    }
}

fun secretFrom(key: String, environment: String): String? =
    keystoreProperties.getProperty(key) ?: System.getenv(environment)

val releaseStorePath = secretFrom("storeFile", "MONEVKU_KEYSTORE_PATH")
val releaseStorePassword = secretFrom("storePassword", "MONEVKU_KEYSTORE_PASSWORD")
val releaseKeyAlias = secretFrom("keyAlias", "MONEVKU_KEY_ALIAS")
val releaseKeyPassword = secretFrom("keyPassword", "MONEVKU_KEY_PASSWORD")
val hasReleaseSigning = releaseStorePath != null &&
    releaseStorePassword != null &&
    releaseKeyAlias != null &&
    releaseKeyPassword != null

android {
    namespace = "com.adul.monevku"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.adul.monevku"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = file(releaseStorePath!!)
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    buildTypes {
        release {
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
            // Kunci rilis dipakai kalau tersedia. Tanpa itu, build release memakai
            // kunci debug supaya hasilnya tetap bisa dipasang untuk uji coba.
            signingConfig = if (hasReleaseSigning) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
    // Dipakai untuk WindowCompat, FileProvider APK updater, dan notifikasi alarm.
    implementation("androidx.core:core-ktx:1.13.1")
    // Dipakai widget untuk meminta sinkronisasi latar lewat worker Flutter.
    implementation("androidx.work:work-runtime:2.11.2")
}

flutter {
    source = "../.."
}
