#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=scripts/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

SCRATCH_BASE=""
MIN_LINE_PCT=90
MIN_REGION_PCT=85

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
        --min-line)
            MIN_LINE_PCT="$2"
            shift 2
            ;;
        --min-region)
            MIN_REGION_PCT="$2"
            shift 2
            ;;
        *)
            echo "error: Unknown option '$1'. Usage: $0 [--scratch-path <dir>] [--min-line <pct>] [--min-region <pct>]" >&2
            exit 1
            ;;
    esac
done

if ! command -v python3 >/dev/null 2>&1; then
    echo "NOTE: python3 not found on $OS; skipping kernel branch/line coverage gate."
    exit 0
fi

cd "$REPO_ROOT"

COV_ARGS=()
if [ -n "$SCRATCH_BASE" ]; then
    COV_ARGS=(--scratch-path "$(to_native_path "$SCRATCH_BASE")")
fi

echo "Running kernel coverage gate (IEEE-754 + MPFR golden + invariant tests)..."
swift test ${BUILD_SYS_ARGS[@]+"${BUILD_SYS_ARGS[@]}"} ${COV_ARGS[@]+"${COV_ARGS[@]}"} \
    --enable-code-coverage \
    --filter "SIMDMathIEEE754Tests|SIMDMathGoldenTests|SIMDMathInvariantTests"

CODECOV_JSON="$(swift test ${BUILD_SYS_ARGS[@]+"${BUILD_SYS_ARGS[@]}"} ${COV_ARGS[@]+"${COV_ARGS[@]}"} --show-codecov-path)"
if [ ! -f "$CODECOV_JSON" ]; then
    echo "error: Missing SwiftPM codecov JSON at $CODECOV_JSON" >&2
    exit 1
fi

python3 - "$CODECOV_JSON" "$MIN_LINE_PCT" "$MIN_REGION_PCT" <<'PY'
import json, pathlib, re, shutil, subprocess, sys

summary_path, min_line, min_region = sys.argv[1], float(sys.argv[2]), float(sys.argv[3])
data = json.loads(pathlib.Path(summary_path).read_text())
files = data["data"][0]["files"]
kernels = [f for f in files if "/Sources/SwiftSIMDMath/Kernels/" in f["filename"] and f["filename"].endswith(".swift")]
kernels.sort(key=lambda f: f["filename"])

if not kernels:
    print("error: No kernel files found in llvm-cov export", file=sys.stderr)
    sys.exit(1)

print("\n--- SwiftSIMDMath Kernel Coverage Summary (IEEE-754 + Golden + Invariants) ---")
print(f"{'Kernel File':<32} | {'Lines %':>8} | {'Regions %':>9} | {'Missed Lines':>12}")
failed = []
for f in kernels:
    name = pathlib.Path(f["filename"]).name
    lines = f["summary"]["lines"]
    regions = f["summary"]["regions"]
    lp = float(lines["percent"])
    rp = float(regions["percent"])
    missed = int(lines["count"]) - int(lines["covered"])
    status = "OK"
    if lp < min_line or rp < min_region:
        status = "FAIL"
        failed.append((name, lp, rp))
    print(f"{name:<32} | {lp:7.2f}% | {rp:8.2f}% | {missed:12d}  [{status}]")

# Gate 3: zero unexecuted named Swift functions in Sources/SwiftSIMDMath/Kernels/
zero_funcs = []
for fn in data["data"][0].get("functions", []):
    fn_files = [p for p in fn.get("filenames", []) if "/Sources/SwiftSIMDMath/Kernels/" in p and p.endswith(".swift")]
    if not fn_files or fn.get("count", 0) != 0:
        continue
    mangled = fn.get("name", "")
    # Keep named Swift func / static func symbols (end in F or FZ); skip compiler-synthesized closures/thunks.
    if not re.search(r"FZ?$", mangled):
        continue
    zero_funcs.append((pathlib.Path(fn_files[0]).name, mangled))

if zero_funcs:
    demangle = shutil.which("swift")
    demangled_map = {}
    if demangle:
        try:
            out = subprocess.check_output(
                [demangle, "demangle", "--simplified"],
                input="\n".join(m for _, m in zero_funcs),
                text=True,
            )
            for (_, m), d in zip(zero_funcs, out.splitlines()):
                demangled_map[m] = d.strip() or m
        except Exception:
            pass
    print("\nUnexecuted named kernel functions (must be covered via spec cold regimes or removed):", file=sys.stderr)
    for fname, mangled in sorted(zero_funcs):
        print(f"  - {fname}: {demangled_map.get(mangled, mangled)}", file=sys.stderr)

if failed:
    print(f"\nCoverage gate FAILED (floors: lines >= {min_line:.0f}%, regions >= {min_region:.0f}%):", file=sys.stderr)
    for name, lp, rp in failed:
        print(f"  - {name}: lines={lp:.2f}%, regions={rp:.2f}%", file=sys.stderr)
if failed or zero_funcs:
    sys.exit(1)

print(f"\n✓ Kernel coverage gate passed (floors: lines >= {min_line:.0f}%, regions >= {min_region:.0f}%, 0 unexecuted named functions).")
PY
