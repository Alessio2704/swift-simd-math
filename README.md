# swift-simd-math

[![CI](https://github.com/Alessio2704/swift-simd-math/actions/workflows/ci.yml/badge.svg)](https://github.com/Alessio2704/swift-simd-math/actions/workflows/ci.yml)

Zero-dependency, pure-Swift vectorized double-precision (`SIMD2<Double>`, `SIMD4<Double>`, `SIMD8<Double>`) math library (`SwiftSIMDMath`) verified against GNU MPFR.

## Features

- **Zero external dependencies** — pure Swift Standard Library (`Swift 6.0+`) in `SwiftSIMDMath` and `SwiftSIMDMathTests`, targeting and CI-tested on macOS ARM64 and Linux ARM64 only.
- **42 operations across 4 categories** (126 public vector entrypoints across `SIMD2<Double>`, `SIMD4<Double>`, and `SIMD8<Double>`):
  - **Unary (31):** `exp`, `exp2`, `exp10`, `expm1`, `log`, `log2`, `log10`, `log1p`, `sin`, `cos`, `tan`, `asin`, `acos`, `atan`, `sinpi`, `cospi`, `tanpi`, `abs`, `cbrt`, `sign`, `fract`, `sinh`, `cosh`, `tanh`, `asinh`, `acosh`, `atanh`, `erf`, `erfc`, `tgamma`, `lgamma`
  - **Binary (6):** `pow`, `atan2`, `hypot`, `min`, `max`, `step`
  - **Ternary (3):** `clamp`, `mix`, `smoothstep`
  - **Dual-Unary (2):** `sincos`, `sincospi`
- **Strict IEEE-754 semantics** across signed zeros, subnormals, infinities, quiet/signaling NaNs, and bit-identical lane behavior across `SIMD2`, `SIMD4`, and `SIMD8`.
- **Standalone GNU MPFR certification tool** (`Tools/MPFRAudit`) kept in an isolated Swift package so consumers never need `mpfr`/`gmp` installed.

## Usage

Add `swift-simd-math` to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/Alessio2704/swift-simd-math.git", from: "1.0.0")
]
```

And depend on the `SwiftSIMDMath` product:

```swift
import SwiftSIMDMath

let x = SIMD8<Double>(0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8)
let y = SIMDMath.exp(x)
let (s, c) = SIMDMath.sincos(x)
```

## Accuracy & Benchmarks

- **GNU MPFR Exhaustive Audit (`MPFRAudit --exhaustive`):** `ALL CERTIFIED PASS` across **422,500,481** evaluations (42 operations + 5 reference oracles) in `103.05 s`, with `wErr: 0` (width-consistency errors) and `spErr: 0` (special-value errors).
- **macOS ARM64 Throughput vs Apple `<simd/simd.h>`:** **1.18x** geometric mean speedup across all 42 operations (`min 0.95x`, `max 2.10x`).
- **Linux ARM64 Throughput vs SLEEF / NEON:** **2.45x** geometric mean speedup across all 42 operations (**2.85x** across the 36 SLEEF-backed operations; `min 0.93x`, `max 6.13x`).

### Reproducibility Environment

- **Hardware:** Apple M4 Pro (12 CPU cores, 24 GB RAM / `25769803776` bytes, `arm64` / `aarch64`)
- **macOS:** macOS `26.7.3` (Build `25G342`), Apple Swift `6.4.2` (`swiftlang-6.4.2.1.9 clang-2100.4.1.1`), `gmp 6.3.0`, `mpfr 4.2.2`
- **Linux ARM64 (Docker `aarch64` on M4 Pro):** Ubuntu `24.04.5 LTS` (`aarch64`), Swift `6.4.3` (`swift-6.4.3-RELEASE`), `libc6:arm64 2.39-0ubuntu8.12`, `libsleef-dev:arm64 3.5.1-3`, `libmpfr-dev:arm64 4.2.1-1build1.1`
- **Benchmark Harness:** `-c release`, paired median-of-5 runs, throughput reported in `M eval/s` (million `Double` lane evaluations/s across coherent fast-path `SIMD8` sweeps, `cur += 1e-9`; `SwiftSIMDMath` vs baseline). This table measures hot-path vector throughput; cold-path and divergent-lane edge cases are verified separately by the MPFR audit and adversarial suites.

| Operation | Max ULP (Contract) | 0-ULP % | macOS vs Apple `simd` | Linux vs SLEEF / NEON |
|---|---:|---:|---:|---:|
| `exp` | 1 (`<= 1`) | 78.51% | **1.46x** (896 vs 616) | **1.82x** (SLEEF, 967 vs 530) |
| `exp2` | 1 (`<= 1`) | 91.97% | **1.59x** (1184 vs 747) | **1.84x** (SLEEF, 1112 vs 603) |
| `exp10` | 1 (`<= 1`) | 98.13% | **1.04x** (710 vs 681) | **1.26x** (SLEEF, 642 vs 509) |
| `expm1` | 2 (`<= 2`) | 95.35% | **1.03x** (710 vs 692) | **2.91x** (SLEEF, 648 vs 223) |
| `log` | 1 (`<= 1`) | 99.90% | **1.27x** (790 vs 622) | **2.48x** (SLEEF, 703 vs 284) |
| `log2` | 1 (`<= 1`) | 99.90% | **1.08x** (752 vs 699) | **2.56x** (SLEEF, 689 vs 269) |
| `log10` | 1 (`<= 1`) | 99.89% | **1.13x** (722 vs 637) | **2.34x** (SLEEF, 643 vs 275) |
| `log1p` | 1 (`<= 1`) | 90.97% | **1.13x** (615 vs 546) | **2.07x** (SLEEF, 548 vs 265) |
| `sin` | 2 (`<= 2`) | 85.36% | **1.04x** (744 vs 715) | **1.63x** (SLEEF, 687 vs 422) |
| `cos` | 2 (`<= 2`) | 85.32% | **1.11x** (750 vs 674) | **1.82x** (SLEEF, 673 vs 369) |
| `tan` | 2 (`<= 2`) | 97.21% | **1.13x** (744 vs 660) | **2.50x** (SLEEF, 700 vs 280) |
| `asin` | 2 (`<= 2`) | 86.89% | **1.06x** (645 vs 608) | **1.63x** (SLEEF, 575 vs 352) |
| `acos` | 1 (`<= 2`) | 80.32% | **1.22x** (718 vs 587) | **2.17x** (SLEEF, 618 vs 285) |
| `atan` | 2 (`<= 2`) | 99.97% | **1.25x** (676 vs 542) | **2.74x** (SLEEF, 659 vs 241) |
| `sinpi` | 2 (`<= 2`) | 99.42% | **1.13x** (940 vs 829) | **3.57x** (SLEEF, 911 vs 255) |
| `cospi` | 2 (`<= 2`) | 97.98% | **1.27x** (1064 vs 840) | **3.86x** (SLEEF, 1018 vs 263) |
| `tanpi` | 2 (`<= 2`) | 97.62% | **1.16x** (832 vs 718) | **4.30x** (SLEEF, 780 vs 181) |
| `abs` | 0 (`<= 0`) | 100.00% | **0.99x** (9722 vs 9852) | **4.47x** (SLEEF, 9585 vs 2145) |
| `cbrt` | 1 (`<= 1`) | 100.00% | **1.31x** (539 vs 413) | **3.31x** (SLEEF, 515 vs 156) |
| `sign` | 0 (`<= 0`) | 100.00% | **1.04x** (5037 vs 4827) | **1.04x** (NEON, 4769 vs 4581) |
| `fract` | 0 (`<= 0`) | 100.00% | **1.01x** (6617 vs 6583) | **0.96x** (NEON, 6205 vs 6432) |
| `sinh` | 2 (`<= 2`) | 79.27% | **0.99x** (623 vs 630) | **2.84x** (SLEEF, 571 vs 201) |
| `cosh` | 2 (`<= 2`) | 69.73% | **1.30x** (884 vs 678) | **4.09x** (SLEEF, 856 vs 209) |
| `tanh` | 2 (`<= 2`) | 99.51% | **1.09x** (571 vs 524) | **3.01x** (SLEEF, 530 vs 176) |
| `asinh` | 2 (`<= 2`) | 99.86% | **2.10x** (382 vs 182) | **3.42x** (SLEEF, 365 vs 106) |
| `acosh` | 2 (`<= 2`) | 89.60% | **1.82x** (355 vs 195) | **2.76x** (SLEEF, 316 vs 115) |
| `atanh` | 2 (`<= 2`) | 80.69% | **1.60x** (495 vs 309) | **2.87x** (SLEEF, 476 vs 166) |
| `erf` | 2 (`<= 2`) | 94.17% | **1.09x** (182 vs 167) | **2.37x** (SLEEF, 173 vs 73) |
| `erfc` | 6 (`<= 6`) | 52.44% | **0.97x** (162 vs 168) | **2.99x** (SLEEF, 150 vs 50) |
| `tgamma` | 4 (`<= 4`) | 66.05% | **1.64x** (161 vs 98) | **4.00x** (SLEEF, 150 vs 37) |
| `lgamma` | 4 (`<= 4`) | 64.61% | **1.07x** (217 vs 203) | **4.88x** (SLEEF, 195 vs 40) |
| `pow` | 2 (`<= 2`) | 78.47% | **1.49x** (392 vs 264) | **3.53x** (SLEEF, 317 vs 90) |
| `atan2` | 2 (`<= 2`) | 99.82% | **1.09x** (419 vs 386) | **2.32x** (SLEEF, 385 vs 166) |
| `hypot` | 1 (`<= 1`) | 93.25% | **1.11x** (1540 vs 1391) | **5.55x** (SLEEF, 1575 vs 284) |
| `min` | 0 (`<= 0`) | 100.00% | **0.99x** (10446 vs 10569) | **4.81x** (SLEEF, 9722 vs 2022) |
| `max` | 0 (`<= 0`) | 100.00% | **0.97x** (10138 vs 10478) | **6.13x** (SLEEF, 9781 vs 1596) |
| `step` | 0 (`<= 0`) | 100.00% | **0.95x** (3041 vs 3204) | **0.93x** (NEON, 7584 vs 8174) |
| `clamp` | 0 (`<= 0`) | 100.00% | **1.04x** (8934 vs 8560) | **1.00x** (NEON, 8164 vs 8134) |
| `mix` | 0 (`<= 0`) | 100.00% | **1.14x** (7951 vs 6948) | **0.93x** (NEON, 7454 vs 8028) |
| `smoothstep` | 0 (`<= 0`) | 100.00% | **0.96x** (3132 vs 3263) | **1.06x** (NEON, 3044 vs 2862) |
| `sincos` | 2 (`<= 2`) | 74.73% | **1.37x** (658 vs 479) | **1.73x** (SLEEF, 590 vs 341) |
| `sincospi` | 1 (`<= 2`) | 99.41% | **1.09x** (626 vs 575) | **3.24x** (SLEEF, 604 vs 186) |

> **Note on Linux SLEEF ratios (`abs`, `min`, `max`, `hypot`):** `SwiftSIMDMath` entrypoints are `@inlinable` (`@inline(__always)`), allowing LLVM to inline single-cycle NEON instructions (`fabs`, `fminnm`, `fmaxnm`) and hoist vector constants out of the loop. On Linux, the 36 `SLEEF` baselines are dynamically linked (`-lsleef`) and called across a C library boundary four times (`float64x2_t`) per `SIMD8` step, whereas the 6 `NEON` baselines (`sign`, `fract`, `step`, `clamp`, `mix`, `smoothstep`) are `static inline` in C (`0.93x–1.06x`), matching Apple `<simd/simd.h>`'s inlined behavior (`0.97x–0.99x` on `abs`/`min`/`max`).

## Verification & Testing

### Zero-Dependency Test Suite

```bash
swift test -c release
```

Includes:
- **Catalog Coverage Guard:** Verifies every `public` operation in `Sources/SwiftSIMDMath` is registered across all exhaustive enums and exposes every `SIMDVectorWidth` (`SIMD2`, `SIMD4`, `SIMD8`).
- **Grounding & Identities:** Dense domain sweeps, subnormals, large-range Payne–Hanek reduction, and mathematical identities across all widths.
- **Adversarial IEEE-754 Matrix:** All 10 IEEE-754 classes, cross-lane poison isolation, singularities, and bit-exact cross-width parity.
- **MPFR Golden Corpus Regression:** Replays GNU MPFR-certified exact 64-bit reference vectors (every op's curated domain anchors plus up to 8 distinct-regime worst-ULP inputs discovered during exhaustive certification) without requiring MPFR at test time.
- **Test-Harness Self-Tests:** Unit tests for the IEEE-754 matchers, source catalog parser, and metadata catalogs.

### Developer Setup (`scripts/setup.sh`)

Consuming `SwiftSIMDMath` via SwiftPM requires **zero** setup or system libraries. For contributors developing or running the full MPFR audit and lint hooks locally, run:

```bash
./scripts/setup.sh
```

This configures `git config core.hooksPath .githooks` and installs any missing developer tools (`pkg-config`, `gmp`, `mpfr`, plus `libsleef-dev` on Linux and `swiftlint` / `periphery` on macOS). Both the git hooks and GitHub Actions CI delegate to `./scripts/check-build.sh` and `./scripts/check-test.sh`.

### Optional GNU MPFR Certification Tool (`Tools/MPFRAudit`)

After running `./scripts/setup.sh` (or installing `gmp`, `mpfr`, and `pkg-config` manually):

```bash
# Run MPFR tool unit tests
swift test -c release --package-path Tools/MPFRAudit

# Quick certification (10,000 samples/op, ~0.5 s — also run by pre-push hook)
swift run -c release --package-path Tools/MPFRAudit MPFRAudit --quick

# Full certification (100,000 samples/op, ~4.7 s)
swift run -c release --package-path Tools/MPFRAudit MPFRAudit

# Deep certification (1,000,000 samples/op = 42M+ evals, ~48 s)
swift run -c release --package-path Tools/MPFRAudit MPFRAudit --deep

# Exhaustive certification (10,000,000 samples/op = 422M+ evals, ~1.7 min — also run by CI) + regenerate golden corpus
swift run -c release --package-path Tools/MPFRAudit MPFRAudit \
  --exhaustive --emit-golden Tests/SwiftSIMDMathTests

# Custom sample budget
swift run -c release --package-path Tools/MPFRAudit MPFRAudit --samples 500000
```

Passing `--emit-golden Tests/SwiftSIMDMathTests` writes every operation's curated `goldenAnchors` plus up to 8 distinct-regime worst-ULP inputs discovered during the sweep as exact 64-bit IEEE-754 hex bit patterns, automatically partitioning generated files to stay within strict lint limits and cleaning stale slices.

### Standalone Benchmark Tool (`Tools/SIMDBench`)

`Tools/SIMDBench` benchmarks all 42 `SIMD8<Double>` operations head-to-head against Apple `<simd/simd.h>` on macOS ARM64 (zero external dependencies) and against SLEEF AdvSIMD (`float64x2_t`) + ARM64 NEON intrinsics on Linux ARM64 (`libsleef-dev` via `./scripts/setup.sh`), while verifying single-vector ULP and accumulator parity:

```bash
# Run SIMDBench coverage, 42-op baseline parity, and fault-injection unit tests
swift test -c release --package-path Tools/SIMDBench

# Run full head-to-head benchmark (enforces parity and >= 0.90x throughput)
swift run -c release --package-path Tools/SIMDBench SIMDBench

# Run divergent multi-regime 1,024-vector benchmark (mixed branches & cold paths, >= 0.90x)
swift run -c release --package-path Tools/SIMDBench SIMDBench --divergent

# Quick smoke run or custom ratio threshold / report-only mode
swift run -c release --package-path Tools/SIMDBench SIMDBench --quick
swift run -c release --package-path Tools/SIMDBench SIMDBench --min-ratio 0.90 --no-fail
```

## License

Released under the [MIT License](LICENSE).
