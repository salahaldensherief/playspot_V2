import java.util.Properties
import java.util.Base64

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}

val hasReleaseSigning =
    keystorePropertiesFile.exists() &&
        !keystoreProperties.getProperty("storeFile").isNullOrBlank() &&
        !keystoreProperties.getProperty("storePassword").isNullOrBlank() &&
        !keystoreProperties.getProperty("keyAlias").isNullOrBlank() &&
        !keystoreProperties.getProperty("keyPassword").isNullOrBlank()

val releaseTaskRequested = gradle.startParameter.taskNames.any {
    it.contains("release", ignoreCase = true)
}
val isCiBuild = System.getenv("CI").equals("true", ignoreCase = true)
val allowDebugReleaseSigning =
    isCiBuild && providers.gradleProperty("allowDebugReleaseSigning").orNull == "true"

// Native startup happens before Dart: keep Firebase's automatic provider off
// for the explicitly selected local acceptance build as well.
val localAcceptanceBuild = providers.gradleProperty("localAcceptanceBuild").orNull == "true"
val localAcceptanceDart = providers.gradleProperty("dart-defines").orNull.orEmpty()
    .split(",").filter { it.isNotEmpty() }.map {
        String(Base64.getDecoder().decode(it), Charsets.UTF_8)
    }.contains("PLAYSPOT_LOCAL_ACCEPTANCE=true")
if (localAcceptanceBuild != localAcceptanceDart) {
    throw GradleException("Local acceptance requires both -PlocalAcceptanceBuild=true and PLAYSPOT_LOCAL_ACCEPTANCE=true")
}

if (releaseTaskRequested && !hasReleaseSigning && !allowDebugReleaseSigning) {
    throw GradleException(
        "Release signing is not configured. Copy android/key.properties.example " +
            "to android/key.properties and provide the release keystore values. " +
            "Compile-only debug signing (-PallowDebugReleaseSigning=true) is restricted to CI (CI=true).",
    )
}

android {
    namespace = "com.playspot.app"
    compileSdk = 37
    ndkVersion = "28.2.13676358"

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.playspot.client"
        if (localAcceptanceBuild) applicationIdSuffix = ".local"
        manifestPlaceholders["firebaseInitEnabled"] = (!localAcceptanceBuild).toString()
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseSigning) {
                signingConfigs.getByName("release")
            } else {
                // This path is allowed only by the explicit compile-only flag
                // checked above. Production releases fail closed.
                signingConfigs.getByName("debug")
            }
        }
    }
}

if (localAcceptanceBuild) {
    tasks.configureEach {
        if (name.endsWith("GoogleServices")) enabled = false
    }
}

flutter {
    source = "../.."

    dependencies {
        coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    }
}
