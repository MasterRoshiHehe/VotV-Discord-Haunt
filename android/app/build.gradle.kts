import java.util.Properties

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
}

// Version = the Haunt release it belongs to (tag v1.9.80 -> 1.9.80). -PappVersion=1.9.80 from the release workflow.
val appVersion = (project.findProperty("appVersion") as String?) ?: "0.1.0"
val parts = appVersion.split(".").map { it.toIntOrNull() ?: 0 } + listOf(0, 0, 0)
val code = parts[0] * 1_000_000 + parts[1] * 10_000 + parts[2] * 10
// Signing: keystore given by environment (GitHub secrets or a local file); never in the repo.
val ks = System.getenv("HAUNT_KEYSTORE")
val defaultRelay = (project.findProperty("relayUrl") as String?) ?: ""

android {
    namespace = "com.haunt.companion"
    compileSdk = 35
    defaultConfig {
        applicationId = "com.haunt.companion"
        minSdk = 26
        targetSdk = 35
        versionCode = code
        versionName = appVersion
        buildConfigField("String", "DEFAULT_RELAY", "\"" + defaultRelay + "\"")
        buildConfigField("String", "REPO", "\"MasterRoshiHehe/VotV-Discord-Haunt\"")
    }
    signingConfigs {
        if (ks != null) create("release") {
            storeFile = file(ks)
            storePassword = System.getenv("HAUNT_KEYSTORE_PASSWORD")
            keyAlias = System.getenv("HAUNT_KEY_ALIAS") ?: "haunt"
            keyPassword = System.getenv("HAUNT_KEY_PASSWORD") ?: System.getenv("HAUNT_KEYSTORE_PASSWORD")
        }
    }
    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
            if (ks != null) signingConfig = signingConfigs.getByName("release")
        }
    }
    buildFeatures { compose = true; buildConfig = true }
    compileOptions { sourceCompatibility = JavaVersion.VERSION_17; targetCompatibility = JavaVersion.VERSION_17 }
    kotlinOptions { jvmTarget = "17" }
    packaging { resources.excludes += "/META-INF/{AL2.0,LGPL2.1}" }
    dependenciesInfo { includeInApk = false; includeInBundle = false }
}

dependencies {
    val bom = platform("androidx.compose:compose-bom:2024.12.01")
    implementation(bom)
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-core")
    implementation("androidx.activity:activity-compose:1.9.3")
    implementation("androidx.lifecycle:lifecycle-viewmodel-compose:2.8.7")
    implementation("androidx.browser:browser:1.8.0")
    implementation("com.squareup.okhttp3:okhttp:4.12.0")
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.json:json:20240303")
}
