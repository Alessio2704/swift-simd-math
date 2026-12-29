# Shared helpers for scripts/*.sh. Source this file; do not execute directly.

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

has_pkg_config_gmp_mpfr() {
    command -v pkg-config >/dev/null 2>&1 && pkg-config --exists mpfr gmp && pkg-config --atleast-version=4.2.0 mpfr
}

has_win_gmp_mpfr() {
    [ -f "$WIN_DEPS_INCLUDE/mpfr.h" ] && [ -f "$WIN_DEPS_INCLUDE/gmp.h" ] \
        && [ -f "$WIN_DEPS_LIB/mpfr.lib" ] && [ -f "$WIN_DEPS_LIB/gmp.lib" ]
}

find_boost_header() {
    local candidates=(
        "/opt/homebrew/include/boost/math/special_functions.hpp"
        "/usr/local/include/boost/math/special_functions.hpp"
        "/usr/include/boost/math/special_functions.hpp"
    )
    if [ "$IS_WINDOWS" -eq 1 ]; then
        candidates=("$WIN_DEPS_INCLUDE/boost/math/special_functions.hpp" "${candidates[@]}")
    fi
    local hdr
    for hdr in "${candidates[@]}"; do
        if [ -f "$hdr" ]; then
            printf '%s\n' "$hdr"
            return 0
        fi
    done
    return 1
}

discover_tool_packages() {
    TOOL_PACKAGES=()
    if [ -d "$REPO_ROOT/Tools" ]; then
        local pkg_file
        for pkg_file in "$REPO_ROOT"/Tools/*/Package.swift; do
            [ -f "$pkg_file" ] || continue
            TOOL_PACKAGES+=("$(dirname "$pkg_file")")
        done
    fi
}

require_tool_deps() {
    local tool_name="$1"
    case "$tool_name" in
        SIMDAudit)
            if [ "$IS_WINDOWS" -eq 1 ]; then
                if ! has_win_gmp_mpfr; then
                    echo "error: GMP and MPFR are required in $WIN_DEPS_ROOT (run ./scripts/setup.sh)" >&2
                    exit 1
                fi
            elif ! has_pkg_config_gmp_mpfr; then
                echo "error: GMP and GNU MPFR >= 4.2.0 via pkg-config are required (run ./scripts/setup.sh)" >&2
                exit 1
            fi
            if ! find_boost_header >/dev/null 2>&1; then
                echo "error: Boost.Math headers are required for SIMDAudit (run ./scripts/setup.sh)" >&2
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
            if ! find_boost_header >/dev/null 2>&1; then
                echo "error: Boost.Math headers are required for SIMDBench (run ./scripts/setup.sh)" >&2
                exit 1
            fi
            ;;
    esac
}

build_package_with_index() {
    local pkg_dir="$1"
    local scratch_dir="$2"
    local index_store="$3"

    local pkg_args=()
    if [ "$pkg_dir" != "$REPO_ROOT" ]; then
        pkg_args+=(--package-path "$(to_native_path "$pkg_dir")")
    fi

    local scratch_args=()
    if [ -n "$scratch_dir" ]; then
        scratch_args+=(--scratch-path "$(to_native_path "$scratch_dir")")
    fi

    local native_index_store
    native_index_store="$(to_native_path "$index_store")"

    local extra_build_args=()
    if [ "$OS" = "Linux" ]; then
        extra_build_args+=(-Xcc -fno-math-errno)
        if [ "$pkg_dir" != "$REPO_ROOT" ] && [ "$ARCH" = "x86_64" ]; then
            extra_build_args+=(-Xswiftc -target-cpu -Xswiftc haswell)
        fi
    elif [ "$IS_WINDOWS" -eq 1 ]; then
        extra_build_args+=(-Xcc -fno-math-errno)
        local tool_name=""
        if [ "$pkg_dir" != "$REPO_ROOT" ]; then
            tool_name="$(basename "$pkg_dir")"
        fi
        case "$tool_name" in
            SIMDAudit)
                extra_build_args+=(
                    -Xcc "-I$(to_native_path "$WIN_DEPS_INCLUDE")"
                    -Xlinker "/LIBPATH:$(to_native_path "$WIN_DEPS_LIB")"
                )
                ;;
            SIMDBench)
                extra_build_args+=(-Xcc "-I$(to_native_path "$WIN_DEPS_INCLUDE")")
                if [ "$ARCH" = "x86_64" ]; then
                    extra_build_args+=(-Xswiftc -target-cpu -Xswiftc haswell)
                fi
                ;;
        esac
    fi

    local index_store_args=()
    if [ "$IS_WINDOWS" -eq 0 ]; then
        index_store_args=(-Xswiftc -index-store-path -Xswiftc "$native_index_store")
    fi

    swift build ${BUILD_SYS_ARGS[@]+"${BUILD_SYS_ARGS[@]}"} ${pkg_args[@]+"${pkg_args[@]}"} ${scratch_args[@]+"${scratch_args[@]}"} \
        -c release --build-tests -Xswiftc -warnings-as-errors ${index_store_args[@]+"${index_store_args[@]}"} \
        ${extra_build_args[@]+"${extra_build_args[@]}"}

    if command -v periphery >/dev/null 2>&1 && [ ! -d "$index_store/v5" ]; then
        swift package ${BUILD_SYS_ARGS[@]+"${BUILD_SYS_ARGS[@]}"} ${pkg_args[@]+"${pkg_args[@]}"} ${scratch_args[@]+"${scratch_args[@]}"} clean
        swift build ${BUILD_SYS_ARGS[@]+"${BUILD_SYS_ARGS[@]}"} ${pkg_args[@]+"${pkg_args[@]}"} ${scratch_args[@]+"${scratch_args[@]}"} \
            -c release --build-tests -Xswiftc -warnings-as-errors ${index_store_args[@]+"${index_store_args[@]}"} \
            ${extra_build_args[@]+"${extra_build_args[@]}"}
    fi
}

run_swift_test_checked() {
    local label="$1"
    shift

    local test_log
    test_log="$(mktemp)"
    local rc=0
    swift test "$@" 2>&1 | tee "$test_log" || rc=$?
    if [ "$rc" -ne 0 ]; then
        rm -f "$test_log"
        return "$rc"
    fi
    if grep -q "0 tests in 0 suites" "$test_log"; then
        rm -f "$test_log"
        echo "error: Swift Testing discovered 0 tests in 0 suites for $label." >&2
        return 1
    fi
    rm -f "$test_log"
}
