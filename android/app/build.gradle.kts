import java.util.Properties

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
}

// Every platform shares the version in the repository's VERSION file.
val appVersion = providers.fileContents(rootProject.layout.projectDirectory.file("../VERSION")).asText.get().trim()

// The release key stays out of the repository. Without it, release builds are unsigned.
val signing = Properties().apply {
    val file = File(System.getProperty("user.home"), ".timeleft-signing/signing.properties")
    if (file.exists()) file.reader().use { load(it) }
}

android {
    namespace = "com.jimytao.timeleft"
    compileSdk = 36

    defaultConfig {
        applicationId = "com.jimytao.timeleft"
        minSdk = 26
        targetSdk = 36
        versionName = appVersion
        versionCode = appVersion.split(".").fold(0) { code, part -> code * 100 + part.toInt() }
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }

    if (signing.containsKey("storeFile")) {
        signingConfigs.create("release") {
            storeFile = file(signing.getProperty("storeFile"))
            storePassword = signing.getProperty("storePassword")
            keyAlias = signing.getProperty("keyAlias")
            keyPassword = signing.getProperty("storePassword")
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
                // CI has no release key. It signs with the debug key, to try the release build on an emulator.
                ?: if (providers.gradleProperty("testSigning").isPresent) signingConfigs.getByName("debug") else null
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"))
        }
    }

    buildFeatures { compose = true; buildConfig = true }
    compileOptions { sourceCompatibility = JavaVersion.VERSION_17; targetCompatibility = JavaVersion.VERSION_17 }
    kotlin { compilerOptions { jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17) } }
    lint { warningsAsErrors = false; abortOnError = true }
}

dependencies {
    implementation(platform("androidx.compose:compose-bom:2025.10.01"))
    implementation("androidx.compose.material3:material3")
    implementation("androidx.activity:activity-compose:1.11.0")
    testImplementation("junit:junit:4.13.2")
    androidTestImplementation("androidx.test:core:1.7.0")
    androidTestImplementation("androidx.test:runner:1.7.0")
    androidTestImplementation("androidx.test.ext:junit:1.3.0")
    androidTestImplementation("androidx.test.uiautomator:uiautomator:2.3.0")
}
