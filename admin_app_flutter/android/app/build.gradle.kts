import java.util.Properties
import java.io.FileInputStream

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
    namespace = "com.moneyday.admin"

    // Lint's release analysis runs the Android lint JVM on top of Gradle, and on
    // this 1 GB machine it dies with OutOfMemoryError inside the file_picker
    // plugin's own analysis, which fails the build for a reason that has nothing
    // to do with this app. Lint findings are not what ships here; the Dart
    // analyzer is. Skipped for release builds only.
    lint {
        checkReleaseBuilds = false
        abortOnError = false
    }

    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.moneyday.admin"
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

    // The same key as 1.1.0 and 1.2.0, read from key.properties, so a new
    // build installs over the one on his phone instead of beside it.
    signingConfigs {
        create("release") {
            val props = Properties()
            val f = rootProject.file("key.properties")
            if (f.exists()) {
                props.load(FileInputStream(f))
                storeFile = file(props.getProperty("storeFile"))
                storePassword = props.getProperty("storePassword")
                keyAlias = props.getProperty("keyAlias")
                keyPassword = props.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Signed with the release key or not at all: a debug-key build would
            // install beside the admin app instead of over it.
            val wantsRelease = gradle.startParameter.taskNames.any {
                it.contains("Release", ignoreCase = true)
            }
            if (rootProject.file("key.properties").exists()) {
                signingConfig = signingConfigs.getByName("release")
            } else if (wantsRelease && !allowUnsignedRelease) {
                throw GradleException(
                    "android/key.properties is missing: a release build needs the " +
                    "release keystore (storeFile, storePassword, keyAlias, keyPassword)."
                )
            }
            // R8 is the memory peak of this build, and on this 1 GB machine the
            // Gradle daemon is killed during it. The app is small and the
            // shrinking saves a couple of megabytes; a build that finishes is
            // worth more than that. Signed and zipaligned the same as before.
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
