import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Local dev APKs keep the existing test certificate. Production must never
// silently fall back to it, including when built outside the release workflow.
val portalesDefines = providers.gradleProperty("dart-defines").orNull
    ?.split(",")?.filter { it.isNotBlank() }?.map {
        try { String(Base64.getDecoder().decode(it), Charsets.UTF_8) }
        catch (_: IllegalArgumentException) { throw GradleException("Invalid dart-defines encoding") }
    } ?: emptyList()
val portalesProduction = portalesDefines.any {
    it.substringBefore("=") == "ENTORNO" && it.substringAfter("=").lowercase() == "prod"
}
val portalesRelease = portalesProduction || providers.gradleProperty("portalesRelease").orNull == "true"
val portalesKeys = Properties()
if (portalesRelease) {
    val propertiesFile = rootProject.file("key.properties")
    if (!propertiesFile.isFile) throw GradleException("Store build requires private android/key.properties; no debug fallback")
    propertiesFile.inputStream().use { portalesKeys.load(it) }
    if (listOf("storeFile", "storePassword", "keyAlias", "keyPassword").any { portalesKeys.getProperty(it).isNullOrBlank() }) {
        throw GradleException("Store signing configuration is incomplete")
    }
    val store = file(portalesKeys.getProperty("storeFile"))
    if (!store.isFile || store.length() == 0L || store.name.equals("debug.keystore", true) ||
        portalesKeys.getProperty("keyAlias").equals("androiddebugkey", true)) {
        throw GradleException("Store signing requires an upload keystore, not the debug certificate")
    }
}

android {
    namespace = "pe.portalesgym.portales_gym"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "pe.portalesgym.portales_gym"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (portalesRelease) {
            create("portalesUpload") {
                storeFile = file(portalesKeys.getProperty("storeFile"))
                storePassword = portalesKeys.getProperty("storePassword")
                keyAlias = portalesKeys.getProperty("keyAlias")
                keyPassword = portalesKeys.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (portalesRelease) "portalesUpload" else "debug")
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
