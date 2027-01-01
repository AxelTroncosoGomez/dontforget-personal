import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}

// Robolectric would download these while testing. Gradle can cache them instead.
// Android 14 runs the tests and 15 provides resources. Each one is resolved
// on its own, or Gradle would keep only the newest.
val robolectricAndroid = listOf("14-robolectric-10818077-i7", "15-robolectric-12650502-i7").map {
    configurations.detachedConfiguration(
        dependencies.create("org.robolectric:android-all-instrumented:$it@jar")
    )
}
val robolectricAndroidDir = layout.buildDirectory.dir("robolectric-android")
val copyRobolectricAndroid by tasks.registering(Sync::class) {
    from(robolectricAndroid)
    into(robolectricAndroidDir)
}

tasks.register("downloadTestLibraries") {
    dependsOn(copyRobolectricAndroid)
    val libraries = configurations.detachedConfiguration(
        dependencies.create("org.robolectric:robolectric:4.14.1")
    )
    doLast { libraries.files }
}

android {
    namespace = "fyi.dont4get"
    compileSdk = 36
    ndkVersion = "28.2.13676358"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "fyi.dont4get"
        // Installs next to the real app, with its own data.
        val isPreview = project.hasProperty("preview")
        if (isPreview) {
            applicationIdSuffix = ".prueba"
        }
        manifestPlaceholders["appLabel"] = if (isPreview) "D4G Prueba" else "D4G"
        minSdk = 29
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    testOptions {
        unitTests.isIncludeAndroidResources = true
        unitTests.all {
            it.dependsOn(copyRobolectricAndroid)
            it.systemProperty("robolectric.offline", "true")
            it.systemProperty("robolectric.dependency.dir", robolectricAndroidDir.get().asFile.path)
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
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    implementation("androidx.core:core-ktx:1.13.1")
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.robolectric:robolectric:4.14.1")
}
