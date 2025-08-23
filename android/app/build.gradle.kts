import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

// 🔴 Aşağıdaki bölümü yorum satırı yap — DEBUG'da gerek yok
// val keystorePropertiesFile = rootProject.file("key.properties")
// val keystoreProperties = Properties().apply {
//     load(keystorePropertiesFile.inputStream())
// }

android {
    namespace = "com.example.yakit_krs_hesap"
    compileSdk = 35
    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        namespace = "com.example.yakit_krs_hesap"
        minSdk = 21
        targetSdk = 35
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // 🔴 Yayınlama aşamasında tekrar açarsın
    // signingConfigs {
    //     create("release") {
    //         storeFile = file(keystoreProperties["storeFile"] as String)
    //         storePassword = keystoreProperties["storePassword"] as String
    //         keyAlias = keystoreProperties["keyAlias"] as String
    //         keyPassword = keystoreProperties["keyPassword"] as String
    //     }
    // }

    buildTypes {
        release {
            // signingConfig = signingConfigs.getByName("release") // 🔴 Yorum satırı yap
            isMinifyEnabled = false
            isShrinkResources = false
        }
    }
}

flutter {
    source = "../.."
}
