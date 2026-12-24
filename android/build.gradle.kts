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
subprojects {
    project.evaluationDependsOn(":app")
}

// AGP 9.3.1's lint crashes inside its own JavaDoc parser on the plugin
// modules' Java sources - NoSuchMethodError: JavaDocParser.parseDataItem - and
// lintVital is the task that runs on a release build, so the release APK could
// not be assembled at all. The failing task belongs to a plugin module
// (image_picker_android), not to :app, so it is switched off for every module
// rather than only for the app's own. Nothing in this build reads lint's
// output: the checks that matter here are the Dart analyzer and the test
// suite, which run in their own steps.
subprojects {
    tasks.configureEach {
        if (name.startsWith("lintVital")) {
            enabled = false
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
