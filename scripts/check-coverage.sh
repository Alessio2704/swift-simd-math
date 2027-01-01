#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=scripts/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

SCRATCH_BASE=""
TOOL_SCRATCH=""
SKIP_TOOL_BUILD=0
MIN_LINE_PCT=90
MIN_REGION_PCT=90

while [ "$#" -gt 0 ]; do
    case "$1" in
        --scratch-path)
            if [ "$#" -lt 2 ]; then
                echo "error: --scratch-path requires a directory argument" >&2
                exit 1
            fi
            SCRATCH_BASE="$2"
            shift 2
            ;;
        --tool-scratch-path)
            if [ "$#" -lt 2 ]; then
                echo "error: --tool-scratch-path requires a directory argument" >&2
                exit 1
            fi
            TOOL_SCRATCH="$2"
            shift 2
            ;;
        --skip-tool-build)
            SKIP_TOOL_BUILD=1
            shift
            ;;
        --min-line)
            if [ "$#" -lt 2 ]; then
                echo "error: --min-line requires a percentage argument" >&2
                exit 1
            fi
            MIN_LINE_PCT="$2"
            shift 2
            ;;
        --min-region)
            if [ "$#" -lt 2 ]; then
                echo "error: --min-region requires a percentage argument" >&2
                exit 1
            fi
            MIN_REGION_PCT="$2"
            shift 2
            ;;
        *)
            echo "error: Unknown option '$1'. Usage: $0 [--scratch-path <dir>] [--tool-scratch-path <dir>] [--skip-tool-build] [--min-line <pct>] [--min-region <pct>]" >&2
            exit 1
            ;;
    esac
done

cd "$REPO_ROOT"

COV_ARGS=()
if [ -n "$SCRATCH_BASE" ]; then
    COV_ARGS=(--scratch-path "$(to_native_path "$SCRATCH_BASE")")
fi

echo "Running kernel coverage gate (IEEE-754 + MPFR golden + math property tests)..."
run_swift_test_checked "SwiftSIMDMathTests (coverage)" \
    ${BUILD_SYS_ARGS[@]+"${BUILD_SYS_ARGS[@]}"} ${COV_ARGS[@]+"${COV_ARGS[@]}"} \
    --enable-code-coverage \
    --filter "SIMDMathIEEE754Tests|SIMDMathGoldenTests|SIMDMathPropertyTests"

CODECOV_JSON="$(swift test ${BUILD_SYS_ARGS[@]+"${BUILD_SYS_ARGS[@]}"} ${COV_ARGS[@]+"${COV_ARGS[@]}"} --show-codecov-path | tr -d '\r')"
if [ ! -f "$CODECOV_JSON" ]; then
    echo "error: Missing SwiftPM codecov JSON at $CODECOV_JSON" >&2
    exit 1
fi

TOOL_DIR="$REPO_ROOT/Tools/SIMDCoverage"
NATIVE_TOOL_DIR="$(to_native_path "$TOOL_DIR")"
TOOL_RUN_ARGS=()
if [ -n "$TOOL_SCRATCH" ]; then
    TOOL_RUN_ARGS+=(--scratch-path "$(to_native_path "$TOOL_SCRATCH")")
fi
if [ "$SKIP_TOOL_BUILD" -eq 1 ]; then
    TOOL_RUN_ARGS+=(--skip-build)
fi

swift run ${BUILD_SYS_ARGS[@]+"${BUILD_SYS_ARGS[@]}"} ${TOOL_RUN_ARGS[@]+"${TOOL_RUN_ARGS[@]}"} \
    -c release --package-path "$NATIVE_TOOL_DIR" SIMDCoverage \
    --codecov-json "$(to_native_path "$CODECOV_JSON")" \
    --min-line "$MIN_LINE_PCT" \
    --min-region "$MIN_REGION_PCT"
