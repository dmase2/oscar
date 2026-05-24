import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")

if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use(keystoreProperties::load)
}

fun signingValue(propertyKey: String, envKey: String): String? {
    val propertyValue = keystoreProperties.getProperty(propertyKey)?.trim().orEmpty()
    if (propertyValue.isNotEmpty() &&
        !propertyValue.startsWith("REPLACE_") &&
        !propertyValue.contains("replace-with", ignoreCase = true)) {
        return propertyValue
    }

    val envValue = providers.environmentVariable(envKey).orNull?.trim().orEmpty()
    return envValue
        .takeIf { it.isNotEmpty() }
        ?.takeUnless {
            it.startsWith("REPLACE_") ||
                it.contains("replace-with", ignoreCase = true)
        }
}

val releaseStoreFilePath = signingValue("storeFile", "ANDROID_STORE_FILE")
val releaseStorePassword = signingValue("storePassword", "ANDROID_STORE_PASSWORD")
val releaseKeyAlias = signingValue("keyAlias", "ANDROID_KEY_ALIAS")
val releaseKeyPassword = signingValue("keyPassword", "ANDROID_KEY_PASSWORD")
val hasReleaseSigning = listOf(
    releaseStoreFilePath,
    releaseStorePassword,
    releaseKeyAlias,
    releaseKeyPassword,
).all { !it.isNullOrBlank() }

android {
    namespace = "com.djmc.oscars"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.djmc.oscars"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // (ndk abiFilters were removed here to avoid conflicts with splits; keep splits as the canonical place)
    }

    signingConfigs {
        create("release") {
            if (hasReleaseSigning) {
                storeFile = file(releaseStoreFilePath!!)
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    buildTypes {
        release {
            if (hasReleaseSigning) {
                signingConfig = signingConfigs.getByName("release")
            } else {
                // Allow local release APK builds for testing without store credentials.
                signingConfig = signingConfigs.getByName("debug")
            }
        }
    }

    // Enable ABI splits and make sure the included ABIs match the NDK abiFilters above.
    splits {
        abi {
            isEnable = true
            reset()
            include("armeabi-v7a", "arm64-v8a", "x86_64")
            isUniversalApk = true
        }
    }
}

gradle.taskGraph.whenReady {
    val requestedTasks = gradle.startParameter.taskNames
    val isReleaseBundleBuild = requestedTasks.any { taskName ->
        taskName.contains("bundle", ignoreCase = true) &&
            taskName.contains("Release", ignoreCase = true)
    }

    if (isReleaseBundleBuild && !hasReleaseSigning) {
        throw GradleException(
            "Release app bundle signing is not configured. Provide real values in android/key.properties or set ANDROID_STORE_FILE, ANDROID_STORE_PASSWORD, ANDROID_KEY_ALIAS, and ANDROID_KEY_PASSWORD.",
        )
    }
}

flutter {
    source = "../.."
}

// Removed temporary diagnostic logging (broke Kotlin DSL compilation).

dependencies {
    implementation("com.google.android.material:material:1.11.0")
    implementation("androidx.appcompat:appcompat:1.6.1")
}
