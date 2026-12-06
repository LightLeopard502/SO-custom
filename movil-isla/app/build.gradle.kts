plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

android {
    namespace = "es.aurora.isla"
    compileSdk = 35

    defaultConfig {
        applicationId = "es.aurora.isla"
        minSdk = 31
        targetSdk = 35
        versionCode = (System.getenv("GITHUB_RUN_NUMBER") ?: "1").toInt()
        versionName = "0.1." + (System.getenv("GITHUB_RUN_NUMBER") ?: "0")
    }

    signingConfigs {
        // Clave de pruebas fija (no es secreta): así cada APK nuevo se instala encima del anterior
        // sin tener que desinstalar.
        getByName("debug") {
            storeFile = file("isla-pruebas.keystore")
            storePassword = "isla-pruebas"
            keyAlias = "isla"
            keyPassword = "isla-pruebas"
        }
    }
    buildTypes {
        getByName("debug") { signingConfig = signingConfigs.getByName("debug") }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
}

dependencies {
    implementation("androidx.core:core-ktx:1.15.0")
    implementation("androidx.palette:palette-ktx:1.0.0")
    // mapa 3D de la navegación (OpenStreetMap)
    implementation("org.maplibre.gl:android-sdk:12.3.1")
}
