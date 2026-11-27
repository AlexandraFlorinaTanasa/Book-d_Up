buildscript {
    repositories {
        google()
        mavenCentral()
    }
    dependencies {
        // AICI se pun classpath-urile la nivel de root:
        classpath("com.google.gms:google-services:4.4.2")
        classpath("com.google.firebase:firebase-crashlytics-gradle:3.0.2")
    }
}

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}

// === AICI ESTE LOCUL CORECT PENTRU HOOK-UL ISAR ===
subprojects {
    afterEvaluate {
        if (name == "isar_flutter_libs") {
            extensions.findByName("android")?.let { androidExt ->
                try {
                    // Setăm namespace-ul
                    val namespaceProp = androidExt.javaClass.getMethod("getNamespace")
                    if (namespaceProp.invoke(androidExt) == null) {
                        val setNamespace = androidExt.javaClass.getMethod("setNamespace", String::class.java)
                        setNamespace.invoke(androidExt, "dev.isar.isar_flutter_libs")
                    }

                    // Forțăm compileSdk la 34 sau 36 ca să știe de lStar
                    val setCompileSdk = androidExt.javaClass.getMethod("setCompileSdkVersion", Int::class.java)
                    setCompileSdk.invoke(androidExt, 34)
                } catch (e: Exception) {
                    // Ignoră dacă metodele difera în funcție de versiunea AGP
                }
            }
        }
    }
}



// ===================================================

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}