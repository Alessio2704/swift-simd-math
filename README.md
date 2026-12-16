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

- **GNU MPFR Exhaustive Audit (`MPFRAudit --exhaustive`):** `ALL CERTIFIED PASS` across **457,786,508** evaluations (45 ops, **all 45 operations `<= 2 ULP`**) in `111.96 s`. Every 8-lane sample batch evaluates and cross-checks **all three vector widths (`SIMD2<Double>`, `SIMD4<Double>`, `SIMD8<Double>`)**, passing with `wErr: 0` (bit-exact cross-width identity) and `spErr: 0` (IEEE-754 special-value errors).
- **macOS ARM64 Throughput vs Apple `<simd/simd.h>` (`135/135` across `SIMD2`, `SIMD4`, `SIMD8`):** **1.40x** geometric mean speedup in coherent sweeps (`min 0.95x`, `max 4.32x`) and **1.37x** in divergent multi-regime workloads (`min 0.90x`, `max 4.47x`), with every width passing the `>= 0.90x` gate on all 45 operations.
- **Linux ARM64 Throughput vs Header-Inlined SLEEF `3.9.0` (`sleefinline_advsimd.h`, `-O3`) / NEON (`135/135` across `SIMD2`, `SIMD4`, `SIMD8`):** **2.00x** geometric mean speedup in coherent sweeps (**2.37x** across the 36 SLEEF-backed operations; `min 0.93x`, `max 11.30x`) and **1.81x** in divergent multi-regime workloads (**2.09x** across the 36 SLEEF-backed operations; `min 0.92x`, `max 4.10x`), with every width passing the `>= 0.90x` gate on all 45 operations. *(Against Ubuntu's default dynamically linked `libsleef.so`, the geometric mean speedup is `~2.5x`.)*

### Reproducibility Environment

- **Hardware:** Apple M4 Pro (12 CPU cores, 24 GB RAM / `25769803776` bytes, `arm64` / `aarch64`)
- **macOS:** macOS `26.7.3` (Build `25G342`), Apple Swift `6.4.2` (`swiftlang-6.4.2.1.9 clang-2100.4.1.1`), `gmp 6.3.0`, `mpfr 4.2.2`
- **Linux ARM64 (Docker `aarch64` on M4 Pro):** Ubuntu `24.04.5 LTS` (`aarch64`), Swift `6.4.3` (`swift-6.4.3-RELEASE`), `libc6:arm64 2.39-0ubuntu8.12`, header-inlined SLEEF `3.9.0` (`/usr/local/include/sleefinline_advsimd.h`, compiled with Clang `-O3`), `libmpfr-dev:arm64 4.2.1-1build1.1`
- **Benchmark Harness:** `-c release`, paired median-of-5 runs timed with `CLOCK_THREAD_CPUTIME_ID` (alternating Swift/baseline trial order; any parity-passing op below `0.90x` is queued for up to 2 deferred end-of-sweep retry passes after a 500 ms cooldown, keeping the best ratio), throughput reported in `M eval/s` (million `Double` lane evaluations/s; `SwiftSIMDMath` vs unified C baseline bridge). Every run benchmarks and gates **all three widths** (`SIMD2<Double>`, `SIMD4<Double>`, `SIMD8<Double>` — 135 evaluations per mode). Coherent mode cycles through `256`-vector (`16 KB` per `SIMD8` table / `<= 48 KB` across ternary inputs, L1D-resident) fast-path tables, while `--divergent` mode cycles through `256`-vector L1D-resident tables with seeded per-lane random regime selection across cold/slow paths and mixed special values.

### Per-Width Throughput Summary

| Width | macOS Coherent (geomean / min / max) | macOS Divergent (geomean / min / max) | Linux Coherent (geomean / min / max) | Linux Divergent (geomean / min / max) |
|---|---:|---:|---:|---:|
| `SIMD2<Double>` (45 ops) | **1.52x** (0.99x / 4.32x) | **1.44x** (0.93x / 4.39x) | **2.08x** (0.98x / 11.30x) | **1.87x** (0.97x / 4.10x) |
| `SIMD4<Double>` (45 ops) | **1.38x** (0.97x / 3.91x) | **1.35x** (0.91x / 4.41x) | **2.03x** (0.98x / 9.19x) | **1.81x** (0.98x / 3.79x) |
| `SIMD8<Double>` (45 ops) | **1.32x** (0.95x / 3.77x) | **1.31x** (0.90x / 4.47x) | **1.89x** (0.93x / 5.04x) | **1.75x** (0.92x / 3.53x) |
| **All Widths (135 evals)** | **1.40x** (0.95x / 4.32x) | **1.37x** (0.90x / 4.47x) | **2.00x** (0.93x / 11.30x) | **1.81x** (0.92x / 4.10x) |

### Coherent Fast-Path Throughput (All 45 Ops × All 3 Widths)

| Operation | Max ULP (Contract) | 0-ULP % | macOS `SIMD2` | macOS `SIMD4` | macOS `SIMD8` | Linux Ref | Linux `SIMD2` | Linux `SIMD4` | Linux `SIMD8` |
|---|---:|---:|---:|---:|---:|:---:|---:|---:|---:|
| `exp` | 1 (`<= 1`) | 99.91% | **1.89x** (1068 vs 566) | **1.55x** (1041 vs 671) | **1.62x** (1088 vs 671) | SLEEF | **1.09x** (887 vs 811) | **1.09x** (878 vs 805) | **1.11x** (892 vs 806) |
| `exp2` | 1 (`<= 1`) | 99.89% | **2.02x** (1119 vs 553) | **1.55x** (1092 vs 705) | **1.59x** (1133 vs 711) | SLEEF | **1.12x** (1011 vs 902) | **1.11x** (1023 vs 922) | **1.12x** (998 vs 890) |
| `exp10` | 1 (`<= 1`) | 99.88% | **1.74x** (990 vs 570) | **1.51x** (997 vs 659) | **1.60x** (1059 vs 663) | SLEEF | **1.01x** (888 vs 878) | **1.00x** (875 vs 877) | **0.97x** (869 vs 899) |
| `expm1` | 2 (`<= 2`) | 99.35% | **1.38x** (911 vs 659) | **1.39x** (922 vs 664) | **1.45x** (966 vs 668) | SLEEF | **2.27x** (597 vs 264) | **2.54x** (698 vs 274) | **2.55x** (726 vs 285) |
| `log` | 1 (`<= 1`) | 99.90% | **1.65x** (930 vs 565) | **1.56x** (927 vs 595) | **1.42x** (864 vs 608) | SLEEF | **2.36x** (848 vs 359) | **2.25x** (840 vs 374) | **1.88x** (745 vs 397) |
| `log2` | 1 (`<= 1`) | 99.91% | **1.63x** (900 vs 553) | **1.29x** (894 vs 693) | **1.19x** (835 vs 704) | SLEEF | **2.41x** (821 vs 341) | **2.31x** (815 vs 352) | **1.93x** (718 vs 372) |
| `log10` | 1 (`<= 1`) | 99.91% | **1.54x** (869 vs 565) | **1.45x** (865 vs 595) | **1.31x** (798 vs 609) | SLEEF | **2.10x** (731 vs 349) | **1.98x** (722 vs 364) | **1.70x** (657 vs 386) |
| `log1p` | 1 (`<= 1`) | 90.97% | **1.31x** (651 vs 497) | **1.31x** (662 vs 506) | **1.20x** (622 vs 517) | SLEEF | **1.90x** (658 vs 346) | **1.84x** (657 vs 356) | **1.72x** (605 vs 352) |
| `sin` | 2 (`<= 2`) | 85.27% | **1.45x** (908 vs 625) | **1.30x** (914 vs 705) | **1.15x** (830 vs 723) | SLEEF | **2.15x** (900 vs 418) | **2.13x** (895 vs 421) | **1.89x** (806 vs 426) |
| `cos` | 2 (`<= 2`) | 85.27% | **1.57x** (894 vs 569) | **1.32x** (885 vs 668) | **1.19x** (806 vs 679) | SLEEF | **2.37x** (874 vs 368) | **2.31x** (866 vs 375) | **2.07x** (781 vs 377) |
| `tan` | 2 (`<= 2`) | 84.43% | **1.68x** (926 vs 553) | **1.42x** (929 vs 656) | **1.26x** (841 vs 665) | SLEEF | **3.26x** (897 vs 275) | **3.24x** (904 vs 279) | **2.97x** (832 vs 280) |
| `asin` | 2 (`<= 2`) | 86.95% | **1.51x** (938 vs 620) | **1.48x** (937 vs 634) | **1.50x** (964 vs 644) | SLEEF | **1.86x** (779 vs 418) | **1.76x** (733 vs 416) | **1.60x** (710 vs 445) |
| `acos` | 1 (`<= 2`) | 80.28% | **1.43x** (833 vs 584) | **1.38x** (822 vs 594) | **1.39x** (835 vs 601) | SLEEF | **2.04x** (697 vs 342) | **1.95x** (675 vs 347) | **1.79x** (657 vs 367) |
| `atan` | 2 (`<= 2`) | 99.96% | **1.60x** (860 vs 536) | **1.52x** (826 vs 544) | **1.32x** (735 vs 557) | SLEEF | **2.72x** (834 vs 306) | **2.60x** (810 vs 312) | **1.93x** (686 vs 356) |
| `sinpi` | 2 (`<= 2`) | 99.67% | **2.27x** (1283 vs 566) | **1.52x** (1287 vs 849) | **1.46x** (1276 vs 871) | SLEEF | **4.01x** (1238 vs 308) | **3.71x** (1218 vs 329) | **3.43x** (1217 vs 355) |
| `cospi` | 2 (`<= 2`) | 98.89% | **2.31x** (1322 vs 571) | **1.49x** (1291 vs 865) | **1.50x** (1331 vs 886) | SLEEF | **4.10x** (1247 vs 304) | **3.75x** (1271 vs 339) | **3.54x** (1262 vs 357) |
| `tanpi` | 2 (`<= 2`) | 98.68% | **1.39x** (785 vs 565) | **1.11x** (823 vs 741) | **1.09x** (829 vs 763) | SLEEF | **3.52x** (791 vs 225) | **3.35x** (759 vs 227) | **3.01x** (756 vs 251) |
| `abs` | 0 | 100.00% | **1.01x** (3475 vs 3439) | **0.97x** (5932 vs 6117) | **0.99x** (11757 vs 11906) | SLEEF | **0.99x** (3337 vs 3371) | **1.02x** (6366 vs 6236) | **1.00x** (11479 vs 11498) |
| `cbrt` | 1 (`<= 1`) | 100.00% | **1.20x** (506 vs 420) | **1.31x** (552 vs 422) | **1.16x** (485 vs 419) | SLEEF | **2.73x** (495 vs 181) | **2.64x** (511 vs 193) | **2.05x** (457 vs 223) |
| `sign` | 0 | 100.00% | **1.01x** (3074 vs 3048) | **1.11x** (5895 vs 5322) | **1.22x** (6639 vs 5446) | NEON | **1.01x** (3109 vs 3082) | **1.11x** (6001 vs 5412) | **1.19x** (6514 vs 5457) |
| `fract` | 0 | 100.00% | **1.02x** (3251 vs 3195) | **1.00x** (6099 vs 6071) | **0.99x** (8265 vs 8357) | NEON | **0.99x** (2899 vs 2934) | **1.01x** (5990 vs 5923) | **1.00x** (8073 vs 8076) |
| `sinh` | 2 (`<= 2`) | 83.01% | **1.50x** (856 vs 570) | **1.27x** (823 vs 647) | **1.15x** (758 vs 660) | SLEEF | **3.31x** (821 vs 248) | **3.22x** (803 vs 250) | **2.80x** (729 vs 260) |
| `cosh` | 1 (`<= 2`) | 89.11% | **2.02x** (1110 vs 549) | **1.65x** (1135 vs 687) | **1.54x** (1082 vs 700) | SLEEF | **3.74x** (952 vs 255) | **3.69x** (945 vs 256) | **3.27x** (878 vs 269) |
| `tanh` | 2 (`<= 2`) | 98.65% | **1.56x** (773 vs 495) | **1.51x** (781 vs 518) | **1.29x** (664 vs 516) | SLEEF | **2.48x** (503 vs 203) | **2.45x** (531 vs 217) | **2.43x** (542 vs 223) |
| `asinh` | 2 (`<= 2`) | 99.84% | **2.59x** (469 vs 181) | **2.31x** (430 vs 186) | **2.05x** (380 vs 186) | SLEEF | **3.92x** (475 vs 121) | **3.07x** (407 vs 132) | **2.35x** (357 vs 152) |
| `acosh` | 2 (`<= 2`) | 89.59% | **1.99x** (381 vs 191) | **1.98x** (387 vs 195) | **1.77x** (343 vs 194) | SLEEF | **2.34x** (303 vs 129) | **2.15x** (304 vs 142) | **1.87x** (295 vs 158) |
| `atanh` | 2 (`<= 2`) | 80.63% | **1.86x** (539 vs 290) | **1.88x** (552 vs 293) | **1.70x** (507 vs 298) | SLEEF | **2.77x** (550 vs 198) | **2.46x** (531 vs 216) | **2.08x** (489 vs 235) |
| `erf` | 1 (`<= 2`) | 87.16% | **4.32x** (577 vs 133) | **3.91x** (605 vs 155) | **3.77x** (606 vs 161) | SLEEF | **2.36x** (184 vs 78) | **2.64x** (300 vs 114) | **2.45x** (272 vs 111) |
| `erfc` | 2 (`<= 2`) | 82.30% | **3.17x** (428 vs 135) | **3.06x** (470 vs 154) | **3.18x** (506 vs 159) | SLEEF | **3.14x** (158 vs 50) | **5.08x** (266 vs 52) | **4.91x** (249 vs 51) |
| `tgamma` | 2 (`<= 2`) | 78.10% | **2.05x** (343 vs 167) | **1.71x** (321 vs 188) | **1.72x** (172 vs 100) | SLEEF | **11.30x** (431 vs 38) | **9.19x** (361 vs 39) | **4.26x** (166 vs 39) |
| `lgamma` | 2 (`<= 2`) | 96.69% | **1.24x** (228 vs 183) | **1.04x** (207 vs 199) | **0.96x** (201 vs 209) | SLEEF | **5.28x** (220 vs 42) | **5.00x** (211 vs 42) | **4.73x** (201 vs 42) |
| `pow` | 2 (`<= 2`) | 80.43% | **1.13x** (317 vs 281) | **1.07x** (276 vs 257) | **1.02x** (243 vs 238) | SLEEF | **2.86x** (263 vs 92) | **2.59x** (241 vs 93) | **2.66x** (246 vs 92) |
| `atan2` | 2 (`<= 2`) | 99.82% | **1.36x** (485 vs 357) | **1.19x** (428 vs 358) | **1.14x** (376 vs 331) | SLEEF | **2.35x** (486 vs 207) | **1.98x** (428 vs 217) | **1.50x** (376 vs 250) |
| `hypot` | 1 (`<= 1`) | 93.25% | **3.76x** (2215 vs 589) | **1.84x** (2003 vs 1091) | **1.16x** (1773 vs 1532) | SLEEF | **6.72x** (2228 vs 331) | **5.78x** (2004 vs 347) | **5.04x** (1790 vs 355) |
| `min` | 0 | 100.00% | **1.02x** (3431 vs 3367) | **1.01x** (6050 vs 5993) | **0.95x** (11308 vs 11846) | SLEEF | **1.05x** (3282 vs 3137) | **1.03x** (5866 vs 5707) | **1.70x** (10867 vs 6383) |
| `max` | 0 | 100.00% | **1.02x** (3441 vs 3360) | **1.01x** (6089 vs 6023) | **0.95x** (11300 vs 11931) | SLEEF | **1.05x** (3378 vs 3213) | **1.03x** (5849 vs 5706) | **1.68x** (10703 vs 6376) |
| `minimum` | 0 | 100.00% | **0.99x** (3363 vs 3380) | **1.02x** (6110 vs 6008) | **0.95x** (11326 vs 11937) | NEON | **1.02x** (3224 vs 3168) | **1.00x** (5866 vs 5857) | **1.01x** (10722 vs 10637) |
| `maximum` | 0 | 100.00% | **1.01x** (3405 vs 3364) | **1.02x** (5980 vs 5872) | **0.95x** (11341 vs 11940) | NEON | **1.02x** (3237 vs 3169) | **1.00x** (5871 vs 5886) | **1.01x** (10716 vs 10636) |
| `step` | 0 | 100.00% | **1.04x** (3228 vs 3093) | **0.98x** (5690 vs 5784) | **1.00x** (10761 vs 10745) | NEON | **1.02x** (3194 vs 3135) | **1.00x** (5825 vs 5835) | **1.01x** (9862 vs 9795) |
| `clamp` | 0 | 100.00% | **1.02x** (3144 vs 3089) | **1.01x** (5755 vs 5708) | **1.02x** (7829 vs 7661) | NEON | **1.00x** (3130 vs 3123) | **1.04x** (5894 vs 5647) | **1.01x** (6746 vs 6703) |
| `clampPropagating` | 0 | 100.00% | **1.02x** (3144 vs 3088) | **1.00x** (5739 vs 5767) | **1.01x** (7886 vs 7771) | NEON | **1.00x** (3080 vs 3091) | **1.04x** (5897 vs 5648) | **1.01x** (6779 vs 6729) |
| `mix` | 0 | 100.00% | **1.03x** (3144 vs 3053) | **1.02x** (5850 vs 5725) | **1.02x** (7801 vs 7668) | NEON | **1.00x** (3081 vs 3080) | **1.03x** (5845 vs 5648) | **1.01x** (6665 vs 6632) |
| `smoothstep` | 0 | 100.00% | **1.00x** (2496 vs 2489) | **1.35x** (3037 vs 2243) | **1.37x** (3105 vs 2259) | NEON | **0.98x** (2692 vs 2735) | **0.98x** (2995 vs 3065) | **0.93x** (2901 vs 3127) |
| `sincos` | 2 (`<= 2`) | 74.60% | **1.65x** (798 vs 482) | **1.58x** (743 vs 470) | **1.44x** (688 vs 476) | SLEEF | **2.19x** (781 vs 356) | **2.08x** (735 vs 353) | **1.88x** (663 vs 352) |
| `sincospi` | 1 (`<= 2`) | 99.70% | **1.17x** (706 vs 601) | **1.21x** (718 vs 593) | **1.23x** (726 vs 591) | SLEEF | **2.93x** (669 vs 228) | **2.90x** (688 vs 237) | **2.67x** (677 vs 254) |

> **Note on Linux header-inlined SLEEF & NEON baselines:** Both `SwiftSIMDMath` (`@inlinable` / `@inline(__always)`) and `SLEEF 3.9.0` (`sleefinline_advsimd.h`, `-O3`) are fully inlined directly into the benchmark loops with zero dynamic library calls (`0.93x–1.19x` across the 9 `NEON` hardware/branchless baselines). On `min` and `max`, SLEEF's `Sleef_fmind2` / `Sleef_fmaxd2` includes explicit NaN/signed-zero masking, whereas `SwiftSIMDMath` lowers directly to single-instruction NEON `fminnm` / `fmaxnm` (`0.95x–1.01x` vs Apple `<simd/simd.h>`).

### Divergent Multi-Regime Throughput (Seeded Random Per-Lane Regimes, All 3 Widths)

The `--divergent` suite replaces uniform fast-path sweeps with `256`-vector (`16 KB` per `SIMD8` table, `<= 48 KB` ternary L1D-resident) tables where each lane is independently sampled from a seeded PRNG across multiple numerical regimes (fast-path, large-argument Payne-Hanek/reduction paths, near-singularity/asymptotic branches, and subnormal/special-value lanes), triggering branchless cold-path masking on every `SIMD2`/`SIMD4`/`SIMD8` step.

| Operation | macOS `SIMD2` | macOS `SIMD4` | macOS `SIMD8` | Linux Ref | Linux `SIMD2` | Linux `SIMD4` | Linux `SIMD8` |
|---|---:|---:|---:|:---:|---:|---:|---:|
| `exp` | **1.89x** (1075 vs 569) | **1.56x** (1045 vs 668) | **1.61x** (1094 vs 678) | SLEEF | **1.10x** (910 vs 827) | **1.10x** (907 vs 821) | **1.11x** (892 vs 806) |
| `exp2` | **2.02x** (1122 vs 554) | **1.55x** (1091 vs 704) | **1.60x** (1142 vs 714) | SLEEF | **1.12x** (1005 vs 898) | **1.11x** (1012 vs 914) | **1.12x** (999 vs 892) |
| `exp10` | **1.74x** (992 vs 569) | **1.52x** (1001 vs 660) | **1.60x** (1065 vs 665) | SLEEF | **1.01x** (905 vs 892) | **1.00x** (879 vs 877) | **0.97x** (876 vs 899) |
| `expm1` | **1.38x** (914 vs 660) | **1.39x** (928 vs 668) | **1.45x** (968 vs 667) | SLEEF | **2.26x** (593 vs 262) | **2.55x** (698 vs 273) | **2.55x** (715 vs 280) |
| `log` | **1.77x** (900 vs 507) | **1.69x** (912 vs 538) | **1.54x** (844 vs 547) | SLEEF | **2.35x** (844 vs 359) | **2.24x** (839 vs 374) | **1.87x** (744 vs 397) |
| `log2` | **1.55x** (861 vs 555) | **1.48x** (874 vs 590) | **1.36x** (815 vs 598) | SLEEF | **2.38x** (812 vs 341) | **2.33x** (836 vs 360) | **1.93x** (720 vs 374) |
| `log10` | **1.63x** (832 vs 511) | **1.56x** (839 vs 537) | **1.41x** (767 vs 545) | SLEEF | **2.10x** (731 vs 348) | **1.99x** (717 vs 360) | **1.69x** (654 vs 386) |
| `log1p` | **1.34x** (664 vs 494) | **1.31x** (673 vs 514) | **1.20x** (613 vs 510) | SLEEF | **1.89x** (653 vs 346) | **1.83x** (653 vs 357) | **1.71x** (605 vs 354) |
| `sin` | **1.36x** (327 vs 241) | **1.28x** (318 vs 248) | **1.27x** (314 vs 246) | SLEEF | **1.22x** (315 vs 259) | **1.19x** (308 vs 259) | **1.16x** (304 vs 262) |
| `cos` | **1.38x** (326 vs 236) | **1.32x** (316 vs 239) | **1.27x** (306 vs 241) | SLEEF | **1.39x** (316 vs 227) | **1.34x** (310 vs 231) | **1.30x** (297 vs 229) |
| `tan` | **1.27x** (343 vs 270) | **1.19x** (325 vs 274) | **1.17x** (326 vs 277) | SLEEF | **1.88x** (326 vs 173) | **1.81x** (312 vs 173) | **1.78x** (310 vs 175) |
| `asin` | **1.52x** (956 vs 629) | **1.47x** (925 vs 628) | **1.50x** (956 vs 639) | SLEEF | **1.87x** (779 vs 416) | **1.77x** (732 vs 414) | **1.60x** (716 vs 446) |
| `acos` | **1.41x** (816 vs 577) | **1.39x** (821 vs 592) | **1.38x** (820 vs 593) | SLEEF | **2.04x** (685 vs 336) | **1.97x** (684 vs 347) | **2.26x** (656 vs 290) |
| `atan` | **1.57x** (831 vs 529) | **1.52x** (823 vs 543) | **1.32x** (724 vs 549) | SLEEF | **2.72x** (835 vs 307) | **2.60x** (807 vs 311) | **1.92x** (688 vs 358) |
| `sinpi` | **2.25x** (1281 vs 569) | **1.50x** (1281 vs 856) | **1.46x** (1273 vs 870) | SLEEF | **4.07x** (1219 vs 299) | **3.67x** (1224 vs 334) | **3.39x** (1212 vs 357) |
| `cospi` | **2.35x** (1340 vs 571) | **1.50x** (1291 vs 863) | **1.49x** (1320 vs 886) | SLEEF | **4.10x** (1249 vs 305) | **3.79x** (1243 vs 328) | **3.51x** (1257 vs 358) |
| `tanpi` | **1.39x** (798 vs 576) | **1.09x** (808 vs 742) | **1.09x** (827 vs 760) | SLEEF | **3.53x** (783 vs 222) | **3.35x** (760 vs 227) | **3.05x** (777 vs 255) |
| `abs` | **1.01x** (3437 vs 3402) | **1.01x** (5922 vs 5873) | **0.99x** (11521 vs 11667) | SLEEF | **0.99x** (3304 vs 3333) | **0.99x** (6199 vs 6263) | **1.00x** (11495 vs 11541) |
| `cbrt` | **1.24x** (509 vs 411) | **1.28x** (529 vs 413) | **1.16x** (475 vs 411) | SLEEF | **2.72x** (494 vs 182) | **2.65x** (512 vs 193) | **2.06x** (457 vs 222) |
| `sign` | **1.01x** (3102 vs 3086) | **1.11x** (6038 vs 5450) | **1.21x** (6471 vs 5340) | NEON | **0.99x** (3169 vs 3187) | **1.11x** (5996 vs 5426) | **1.20x** (6601 vs 5519) |
| `fract` | **1.03x** (3183 vs 3099) | **1.01x** (6126 vs 6094) | **0.99x** (8163 vs 8222) | NEON | **0.99x** (3028 vs 3061) | **1.00x** (5999 vs 6008) | **1.01x** (8200 vs 8122) |
| `sinh` | **1.48x** (841 vs 566) | **1.29x** (836 vs 647) | **1.14x** (749 vs 656) | SLEEF | **3.30x** (817 vs 248) | **3.24x** (809 vs 250) | **2.79x** (727 vs 261) |
| `cosh` | **2.03x** (1111 vs 548) | **1.65x** (1134 vs 686) | **1.54x** (1076 vs 700) | SLEEF | **3.72x** (950 vs 255) | **3.71x** (957 vs 258) | **3.25x** (876 vs 270) |
| `tanh` | **1.56x** (773 vs 496) | **1.51x** (779 vs 518) | **1.29x** (669 vs 517) | SLEEF | **2.47x** (500 vs 202) | **2.44x** (529 vs 217) | **2.78x** (540 vs 194) |
| `asinh` | **1.33x** (240 vs 181) | **1.29x** (238 vs 184) | **1.26x** (231 vs 183) | SLEEF | **1.96x** (235 vs 120) | **1.70x** (229 vs 135) | **1.47x** (221 vs 150) |
| `acosh` | **1.79x** (333 vs 186) | **1.74x** (335 vs 192) | **1.58x** (304 vs 192) | SLEEF | **2.24x** (293 vs 131) | **2.01x** (279 vs 139) | **1.67x** (268 vs 160) |
| `atanh` | **1.92x** (529 vs 276) | **1.94x** (556 vs 287) | **1.76x** (510 vs 289) | SLEEF | **2.75x** (545 vs 198) | **2.46x** (534 vs 217) | **2.10x** (495 vs 236) |
| `erf` | **4.39x** (575 vs 131) | **4.41x** (595 vs 135) | **4.47x** (603 vs 135) | SLEEF | **3.97x** (336 vs 85) | **3.55x** (313 vs 88) | **3.36x** (295 vs 88) |
| `erfc` | **3.36x** (441 vs 131) | **3.41x** (466 vs 137) | **3.75x** (504 vs 134) | SLEEF | **3.85x** (191 vs 49) | **3.76x** (188 vs 50) | **3.53x** (181 vs 51) |
| `tgamma` | **1.45x** (123 vs 85) | **1.48x** (128 vs 86) | **1.43x** (127 vs 88) | SLEEF | **3.59x** (128 vs 36) | **3.49x** (130 vs 37) | **3.52x** (127 vs 36) |
| `lgamma` | **0.93x** (140 vs 150) | **0.91x** (139 vs 152) | **0.90x** (136 vs 151) | SLEEF | **3.56x** (140 vs 39) | **3.52x** (136 vs 39) | **3.45x** (133 vs 39) |
| `pow` | **1.16x** (224 vs 193) | **1.06x** (204 vs 192) | **1.06x** (204 vs 192) | SLEEF | **2.11x** (193 vs 91) | **1.97x** (182 vs 93) | **1.97x** (184 vs 93) |
| `atan2` | **1.38x** (492 vs 357) | **1.19x** (431 vs 362) | **1.08x** (388 vs 361) | SLEEF | **2.34x** (477 vs 204) | **1.96x** (429 vs 218) | **1.56x** (386 vs 247) |
| `hypot` | **2.03x** (1026 vs 507) | **1.29x** (1048 vs 810) | **1.28x** (1019 vs 794) | SLEEF | **3.08x** (1031 vs 334) | **2.93x** (1021 vs 349) | **2.74x** (984 vs 359) |
| `min` | **1.02x** (3374 vs 3309) | **1.01x** (6033 vs 5953) | **0.95x** (11311 vs 11954) | SLEEF | **1.07x** (3271 vs 3045) | **1.03x** (5867 vs 5696) | **1.77x** (11264 vs 6374) |
| `max` | **1.01x** (3362 vs 3331) | **1.01x** (6059 vs 5986) | **0.95x** (11293 vs 11875) | SLEEF | **1.07x** (3297 vs 3084) | **1.03x** (5907 vs 5730) | **1.76x** (11274 vs 6422) |
| `minimum` | **1.01x** (3391 vs 3349) | **1.01x** (5938 vs 5892) | **0.95x** (11318 vs 11880) | NEON | **1.03x** (3292 vs 3206) | **1.00x** (5886 vs 5866) | **1.01x** (11239 vs 11180) |
| `maximum` | **1.03x** (3328 vs 3242) | **1.01x** (6008 vs 5953) | **0.95x** (11268 vs 11881) | NEON | **1.03x** (3317 vs 3206) | **1.00x** (5892 vs 5874) | **1.00x** (11240 vs 11198) |
| `step` | **1.04x** (3219 vs 3094) | **0.97x** (5707 vs 5891) | **1.00x** (10756 vs 10749) | NEON | **1.02x** (3147 vs 3079) | **1.00x** (5840 vs 5859) | **1.00x** (10713 vs 10692) |
| `clamp` | **1.03x** (3185 vs 3100) | **1.01x** (5774 vs 5728) | **1.03x** (7942 vs 7707) | NEON | **1.01x** (3067 vs 3049) | **1.04x** (5772 vs 5532) | **1.00x** (7365 vs 7338) |
| `clampPropagating` | **1.01x** (3147 vs 3108) | **1.00x** (5754 vs 5778) | **1.02x** (7834 vs 7647) | NEON | **1.01x** (3083 vs 3055) | **1.05x** (5833 vs 5551) | **1.00x** (7362 vs 7340) |
| `mix` | **0.99x** (3080 vs 3109) | **1.03x** (5913 vs 5750) | **1.01x** (7741 vs 7654) | NEON | **1.00x** (3068 vs 3067) | **1.04x** (5703 vs 5504) | **1.00x** (7391 vs 7371) |
| `smoothstep` | **1.01x** (2503 vs 2483) | **1.39x** (2958 vs 2133) | **1.41x** (3063 vs 2168) | NEON | **0.97x** (2585 vs 2660) | **0.98x** (2995 vs 3063) | **0.92x** (2869 vs 3134) |
| `sincos` | **1.69x** (314 vs 186) | **1.64x** (301 vs 184) | **1.54x** (283 vs 183) | SLEEF | **1.39x** (304 vs 219) | **1.34x** (291 vs 217) | **1.25x** (276 vs 221) |
| `sincospi` | **1.18x** (710 vs 600) | **1.23x** (723 vs 589) | **1.23x** (727 vs 592) | SLEEF | **2.92x** (665 vs 228) | **2.90x** (688 vs 238) | **2.68x** (682 vs 255) |

> **Note on divergent Linux baselines:** Across all 3 widths, the 9 `NEON` baselines run `0.92x–1.20x`, while the 36 header-inlined `SLEEF 3.9.0` operations range from `0.97x` up to `4.10x` (**2.09x** geometric mean).
## Verification & Testing

### Zero-Dependency Test Suite

```bash
swift test -c release
```

Includes:
- **Catalog Coverage Guard:** Verifies every `public` operation in `Sources/SwiftSIMDMath` is registered across all exhaustive enums and exposes every `SIMDVectorWidth` (`SIMD2`, `SIMD4`, `SIMD8`).
- **IEEE-754 Special-Value Matrices & Mixed-Lane Isolation:** Exhaustive Cartesian special-value matrices (`qNaN`, `sNaN`, `±∞`, `±0`, subnormals, poles) and mixed-lane poison isolation across `Double`, `SIMD2`, `SIMD4`, and `SIMD8`.
- **Mathematical & Algebraic Invariants:** Monotonicity across regime splits, exact odd/even parity, commutativity, Pythagorean `sin²+cos²=1`, clamp bounds/idempotence, and exact algebraic identities.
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

# Exhaustive certification (10,000,000 samples/op = 457M+ evals, ~1.8 min — also run by CI) + regenerate golden corpus
swift run -c release --package-path Tools/MPFRAudit MPFRAudit \
  --exhaustive --emit-golden Tests/SwiftSIMDMathTests

# Custom sample budget
swift run -c release --package-path Tools/MPFRAudit MPFRAudit --samples 500000
```

Every 8-lane sample batch evaluates and cross-checks `SIMD2<Double>`, `SIMD4<Double>`, and `SIMD8<Double>` for bit-exact parity (`wErr: 0`). Passing `--emit-golden Tests/SwiftSIMDMathTests` writes every operation's curated `goldenAnchors` plus up to 8 distinct-regime worst-ULP inputs discovered during the sweep as exact 64-bit IEEE-754 hex bit patterns, automatically partitioning generated files to stay within strict lint limits and cleaning stale slices.

### Standalone Benchmark Tool (`Tools/SIMDBench`)

`Tools/SIMDBench` always benchmarks and gates all **135 entrypoints** (all 45 operations across `SIMD2<Double>`, `SIMD4<Double>`, and `SIMD8<Double>`) head-to-head against Apple `<simd/simd.h>` on macOS ARM64 (zero external dependencies) and against header-inlined `SLEEF 3.9.0` (`sleefinline_advsimd.h`, `-O3`) + ARM64 NEON intrinsics on Linux ARM64 (`/usr/local/include/sleefinline_advsimd.h` via `./scripts/setup.sh`), enforcing a universal `0.90x` default gate while verifying single-vector ULP and accumulator parity:

```bash
# Run SIMDBench coverage, 45-op baseline parity, and fault-injection unit tests
swift test -c release --package-path Tools/SIMDBench

# Run full head-to-head benchmark (enforces parity and default platform threshold)
swift run -c release --package-path Tools/SIMDBench SIMDBench

# Run divergent multi-regime 256-vector benchmark (mixed branches & cold paths)
swift run -c release --package-path Tools/SIMDBench SIMDBench --divergent

# Custom ratio threshold
swift run -c release --package-path Tools/SIMDBench SIMDBench --min-ratio 0.90
```

## License

Released under the [MIT License](LICENSE).
