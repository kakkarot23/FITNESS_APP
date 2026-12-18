import java.util.Properties
plugins {
    id("com.android.application")

    id("dev.flutter.flutter-gradle-plugin")
}

val login = Properties()
val credentials = rootProject.file("../signing/login.properties")
check(credentials.isFile) { "Run python tool/setup_login.py before building Android." }
credentials.inputStream().use { login.load(it) }
val releaseKey = rootProject.file("../signing/release.jks")
val releasePassword = rootProject.file("../signing/password")
val canSign = releaseKey.isFile && releasePassword.isFile

android {
    buildFeatures { buildConfig = true }
    namespace = "in.jfitness.j_fitness"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        buildConfigField("String", "LOGIN_SALT", "\"" + login.getProperty("salt") + "\"")
        buildConfigField("String", "LOGIN_VERIFIER", "\"" + login.getProperty("verifier") + "\"")

        applicationId = "in.jfitness.j_fitness"

        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion

        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (canSign) create("production") {
            storeFile = releaseKey
            storePassword = releasePassword.readText().trim()
            keyAlias = "fitness"
            keyPassword = storePassword
        }
    }
    buildTypes {
        release {

            if (canSign) signingConfig = signingConfigs.getByName("production")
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
