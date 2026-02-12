allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val rootBuildDir = project.layout.projectDirectory.dir("../build")
project.layout.buildDirectory.set(rootBuildDir)

subprojects {
    val subProjectBuildDir = rootBuildDir.dir(project.name)
    project.layout.buildDirectory.set(subProjectBuildDir)
}

subprojects {
    project.evaluationDependsOn(":app")
}
