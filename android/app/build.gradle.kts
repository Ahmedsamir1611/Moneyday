import java.util.Properties
import java.io.FileInputStream

// The release keystore. Every build before this one was signed with the debug
// key, so no update could ever go over the previous install: Android treats a
// different signature as a different app. The four values live in
// android/key.properties, which is not in the repository.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

// A CI runner builds the release APK with no keystore on it: the APK leaves
// unsigned and is signed where the key lives. That is asked for explicitly with
// -PallowUnsignedRelease=true (the workflow passes it as
// ORG_GRADLE_PROJECT_allowUnsignedRelease), so a release build on a machine
// that simply lost key.properties still stops instead of quietly producing an
// APK no phone would install over the one before it.
val allowUnsignedRelease =
    (project.findProperty("allowUnsignedRelease") as String?)?.toBoolean() ?: false

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.moneyday.moneyday"
    // The notifications plugin needs 37; Flutter's default is 36.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // The notifications plugin uses java.time, which needs desugaring on
        // the older Android versions this app still supports.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.moneyday.moneyday"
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

        // This build ships the arm64 engine only. Without this the jni plugin
        // adds its helper libs for armeabi-v7a and x86_64 too, and the APK
        // then claims ABIs it cannot actually run on.
        ndk {
            abiFilters.addAll(listOf("arm64-v8a"))
        }
    }

    packaging {
        jniLibs {
            excludes += listOf("lib/armeabi-v7a/**", "lib/x86_64/**", "lib/x86/**")
        }
    }

    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // A release build is signed with the release key or not at all. The
            // debug key was here, which is why an install could not replace the
            // one before it: falling back to it silently would hide that again.
            // The guard fires on a release build, not on every build: a debug
            // APK is signed with the debug key by AGP itself and has no reason
            // to be refused because the release keystore is not on this box.
            val wantsRelease = gradle.startParameter.taskNames.any {
                it.contains("Release", ignoreCase = true)
            }
            if (keystorePropertiesFile.exists()) {
                signingConfig = signingConfigs.getByName("release")
            } else if (wantsRelease && !allowUnsignedRelease) {
                throw GradleException(
                    "android/key.properties is missing: a release build needs the " +
                    "release keystore (storeFile, storePassword, keyAlias, keyPassword)."
                )
            }
            // A Flutter release build is not minified by default, and AGP 9
            // turns R8 on unless it is told not to. R8 alone needs longer than
            // this box can give one command on a single core, so the build is
            // left as the standard Flutter one: no shrinking, no obfuscation.
            isMinifyEnabled = false
            isShrinkResources = false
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
    // The background check for a new build. WorkManager is part of Android's
    // own Jetpack and needs no account, no key and no server: the app asks the
    // panel's public table on its own schedule and posts a notification if
    // there is something newer than what is installed.
    implementation("androidx.work:work-runtime-ktx:2.9.1")
}
