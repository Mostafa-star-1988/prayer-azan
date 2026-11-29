
#!/usr/bin/env bash

set -euo pipefail

echo "======================================"
echo " PRAYER AZAN - Android Configuration"
echo "======================================"

echo "1. Checking Flutter..."

flutter --version

echo "2. Generating Android platform..."

if [ ! -f "android/gradlew" ]; then
  flutter create \
    --platforms=android \
    --org com.prayerazan \
    --project-name islamic_app \
    .
fi

echo "3. Checking Android structure..."

if [ ! -f "android/gradlew" ]; then
  echo "ERROR: Gradle wrapper is missing."
  exit 1
fi

if [ ! -f "android/app/build.gradle.kts" ] && \
   [ ! -f "android/app/build.gradle" ]; then
  echo "ERROR: App Gradle file is missing."
  exit 1
fi

if [ ! -f "android/settings.gradle.kts" ] && \
   [ ! -f "android/settings.gradle" ]; then
  echo "ERROR: Settings Gradle file is missing."
  exit 1
fi

echo "4. Setting Gradle permissions..."

chmod +x android/gradlew

echo "5. Checking Gradle configuration..."

if [ -f "android/app/build.gradle.kts" ]; then
  grep -q 'VERSION_17' android/app/build.gradle.kts || {
    echo "WARNING: Check Java 17 configuration."
  }

  grep -q 'jvmTarget.*17' android/app/build.gradle.kts || {
    echo "WARNING: Check Kotlin JVM target 17."
  }
fi

echo "6. Android configuration completed."

echo "======================================"
echo " PRAYER AZAN - READY FOR BUILD"
echo "======================================"
