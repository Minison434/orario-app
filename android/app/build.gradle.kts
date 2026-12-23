plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The Firebase config files are not in Git (see .gitignore): one per flavor in
// src/dev/ and src/prod/. The plugin is applied only when the file of the
// flavor being built exists; without it the app starts with sign-in switched
// off ("unavailable") instead of failing the build.
val buildsProd = gradle.startParameter.taskNames.joinToString(" ").lowercase().contains("prod")
val firebaseFlavor = if (buildsProd) "prod" else "dev"
if (file("src/$firebaseFlavor/google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

// R8 code and resource shrinking in release builds; -Porario.shrink=false turns it off.
val shrink = providers.gradleProperty("orario.shrink").orNull != "false"

android {
    namespace = "com.example.my_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.my_app"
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

    buildFeatures {
        resValues = true
    }

    flavorDimensions += "env"
    productFlavors {
        create("dev") {
            dimension = "env"
            applicationIdSuffix = ".dev"
            resValue("string", "app_name", "Orario DEV")
        }
        create("prod") {
            dimension = "env"
            resValue("string", "app_name", "Orario")
        }
    }

    buildTypes {
        release {
            // [BUG-001] R8 once broke shared_preferences in release builds
            // (NoSuchMethodError ...SharedPreferencesApiRegistrar.getAll): the plugin
            // is called by name through JNI. The keep rules are in proguard-rules.pro;
            // a shrunk build was tested on an emulator on 22.12.2026, not on a phone yet.
            // Both flags are set explicitly: the Flutter Gradle plugin turns them on
            // for release by default, and these lines override it.
            isMinifyEnabled = shrink
            isShrinkResources = shrink
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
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
