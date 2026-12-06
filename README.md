# swift-simd-math

[![CI](https://github.com/Alessio2704/swift-simd-math/actions/workflows/ci.yml/badge.svg)](https://github.com/Alessio2704/swift-simd-math/actions/workflows/ci.yml)

Zero-dependency, pure-Swift vectorized double-precision (`SIMD2<Double>`, `SIMD4<Double>`, `SIMD8<Double>`) math library (`SwiftSIMDMath`) verified against GNU MPFR.

## Features

- **Zero external dependencies** — pure Swift Standard Library (`Swift 6.0+`) in `SwiftSIMDMath` and `SwiftSIMDMathTests`, targeting and CI-tested on macOS ARM64 and Linux ARM64 only.
- **45 operations across 4 categories** (135 public vector entrypoints across `SIMD2<Double>`, `SIMD4<Double>`, and `SIMD8<Double>`):
  - **Unary (31):** `exp`, `exp2`, `exp10`, `expm1`, `log`, `log2`, `log10`, `log1p`, `sin`, `cos`, `tan`, `asin`, `acos`, `atan`, `sinpi`, `cospi`, `tanpi`, `abs`, `cbrt`, `sign`, `fract`, `sinh`, `cosh`, `tanh`, `asinh`, `acosh`, `atanh`, `erf`, `erfc`, `tgamma`, `lgamma`
  - **Binary (8):** `pow`, `atan2`, `hypot`, `min`, `max`, `minimum`, `maximum`, `step`
  - **Ternary (4):** `clamp`, `clampPropagating`, `mix`, `smoothstep`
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

- **GNU MPFR Exhaustive Audit (`MPFRAudit --exhaustive`):** `ALL CERTIFIED PASS` across **452,500,499** evaluations (45 operations + 5 reference oracles) in `105.70 s`, with `wErr: 0` (width-consistency errors) and `spErr: 0` (special-value errors).
- **macOS ARM64 Throughput vs Apple `<simd/simd.h>`:** **1.21x** geometric mean speedup in coherent sweeps (`min 0.94x`, `max 2.13x`) and **1.22x** in divergent multi-regime workloads (`min 0.95x`, `max 2.44x`).
- **Linux ARM64 Throughput vs Header-Inlined SLEEF `3.9.0` (`sleefinline_advsimd.h`, `-O3`) / NEON (42-op Docker baseline):** **1.98x** geometric mean speedup in coherent sweeps (**2.21x** across the 36 SLEEF-backed operations; `min 0.77x`, `max 4.68x`) and **2.00x** in divergent multi-regime workloads (**2.25x** across the 36 SLEEF-backed operations; `min 0.79x`, `max 4.24x`). *(Against Ubuntu's default dynamically linked `libsleef.so`, the geometric mean speedup is `~2.5x`. `minimum`, `maximum`, and `clampPropagating` are hardware `vminq_f64`/`vmaxq_f64` NEON ops pending a Linux Docker run.)*

### Reproducibility Environment

- **Hardware:** Apple M4 Pro (12 CPU cores, 24 GB RAM / `25769803776` bytes, `arm64` / `aarch64`)
- **macOS:** macOS `26.7.3` (Build `25G342`), Apple Swift `6.4.2` (`swiftlang-6.4.2.1.9 clang-2100.4.1.1`), `gmp 6.3.0`, `mpfr 4.2.2`
- **Linux ARM64 (Docker `aarch64` on M4 Pro):** Ubuntu `24.04.5 LTS` (`aarch64`), Swift `6.4.3` (`swift-6.4.3-RELEASE`), `libc6:arm64 2.39-0ubuntu8.12`, header-inlined SLEEF `3.9.0` (`/usr/local/include/sleefinline_advsimd.h`, compiled with Clang `-O3`), `libmpfr-dev:arm64 4.2.1-1build1.1`
- **Benchmark Harness:** `-c release`, paired median-of-5 runs timed with `CLOCK_THREAD_CPUTIME_ID`, throughput reported in `M eval/s` (million `Double` lane evaluations/s; `SwiftSIMDMath` vs baseline). Coherent mode sweeps fast-path `SIMD8` inputs (`cur += 1e-9`), while `--divergent` mode cycles through `1,024`-vector (`64 KB` L1-resident) tables with seeded per-lane random regime selection across cold/slow paths and mixed special values.

| Operation | Max ULP (Contract) | 0-ULP % | macOS vs Apple `simd` | Linux vs SLEEF / NEON |
|---|---:|---:|---:|---:|
| `exp` | 1 (`<= 1`) | 78.51% | **1.46x** (759 vs 521) | **1.23x** (SLEEF, 999 vs 810) |
| `exp2` | 1 (`<= 1`) | 91.97% | **1.61x** (1087 vs 676) | **1.31x** (SLEEF, 1164 vs 891) |
| `exp10` | 1 (`<= 1`) | 88.94% | **1.07x** (691 vs 643) | **0.77x** (SLEEF, 697 vs 909) |
| `expm1` | 2 (`<= 2`) | 95.35% | **1.06x** (686 vs 649) | **2.43x** (SLEEF, 669 vs 275) |
| `log` | 1 (`<= 1`) | 99.90% | **1.31x** (774 vs 591) | **1.93x** (SLEEF, 765 vs 396) |
| `log2` | 1 (`<= 1`) | 99.90% | **1.12x** (754 vs 674) | **1.93x** (SLEEF, 736 vs 382) |
| `log10` | 1 (`<= 1`) | 99.89% | **1.21x** (716 vs 589) | **1.91x** (SLEEF, 717 vs 375) |
| `log1p` | 1 (`<= 1`) | 90.97% | **1.17x** (563 vs 482) | **1.64x** (SLEEF, 599 vs 365) |
| `sin` | 2 (`<= 2`) | 85.36% | **1.12x** (766 vs 683) | **1.73x** (SLEEF, 776 vs 447) |
| `cos` | 2 (`<= 2`) | 85.32% | **1.17x** (748 vs 642) | **1.92x** (SLEEF, 733 vs 381) |
| `tan` | 2 (`<= 2`) | 97.21% | **1.12x** (714 vs 637) | **2.56x** (SLEEF, 722 vs 282) |
| `asin` | 2 (`<= 2`) | 86.95% | **1.29x** (794 vs 614) | **1.96x** (SLEEF, 776 vs 395) |
| `acos` | 1 (`<= 2`) | 80.32% | **1.21x** (696 vs 576) | **1.77x** (SLEEF, 631 vs 356) |
| `atan` | 2 (`<= 2`) | 99.97% | **1.28x** (674 vs 528) | **2.19x** (SLEEF, 686 vs 313) |
| `sinpi` | 2 (`<= 2`) | 99.42% | **1.19x** (983 vs 824) | **3.75x** (SLEEF, 939 vs 250) |
| `cospi` | 2 (`<= 2`) | 97.98% | **1.22x** (1015 vs 830) | **4.11x** (SLEEF, 1033 vs 251) |
| `tanpi` | 2 (`<= 2`) | 97.62% | **1.16x** (843 vs 728) | **3.29x** (SLEEF, 809 vs 246) |
| `abs` | 0 | 100.00% | **1.01x** (9544 vs 9419) | **0.97x** (SLEEF, 10127 vs 10425) |
| `cbrt` | 1 (`<= 1`) | 100.00% | **1.34x** (532 vs 396) | **2.45x** (SLEEF, 531 vs 217) |
| `sign` | 0 | 100.00% | **1.13x** (5104 vs 4529) | **1.16x** (NEON, 5526 vs 4779) |
| `fract` | 0 | 100.00% | **0.95x** (5891 vs 6210) | **1.01x** (NEON, 6585 vs 6500) |
| `sinh` | 2 (`<= 2`) | 84.02% | **0.97x** (614 vs 635) | **2.45x** (SLEEF, 627 vs 256) |
| `cosh` | 2 (`<= 2`) | 69.73% | **1.30x** (869 vs 669) | **3.20x** (SLEEF, 872 vs 273) |
| `tanh` | 2 (`<= 2`) | 99.51% | **1.15x** (562 vs 490) | **2.39x** (SLEEF, 539 vs 225) |
| `asinh` | 2 (`<= 2`) | 99.86% | **2.13x** (375 vs 176) | **2.44x** (SLEEF, 378 vs 155) |
| `acosh` | 2 (`<= 2`) | 89.60% | **1.86x** (342 vs 184) | **2.06x** (SLEEF, 322 vs 157) |
| `atanh` | 2 (`<= 2`) | 80.69% | **1.59x** (476 vs 299) | **2.06x** (SLEEF, 484 vs 235) |
| `erf` | 2 (`<= 2`) | 94.17% | **1.66x** (268 vs 161) | **2.17x** (SLEEF, 246 vs 114) |
| `erfc` | 6 (`<= 6`) | 52.44% | **1.48x** (239 vs 161) | **4.41x** (SLEEF, 233 vs 53) |
| `tgamma` | 4 (`<= 4`) | 66.05% | **1.57x** (161 vs 102) | **3.93x** (SLEEF, 156 vs 40) |
| `lgamma` | 4 (`<= 4`) | 70.42% | **1.04x** (210 vs 202) | **4.68x** (SLEEF, 198 vs 42) |
| `pow` | 2 (`<= 2`) | 78.47% | **1.46x** (363 vs 249) | **3.48x** (SLEEF, 331 vs 95) |
| `atan2` | 2 (`<= 2`) | 99.82% | **1.10x** (405 vs 368) | **1.35x** (SLEEF, 394 vs 293) |
| `hypot` | 1 (`<= 1`) | 93.25% | **1.33x** (1935 vs 1452) | **4.25x** (SLEEF, 1600 vs 377) |
| `min` | 0 | 100.00% | **1.00x** (9536 vs 9536) | **1.58x** (SLEEF, 10663 vs 6735) |
| `max` | 0 | 100.00% | **0.99x** (9458 vs 9543) | **1.60x** (SLEEF, 10776 vs 6746) |
| `minimum` | 0 | 100.00% | **0.99x** (9469 vs 9540) | — (NEON, pending Linux run) |
| `maximum` | 0 | 100.00% | **1.02x** (9486 vs 9288) | — (NEON, pending Linux run) |
| `step` | 0 | 100.00% | **0.94x** (7359 vs 7820) | **1.00x** (NEON, 8588 vs 8551) |
| `clamp` | 0 | 100.00% | **0.98x** (7873 vs 8020) | **1.00x** (NEON, 8527 vs 8489) |
| `clampPropagating` | 0 | 100.00% | **1.00x** (8031 vs 8011) | — (NEON, pending Linux run) |
| `mix` | 0 | 100.00% | **1.22x** (7120 vs 5852) | **1.03x** (NEON, 8512 vs 8284) |
| `smoothstep` | 0 | 100.00% | **1.04x** (3069 vs 2961) | **1.09x** (NEON, 3196 vs 2934) |
| `sincos` | 2 (`<= 2`) | 74.72% | **1.44x** (678 vs 470) | **1.93x** (SLEEF, 677 vs 351) |
| `sincospi` | 1 (`<= 2`) | 99.41% | **1.15x** (668 vs 580) | **2.54x** (SLEEF, 647 vs 255) |

> **Note on Linux header-inlined SLEEF (`abs`, `min`, `max`):** Both `SwiftSIMDMath` (`@inlinable` / `@inline(__always)`) and `SLEEF 3.9.0` (`sleefinline_advsimd.h`, `-O3`) are fully inlined directly into the benchmark loops with zero dynamic library calls (`abs` measures `0.97x` coherent / `1.01x` divergent parity, and the 6 `NEON` baselines run `1.00x–1.16x`). On `min` and `max` (`1.58x–1.60x`), SLEEF's `Sleef_fmind2` / `Sleef_fmaxd2` includes explicit NaN/signed-zero masking, whereas `SwiftSIMDMath` lowers directly to single-instruction NEON `fminnm` / `fmaxnm` (`0.99x–1.01x` vs Apple `<simd/simd.h>`).

### Divergent Multi-Regime Throughput (Seeded Random Per-Lane Regimes)

The `--divergent` suite replaces uniform fast-path sweeps with `1,024`-vector (`64 KB` L1-resident) tables where each lane is independently sampled from a seeded PRNG across multiple numerical regimes (fast-path, large-argument Payne-Hanek/reduction paths, near-singularity/asymptotic branches, and subnormal/special-value lanes), triggering branchless cold-path masking on every `SIMD8` step.

| Operation | macOS vs Apple `simd` | Linux vs SLEEF / NEON |
|---|---:|---:|
| `exp` | **1.53x** (1021 vs 665) | **1.33x** (SLEEF, 1072 vs 803) |
| `exp2` | **1.66x** (1179 vs 711) | **1.40x** (SLEEF, 1243 vs 889) |
| `exp10` | **1.09x** (713 vs 653) | **0.79x** (SLEEF, 707 vs 894) |
| `expm1` | **1.09x** (722 vs 661) | **2.40x** (SLEEF, 670 vs 280) |
| `log` | **1.35x** (796 vs 590) | **1.96x** (SLEEF, 768 vs 391) |
| `log2` | **1.10x** (768 vs 696) | **2.00x** (SLEEF, 738 vs 368) |
| `log10` | **1.24x** (741 vs 597) | **1.84x** (SLEEF, 708 vs 384) |
| `log1p` | **1.14x** (581 vs 508) | **1.62x** (SLEEF, 556 vs 342) |
| `sin` | **1.15x** (788 vs 685) | **2.93x** (SLEEF, 753 vs 257) |
| `cos` | **1.19x** (765 vs 642) | **3.29x** (SLEEF, 727 vs 221) |
| `tan` | **1.12x** (733 vs 655) | **4.01x** (SLEEF, 686 vs 171) |
| `asin` | **1.37x** (848 vs 619) | **1.77x** (SLEEF, 781 vs 442) |
| `acos` | **1.24x** (720 vs 582) | **1.66x** (SLEEF, 599 vs 360) |
| `atan` | **1.27x** (689 vs 542) | **1.88x** (SLEEF, 664 vs 353) |
| `sinpi` | **1.22x** (1010 vs 831) | **2.66x** (SLEEF, 949 vs 356) |
| `cospi` | **1.25x** (1055 vs 847) | **3.09x** (SLEEF, 1089 vs 352) |
| `tanpi` | **1.20x** (883 vs 736) | **3.20x** (SLEEF, 802 vs 251) |
| `abs` | **0.99x** (11379 vs 11477) | **1.01x** (SLEEF, 11344 vs 11262) |
| `cbrt` | **1.32x** (542 vs 410) | **2.34x** (SLEEF, 517 vs 221) |
| `sign` | **1.20x** (6438 vs 5358) | **1.19x** (NEON, 6354 vs 5353) |
| `fract` | **1.00x** (8083 vs 8079) | **0.98x** (NEON, 7870 vs 7996) |
| `sinh` | **1.02x** (657 vs 643) | **2.44x** (SLEEF, 633 vs 260) |
| `cosh` | **1.32x** (895 vs 677) | **3.30x** (SLEEF, 874 vs 265) |
| `tanh` | **1.04x** (526 vs 505) | **2.41x** (SLEEF, 491 vs 204) |
| `asinh` | **2.10x** (381 vs 182) | **2.49x** (SLEEF, 373 vs 150) |
| `acosh` | **1.61x** (302 vs 188) | **1.73x** (SLEEF, 275 vs 159) |
| `atanh` | **1.64x** (478 vs 292) | **2.03x** (SLEEF, 476 vs 235) |
| `erf` | **2.49x** (297 vs 119) | **3.16x** (SLEEF, 271 vs 86) |
| `erfc` | **1.51x** (179 vs 118) | **3.44x** (SLEEF, 172 vs 50) |
| `tgamma` | **1.25x** (106 vs 85) | **3.00x** (SLEEF, 107 vs 36) |
| `lgamma` | **0.98x** (123 vs 126) | **3.10x** (SLEEF, 117 vs 38) |
| `pow` | **1.45x** (359 vs 248) | **3.43x** (SLEEF, 312 vs 91) |
| `atan2` | **1.11x** (410 vs 370) | **1.54x** (SLEEF, 385 vs 250) |
| `hypot` | **1.35x** (1899 vs 1410) | **4.24x** (SLEEF, 1490 vs 352) |
| `min` | **0.99x** (10813 vs 10924) | **1.68x** (SLEEF, 10155 vs 6052) |
| `max` | **0.99x** (10954 vs 11105) | **1.60x** (SLEEF, 9517 vs 5951) |
| `minimum` | **1.02x** (11138 vs 10970) | — (NEON, pending Linux run) |
| `maximum` | **0.98x** (11007 vs 11189) | — (NEON, pending Linux run) |
| `step` | **1.01x** (10615 vs 10479) | **1.15x** (NEON, 10160 vs 8817) |
| `clamp` | **1.01x** (5097 vs 5024) | **0.88x** (NEON, 4189 vs 4751) |
| `clampPropagating` | **1.00x** (4940 vs 4940) | — (NEON, pending Linux run) |
| `mix` | **0.99x** (4681 vs 4734) | **0.87x** (NEON, 4114 vs 4709) |
| `smoothstep` | **1.00x** (2952 vs 2958) | **0.96x** (NEON, 2829 vs 2960) |
| `sincos` | **1.46x** (701 vs 479) | **3.16x** (SLEEF, 675 vs 214) |
| `sincospi` | **1.15x** (691 vs 601) | **2.54x** (SLEEF, 651 vs 256) |

> **Note on divergent Linux NEON ternary ops (`clamp`, `mix`, `smoothstep`):** On Linux `NEON` baselines (`0.87x–1.19x` across the 6 `NEON` ops), ternary kernels (`clamp` `0.88x`, `mix` `0.87x`, `smoothstep` `0.96x`) reflect a small 3-buffer L1 load-indexing difference between Swift's `SIMD8` buffer loop and C's `const double *restrict` loop (`mix` itself lowers to `fsub` + `fmla`), while all 36 header-inlined `SLEEF 3.9.0` operations range from `0.79x` (`exp10`) up to `4.24x` (`2.25x` geomean).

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

This configures `git config core.hooksPath .githooks` and installs any missing developer tools (`pkg-config`, `gmp`, `mpfr`, plus header-inlined `SLEEF 3.9.0` at `/usr/local/include/sleefinline_advsimd.h` on Linux and `swiftlint` / `periphery` on macOS). Both the git hooks and GitHub Actions CI delegate to `./scripts/check-build.sh` and `./scripts/check-test.sh`.

### Optional GNU MPFR Certification Tool (`Tools/MPFRAudit`)

After running `./scripts/setup.sh` (or installing `gmp`, `mpfr`, and `pkg-config` manually):

```bash
# Run MPFR tool unit tests
swift test -c release --package-path Tools/MPFRAudit

# Quick certification (10,000 samples/op, ~0.5 s — also run by pre-push hook)
swift run -c release --package-path Tools/MPFRAudit MPFRAudit --quick

# Full certification (100,000 samples/op, ~4.7 s)
swift run -c release --package-path Tools/MPFRAudit MPFRAudit

# Deep certification (1,000,000 samples/op = 45M+ evals, ~50 s)
swift run -c release --package-path Tools/MPFRAudit MPFRAudit --deep

# Exhaustive certification (10,000,000 samples/op = 452M+ evals, ~1.8 min — also run by CI) + regenerate golden corpus
swift run -c release --package-path Tools/MPFRAudit MPFRAudit \
  --exhaustive --emit-golden Tests/SwiftSIMDMathTests

# Custom sample budget
swift run -c release --package-path Tools/MPFRAudit MPFRAudit --samples 500000
```

Passing `--emit-golden Tests/SwiftSIMDMathTests` writes every operation's curated `goldenAnchors` plus up to 8 distinct-regime worst-ULP inputs discovered during the sweep as exact 64-bit IEEE-754 hex bit patterns, automatically partitioning generated files to stay within strict lint limits and cleaning stale slices.

### Standalone Benchmark Tool (`Tools/SIMDBench`)

`Tools/SIMDBench` benchmarks all 45 `SIMD8<Double>` operations head-to-head against Apple `<simd/simd.h>` on macOS ARM64 (zero external dependencies, `0.90x` default gate) and against header-inlined `SLEEF 3.9.0` (`sleefinline_advsimd.h`, `-O3`) + ARM64 NEON intrinsics on Linux ARM64 (`/usr/local/include/sleefinline_advsimd.h` via `./scripts/setup.sh`, `0.70x` default gate), while verifying single-vector ULP and accumulator parity:

```bash
# Run SIMDBench coverage, 45-op baseline parity, and fault-injection unit tests
swift test -c release --package-path Tools/SIMDBench

# Run full head-to-head benchmark (enforces parity and default platform threshold)
swift run -c release --package-path Tools/SIMDBench SIMDBench

# Run divergent multi-regime 1,024-vector benchmark (mixed branches & cold paths)
swift run -c release --package-path Tools/SIMDBench SIMDBench --divergent

# Quick smoke run or custom ratio threshold / report-only mode
swift run -c release --package-path Tools/SIMDBench SIMDBench --quick
swift run -c release --package-path Tools/SIMDBench SIMDBench --min-ratio 0.90 --no-fail
```

## License

Released under the [MIT License](LICENSE).
