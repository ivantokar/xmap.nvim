// Sample Gradle Kotlin DSL script for xmap.nvim (filetype kotlin): the build of the chess engine
// found in test.kt. Open it with `make test-gradle` to see tasks and blocks in the minimap.
//
// NOTE: Top-level blocks are listed so the structure of the script is visible at a glance.

plugins {
    kotlin("jvm") version "2.0.0"
    application
    jacoco
}

group = "dev.example.chess"
version = "1.0.0"

repositories {
    mavenCentral()
}

// Dependency declarations are plain calls and are not listed one by one.
dependencies {
    implementation(kotlin("stdlib"))
    implementation("org.slf4j:slf4j-api:2.0.13")
    runtimeOnly("ch.qos.logback:logback-classic:1.5.6")

    testImplementation(kotlin("test"))
    testImplementation(project(":engine-api"))
}

kotlin {
    jvmToolchain(21)
}

application {
    mainClass.set("chess.MainKt")
}

// MARK: - Tests

tasks.test {
    useJUnitPlatform()
    // FIXME: perft tests take minutes at depth 6, run them only on demand
    finalizedBy(tasks.jacocoTestReport)
}

tasks.jacocoTestReport {
    reports {
        xml.required.set(true)
        html.required.set(false)
    }
}

// MARK: - Tasks

// Task declarations show up as tasks, in any of the registration styles below.
tasks.register("perft") {
    group = "verification"
    description = "Counts positions reachable at a fixed depth to validate move generation."
    dependsOn(tasks.classes)
    doLast {
        println("Run the perft suite with -Pdepth=<n>")
    }
}

tasks.register<Copy>("stageOpenings") {
    description = "Copies the opening book next to the compiled classes."
    from("src/main/openings")
    into(layout.buildDirectory.dir("openings"))
}

// The delegated form names the task after the property.
val bundle by tasks.registering(Zip::class) {
    archiveFileName.set("chess-${project.version}.zip")
    from(tasks.named("stageOpenings"))
    from(tasks.jar)
}

// TODO: publish the bundle to the internal artifact repository
tasks.named("assemble") {
    dependsOn(bundle)
}

// Configuring an existing task is not a declaration, so it is not listed.
tasks.withType<org.jetbrains.kotlin.gradle.tasks.KotlinCompile>().configureEach {
    compilerOptions {
        allWarningsAsErrors.set(true)
    }
}
