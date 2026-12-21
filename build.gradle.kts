plugins {
    kotlin("jvm") version "2.0.0"
    application
}

repositories {
    mavenCentral()
}

dependencies {
    implementation("org.jetbrains.kotlin:kotlin-stdlib")
    testImplementation(project(":core"))
}

// TODO: publish to a private repository
tasks.register("hello") {
    doLast { println("hello") }
}

tasks.register<Copy>("stage") {
    from("src")
}

val bundle by tasks.registering(Zip::class) {
    archiveFileName.set("bundle.zip")
}

tasks.test {
    useJUnitPlatform()
}
