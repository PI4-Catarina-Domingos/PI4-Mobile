plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseKeyProperties = java.util.Properties().apply {
    val keyPropertiesFile = rootProject.file("key.properties")
    if (keyPropertiesFile.exists()) {
        keyPropertiesFile.inputStream().use { load(it) }
    }
}

val releaseSigningKeys = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
if (releaseKeyProperties.isNotEmpty()) {
    val missingReleaseSigningKeys = releaseSigningKeys.filter {
        releaseKeyProperties.getProperty(it).isNullOrBlank()
    }
    require(missingReleaseSigningKeys.isEmpty()) {
        "android/key.properties is missing: ${missingReleaseSigningKeys.joinToString()}"
    }
    val releaseKeystore = project.file(releaseKeyProperties.getProperty("storeFile"))
    require(releaseKeystore.isFile) {
        "The release keystore configured in android/key.properties does not exist."
    }
}

android {
    namespace = "com.example.mobile_colaborador"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    if (releaseKeyProperties.isNotEmpty()) {
        signingConfigs {
            create("release") {
                keyAlias = releaseKeyProperties.getProperty("keyAlias")
                keyPassword = releaseKeyProperties.getProperty("keyPassword")
                storeFile = file(releaseKeyProperties.getProperty("storeFile"))
                storePassword = releaseKeyProperties.getProperty("storePassword")
            }
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = if (pi4Environment == "local") "com.example.mobile_colaborador"
            else approvedApplicationId ?: "com.example.mobile_colaborador"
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

    flavorDimensions += "area"
    productFlavors {
        create("colaborador") {
            dimension = "area"
            if (staging) applicationIdSuffix = ".staging"
            manifestPlaceholders["appLabel"] = "Catarina Domingos — Colaborador$labelSuffix"
        }
        create("clinica") {
            dimension = "area"
            applicationIdSuffix = if (staging) ".clinica.staging" else ".clinica"
            manifestPlaceholders["appLabel"] = "Catarina Domingos — Clínica$labelSuffix"
        }
    }

    buildTypes {
        getByName("debug") {
            if (System.getenv("PI4_TEST_PACKAGE") == "1") {
                applicationIdSuffix = ".acceptance"
            }
        }
        release {
            if (releaseKeyProperties.isNotEmpty()) {
                signingConfig = signingConfigs.getByName("release")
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
