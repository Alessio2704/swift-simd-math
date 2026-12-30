#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=scripts/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

SCRATCH_BASE=""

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
        *)
            echo "error: Unknown option '$1'. Usage: $0 [--scratch-path <dir>]" >&2
            exit 1
            ;;
    esac
done

cd "$REPO_ROOT"

ROOT_SCRATCH=""
ROOT_SCRATCH_ARGS=()
if [ -n "$SCRATCH_BASE" ]; then
    ROOT_SCRATCH="$SCRATCH_BASE/root"
    ROOT_SCRATCH_ARGS=(--scratch-path "$(to_native_path "$ROOT_SCRATCH")")
fi
ROOT_INDEX_STORE="${ROOT_SCRATCH:-$REPO_ROOT/.build}/periphery-index"

echo "Running SwiftSIMDMathTests (release)..."
build_package_with_index "$REPO_ROOT" "$ROOT_SCRATCH" "$ROOT_INDEX_STORE"
run_swift_test_checked "SwiftSIMDMathTests" \
    ${BUILD_SYS_ARGS[@]+"${BUILD_SYS_ARGS[@]}"} ${ROOT_SCRATCH_ARGS[@]+"${ROOT_SCRATCH_ARGS[@]}"} -c release --skip-build

discover_tool_packages

for tool_dir in ${TOOL_PACKAGES[@]+"${TOOL_PACKAGES[@]}"}; do
    tool_name="$(basename "$tool_dir")"
    require_tool_deps "$tool_name"

    tool_scratch=""
    tool_scratch_args=()
    if [ -n "$SCRATCH_BASE" ]; then
        tool_scratch="$SCRATCH_BASE/tools/$tool_name"
        tool_scratch_args=(--scratch-path "$(to_native_path "$tool_scratch")")
    fi
    tool_index_store="${tool_scratch:-$tool_dir/.build}/periphery-index"
    native_tool_dir="$(to_native_path "$tool_dir")"

    build_package_with_index "$tool_dir" "$tool_scratch" "$tool_index_store"

    OLD_PATH="$PATH"
    if [ "$IS_WINDOWS" -eq 1 ] && [ "$tool_name" = "SIMDAudit" ]; then
        export PATH="$WIN_DEPS_BIN:$PATH"
    fi

    if [ -d "$tool_dir/Tests" ]; then
        echo "Running Tools/$tool_name unit test suite..."
        run_swift_test_checked "Tools/$tool_name" \
            ${BUILD_SYS_ARGS[@]+"${BUILD_SYS_ARGS[@]}"} ${tool_scratch_args[@]+"${tool_scratch_args[@]}"} \
            -c release --skip-build --package-path "$native_tool_dir"
    fi

    case "$tool_name" in
        SIMDCoverage)
            cov_args=(--skip-tool-build)
            if [ -n "$SCRATCH_BASE" ]; then
                cov_args+=(--scratch-path "$SCRATCH_BASE/coverage")
            else
                cov_args+=(--scratch-path "$REPO_ROOT/.build/coverage")
            fi
            if [ -n "$tool_scratch" ]; then
                cov_args+=(--tool-scratch-path "$tool_scratch")
            fi
            "$REPO_ROOT/scripts/check-coverage.sh" "${cov_args[@]}"
            ;;
        SIMDAudit)
            if [ -n "${CI:-}" ]; then
                echo "Running exhaustive accuracy certification check across all cataloged SIMD operations..."
                swift run ${BUILD_SYS_ARGS[@]+"${BUILD_SYS_ARGS[@]}"} ${tool_scratch_args[@]+"${tool_scratch_args[@]}"} \
                    -c release --skip-build --package-path "$native_tool_dir" SIMDAudit --exhaustive
            else
                echo "Running quick accuracy certification check across all cataloged SIMD operations..."
                swift run ${BUILD_SYS_ARGS[@]+"${BUILD_SYS_ARGS[@]}"} ${tool_scratch_args[@]+"${tool_scratch_args[@]}"} \
                    -c release --skip-build --package-path "$native_tool_dir" SIMDAudit --quick
            fi
            ;;
        SIMDBench)
            simdbench_divergent_args=()
            if [ "$ARCH" = "x86_64" ] && { [ "$OS" = "Linux" ] || [ "$IS_WINDOWS" -eq 1 ]; }; then
                simdbench_divergent_args+=(--min-ratio 0.50)
            fi
            echo "Running coherent head-to-head throughput & parity benchmark across all cataloged SIMD operations..."
            swift run ${BUILD_SYS_ARGS[@]+"${BUILD_SYS_ARGS[@]}"} ${tool_scratch_args[@]+"${tool_scratch_args[@]}"} \
                -c release --skip-build --package-path "$native_tool_dir" SIMDBench
            echo "Running divergent multi-regime throughput & parity benchmark across all cataloged SIMD operations..."
            swift run ${BUILD_SYS_ARGS[@]+"${BUILD_SYS_ARGS[@]}"} ${tool_scratch_args[@]+"${tool_scratch_args[@]}"} \
                -c release --skip-build --package-path "$native_tool_dir" SIMDBench --divergent \
                ${simdbench_divergent_args[@]+"${simdbench_divergent_args[@]}"}
            ;;
    esac

    export PATH="$OLD_PATH"
done

echo "✓ All test & benchmark suites passed."
