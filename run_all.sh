#!/usr/bin/env bash

set -euo pipefail

LOG_FILE="forge_run_$(date +%Y%m%d_%H%M%S).md"
ANVIL_LOG="anvil.log"

# ------------------------
# Cleanup handler
# ------------------------
cleanup() {
    if [[ -n "${ANVIL_PID:-}" ]]; then
        kill "$ANVIL_PID" 2>/dev/null || true
    fi
}
trap cleanup EXIT

# ------------------------
# Header
# ------------------------
echo "# 🧪 Forge Run Report" > "$LOG_FILE"
echo "" >> "$LOG_FILE"
echo "**Date:** $(date)" >> "$LOG_FILE"
echo "" >> "$LOG_FILE"

# ------------------------
# Build
# ------------------------
echo "## 🔨 Build Output" >> "$LOG_FILE"
echo '```' >> "$LOG_FILE"

if forge build >> "$LOG_FILE" 2>&1; then
    echo "✅ Build succeeded" >> "$LOG_FILE"
else
    echo "❌ Build failed" >> "$LOG_FILE"
    echo '```' >> "$LOG_FILE"
    exit 1
fi

echo '```' >> "$LOG_FILE"

# ------------------------
# Test
# ------------------------
echo "" >> "$LOG_FILE"
echo "## 🧪 Test Output" >> "$LOG_FILE"
echo '```' >> "$LOG_FILE"

set +e
TEST_OUTPUT=$(forge test -vvv 2>&1 | tee /dev/tty)
TEST_EXIT_CODE=$?
set -e

echo "$TEST_OUTPUT" >> "$LOG_FILE"
echo '```' >> "$LOG_FILE"

# ------------------------
# Test Summary
# ------------------------
echo "" >> "$LOG_FILE"
echo "## 📊 Test Summary" >> "$LOG_FILE"
echo "" >> "$LOG_FILE"

SUMMARY_LINE=$(echo "$TEST_OUTPUT" | grep -E "Ran .* tests" || true)

if [[ -n "$SUMMARY_LINE" ]]; then
    echo "$SUMMARY_LINE" >> "$LOG_FILE"
else
    echo "_Could not extract summary line_" >> "$LOG_FILE"
fi

if [[ $TEST_EXIT_CODE -eq 0 ]]; then
    echo "- ✅ All tests passed" >> "$LOG_FILE"
else
    echo "- ❌ Some tests failed" >> "$LOG_FILE"
fi

# Optional extra counts
PASSED=$(echo "$TEST_OUTPUT" | grep -c "PASS" || true)
FAILED=$(echo "$TEST_OUTPUT" | grep -c "FAIL" || true)

echo "- Passed (grep): $PASSED" >> "$LOG_FILE"
echo "- Failed (grep): $FAILED" >> "$LOG_FILE"

# ------------------------
# Start Anvil
# ------------------------
echo "" >> "$LOG_FILE"
echo "## ⛓️ Anvil Startup" >> "$LOG_FILE"
echo '```' >> "$LOG_FILE"

anvil > "$ANVIL_LOG" 2>&1 &
ANVIL_PID=$!

sleep 3

echo "Anvil started (PID: $ANVIL_PID)" >> "$LOG_FILE"
echo '```' >> "$LOG_FILE"

# ------------------------
# Deploy
# ------------------------
echo "" >> "$LOG_FILE"
echo "## 🚀 Deployment Output" >> "$LOG_FILE"
echo '```' >> "$LOG_FILE"

set +e
DEPLOY_OUTPUT=$(forge script script/Deploy.s.sol:Deploy \
    --rpc-url http://127.0.0.1:8545 \
    --broadcast 2>&1)
DEPLOY_EXIT_CODE=$?
set -e

echo "$DEPLOY_OUTPUT" >> "$LOG_FILE"

if [[ $DEPLOY_EXIT_CODE -eq 0 ]]; then
    echo "" >> "$LOG_FILE"
    echo "✅ Deployment succeeded" >> "$LOG_FILE"
else
    echo "" >> "$LOG_FILE"
    echo "❌ Deployment failed" >> "$LOG_FILE"
fi

echo '```' >> "$LOG_FILE"

# ------------------------
# Attach Anvil Logs
# ------------------------
echo "" >> "$LOG_FILE"
echo "## 📡 Anvil Logs" >> "$LOG_FILE"
echo '```' >> "$LOG_FILE"

cat "$ANVIL_LOG" >> "$LOG_FILE"

echo '```' >> "$LOG_FILE"

# ------------------------
# Done
# ------------------------
echo "" >> "$LOG_FILE"
echo "## ✅ Done" >> "$LOG_FILE"
echo "" >> "$LOG_FILE"
echo "Log file: $LOG_FILE"

echo "✔ Finished. See $LOG_FILE"