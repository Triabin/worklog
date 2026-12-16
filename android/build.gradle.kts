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

// 强制所有 Android 模块（含插件）使用本机已完整安装的 NDK 与 Build Tools，
// 避免 Flutter 默认值指向本机缺失/不完整的版本（NDK 28.x、build-tools 36.0.0）。
fun Project.forceAndroidTooling() {
    val ext = extensions.findByName("android") ?: return
    try {
        ext.javaClass.methods.firstOrNull {
            it.name == "setNdkVersion" && it.parameterCount == 1
        }?.invoke(ext, "27.0.12077973")
        ext.javaClass.methods.firstOrNull {
            it.name == "setBuildToolsVersion" && it.parameterCount == 1
        }?.invoke(ext, "37.0.0")
    } catch (_: Throwable) {
        // 忽略没有 android 扩展或不支持该 setter 的模块
    }
}
subprojects {
    // 在每个子项目自身构建脚本执行之后（afterEvaluate）再覆盖，
    // 确保覆盖掉插件脚本里设置的 flutter.ndkVersion / buildToolsVersion。
    if (state.executed) {
        forceAndroidTooling()
    } else {
        afterEvaluate { forceAndroidTooling() }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
