#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OS="$(uname -s)"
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

FORMAT_PATHS=(
    "Sources"
    "Tests"
    "Tools/MPFRAudit/Sources/MPFRAuditCore"
    "Tools/MPFRAudit/Sources/MPFRAudit"
    "Tools/MPFRAudit/Tests"
    "Tools/SIMDBench/Sources/SIMDBenchCore"
    "Tools/SIMDBench/Sources/SIMDBench"
    "Tools/SIMDBench/Tests"
)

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

ROOT_SCRATCH_ARGS=()
MPFR_SCRATCH_ARGS=()
BENCH_SCRATCH_ARGS=()
INDEX_STORE="$REPO_ROOT/.build/out"
if [ -n "$SCRATCH_BASE" ]; then
    ROOT_SCRATCH_ARGS=(--scratch-path "$SCRATCH_BASE/root")
    MPFR_SCRATCH_ARGS=(--scratch-path "$SCRATCH_BASE/mpfr")
    BENCH_SCRATCH_ARGS=(--scratch-path "$SCRATCH_BASE/bench")
    INDEX_STORE="$SCRATCH_BASE/root/out"
fi

swift build ${ROOT_SCRATCH_ARGS[@]+"${ROOT_SCRATCH_ARGS[@]}"} \
    -c release --build-tests -Xswiftc -warnings-as-errors -Xswiftc -index-store-path -Xswiftc "$INDEX_STORE"

if command -v periphery >/dev/null 2>&1; then
    echo "Running Periphery unused code analysis (SwiftSIMDMath)..."
    periphery scan --index-store-path "$INDEX_STORE" --skip-build
elif [ "$OS" = "Darwin" ]; then
    echo "error: periphery is required on macOS (run ./scripts/setup.sh)" >&2
    exit 1
fi

if command -v pkg-config >/dev/null 2>&1 && pkg-config --exists mpfr gmp && pkg-config --atleast-version=4.2.0 mpfr; then
    echo "Compile-checking Tools/MPFRAudit..."
    swift build ${MPFR_SCRATCH_ARGS[@]+"${MPFR_SCRATCH_ARGS[@]}"} \
        -c release --build-tests -Xswiftc -warnings-as-errors --package-path "$REPO_ROOT/Tools/MPFRAudit"
else
    echo "error: GMP and GNU MPFR >= 4.2.0 via pkg-config are required (run ./scripts/setup.sh)" >&2
    exit 1
fi

if [ "$OS" = "Darwin" ] || [ -f /usr/local/include/sleefinline_advsimd.h ]; then
    echo "Compile-checking Tools/SIMDBench..."
    swift build ${BENCH_SCRATCH_ARGS[@]+"${BENCH_SCRATCH_ARGS[@]}"} \
        -c release --build-tests -Xswiftc -warnings-as-errors --package-path "$REPO_ROOT/Tools/SIMDBench"
elif [ "$OS" = "Linux" ]; then
    echo "error: /usr/local/include/sleefinline_advsimd.h is required on Linux (run ./scripts/setup.sh)" >&2
    exit 1
fi

echo "✓ Build & static verification checks passed."
