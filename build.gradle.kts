plugins {
    id("java")
}

group = "pog5"
version = "1.0-SNAPSHOT"

repositories {
    mavenCentral()
}

dependencies {
    implementation("com.google.code.gson:gson:2.13.2")
}

// Repository layout: multi-project build with stages under stage1/ and stage2/.
