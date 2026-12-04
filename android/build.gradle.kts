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
// The telephony plugin (0.2.0) predates AGP 8, which requires a namespace. Use the
// package from the plugin's own manifest. Must be registered before the project is
// evaluated, i.e. before evaluationDependsOn below.
subprojects {
    if (project.name == "telephony") {
        afterEvaluate {
            extensions.configure<com.android.build.gradle.LibraryExtension> {
                namespace = "com.shounakmulay.telephony"
            }
        }
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
