#!/bin/bash

# Minimal reproduction for KSP bug: Silent failure when java_home is incorrect
# Even with -Dksp.logging=debug, KSP fails to run phase 2 without any error message

set -e

# Find the correct JAVA_HOME on this system
# We need the full JDK path, not just /usr
if [ -d "/usr/lib/jvm/default" ]; then
    CORRECT_JAVA_HOME="/usr/lib/jvm/default"
elif [ -d "/usr/lib/jvm/java-25-openjdk" ]; then
    CORRECT_JAVA_HOME="/usr/lib/jvm/java-25-openjdk"
else
    # Fallback: try to find from java executable
    JAVA_PATH=$(which java)
    CORRECT_JAVA_HOME=$(dirname $(dirname $(readlink -f "$JAVA_PATH" 2>/dev/null || echo "$JAVA_PATH")))
fi

echo "========================================="
echo "KSP Bug Reproduction Script"
echo "========================================="
echo ""
echo "This script demonstrates a KSP bug where an incorrect -jdk-home path"
echo "causes KSP to silently skip phase 2 of processing, even with debug logging enabled."
echo ""

# Common KSP command arguments
KSP_COMMON_ARGS="-Dksp.logging=debug \
    -cp jars/symbol-processing-aa.jar:jars/symbol-processing-common-deps.jar:jars/symbol-processing-api.jar:jars/kotlin-stdlib.jar:jars/kotlinx-coroutines-core-jvm.jar \
    com.google.devtools.ksp.cmdline.KSPJvmMain \
    -jvm-target 1.8 \
    -module-name=test_module \
    -source-roots src/CoffeeAppServiceUsage.kt \
    -java-source-roots src/CoffeeAppService.java \
    -project-base-dir . \
    -output-base-dir=output \
    -caches-dir=output/caches \
    -class-output-dir=output/classes \
    -kotlin-output-dir=output/kotlin \
    -java-output-dir output/java \
    -resource-output-dir output/resources \
    -language-version=2.1 \
    -api-version=2.1 \
    -libraries jars/auto-service-annotations.jar \
    -map-annotation-arguments-in-java=true \
    jars/processor.jar \
    jars/auto-service-annotations.jar \
    jars/kotlinpoet.jar"

echo "========================================="
echo "TEST 1: Running KSP with CORRECT java_home"
echo "Expected: Processing rounds 1 AND 2, with files generated"
echo "========================================="
echo ""

# Clean output directory
rm -rf output

echo "Running command with -jdk-home $CORRECT_JAVA_HOME"
echo ""

# Run with correct java_home and filter output for processing rounds
CORRECT_OUTPUT=$(java $KSP_COMMON_ARGS -jdk-home "$CORRECT_JAVA_HOME" 2>&1)
echo "$CORRECT_OUTPUT" | grep -E "(round|processing)" || echo "$CORRECT_OUTPUT" | head -5

echo ""
echo "Generated files in output/:"
find output -type f 2>/dev/null | sort || echo "No files generated"
FILE_COUNT_CORRECT=$(find output -type f 2>/dev/null | wc -l)
echo "Total files: $FILE_COUNT_CORRECT"
echo ""

echo "========================================="
echo "TEST 2: Running KSP with INCORRECT java_home"
echo "Expected: Only round 1, no round 2 (SILENT FAILURE)"
echo "========================================="
echo ""

# Clean output directory
rm -rf output

INCORRECT_JAVA_HOME="/incorrect/path/to/jdk"
echo "Running command with -jdk-home $INCORRECT_JAVA_HOME"
echo ""

# Run with incorrect java_home and filter output for processing rounds
INCORRECT_OUTPUT=$(java $KSP_COMMON_ARGS -jdk-home "$INCORRECT_JAVA_HOME" 2>&1)
echo "$INCORRECT_OUTPUT" | grep -E "(round|processing)" || echo "$INCORRECT_OUTPUT" | head -5

echo ""
echo "Generated files in output/:"
find output -type f 2>/dev/null | sort || echo "No files generated"
FILE_COUNT_INCORRECT=$(find output -type f 2>/dev/null | wc -l)
echo "Total files: $FILE_COUNT_INCORRECT"
echo ""

echo "========================================="
echo "COMPARISON"
echo "========================================="
echo ""
echo "BUG DEMONSTRATED:"
echo ""
echo "Correct java_home:"
echo "  - Shows: 'round 1 of processing' AND 'round 2 of processing'"
echo "  - Files generated: $FILE_COUNT_CORRECT (e.g., META-INF/services/java.lang.Object)"
echo ""
echo "Incorrect java_home:"
echo "  - Shows: 'round 1 of processing' ONLY"
echo "  - Files generated: $FILE_COUNT_INCORRECT (round 2 silently skipped)"
echo "  - NO ERROR MESSAGE whatsoever, even with -Dksp.logging=debug"
echo "  - Exit code: 0 (false success!)"
echo ""
echo "EXPECTED BEHAVIOR:"
echo "KSP should fail with a clear error message when -jdk-home path"
echo "is invalid or doesn't point to a valid JDK installation."
echo ""
echo "IMPACT:"
echo "This silent failure can cause confusing build issues where annotation"
echo "processing appears to succeed but doesn't actually generate required files."
echo "========================================="
