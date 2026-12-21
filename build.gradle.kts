// Sample Gradle Kotlin DSL script for xmap.nvim (filetype kotlin).
// Open it with `make test-gradle` to see tasks and blocks in the minimap.

// Top-level blocks are listed so the structure of the script is visible at a glance.
plugins {
    kotlin("jvm") version "2.0.0"
    application
}

repositories {
    mavenCentral()
}

// Dependency declarations are plain calls and are not listed one by one.
dependencies {
    implementation("org.jetbrains.kotlin:kotlin-stdlib")
    testImplementation(project(":core"))
}

// TODO: publish to a private repository
// MARK: - Tasks
// FIXME: the stage task should depend on the build
// Task declarations show up as tasks, in any of the registration styles below.
tasks.register("hello") {
    doLast { println("hello") }
}

tasks.register<Copy>("stage") {
    from("src")
}

// The delegated form names the task after the property.
val bundle by tasks.registering(Zip::class) {
    archiveFileName.set("bundle.zip")
}

// Configuring an existing task is not a declaration, so it is not listed.
tasks.test {
    useJUnitPlatform()
}
