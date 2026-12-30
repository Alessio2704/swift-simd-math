#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=scripts/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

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

discover_tool_packages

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

run_periphery_public_lib_scan() {
    local index_store="$1"

    if command -v periphery >/dev/null 2>&1; then
        echo "Running Periphery unused code analysis (SwiftSIMDMath public library)..."
        (cd "$REPO_ROOT" && periphery scan --config "$REPO_ROOT/.periphery.yml" \
            --index-store-path "$index_store" --skip-build \
            --report-include "Sources/SwiftSIMDMath/**" --report-include "Tests/**") || PERIPHERY_FAILED=1
    elif [ "$OS" = "Darwin" ]; then
        echo "error: periphery is required on macOS (run ./scripts/setup.sh)" >&2
        exit 1
    fi
}

run_periphery_cross_package_scan() {
    if command -v periphery >/dev/null 2>&1; then
        echo "Running Periphery cross-package unused code analysis (support libs & tools)..."
        (cd "$REPO_ROOT" && periphery scan --config "$REPO_ROOT/.periphery-internal.yml" \
            "${PERIPHERY_INDEX_ARGS[@]}" --skip-build \
            --report-include "Sources/SwiftSIMDMathTestSupport/**" \
            --report-include "Sources/_SIMDTesting/**" \
            --report-include "Tools/*/Sources/**" \
            --index-exclude "**/*SelfTests.swift" \
            --index-exclude "Tools/*/Tests/**" \
            --index-exclude "Tests/_SIMDTestingTests/**") || PERIPHERY_FAILED=1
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
PERIPHERY_INDEX_ARGS=(--index-store-path "$ROOT_INDEX_STORE")

build_package_with_index "$REPO_ROOT" "$ROOT_SCRATCH" "$ROOT_INDEX_STORE"

for tool_dir in ${TOOL_PACKAGES[@]+"${TOOL_PACKAGES[@]}"}; do
    tool_name="$(basename "$tool_dir")"
    require_tool_deps "$tool_name"

    echo "Compile-checking Tools/$tool_name..."
    tool_scratch=""
    if [ -n "$SCRATCH_BASE" ]; then
        tool_scratch="$SCRATCH_BASE/tools/$tool_name"
    fi
    tool_index_store="${tool_scratch:-$tool_dir/.build}/periphery-index"
    PERIPHERY_INDEX_ARGS+=(--index-store-path "$tool_index_store")

    build_package_with_index "$tool_dir" "$tool_scratch" "$tool_index_store"
done

run_periphery_public_lib_scan "$ROOT_INDEX_STORE"
run_periphery_cross_package_scan

if [ "$PERIPHERY_FAILED" -ne 0 ]; then
    echo "error: Periphery detected unused code." >&2
    exit 1
fi

echo "✓ Build & static verification checks passed."
