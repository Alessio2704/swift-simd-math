#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OS="$(uname -s)"
IS_WINDOWS=0
case "$OS" in
    MINGW*|MSYS*|CYGWIN*) IS_WINDOWS=1 ;;
esac

to_native_path() {
    if [ "$IS_WINDOWS" -eq 1 ] && command -v cygpath >/dev/null 2>&1; then
        cygpath -w "$1"
    else
        printf '%s\n' "$1"
    fi
}

ARCH="$(uname -m)"
if [ "$IS_WINDOWS" -eq 1 ]; then
    WIN_TARGET=""
    if command -v swift >/dev/null 2>&1; then
        WIN_TARGET="$(swift --version 2>/dev/null | sed -nE 's/^Target:[[:space:]]*([^[:space:]-]+).*/\1/p' | head -n 1 || true)"
    fi
    WIN_ARCH="${WIN_TARGET:-${VSCMD_ARG_TGT_ARCH:-${PROCESSOR_ARCHITEW6432:-${PROCESSOR_ARCHITECTURE:-$ARCH}}}}"
    case "$WIN_ARCH" in
        ARM64|arm64|aarch64) ARCH="aarch64" ;;
        AMD64|amd64|x86_64|x64) ARCH="x86_64" ;;
    esac
fi
SLEEF_HEADER="sleefinline_advsimd.h"
if [ "$ARCH" = "x86_64" ]; then
    SLEEF_HEADER="sleefinline_avx2128.h"
fi

WIN_DEPS_ROOT="${SWIFT_SIMD_MATH_DEPS_DIR:-/c/swift-simd-math-deps}"
WIN_DEPS_INCLUDE="$WIN_DEPS_ROOT/include"
WIN_DEPS_LIB="$WIN_DEPS_ROOT/lib"
WIN_DEPS_BIN="$WIN_DEPS_ROOT/bin"

BUILD_SYS_ARGS=()
if [ "$IS_WINDOWS" -eq 1 ]; then
    BUILD_SYS_ARGS=(--build-system native)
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
    ROOT_SCRATCH_ARGS=(--scratch-path "$(to_native_path "$ROOT_SCRATCH")")
fi
ROOT_INDEX_STORE="$(to_native_path "${ROOT_SCRATCH:-$REPO_ROOT/.build}/periphery-index")"

ROOT_EXTRA_BUILD_ARGS=()
if [ "$OS" = "Linux" ] || [ "$IS_WINDOWS" -eq 1 ]; then
    ROOT_EXTRA_BUILD_ARGS+=(-Xcc -fno-math-errno)
fi

ROOT_INDEX_STORE_ARGS=()
if [ "$IS_WINDOWS" -eq 0 ]; then
    ROOT_INDEX_STORE_ARGS=(-Xswiftc -index-store-path -Xswiftc "$ROOT_INDEX_STORE")
fi

echo "Running SwiftSIMDMathTests (release)..."
swift build ${BUILD_SYS_ARGS[@]+"${BUILD_SYS_ARGS[@]}"} ${ROOT_SCRATCH_ARGS[@]+"${ROOT_SCRATCH_ARGS[@]}"} \
    -c release --build-tests -Xswiftc -warnings-as-errors ${ROOT_INDEX_STORE_ARGS[@]+"${ROOT_INDEX_STORE_ARGS[@]}"} \
    ${ROOT_EXTRA_BUILD_ARGS[@]+"${ROOT_EXTRA_BUILD_ARGS[@]}"}
TEST_LOG="$(mktemp)"
trap 'rm -f "$TEST_LOG"' EXIT
swift test ${BUILD_SYS_ARGS[@]+"${BUILD_SYS_ARGS[@]}"} ${ROOT_SCRATCH_ARGS[@]+"${ROOT_SCRATCH_ARGS[@]}"} -c release --skip-build 2>&1 | tee "$TEST_LOG"
if grep -q "0 tests in 0 suites" "$TEST_LOG"; then
    echo "error: Swift Testing discovered 0 tests in 0 suites." >&2
    exit 1
fi
rm -f "$TEST_LOG"
trap - EXIT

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
            if [ "$IS_WINDOWS" -eq 1 ]; then
                if [ ! -f "$WIN_DEPS_INCLUDE/mpfr.h" ] || [ ! -f "$WIN_DEPS_INCLUDE/gmp.h" ] \
                    || [ ! -f "$WIN_DEPS_LIB/mpfr.lib" ] || [ ! -f "$WIN_DEPS_LIB/gmp.lib" ]; then
                    echo "error: GMP and MPFR are required in $WIN_DEPS_ROOT (run ./scripts/setup.sh)" >&2
                    exit 1
                fi
            elif ! (command -v pkg-config >/dev/null 2>&1 && pkg-config --exists mpfr gmp && pkg-config --atleast-version=4.2.0 mpfr); then
                echo "error: GMP/MPFR via pkg-config is required (run ./scripts/setup.sh)" >&2
                exit 1
            fi
            ;;
        SIMDBench)
            if [ "$OS" = "Linux" ] && [ ! -f "/usr/local/include/$SLEEF_HEADER" ]; then
                echo "error: /usr/local/include/$SLEEF_HEADER is required on Linux (run ./scripts/setup.sh)" >&2
                exit 1
            elif [ "$IS_WINDOWS" -eq 1 ] && [ ! -f "$WIN_DEPS_INCLUDE/$SLEEF_HEADER" ]; then
                echo "error: $WIN_DEPS_INCLUDE/$SLEEF_HEADER is required on Windows (run ./scripts/setup.sh)" >&2
                exit 1
            fi
            ;;
    esac

    tool_scratch=""
    tool_scratch_args=()
    if [ -n "$SCRATCH_BASE" ]; then
        tool_scratch="$SCRATCH_BASE/tools/$tool_name"
        tool_scratch_args=(--scratch-path "$(to_native_path "$tool_scratch")")
    fi
    tool_index_store="$(to_native_path "${tool_scratch:-$tool_dir/.build}/periphery-index")"
    native_tool_dir="$(to_native_path "$tool_dir")"

    tool_extra_build_args=()
    if [ "$OS" = "Linux" ]; then
        tool_extra_build_args+=(-Xcc -fno-math-errno)
        if [ "$ARCH" = "x86_64" ]; then
            tool_extra_build_args+=(-Xswiftc -target-cpu -Xswiftc haswell)
        fi
    elif [ "$IS_WINDOWS" -eq 1 ]; then
        tool_extra_build_args+=(-Xcc -fno-math-errno)
        case "$tool_name" in
            MPFRAudit)
                tool_extra_build_args+=(
                    -Xcc "-I$(to_native_path "$WIN_DEPS_INCLUDE")"
                    -Xlinker "/LIBPATH:$(to_native_path "$WIN_DEPS_LIB")"
                )
                ;;
            SIMDBench)
                tool_extra_build_args+=(-Xcc "-I$(to_native_path "$WIN_DEPS_INCLUDE")")
                if [ "$ARCH" = "x86_64" ]; then
                    tool_extra_build_args+=(-Xswiftc -target-cpu -Xswiftc haswell)
                fi
                ;;
        esac
    fi

    tool_index_store_args=()
    if [ "$IS_WINDOWS" -eq 0 ]; then
        tool_index_store_args=(-Xswiftc -index-store-path -Xswiftc "$tool_index_store")
    fi

    swift build ${BUILD_SYS_ARGS[@]+"${BUILD_SYS_ARGS[@]}"} ${tool_scratch_args[@]+"${tool_scratch_args[@]}"} \
        -c release --build-tests -Xswiftc -warnings-as-errors ${tool_index_store_args[@]+"${tool_index_store_args[@]}"} \
        ${tool_extra_build_args[@]+"${tool_extra_build_args[@]}"} --package-path "$native_tool_dir"

    OLD_PATH="$PATH"
    if [ "$IS_WINDOWS" -eq 1 ] && [ "$tool_name" = "MPFRAudit" ]; then
        export PATH="$WIN_DEPS_BIN:$PATH"
    fi

    if [ -d "$tool_dir/Tests" ]; then
        echo "Running Tools/$tool_name unit test suite..."
        TEST_LOG="$(mktemp)"
        trap 'rm -f "$TEST_LOG"' EXIT
        swift test ${BUILD_SYS_ARGS[@]+"${BUILD_SYS_ARGS[@]}"} ${tool_scratch_args[@]+"${tool_scratch_args[@]}"} -c release --skip-build --package-path "$native_tool_dir" 2>&1 | tee "$TEST_LOG"
        if grep -q "0 tests in 0 suites" "$TEST_LOG"; then
            echo "error: Swift Testing discovered 0 tests in 0 suites for Tools/$tool_name." >&2
            exit 1
        fi
        rm -f "$TEST_LOG"
        trap - EXIT
    fi

    case "$tool_name" in
        MPFRAudit)
            if [ -n "${CI:-}" ]; then
                echo "Running GNU MPFR exhaustive certification check across all cataloged SIMD operations..."
                swift run ${BUILD_SYS_ARGS[@]+"${BUILD_SYS_ARGS[@]}"} ${tool_scratch_args[@]+"${tool_scratch_args[@]}"} -c release --skip-build --package-path "$native_tool_dir" MPFRAudit --exhaustive
            else
                echo "Running GNU MPFR quick certification check across all cataloged SIMD operations..."
                swift run ${BUILD_SYS_ARGS[@]+"${BUILD_SYS_ARGS[@]}"} ${tool_scratch_args[@]+"${tool_scratch_args[@]}"} -c release --skip-build --package-path "$native_tool_dir" MPFRAudit --quick
            fi
            ;;
        SIMDBench)
            simdbench_divergent_args=()
            if [ "$ARCH" = "x86_64" ] && { [ "$OS" = "Linux" ] || [ "$IS_WINDOWS" -eq 1 ]; }; then
                simdbench_divergent_args+=(--min-ratio 0.50)
            fi
            echo "Running coherent head-to-head throughput & parity benchmark across all cataloged SIMD operations..."
            swift run ${BUILD_SYS_ARGS[@]+"${BUILD_SYS_ARGS[@]}"} ${tool_scratch_args[@]+"${tool_scratch_args[@]}"} -c release --skip-build --package-path "$native_tool_dir" SIMDBench
            echo "Running divergent multi-regime throughput & parity benchmark across all cataloged SIMD operations..."
            swift run ${BUILD_SYS_ARGS[@]+"${BUILD_SYS_ARGS[@]}"} ${tool_scratch_args[@]+"${tool_scratch_args[@]}"} -c release --skip-build --package-path "$native_tool_dir" SIMDBench --divergent ${simdbench_divergent_args[@]+"${simdbench_divergent_args[@]}"}
            ;;
    esac

    export PATH="$OLD_PATH"
done

echo "✓ All test & benchmark suites passed."
