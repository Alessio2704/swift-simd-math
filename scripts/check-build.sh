#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OS="$(uname -s)"
ARCH="$(uname -m)"
SLEEF_HEADER="sleefinline_advsimd.h"
if [ "$ARCH" = "x86_64" ]; then
    SLEEF_HEADER="sleefinline_avx2128.h"
fi
FIX_FORMAT=0
STAGE_FORMATTED=0
SCRATCH_BASE=""

while [ "$#" -gt 0 ]; do
    case "$1" in
        --fix) FIX_FORMAT=1; shift ;;
        --stage-formatted) STAGE_FORMATTED=1; shift ;;
        --scratch-path)
            if [ "$#" -lt 2 ]; then
                echo "error: --scratch-path requires a directory argument" >&2
                exit 1
            fi
            SCRATCH_BASE="$2"
            shift 2
            ;;
        *)
            echo "error: Unknown option '$1'. Usage: $0 [--fix] [--stage-formatted] [--scratch-path <dir>]" >&2
            exit 1
            ;;
    esac
done

cd "$REPO_ROOT"

TOOL_PACKAGES=()
if [ -d "$REPO_ROOT/Tools" ]; then
    for pkg_file in "$REPO_ROOT"/Tools/*/Package.swift; do
        [ -f "$pkg_file" ] || continue
        TOOL_PACKAGES+=("$(dirname "$pkg_file")")
    done
fi

FORMAT_PATHS=("Sources" "Tests")
for tool_dir in ${TOOL_PACKAGES[@]+"${TOOL_PACKAGES[@]}"}; do
    tool_rel="${tool_dir#"$REPO_ROOT/"}"
    if [ -d "$tool_dir/Sources" ]; then
        FORMAT_PATHS+=("$tool_rel/Sources")
    fi
    if [ -d "$tool_dir/Tests" ]; then
        FORMAT_PATHS+=("$tool_rel/Tests")
    fi
done

echo "Running build & static verification checks..."

if [ "$FIX_FORMAT" -eq 1 ]; then
    swift format --in-place --recursive "${FORMAT_PATHS[@]}"
fi
swift format lint --strict --recursive "${FORMAT_PATHS[@]}"

if command -v swiftlint >/dev/null 2>&1; then
    swiftlint lint --strict
elif [ "$OS" = "Darwin" ]; then
    echo "error: swiftlint is required on macOS (run ./scripts/setup.sh)" >&2
    exit 1
fi

if [ "$STAGE_FORMATTED" -eq 1 ]; then
    git add -u
fi

PERIPHERY_FAILED=0

build_package_with_index() {
    local pkg_dir="$1"
    local scratch_dir="$2"
    local index_store="$3"

    local pkg_args=()
    if [ "$pkg_dir" != "$REPO_ROOT" ]; then
        pkg_args+=(--package-path "$pkg_dir")
    fi

    local scratch_args=()
    if [ -n "$scratch_dir" ]; then
        scratch_args+=(--scratch-path "$scratch_dir")
    fi

    local extra_build_args=()
    if [ "$OS" = "Linux" ]; then
        extra_build_args+=(-Xcc -fno-math-errno)
        if [ "$pkg_dir" != "$REPO_ROOT" ] && [ "$ARCH" = "x86_64" ]; then
            extra_build_args+=(-Xswiftc -target-cpu -Xswiftc haswell)
        fi
    fi

    swift build ${pkg_args[@]+"${pkg_args[@]}"} ${scratch_args[@]+"${scratch_args[@]}"} \
        -c release --build-tests -Xswiftc -warnings-as-errors -Xswiftc -index-store-path -Xswiftc "$index_store" \
        ${extra_build_args[@]+"${extra_build_args[@]}"}

    if command -v periphery >/dev/null 2>&1 && [ ! -d "$index_store/v5" ]; then
        swift package ${pkg_args[@]+"${pkg_args[@]}"} ${scratch_args[@]+"${scratch_args[@]}"} clean
        swift build ${pkg_args[@]+"${pkg_args[@]}"} ${scratch_args[@]+"${scratch_args[@]}"} \
            -c release --build-tests -Xswiftc -warnings-as-errors -Xswiftc -index-store-path -Xswiftc "$index_store" \
            ${extra_build_args[@]+"${extra_build_args[@]}"}
    fi
}

run_periphery_scan() {
    local label="$1"
    local pkg_dir="$2"
    local index_store="$3"

    if command -v periphery >/dev/null 2>&1; then
        echo "Running Periphery unused code analysis ($label)..."
        if [ -f "$pkg_dir/.periphery.yml" ]; then
            (cd "$pkg_dir" && periphery scan --index-store-path "$index_store" --skip-build) || PERIPHERY_FAILED=1
        else
            (cd "$pkg_dir" && periphery scan --index-store-path "$index_store" --skip-build \
                --strict --retain-assign-only-properties --report-include "Sources/**" --report-include "Tests/**") || PERIPHERY_FAILED=1
        fi
    elif [ "$OS" = "Darwin" ]; then
        echo "error: periphery is required on macOS (run ./scripts/setup.sh)" >&2
        exit 1
    fi
}

ROOT_SCRATCH=""
if [ -n "$SCRATCH_BASE" ]; then
    ROOT_SCRATCH="$SCRATCH_BASE/root"
fi
ROOT_INDEX_STORE="${ROOT_SCRATCH:-$REPO_ROOT/.build}/periphery-index"

build_package_with_index "$REPO_ROOT" "$ROOT_SCRATCH" "$ROOT_INDEX_STORE"
run_periphery_scan "SwiftSIMDMath" "$REPO_ROOT" "$ROOT_INDEX_STORE"

for tool_dir in ${TOOL_PACKAGES[@]+"${TOOL_PACKAGES[@]}"}; do
    tool_name="$(basename "$tool_dir")"
    case "$tool_name" in
        MPFRAudit)
            if ! (command -v pkg-config >/dev/null 2>&1 && pkg-config --exists mpfr gmp && pkg-config --atleast-version=4.2.0 mpfr); then
                echo "error: GMP and GNU MPFR >= 4.2.0 via pkg-config are required (run ./scripts/setup.sh)" >&2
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

    echo "Compile-checking Tools/$tool_name..."
    tool_scratch=""
    if [ -n "$SCRATCH_BASE" ]; then
        tool_scratch="$SCRATCH_BASE/tools/$tool_name"
    fi
    tool_index_store="${tool_scratch:-$tool_dir/.build}/periphery-index"

    build_package_with_index "$tool_dir" "$tool_scratch" "$tool_index_store"
    run_periphery_scan "Tools/$tool_name" "$tool_dir" "$tool_index_store"
done

if [ "$PERIPHERY_FAILED" -ne 0 ]; then
    echo "error: Periphery detected unused code." >&2
    exit 1
fi

echo "✓ Build & static verification checks passed."
