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

- **GNU MPFR Exhaustive Audit (`MPFRAudit --exhaustive`):** `ALL CERTIFIED PASS` across **452,500,499** evaluations (45 ops) in `100.07 s`. Every 8-lane sample batch evaluates and cross-checks **all three vector widths (`SIMD2<Double>`, `SIMD4<Double>`, `SIMD8<Double>`)**, passing with `wErr: 0` (bit-exact cross-width identity) and `spErr: 0` (IEEE-754 special-value errors).
- **macOS ARM64 Throughput vs Apple `<simd/simd.h>` (`135/135` across `SIMD2`, `SIMD4`, `SIMD8`):** **1.30x** geometric mean speedup in coherent sweeps (`min 0.97x`, `max 3.98x`) and **1.28x** in divergent multi-regime workloads (`min 0.96x`, `max 2.88x`), with every width passing the `>= 0.90x` gate on all 45 operations.
- **Linux ARM64 Throughput vs Header-Inlined SLEEF `3.9.0` (`sleefinline_advsimd.h`, `-O3`) / NEON (`135/135` across `SIMD2`, `SIMD4`, `SIMD8`):** **1.99x** geometric mean speedup in coherent sweeps (**2.35x** across the 36 SLEEF-backed operations; `min 0.79x`, `max 11.28x`) and **1.80x** in divergent multi-regime workloads (**2.07x** across the 36 SLEEF-backed operations; `min 0.79x`, `max 4.17x`), with every width passing the `>= 0.70x` gate on all 45 operations. *(Against Ubuntu's default dynamically linked `libsleef.so`, the geometric mean speedup is `~2.5x`.)*

### Reproducibility Environment

- **Hardware:** Apple M4 Pro (12 CPU cores, 24 GB RAM / `25769803776` bytes, `arm64` / `aarch64`)
- **macOS:** macOS `26.7.3` (Build `25G342`), Apple Swift `6.4.2` (`swiftlang-6.4.2.1.9 clang-2100.4.1.1`), `gmp 6.3.0`, `mpfr 4.2.2`
- **Linux ARM64 (Docker `aarch64` on M4 Pro):** Ubuntu `24.04.5 LTS` (`aarch64`), Swift `6.4.3` (`swift-6.4.3-RELEASE`), `libc6:arm64 2.39-0ubuntu8.12`, header-inlined SLEEF `3.9.0` (`/usr/local/include/sleefinline_advsimd.h`, compiled with Clang `-O3`), `libmpfr-dev:arm64 4.2.1-1build1.1`
- **Benchmark Harness:** `-c release`, paired median-of-5 runs timed with `CLOCK_THREAD_CPUTIME_ID`, throughput reported in `M eval/s` (million `Double` lane evaluations/s; `SwiftSIMDMath` vs baseline). Every run benchmarks and gates **all three widths** (`SIMD2<Double>`, `SIMD4<Double>`, `SIMD8<Double>` — 135 evaluations per mode). Coherent mode sweeps fast-path inputs (`cur += 1e-9`), while `--divergent` mode cycles through `1,024`-vector (`64 KB` L1-resident) tables with seeded per-lane random regime selection across cold/slow paths and mixed special values.

### Per-Width Throughput Summary

| Width | macOS Coherent (geomean / min / max) | macOS Divergent (geomean / min / max) | Linux Coherent (geomean / min / max) | Linux Divergent (geomean / min / max) |
|---|---:|---:|---:|---:|
| `SIMD2<Double>` (45 ops) | **1.39x** (0.99x / 3.98x) | **1.34x** (0.98x / 2.88x) | **2.06x** (0.79x / 11.28x) | **1.86x** (0.79x / 4.17x) |
| `SIMD4<Double>` (45 ops) | **1.30x** (0.99x / 2.40x) | **1.27x** (0.96x / 2.56x) | **2.01x** (0.80x / 9.12x) | **1.79x** (0.80x / 3.71x) |
| `SIMD8<Double>` (45 ops) | **1.23x** (0.97x / 2.04x) | **1.23x** (0.99x / 2.51x) | **1.89x** (0.81x / 4.89x) | **1.76x** (0.80x / 3.73x) |
| **All Widths (135 evals)** | **1.30x** (0.97x / 3.98x) | **1.28x** (0.96x / 2.88x) | **1.99x** (0.79x / 11.28x) | **1.80x** (0.79x / 4.17x) |

### Coherent Fast-Path Throughput (All 45 Ops × All 3 Widths)

| Operation | Max ULP (Contract) | 0-ULP % | macOS `SIMD2` | macOS `SIMD4` | macOS `SIMD8` | Linux Ref | Linux `SIMD2` | Linux `SIMD4` | Linux `SIMD8` |
|---|---:|---:|---:|---:|---:|:---:|---:|---:|---:|
| `exp` | 1 (`<= 1`) | 78.51% | **1.53x** (793 vs 520) | **1.34x** (940 vs 701) | **1.35x** (965 vs 716) | SLEEF | **1.10x** (910 vs 824) | **1.08x** (901 vs 835) | **1.07x** (901 vs 839) |
| `exp2` | 1 (`<= 1`) | 91.97% | **1.76x** (1053 vs 599) | **1.48x** (1076 vs 727) | **1.45x** (1056 vs 727) | SLEEF | **1.12x** (1027 vs 915) | **1.12x** (1041 vs 933) | **1.11x** (1007 vs 909) |
| `exp10` | 1 (`<= 1`) | 89.48% | **1.19x** (749 vs 627) | **1.11x** (757 vs 683) | **1.11x** (761 vs 688) | SLEEF | **0.79x** (720 vs 916) | **0.80x** (711 vs 890) | **0.81x** (739 vs 914) |
| `expm1` | 2 (`<= 2`) | 95.35% | **1.12x** (667 vs 594) | **1.10x** (751 vs 686) | **1.20x** (821 vs 686) | SLEEF | **2.29x** (611 vs 266) | **2.55x** (706 vs 277) | **2.60x** (737 vs 284) |
| `log` | 1 (`<= 1`) | 99.90% | **1.50x** (904 vs 603) | **1.42x** (892 vs 630) | **1.24x** (813 vs 654) | SLEEF | **2.35x** (869 vs 369) | **2.22x** (846 vs 381) | **1.89x** (749 vs 397) |
| `log2` | 1 (`<= 1`) | 99.90% | **1.47x** (860 vs 584) | **1.18x** (851 vs 723) | **1.09x** (776 vs 713) | SLEEF | **2.42x** (846 vs 349) | **2.26x** (838 vs 370) | **1.96x** (750 vs 383) |
| `log10` | 1 (`<= 1`) | 99.89% | **1.29x** (764 vs 592) | **1.19x** (748 vs 629) | **1.07x** (705 vs 660) | SLEEF | **2.04x** (737 vs 361) | **1.98x** (728 vs 368) | **1.68x** (660 vs 392) |
| `log1p` | 1 (`<= 1`) | 90.97% | **1.29x** (693 vs 535) | **1.35x** (705 vs 523) | **1.21x** (630 vs 522) | SLEEF | **1.87x** (658 vs 352) | **1.84x** (667 vs 362) | **1.69x** (604 vs 357) |
| `sin` | 2 (`<= 2`) | 85.36% | **1.62x** (971 vs 600) | **1.27x** (943 vs 742) | **1.16x** (861 vs 739) | SLEEF | **2.15x** (909 vs 423) | **2.10x** (922 vs 440) | **1.88x** (816 vs 434) |
| `cos` | 2 (`<= 2`) | 85.32% | **1.44x** (936 vs 648) | **1.32x** (902 vs 685) | **1.20x** (825 vs 687) | SLEEF | **2.36x** (865 vs 367) | **2.29x** (902 vs 394) | **2.06x** (785 vs 381) |
| `tan` | 2 (`<= 2`) | 97.21% | **1.67x** (993 vs 595) | **1.32x** (967 vs 735) | **1.21x** (879 vs 727) | SLEEF | **3.27x** (905 vs 277) | **3.22x** (911 vs 283) | **3.03x** (856 vs 283) |
| `asin` | 2 (`<= 2`) | 86.95% | **1.61x** (967 vs 601) | **1.46x** (980 vs 671) | **1.51x** (998 vs 662) | SLEEF | **1.85x** (786 vs 425) | **1.77x** (747 vs 422) | **1.61x** (718 vs 446) |
| `acos` | 1 (`<= 2`) | 80.32% | **1.41x** (864 vs 614) | **1.38x** (857 vs 619) | **1.39x** (836 vs 601) | SLEEF | **2.05x** (722 vs 352) | **1.95x** (686 vs 352) | **1.77x** (674 vs 381) |
| `atan` | 2 (`<= 2`) | 99.97% | **1.65x** (886 vs 536) | **1.56x** (869 vs 558) | **1.30x** (748 vs 573) | SLEEF | **2.71x** (850 vs 314) | **2.58x** (839 vs 325) | **1.92x** (685 vs 357) |
| `sinpi` | 2 (`<= 2`) | 99.42% | **2.20x** (1312 vs 597) | **1.63x** (1352 vs 832) | **1.49x** (1344 vs 902) | SLEEF | **4.02x** (1238 vs 308) | **3.67x** (1208 vs 330) | **3.34x** (1216 vs 364) |
| `cospi` | 2 (`<= 2`) | 97.98% | **2.27x** (1419 vs 626) | **1.64x** (1360 vs 831) | **1.53x** (1379 vs 904) | SLEEF | **4.10x** (1266 vs 309) | **3.78x** (1321 vs 349) | **3.48x** (1253 vs 360) |
| `tanpi` | 2 (`<= 2`) | 97.65% | **1.32x** (830 vs 628) | **1.10x** (874 vs 795) | **1.07x** (855 vs 798) | SLEEF | **3.51x** (799 vs 227) | **3.41x** (797 vs 234) | **3.06x** (776 vs 254) |
| `abs` | 0 | 100.00% | **1.01x** (3463 vs 3430) | **1.01x** (5956 vs 5923) | **1.00x** (12192 vs 12236) | SLEEF | **1.00x** (3419 vs 3422) | **0.99x** (6268 vs 6352) | **0.98x** (11959 vs 12147) |
| `cbrt` | 1 (`<= 1`) | 100.00% | **1.22x** (533 vs 437) | **1.32x** (573 vs 433) | **1.15x** (498 vs 434) | SLEEF | **2.70x** (504 vs 187) | **2.64x** (518 vs 196) | **2.08x** (472 vs 227) |
| `sign` | 0 | 100.00% | **0.99x** (3087 vs 3117) | **1.11x** (6317 vs 5673) | **1.24x** (6982 vs 5615) | NEON | **1.01x** (3182 vs 3152) | **1.12x** (6123 vs 5480) | **1.21x** (6841 vs 5649) |
| `fract` | 0 | 100.00% | **1.00x** (3218 vs 3211) | **1.00x** (6270 vs 6243) | **1.02x** (8654 vs 8517) | NEON | **1.00x** (3127 vs 3132) | **1.00x** (6164 vs 6134) | **1.00x** (8239 vs 8241) |
| `sinh` | 2 (`<= 2`) | 84.02% | **1.47x** (876 vs 595) | **1.28x** (863 vs 676) | **1.14x** (769 vs 672) | SLEEF | **3.26x** (848 vs 260) | **3.20x** (836 vs 261) | **2.84x** (736 vs 260) |
| `cosh` | 2 (`<= 2`) | 69.73% | **1.62x** (1030 vs 638) | **1.47x** (1023 vs 697) | **1.37x** (972 vs 712) | SLEEF | **3.78x** (966 vs 256) | **3.76x** (978 vs 260) | **3.27x** (878 vs 268) |
| `tanh` | 2 (`<= 2`) | 99.51% | **1.04x** (545 vs 525) | **1.08x** (573 vs 531) | **1.07x** (576 vs 537) | SLEEF | **2.48x** (499 vs 202) | **2.45x** (540 vs 220) | **2.42x** (541 vs 223) |
| `asinh` | 2 (`<= 2`) | 99.86% | **2.69x** (524 vs 195) | **2.35x** (444 vs 189) | **2.04x** (384 vs 189) | SLEEF | **3.96x** (481 vs 121) | **2.91x** (407 vs 140) | **2.33x** (368 vs 158) |
| `acosh` | 2 (`<= 2`) | 89.60% | **1.96x** (389 vs 199) | **1.97x** (394 vs 200) | **1.81x** (366 vs 202) | SLEEF | **2.43x** (324 vs 133) | **2.23x** (317 vs 142) | **1.89x** (302 vs 160) |
| `atanh` | 2 (`<= 2`) | 80.69% | **1.86x** (563 vs 304) | **1.85x** (566 vs 306) | **1.75x** (544 vs 311) | SLEEF | **2.74x** (563 vs 205) | **2.41x** (541 vs 224) | **2.12x** (503 vs 238) |
| `erf` | 2 (`<= 2`) | 94.17% | **1.41x** (203 vs 144) | **1.84x** (313 vs 170) | **1.72x** (289 vs 168) | SLEEF | **2.40x** (187 vs 78) | **2.58x** (297 vs 115) | **2.44x** (272 vs 112) |
| `erfc` | 6 (`<= 6`) | 52.44% | **1.20x** (176 vs 147) | **1.65x** (273 vs 165) | **1.52x** (254 vs 167) | SLEEF | **3.10x** (160 vs 52) | **5.00x** (263 vs 53) | **4.89x** (251 vs 51) |
| `tgamma` | 4 (`<= 4`) | 66.05% | **2.54x** (461 vs 182) | **1.99x** (395 vs 198) | **1.77x** (195 vs 110) | SLEEF | **11.28x** (437 vs 39) | **9.12x** (366 vs 40) | **4.23x** (166 vs 39) |
| `lgamma` | 4 (`<= 4`) | 70.42% | **1.19x** (247 vs 209) | **1.10x** (244 vs 222) | **0.97x** (215 vs 221) | SLEEF | **5.23x** (225 vs 43) | **5.22x** (219 vs 42) | **4.71x** (200 vs 43) |
| `pow` | 2 (`<= 2`) | 78.47% | **1.10x** (312 vs 283) | **1.15x** (298 vs 259) | **1.13x** (304 vs 269) | SLEEF | **2.96x** (270 vs 91) | **2.68x** (262 vs 98) | **2.76x** (262 vs 95) |
| `atan2` | 2 (`<= 2`) | 99.82% | **1.37x** (519 vs 378) | **1.16x** (447 vs 385) | **1.07x** (413 vs 387) | SLEEF | **2.28x** (500 vs 219) | **1.97x** (434 vs 220) | **1.49x** (380 vs 255) |
| `hypot` | 1 (`<= 1`) | 93.25% | **3.98x** (2318 vs 582) | **2.40x** (2082 vs 868) | **1.19x** (1837 vs 1542) | SLEEF | **6.44x** (2243 vs 348) | **5.67x** (2058 vs 363) | **4.88x** (1783 vs 366) |
| `min` | 0 | 100.00% | **1.02x** (3409 vs 3343) | **1.01x** (6357 vs 6308) | **1.01x** (11618 vs 11536) | SLEEF | **1.05x** (3363 vs 3194) | **1.03x** (6003 vs 5802) | **1.62x** (10145 vs 6271) |
| `max` | 0 | 100.00% | **1.00x** (3429 vs 3439) | **1.01x** (6430 vs 6351) | **0.98x** (11564 vs 11777) | SLEEF | **1.06x** (3231 vs 3046) | **1.03x** (6009 vs 5813) | **1.62x** (10038 vs 6201) |
| `minimum` | 0 | 100.00% | **1.02x** (3502 vs 3448) | **0.99x** (6195 vs 6282) | **0.99x** (11691 vs 11790) | NEON | **1.03x** (3316 vs 3224) | **1.01x** (6014 vs 5947) | **0.99x** (10055 vs 10154) |
| `maximum` | 0 | 100.00% | **1.00x** (3498 vs 3500) | **0.99x** (6327 vs 6389) | **1.01x** (11683 vs 11612) | NEON | **1.02x** (3378 vs 3298) | **1.01x** (6050 vs 5962) | **1.02x** (10401 vs 10152) |
| `step` | 0 | 100.00% | **1.00x** (3396 vs 3401) | **1.00x** (6033 vs 6022) | **1.00x** (11130 vs 11168) | NEON | **1.03x** (3266 vs 3183) | **1.01x** (5961 vs 5886) | **1.00x** (9782 vs 9755) |
| `clamp` | 0 | 100.00% | **1.03x** (3254 vs 3168) | **1.01x** (6200 vs 6110) | **1.00x** (5300 vs 5301) | NEON | **0.98x** (3007 vs 3060) | **0.98x** (5583 vs 5716) | **1.19x** (4440 vs 3728) |
| `clampPropagating` | 0 | 100.00% | **1.01x** (3227 vs 3199) | **1.02x** (5926 vs 5823) | **1.01x** (5319 vs 5279) | NEON | **1.00x** (3152 vs 3153) | **0.97x** (5440 vs 5607) | **1.20x** (4352 vs 3633) |
| `mix` | 0 | 100.00% | **1.04x** (3200 vs 3071) | **1.06x** (5917 vs 5585) | **0.99x** (5205 vs 5234) | NEON | **1.01x** (3182 vs 3159) | **0.93x** (5267 vs 5639) | **1.09x** (4190 vs 3841) |
| `smoothstep` | 0 | 100.00% | **1.02x** (2616 vs 2564) | **1.00x** (3082 vs 3085) | **1.02x** (3125 vs 3073) | NEON | **0.96x** (2736 vs 2836) | **0.96x** (3006 vs 3141) | **1.00x** (2844 vs 2850) |
| `sincos` | 2 (`<= 2`) | 74.72% | **1.68x** (818 vs 488) | **1.56x** (782 vs 500) | **1.46x** (718 vs 493) | SLEEF | **2.18x** (785 vs 360) | **2.08x** (735 vs 353) | **1.88x** (660 vs 351) |
| `sincospi` | 1 (`<= 2`) | 99.46% | **1.22x** (744 vs 610) | **1.23x** (761 vs 619) | **1.24x** (749 vs 606) | SLEEF | **2.92x** (679 vs 232) | **2.92x** (708 vs 243) | **2.69x** (690 vs 257) |

> **Note on Linux header-inlined SLEEF & NEON baselines:** Both `SwiftSIMDMath` (`@inlinable` / `@inline(__always)`) and `SLEEF 3.9.0` (`sleefinline_advsimd.h`, `-O3`) are fully inlined directly into the benchmark loops with zero dynamic library calls (`0.93x–1.21x` across the 9 `NEON` hardware/branchless baselines). On `min` and `max`, SLEEF's `Sleef_fmind2` / `Sleef_fmaxd2` includes explicit NaN/signed-zero masking, whereas `SwiftSIMDMath` lowers directly to single-instruction NEON `fminnm` / `fmaxnm` (`0.98x–1.01x` vs Apple `<simd/simd.h>`).

### Divergent Multi-Regime Throughput (Seeded Random Per-Lane Regimes, All 3 Widths)

The `--divergent` suite replaces uniform fast-path sweeps with `1,024`-vector (`64 KB` L1-resident) tables where each lane is independently sampled from a seeded PRNG across multiple numerical regimes (fast-path, large-argument Payne-Hanek/reduction paths, near-singularity/asymptotic branches, and subnormal/special-value lanes), triggering branchless cold-path masking on every `SIMD2`/`SIMD4`/`SIMD8` step.

| Operation | macOS `SIMD2` | macOS `SIMD4` | macOS `SIMD8` | Linux Ref | Linux `SIMD2` | Linux `SIMD4` | Linux `SIMD8` |
|---|---:|---:|---:|:---:|---:|---:|---:|
| `exp` | **1.58x** (966 vs 612) | **1.34x** (933 vs 697) | **1.37x** (959 vs 699) | SLEEF | **1.10x** (911 vs 830) | **1.08x** (887 vs 820) | **1.07x** (884 vs 829) |
| `exp2` | **1.76x** (1053 vs 597) | **1.44x** (1077 vs 746) | **1.45x** (1057 vs 730) | SLEEF | **1.13x** (1037 vs 918) | **1.11x** (1023 vs 924) | **1.09x** (982 vs 901) |
| `exp10` | **1.20x** (771 vs 644) | **1.10x** (747 vs 681) | **1.11x** (749 vs 678) | SLEEF | **0.79x** (717 vs 908) | **0.80x** (707 vs 878) | **0.80x** (735 vs 919) |
| `expm1` | **1.11x** (664 vs 596) | **1.11x** (754 vs 680) | **1.18x** (804 vs 682) | SLEEF | **2.29x** (585 vs 256) | **2.56x** (709 vs 277) | **2.56x** (718 vs 280) |
| `log` | **1.67x** (889 vs 533) | **1.66x** (903 vs 546) | **1.42x** (821 vs 580) | SLEEF | **2.38x** (871 vs 365) | **2.21x** (850 vs 385) | **1.87x** (753 vs 402) |
| `log2` | **1.50x** (888 vs 594) | **1.37x** (857 vs 624) | **1.24x** (776 vs 624) | SLEEF | **2.43x** (860 vs 354) | **2.27x** (819 vs 361) | **1.90x** (727 vs 382) |
| `log10` | **1.44x** (782 vs 543) | **1.37x** (776 vs 568) | **1.22x** (690 vs 564) | SLEEF | **2.11x** (756 vs 358) | **1.99x** (730 vs 367) | **1.69x** (662 vs 391) |
| `log1p` | **1.32x** (689 vs 523) | **1.30x** (705 vs 541) | **1.20x** (640 vs 533) | SLEEF | **1.87x** (657 vs 351) | **1.82x** (674 vs 371) | **1.71x** (610 vs 356) |
| `sin` | **1.32x** (331 vs 250) | **1.24x** (324 vs 261) | **1.24x** (308 vs 247) | SLEEF | **1.18x** (300 vs 255) | **1.18x** (310 vs 262) | **1.11x** (298 vs 269) |
| `cos` | **1.33x** (325 vs 245) | **1.27x** (317 vs 250) | **1.25x** (308 vs 247) | SLEEF | **1.34x** (308 vs 229) | **1.34x** (307 vs 230) | **1.27x** (294 vs 231) |
| `tan` | **1.24x** (345 vs 279) | **1.19x** (328 vs 276) | **1.16x** (322 vs 277) | SLEEF | **1.80x** (310 vs 172) | **1.78x** (309 vs 174) | **1.69x** (304 vs 180) |
| `asin` | **1.66x** (998 vs 601) | **1.46x** (951 vs 649) | **1.51x** (980 vs 651) | SLEEF | **1.82x** (776 vs 426) | **1.78x** (745 vs 418) | **1.62x** (733 vs 452) |
| `acos` | **1.41x** (859 vs 610) | **1.39x** (854 vs 613) | **1.38x** (844 vs 609) | SLEEF | **2.06x** (683 vs 332) | **1.94x** (673 vs 348) | **2.46x** (530 vs 216) |
| `atan` | **1.64x** (910 vs 555) | **1.54x** (869 vs 564) | **1.33x** (753 vs 566) | SLEEF | **2.71x** (837 vs 309) | **2.58x** (810 vs 314) | **2.16x** (680 vs 315) |
| `sinpi` | **2.21x** (1332 vs 602) | **1.60x** (1306 vs 815) | **1.49x** (1333 vs 895) | SLEEF | **4.03x** (1237 vs 307) | **3.65x** (1219 vs 334) | **3.31x** (1207 vs 364) |
| `cospi` | **2.30x** (1362 vs 591) | **1.62x** (1316 vs 814) | **1.53x** (1351 vs 883) | SLEEF | **4.09x** (1272 vs 311) | **3.71x** (1251 vs 338) | **3.64x** (1275 vs 350) |
| `tanpi` | **1.33x** (831 vs 624) | **1.08x** (845 vs 782) | **1.06x** (842 vs 797) | SLEEF | **3.52x** (792 vs 225) | **3.40x** (773 vs 228) | **3.09x** (788 vs 255) |
| `abs` | **0.99x** (3403 vs 3437) | **1.03x** (6085 vs 5933) | **1.01x** (12209 vs 12053) | SLEEF | **1.00x** (3353 vs 3337) | **0.98x** (6073 vs 6198) | **1.01x** (11565 vs 11485) |
| `cbrt` | **1.28x** (534 vs 416) | **1.32x** (546 vs 414) | **1.15x** (497 vs 431) | SLEEF | **2.73x** (502 vs 184) | **2.67x** (525 vs 197) | **2.10x** (477 vs 227) |
| `sign` | **0.98x** (3084 vs 3140) | **1.12x** (6314 vs 5645) | **1.21x** (6946 vs 5718) | NEON | **1.00x** (3095 vs 3099) | **1.12x** (6141 vs 5508) | **1.20x** (6779 vs 5668) |
| `fract` | **0.99x** (3214 vs 3248) | **0.99x** (6121 vs 6197) | **0.99x** (8556 vs 8629) | NEON | **1.00x** (3077 vs 3086) | **1.01x** (6120 vs 6064) | **1.00x** (8224 vs 8207) |
| `sinh` | **1.46x** (870 vs 594) | **1.27x** (852 vs 672) | **1.15x** (775 vs 676) | SLEEF | **3.32x** (851 vs 256) | **3.28x** (833 vs 254) | **2.98x** (764 vs 257) |
| `cosh` | **1.60x** (1027 vs 641) | **1.44x** (1017 vs 706) | **1.34x** (949 vs 707) | SLEEF | **3.74x** (972 vs 260) | **3.67x** (946 vs 258) | **3.73x** (880 vs 236) |
| `tanh` | **1.04x** (540 vs 519) | **1.08x** (574 vs 530) | **1.05x** (577 vs 549) | SLEEF | **2.45x** (503 vs 205) | **2.44x** (534 vs 219) | **2.43x** (542 vs 223) |
| `asinh` | **1.40x** (266 vs 190) | **1.34x** (253 vs 188) | **1.27x** (245 vs 192) | SLEEF | **2.08x** (258 vs 124) | **1.76x** (237 vs 134) | **1.50x** (227 vs 151) |
| `acosh` | **1.76x** (353 vs 200) | **1.78x** (348 vs 196) | **1.62x** (328 vs 202) | SLEEF | **2.21x** (298 vs 134) | **2.02x** (289 vs 143) | **1.69x** (271 vs 160) |
| `atanh` | **1.86x** (562 vs 302) | **1.92x** (580 vs 302) | **1.73x** (528 vs 306) | SLEEF | **2.74x** (562 vs 205) | **2.44x** (532 vs 219) | **2.28x** (513 vs 225) |
| `erf` | **2.88x** (380 vs 132) | **2.56x** (333 vs 130) | **2.51x** (316 vs 126) | SLEEF | **4.17x** (364 vs 87) | **3.60x** (315 vs 88) | **3.38x** (302 vs 89) |
| `erfc` | **1.47x** (193 vs 132) | **1.55x** (200 vs 129) | **1.55x** (190 vs 123) | SLEEF | **3.80x** (195 vs 51) | **3.64x** (186 vs 51) | **3.41x** (179 vs 52) |
| `tgamma` | **1.45x** (130 vs 89) | **1.42x** (128 vs 90) | **1.42x** (131 vs 92) | SLEEF | **3.52x** (127 vs 36) | **3.36x** (125 vs 37) | **3.37x** (125 vs 37) |
| `lgamma` | **1.02x** (154 vs 151) | **0.96x** (149 vs 156) | **1.00x** (141 vs 141) | SLEEF | **3.60x** (142 vs 40) | **3.46x** (136 vs 39) | **3.41x** (132 vs 39) |
| `pow` | **1.11x** (223 vs 201) | **1.13x** (218 vs 192) | **1.13x** (221 vs 196) | SLEEF | **2.08x** (194 vs 93) | **2.10x** (198 vs 94) | **2.03x** (193 vs 95) |
| `atan2` | **1.36x** (510 vs 375) | **1.18x** (436 vs 371) | **1.05x** (406 vs 386) | SLEEF | **2.31x** (480 vs 208) | **2.00x** (432 vs 216) | **1.50x** (381 vs 254) |
| `hypot` | **2.04x** (1013 vs 497) | **1.31x** (1048 vs 802) | **1.22x** (1055 vs 866) | SLEEF | **3.10x** (1016 vs 327) | **2.91x** (1034 vs 355) | **2.70x** (984 vs 365) |
| `min` | **1.02x** (3301 vs 3233) | **1.00x** (6117 vs 6134) | **0.99x** (11648 vs 11770) | SLEEF | **1.04x** (3322 vs 3197) | **1.04x** (5965 vs 5715) | **1.61x** (10315 vs 6409) |
| `max` | **0.98x** (3317 vs 3370) | **1.02x** (6242 vs 6109) | **1.00x** (11529 vs 11512) | SLEEF | **1.05x** (3366 vs 3200) | **1.04x** (5975 vs 5718) | **1.59x** (10186 vs 6389) |
| `minimum` | **1.05x** (3435 vs 3258) | **1.01x** (6168 vs 6101) | **1.00x** (11530 vs 11538) | NEON | **1.04x** (3360 vs 3222) | **1.02x** (6014 vs 5925) | **0.99x** (10133 vs 10272) |
| `maximum` | **0.99x** (3337 vs 3357) | **1.00x** (6257 vs 6248) | **1.00x** (11591 vs 11626) | NEON | **1.03x** (3287 vs 3184) | **1.01x** (6001 vs 5920) | **0.98x** (10141 vs 10348) |
| `step` | **0.99x** (3234 vs 3252) | **1.00x** (5776 vs 5789) | **1.00x** (10942 vs 10921) | NEON | **1.02x** (3236 vs 3159) | **0.99x** (5913 vs 5961) | **1.08x** (10334 vs 9592) |
| `clamp` | **0.99x** (3106 vs 3126) | **1.02x** (6116 vs 5979) | **1.01x** (5290 vs 5213) | NEON | **1.02x** (3111 vs 3055) | **0.98x** (5070 vs 5164) | **1.14x** (4222 vs 3693) |
| `clampPropagating` | **1.00x** (3300 vs 3312) | **1.01x** (5999 vs 5953) | **1.01x** (5295 vs 5240) | NEON | **0.97x** (3068 vs 3153) | **0.96x** (4950 vs 5169) | **1.15x** (4109 vs 3565) |
| `mix` | **1.02x** (3239 vs 3174) | **1.07x** (6024 vs 5622) | **1.00x** (5295 vs 5311) | NEON | **1.00x** (3151 vs 3137) | **0.96x** (4909 vs 5089) | **1.10x** (4153 vs 3773) |
| `smoothstep` | **1.02x** (2584 vs 2542) | **0.99x** (3039 vs 3061) | **1.00x** (2989 vs 2995) | NEON | **0.97x** (2639 vs 2728) | **0.98x** (2948 vs 3023) | **1.02x** (2900 vs 2847) |
| `sincos` | **1.66x** (311 vs 188) | **1.62x** (306 vs 189) | **1.45x** (275 vs 189) | SLEEF | **1.32x** (289 vs 219) | **1.30x** (286 vs 219) | **1.19x** (262 vs 221) |
| `sincospi` | **1.21x** (731 vs 604) | **1.24x** (738 vs 597) | **1.23x** (734 vs 599) | SLEEF | **2.94x** (672 vs 229) | **2.88x** (694 vs 241) | **2.67x** (678 vs 254) |

> **Note on divergent Linux baselines:** Across all 3 widths, the 9 `NEON` baselines run `0.96x–1.20x` (reflecting minor L1 buffer indexing differences on multi-input ternary ops), while the 36 header-inlined `SLEEF 3.9.0` operations range from `0.79x` up to `4.17x` (**2.07x** geometric mean).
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

# Exhaustive certification (10,000,000 samples/op = 452M+ evals, ~1.8 min — also run by CI) + regenerate golden corpus
swift run -c release --package-path Tools/MPFRAudit MPFRAudit \
  --exhaustive --emit-golden Tests/SwiftSIMDMathTests

# Custom sample budget
swift run -c release --package-path Tools/MPFRAudit MPFRAudit --samples 500000
```

Every 8-lane sample batch evaluates and cross-checks `SIMD2<Double>`, `SIMD4<Double>`, and `SIMD8<Double>` for bit-exact parity (`wErr: 0`). Passing `--emit-golden Tests/SwiftSIMDMathTests` writes every operation's curated `goldenAnchors` plus up to 8 distinct-regime worst-ULP inputs discovered during the sweep as exact 64-bit IEEE-754 hex bit patterns, automatically partitioning generated files to stay within strict lint limits and cleaning stale slices.

### Standalone Benchmark Tool (`Tools/SIMDBench`)

`Tools/SIMDBench` always benchmarks and gates all **135 entrypoints** (all 45 operations across `SIMD2<Double>`, `SIMD4<Double>`, and `SIMD8<Double>`) head-to-head against Apple `<simd/simd.h>` on macOS ARM64 (zero external dependencies, `0.90x` default gate) and against header-inlined `SLEEF 3.9.0` (`sleefinline_advsimd.h`, `-O3`) + ARM64 NEON intrinsics on Linux ARM64 (`/usr/local/include/sleefinline_advsimd.h` via `./scripts/setup.sh`, `0.70x` default gate), while verifying single-vector ULP and accumulator parity:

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
