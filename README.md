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

- **GNU MPFR Exhaustive Audit (`MPFRAudit --exhaustive`):** `ALL CERTIFIED PASS` across **422,500,481** evaluations (42 operations + 5 reference oracles) in `98.65 s`, with `wErr: 0` (width-consistency errors) and `spErr: 0` (special-value errors).
- **macOS ARM64 Throughput vs Apple `<simd/simd.h>`:** **1.18x** geometric mean speedup in coherent sweeps (`min 0.92x`, `max 2.13x`) and **1.20x** in divergent multi-regime workloads (`min 0.92x`, `max 2.11x`).
- **Linux ARM64 Throughput vs Header-Inlined SLEEF `3.9.0` (`sleefinline_advsimd.h`, `-O3`) / NEON:** **1.92x** geometric mean speedup in coherent sweeps (**2.13x** across the 36 SLEEF-backed operations; `min 0.79x`, `max 4.71x`) and **1.95x** in divergent multi-regime workloads (**2.18x** across the 36 SLEEF-backed operations; `min 0.80x`, `max 4.31x`). *(Against Ubuntu's default dynamically linked `libsleef.so`, the geometric mean speedup is `~2.5x`.)*

### Reproducibility Environment

- **Hardware:** Apple M4 Pro (12 CPU cores, 24 GB RAM / `25769803776` bytes, `arm64` / `aarch64`)
- **macOS:** macOS `26.7.3` (Build `25G342`), Apple Swift `6.4.2` (`swiftlang-6.4.2.1.9 clang-2100.4.1.1`), `gmp 6.3.0`, `mpfr 4.2.2`
- **Linux ARM64 (Docker `aarch64` on M4 Pro):** Ubuntu `24.04.5 LTS` (`aarch64`), Swift `6.4.3` (`swift-6.4.3-RELEASE`), `libc6:arm64 2.39-0ubuntu8.12`, header-inlined SLEEF `3.9.0` (`/usr/local/include/sleefinline_advsimd.h`, compiled with Clang `-O3`), `libmpfr-dev:arm64 4.2.1-1build1.1`
- **Benchmark Harness:** `-c release`, paired median-of-5 runs timed with `CLOCK_THREAD_CPUTIME_ID`, throughput reported in `M eval/s` (million `Double` lane evaluations/s; `SwiftSIMDMath` vs baseline). Coherent mode sweeps fast-path `SIMD8` inputs (`cur += 1e-9`), while `--divergent` mode cycles through `1,024`-vector (`64 KB` L1-resident) tables with seeded per-lane random regime selection across cold/slow paths and mixed special values.

| Operation | Max ULP (Contract) | 0-ULP % | macOS vs Apple `simd` | Linux vs SLEEF / NEON |
|---|---:|---:|---:|---:|
| `exp` | 1 (`<= 1`) | 78.51% | **1.45x** (758 vs 523) | **1.24x** (SLEEF, 1019 vs 821) |
| `exp2` | 1 (`<= 1`) | 91.97% | **1.62x** (1126 vs 696) | **1.30x** (SLEEF, 1182 vs 911) |
| `exp10` | 1 (`<= 1`) | 88.94% | **1.08x** (711 vs 656) | **0.79x** (SLEEF, 713 vs 900) |
| `expm1` | 2 (`<= 2`) | 95.35% | **1.01x** (672 vs 666) | **2.35x** (SLEEF, 657 vs 280) |
| `log` | 1 (`<= 1`) | 99.90% | **1.24x** (750 vs 605) | **1.92x** (SLEEF, 729 vs 380) |
| `log2` | 1 (`<= 1`) | 99.90% | **1.09x** (723 vs 664) | **1.85x** (SLEEF, 698 vs 378) |
| `log10` | 1 (`<= 1`) | 99.89% | **1.13x** (685 vs 606) | **1.76x** (SLEEF, 661 vs 376) |
| `log1p` | 1 (`<= 1`) | 90.97% | **1.17x** (582 vs 497) | **1.62x** (SLEEF, 557 vs 344) |
| `sin` | 2 (`<= 2`) | 85.36% | **1.03x** (719 vs 695) | **1.65x** (SLEEF, 693 vs 421) |
| `cos` | 2 (`<= 2`) | 85.32% | **1.09x** (703 vs 643) | **1.79x** (SLEEF, 677 vs 379) |
| `tan` | 2 (`<= 2`) | 97.21% | **1.12x** (729 vs 651) | **2.58x** (SLEEF, 713 vs 277) |
| `asin` | 2 (`<= 2`) | 86.89% | **1.02x** (627 vs 613) | **1.31x** (SLEEF, 583 vs 445) |
| `acos` | 1 (`<= 2`) | 80.32% | **1.21x** (708 vs 585) | **1.82x** (SLEEF, 610 vs 335) |
| `atan` | 2 (`<= 2`) | 99.97% | **1.27x** (690 vs 541) | **2.11x** (SLEEF, 662 vs 314) |
| `sinpi` | 2 (`<= 2`) | 99.42% | **1.11x** (925 vs 830) | **3.50x** (SLEEF, 912 vs 261) |
| `cospi` | 2 (`<= 2`) | 97.98% | **1.23x** (1027 vs 833) | **2.99x** (SLEEF, 1048 vs 351) |
| `tanpi` | 2 (`<= 2`) | 97.62% | **1.07x** (799 vs 745) | **3.24x** (SLEEF, 785 vs 242) |
| `abs` | 0 | 100.00% | **1.00x** (10077 vs 10101) | **0.99x** (SLEEF, 9858 vs 9947) |
| `cbrt` | 1 (`<= 1`) | 100.00% | **1.33x** (533 vs 400) | **2.44x** (SLEEF, 524 vs 215) |
| `sign` | 0 | 100.00% | **1.11x** (5262 vs 4756) | **1.15x** (NEON, 5557 vs 4830) |
| `fract` | 0 | 100.00% | **0.97x** (6439 vs 6615) | **1.01x** (NEON, 6458 vs 6421) |
| `sinh` | 2 (`<= 2`) | 84.02% | **0.99x** (629 vs 638) | **3.50x** (SLEEF, 624 vs 178) |
| `cosh` | 2 (`<= 2`) | 69.73% | **1.32x** (894 vs 678) | **4.17x** (SLEEF, 866 vs 208) |
| `tanh` | 2 (`<= 2`) | 99.51% | **1.15x** (580 vs 502) | **2.38x** (SLEEF, 536 vs 226) |
| `asinh` | 2 (`<= 2`) | 99.86% | **2.13x** (384 vs 180) | **2.43x** (SLEEF, 374 vs 154) |
| `acosh` | 2 (`<= 2`) | 89.60% | **1.83x** (344 vs 188) | **2.07x** (SLEEF, 323 vs 156) |
| `atanh` | 2 (`<= 2`) | 80.69% | **1.62x** (488 vs 301) | **2.07x** (SLEEF, 481 vs 232) |
| `erf` | 2 (`<= 2`) | 94.17% | **1.09x** (177 vs 163) | **1.54x** (SLEEF, 173 vs 112) |
| `erfc` | 6 (`<= 6`) | 52.44% | **0.96x** (157 vs 163) | **2.97x** (SLEEF, 153 vs 52) |
| `tgamma` | 4 (`<= 4`) | 66.05% | **1.56x** (166 vs 107) | **3.98x** (SLEEF, 156 vs 39) |
| `lgamma` | 4 (`<= 4`) | 70.42% | **1.07x** (215 vs 200) | **4.71x** (SLEEF, 196 vs 42) |
| `pow` | 2 (`<= 2`) | 78.47% | **1.42x** (361 vs 255) | **3.48x** (SLEEF, 325 vs 93) |
| `atan2` | 2 (`<= 2`) | 99.82% | **1.10x** (406 vs 370) | **1.40x** (SLEEF, 394 vs 281) |
| `hypot` | 1 (`<= 1`) | 93.25% | **1.32x** (1988 vs 1510) | **4.28x** (SLEEF, 1595 vs 372) |
| `min` | 0 | 100.00% | **1.01x** (10527 vs 10450) | **1.55x** (SLEEF, 10040 vs 6477) |
| `max` | 0 | 100.00% | **0.95x** (10112 vs 10599) | **1.53x** (SLEEF, 9954 vs 6516) |
| `step` | 0 | 100.00% | **0.92x** (7574 vs 8204) | **0.99x** (NEON, 8209 vs 8293) |
| `clamp` | 0 | 100.00% | **1.01x** (8439 vs 8373) | **1.02x** (NEON, 8320 vs 8184) |
| `mix` | 0 | 100.00% | **1.20x** (7465 vs 6202) | **0.99x** (NEON, 7968 vs 8013) |
| `smoothstep` | 0 | 100.00% | **1.03x** (3141 vs 3040) | **1.07x** (NEON, 3021 vs 2822) |
| `sincos` | 2 (`<= 2`) | 74.73% | **1.34x** (636 vs 473) | **1.81x** (SLEEF, 622 vs 343) |
| `sincospi` | 1 (`<= 2`) | 99.41% | **1.05x** (616 vs 587) | **2.45x** (SLEEF, 614 vs 250) |

> **Note on Linux header-inlined SLEEF (`abs`, `min`, `max`):** Both `SwiftSIMDMath` (`@inlinable` / `@inline(__always)`) and `SLEEF 3.9.0` (`sleefinline_advsimd.h`, `-O3`) are fully inlined directly into the benchmark loops with zero dynamic library calls (`abs` measures `0.99x` coherent / `0.96x` divergent parity, and the 6 `NEON` baselines run `0.99x–1.15x`). On `min` and `max` (`1.53x–1.55x`), SLEEF's `Sleef_fmind2` / `Sleef_fmaxd2` includes explicit NaN/signed-zero masking, whereas `SwiftSIMDMath` lowers directly to single-instruction NEON `fminnm` / `fmaxnm` (`0.95x–1.02x` vs Apple `<simd/simd.h>`).

### Divergent Multi-Regime Throughput (Seeded Random Per-Lane Regimes)

The `--divergent` suite replaces uniform fast-path sweeps with `1,024`-vector (`64 KB` L1-resident) tables where each lane is independently sampled from a seeded PRNG across multiple numerical regimes (fast-path, large-argument Payne-Hanek/reduction paths, near-singularity/asymptotic branches, and subnormal/special-value lanes), triggering branchless cold-path masking on every `SIMD8` step.

| Operation | macOS vs Apple `simd` | Linux vs SLEEF / NEON |
|---|---:|---:|
| `exp` | **1.53x** (1014 vs 662) | **1.30x** (SLEEF, 1067 vs 818) |
| `exp2` | **1.67x** (1180 vs 707) | **1.38x** (SLEEF, 1235 vs 896) |
| `exp10` | **1.08x** (718 vs 663) | **0.80x** (SLEEF, 720 vs 900) |
| `expm1` | **1.02x** (680 vs 667) | **2.35x** (SLEEF, 660 vs 281) |
| `log` | **1.25x** (754 vs 604) | **1.76x** (SLEEF, 696 vs 396) |
| `log2` | **1.07x** (748 vs 696) | **1.85x** (SLEEF, 691 vs 374) |
| `log10` | **1.16x** (697 vs 604) | **1.71x** (SLEEF, 662 vs 388) |
| `log1p` | **1.15x** (585 vs 509) | **1.59x** (SLEEF, 554 vs 348) |
| `sin` | **1.06x** (733 vs 695) | **2.65x** (SLEEF, 692 vs 261) |
| `cos` | **1.11x** (721 vs 651) | **2.99x** (SLEEF, 677 vs 227) |
| `tan` | **1.13x** (746 vs 659) | **4.03x** (SLEEF, 701 vs 174) |
| `asin` | **1.05x** (652 vs 622) | **1.29x** (SLEEF, 574 vs 444) |
| `acos` | **1.23x** (728 vs 591) | **1.65x** (SLEEF, 603 vs 364) |
| `atan` | **1.28x** (705 vs 553) | **1.90x** (SLEEF, 672 vs 354) |
| `sinpi` | **1.11x** (930 vs 835) | **2.58x** (SLEEF, 918 vs 356) |
| `cospi` | **1.27x** (1066 vs 839) | **3.07x** (SLEEF, 1093 vs 356) |
| `tanpi` | **1.12x** (819 vs 733) | **3.21x** (SLEEF, 802 vs 250) |
| `abs` | **1.02x** (11599 vs 11330) | **0.96x** (SLEEF, 11508 vs 11981) |
| `cbrt` | **1.36x** (566 vs 416) | **2.39x** (SLEEF, 534 vs 223) |
| `sign` | **1.21x** (6572 vs 5423) | **1.20x** (NEON, 6579 vs 5494) |
| `fract` | **1.00x** (8248 vs 8231) | **1.01x** (NEON, 8318 vs 8234) |
| `sinh` | **1.03x** (662 vs 646) | **2.44x** (SLEEF, 625 vs 256) |
| `cosh` | **1.32x** (900 vs 682) | **3.29x** (SLEEF, 863 vs 262) |
| `tanh` | **1.05x** (532 vs 504) | **2.21x** (SLEEF, 488 vs 221) |
| `asinh` | **2.11x** (387 vs 183) | **2.50x** (SLEEF, 377 vs 151) |
| `acosh` | **1.58x** (311 vs 197) | **1.77x** (SLEEF, 274 vs 155) |
| `atanh` | **1.67x** (504 vs 302) | **2.01x** (SLEEF, 473 vs 235) |
| `erf` | **1.94x** (237 vs 122) | **2.61x** (SLEEF, 230 vs 88) |
| `erfc` | **1.33x** (165 vs 124) | **3.05x** (SLEEF, 157 vs 51) |
| `tgamma` | **1.23x** (110 vs 89) | **2.92x** (SLEEF, 107 vs 37) |
| `lgamma` | **0.92x** (125 vs 136) | **3.07x** (SLEEF, 120 vs 39) |
| `pow` | **1.46x** (384 vs 262) | **3.37x** (SLEEF, 317 vs 94) |
| `atan2` | **1.12x** (426 vs 382) | **1.79x** (SLEEF, 390 vs 217) |
| `hypot` | **1.31x** (1871 vs 1431) | **4.31x** (SLEEF, 1519 vs 353) |
| `min` | **1.02x** (11294 vs 11112) | **1.79x** (SLEEF, 10823 vs 6034) |
| `max` | **1.02x** (11598 vs 11351) | **1.81x** (SLEEF, 10857 vs 6012) |
| `step` | **0.99x** (10737 vs 10817) | **1.13x** (NEON, 10439 vs 9276) |
| `clamp` | **1.00x** (4780 vs 4760) | **0.88x** (NEON, 4092 vs 4647) |
| `mix` | **1.00x** (5280 vs 5295) | **0.88x** (NEON, 4175 vs 4718) |
| `smoothstep` | **1.01x** (2989 vs 2972) | **0.99x** (NEON, 2847 vs 2889) |
| `sincos` | **1.38x** (664 vs 482) | **2.82x** (SLEEF, 607 vs 215) |
| `sincospi` | **1.03x** (621 vs 603) | **2.44x** (SLEEF, 625 vs 256) |

> **Note on divergent Linux NEON ternary ops (`clamp`, `mix`, `smoothstep`):** On Linux `NEON` baselines (`0.88x–1.20x` across the 6 `NEON` ops), ternary kernels (`clamp` `0.88x`, `mix` `0.88x`, `smoothstep` `0.99x`) reflect a small 3-buffer L1 load-indexing difference between Swift's `SIMD8` buffer loop and C's `const double *restrict` loop (`mix` itself lowers to `fsub` + `fmla`), while all 36 header-inlined `SLEEF 3.9.0` operations range from `0.80x` (`exp10`) up to `4.31x` (`2.18x` geomean).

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

`Tools/SIMDBench` benchmarks all 42 `SIMD8<Double>` operations head-to-head against Apple `<simd/simd.h>` on macOS ARM64 (zero external dependencies, `0.90x` default gate) and against header-inlined `SLEEF 3.9.0` (`sleefinline_advsimd.h`, `-O3`) + ARM64 NEON intrinsics on Linux ARM64 (`/usr/local/include/sleefinline_advsimd.h` via `./scripts/setup.sh`, `0.70x` default gate), while verifying single-vector ULP and accumulator parity:

```bash
# Run SIMDBench coverage, 42-op baseline parity, and fault-injection unit tests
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
