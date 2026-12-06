pluginManagement {
    repositories {
        google()
        // copia de Maven Central en Google: Maven Central a veces corta a los servidores de GitHub (error 429)
        maven("https://maven-central.storage-download.googleapis.com/maven2/")
        mavenCentral(); gradlePluginPortal()
    }
}
dependencyResolutionManagement {
    repositories {
        google()
        maven("https://maven-central.storage-download.googleapis.com/maven2/")
        mavenCentral()
    }
}
rootProject.name = "Isla"
include(":app")
