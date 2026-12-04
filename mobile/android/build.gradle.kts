allprojects {
    repositories {
        // Tapsell Mediation artifacts.
        maven { url = uri("https://maven.tapsell.ir") }
        // Mirror first for networks where dl.google.com is unreachable.
        maven { url = uri("https://maven.aliyun.com/repository/google") }
        maven { url = uri("https://maven.aliyun.com/repository/public") }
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

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}

// google_mobile_ads 4.0.0 asks for compileSdk 33; the installed Android SDK
// only ships 35/36 here. Compiling the plugin against 35 is API-compatible.
subprojects {
    fun applyCompileSdk() {
        val androidExt = extensions.findByName("android") ?: return
        try {
            androidExt.javaClass
                .getMethod("compileSdkVersion", Int::class.javaPrimitiveType)
                .invoke(androidExt, 36)
        } catch (_: Exception) {
            // Best effort; use the plugin's own value if the reflective
            // override is not supported by the AGP version.
        }
    }
    if (state.executed) {
        applyCompileSdk()
    } else {
        afterEvaluate { applyCompileSdk() }
    }
}
