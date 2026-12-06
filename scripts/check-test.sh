#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OS="$(uname -s)"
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

ROOT_SCRATCH_ARGS=()
MPFR_SCRATCH_ARGS=()
BENCH_SCRATCH_ARGS=()
if [ -n "$SCRATCH_BASE" ]; then
    ROOT_SCRATCH_ARGS=(--scratch-path "$SCRATCH_BASE/root")
    MPFR_SCRATCH_ARGS=(--scratch-path "$SCRATCH_BASE/mpfr")
    BENCH_SCRATCH_ARGS=(--scratch-path "$SCRATCH_BASE/bench")
fi

echo "Running SwiftSIMDMathTests (release)..."
swift test ${ROOT_SCRATCH_ARGS[@]+"${ROOT_SCRATCH_ARGS[@]}"} -c release

if command -v pkg-config >/dev/null 2>&1 && pkg-config --exists mpfr gmp; then
    MPFR_TOOL="$REPO_ROOT/Tools/MPFRAudit"
    echo "Running Tools/MPFRAudit unit test suite (CMPFRBridge, emitter, fault injection, samplers)..."
    swift test ${MPFR_SCRATCH_ARGS[@]+"${MPFR_SCRATCH_ARGS[@]}"} -c release --package-path "$MPFR_TOOL"
    if [ -n "${CI:-}" ]; then
        echo "Running GNU MPFR exhaustive certification check across all cataloged SIMD operations..."
        swift run ${MPFR_SCRATCH_ARGS[@]+"${MPFR_SCRATCH_ARGS[@]}"} -c release --package-path "$MPFR_TOOL" MPFRAudit --exhaustive
    else
        echo "Running GNU MPFR quick certification check across all cataloged SIMD operations..."
        swift run ${MPFR_SCRATCH_ARGS[@]+"${MPFR_SCRATCH_ARGS[@]}"} -c release --package-path "$MPFR_TOOL" MPFRAudit --quick
    fi
else
    echo "error: GMP/MPFR via pkg-config is required (run ./scripts/setup.sh)" >&2
    exit 1
fi

if [ "$OS" = "Darwin" ] || (command -v pkg-config >/dev/null 2>&1 && pkg-config --exists sleef); then
    BENCH_TOOL="$REPO_ROOT/Tools/SIMDBench"
    echo "Running Tools/SIMDBench unit test suite (42-op baseline parity, coverage, fault injection)..."
    swift test ${BENCH_SCRATCH_ARGS[@]+"${BENCH_SCRATCH_ARGS[@]}"} -c release --package-path "$BENCH_TOOL"
    echo "Running coherent head-to-head throughput & parity benchmark across all cataloged SIMD operations..."
    swift run ${BENCH_SCRATCH_ARGS[@]+"${BENCH_SCRATCH_ARGS[@]}"} -c release --package-path "$BENCH_TOOL" SIMDBench
    echo "Running divergent multi-regime throughput & parity benchmark across all cataloged SIMD operations..."
    swift run ${BENCH_SCRATCH_ARGS[@]+"${BENCH_SCRATCH_ARGS[@]}"} -c release --package-path "$BENCH_TOOL" SIMDBench --divergent
elif [ "$OS" = "Linux" ]; then
    echo "error: SLEEF via pkg-config is required on Linux (run ./scripts/setup.sh)" >&2
    exit 1
fi

echo "✓ All test & benchmark suites passed."
