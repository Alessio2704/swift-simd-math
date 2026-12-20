#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OS="$(uname -s)"
ARCH="$(uname -m)"
SLEEF_HEADER="sleefinline_advsimd.h"
if [ "$ARCH" = "x86_64" ]; then
    SLEEF_HEADER="sleefinline_avx2128.h"
fi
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
    ROOT_SCRATCH_ARGS=(--scratch-path "$ROOT_SCRATCH")
fi
ROOT_INDEX_STORE="${ROOT_SCRATCH:-$REPO_ROOT/.build}/periphery-index"

ROOT_EXTRA_BUILD_ARGS=()
if [ "$OS" = "Linux" ]; then
    ROOT_EXTRA_BUILD_ARGS+=(-Xcc -fno-math-errno)
fi

echo "Running SwiftSIMDMathTests (release)..."
swift build ${ROOT_SCRATCH_ARGS[@]+"${ROOT_SCRATCH_ARGS[@]}"} \
    -c release --build-tests -Xswiftc -warnings-as-errors -Xswiftc -index-store-path -Xswiftc "$ROOT_INDEX_STORE" \
    ${ROOT_EXTRA_BUILD_ARGS[@]+"${ROOT_EXTRA_BUILD_ARGS[@]}"}
swift test ${ROOT_SCRATCH_ARGS[@]+"${ROOT_SCRATCH_ARGS[@]}"} -c release --skip-build

TOOL_PACKAGES=()
if [ -d "$REPO_ROOT/Tools" ]; then
    for pkg_file in "$REPO_ROOT"/Tools/*/Package.swift; do
        [ -f "$pkg_file" ] || continue
        TOOL_PACKAGES+=("$(dirname "$pkg_file")")
    done
fi

for tool_dir in ${TOOL_PACKAGES[@]+"${TOOL_PACKAGES[@]}"}; do
    tool_name="$(basename "$tool_dir")"
    case "$tool_name" in
        MPFRAudit)
            if ! (command -v pkg-config >/dev/null 2>&1 && pkg-config --exists mpfr gmp && pkg-config --atleast-version=4.2.0 mpfr); then
                echo "error: GMP/MPFR via pkg-config is required (run ./scripts/setup.sh)" >&2
                exit 1
            fi
            ;;
        SIMDBench)
            if [ "$OS" = "Linux" ] && [ ! -f "/usr/local/include/$SLEEF_HEADER" ]; then
                echo "error: /usr/local/include/$SLEEF_HEADER is required on Linux (run ./scripts/setup.sh)" >&2
                exit 1
            fi
            ;;
    esac

    tool_scratch=""
    tool_scratch_args=()
    if [ -n "$SCRATCH_BASE" ]; then
        tool_scratch="$SCRATCH_BASE/tools/$tool_name"
        tool_scratch_args=(--scratch-path "$tool_scratch")
    fi
    tool_index_store="${tool_scratch:-$tool_dir/.build}/periphery-index"

    tool_extra_build_args=()
    if [ "$OS" = "Linux" ]; then
        tool_extra_build_args+=(-Xcc -fno-math-errno)
        if [ "$ARCH" = "x86_64" ]; then
            tool_extra_build_args+=(-Xswiftc -target-cpu -Xswiftc haswell)
        fi
    fi

    swift build ${tool_scratch_args[@]+"${tool_scratch_args[@]}"} \
        -c release --build-tests -Xswiftc -warnings-as-errors -Xswiftc -index-store-path -Xswiftc "$tool_index_store" \
        ${tool_extra_build_args[@]+"${tool_extra_build_args[@]}"} --package-path "$tool_dir"

    if [ -d "$tool_dir/Tests" ]; then
        echo "Running Tools/$tool_name unit test suite..."
        swift test ${tool_scratch_args[@]+"${tool_scratch_args[@]}"} -c release --skip-build --package-path "$tool_dir"
    fi

    case "$tool_name" in
        MPFRAudit)
            if [ -n "${CI:-}" ]; then
                echo "Running GNU MPFR exhaustive certification check across all cataloged SIMD operations..."
                swift run ${tool_scratch_args[@]+"${tool_scratch_args[@]}"} -c release --skip-build --package-path "$tool_dir" MPFRAudit --exhaustive
            else
                echo "Running GNU MPFR quick certification check across all cataloged SIMD operations..."
                swift run ${tool_scratch_args[@]+"${tool_scratch_args[@]}"} -c release --skip-build --package-path "$tool_dir" MPFRAudit --quick
            fi
            ;;
        SIMDBench)
            simdbench_divergent_args=()
            if [ "$OS" = "Linux" ] && [ "$ARCH" = "x86_64" ]; then
                simdbench_divergent_args+=(--min-ratio 0.50)
            fi
            echo "Running coherent head-to-head throughput & parity benchmark across all cataloged SIMD operations..."
            swift run ${tool_scratch_args[@]+"${tool_scratch_args[@]}"} -c release --skip-build --package-path "$tool_dir" SIMDBench
            echo "Running divergent multi-regime throughput & parity benchmark across all cataloged SIMD operations..."
            swift run ${tool_scratch_args[@]+"${tool_scratch_args[@]}"} -c release --skip-build --package-path "$tool_dir" SIMDBench --divergent ${simdbench_divergent_args[@]+"${simdbench_divergent_args[@]}"}
            ;;
    esac
done

echo "✓ All test & benchmark suites passed."
