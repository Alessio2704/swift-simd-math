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

- **GNU MPFR Exhaustive Audit (`MPFRAudit --exhaustive`):** `ALL CERTIFIED PASS` across **457,786,508** evaluations (45 ops) in `109.08 s`. Every 8-lane sample batch evaluates and cross-checks **all three vector widths (`SIMD2<Double>`, `SIMD4<Double>`, `SIMD8<Double>`)**, passing with `wErr: 0` (bit-exact cross-width identity) and `spErr: 0` (IEEE-754 special-value errors).
- **macOS ARM64 Throughput vs Apple `<simd/simd.h>` (`135/135` across `SIMD2`, `SIMD4`, `SIMD8`):** **1.29x** geometric mean speedup in coherent sweeps (`min 0.98x`, `max 3.90x`) and **1.27x** in divergent multi-regime workloads (`min 0.97x`, `max 2.91x`), with every width passing the `>= 0.90x` gate on all 45 operations.
- **Linux ARM64 Throughput vs Header-Inlined SLEEF `3.9.0` (`sleefinline_advsimd.h`, `-O3`) / NEON (`SIMD2`, `SIMD4`, `SIMD8`):** **1.99x** geometric mean speedup in coherent sweeps (`135/135` at `>= 0.90x`; **2.36x** across the 36 SLEEF-backed operations; `min 0.90x`, `max 11.38x`) and **1.80x** in divergent multi-regime workloads (`134/135` in Docker, **2.08x** across the 36 SLEEF-backed operations; `min 0.88x`, `max 4.14x`; only `SIMD8 mix` dipped to `0.88x` in Docker vs `1.00x` on GitHub `ubuntu-24.04-arm`). *(Against Ubuntu's default dynamically linked `libsleef.so`, the geometric mean speedup is `~2.5x`.)*

### Reproducibility Environment

- **Hardware:** Apple M4 Pro (12 CPU cores, 24 GB RAM / `25769803776` bytes, `arm64` / `aarch64`)
- **macOS:** macOS `26.7.3` (Build `25G342`), Apple Swift `6.4.2` (`swiftlang-6.4.2.1.9 clang-2100.4.1.1`), `gmp 6.3.0`, `mpfr 4.2.2`
- **Linux ARM64 (Docker `aarch64` on M4 Pro):** Ubuntu `24.04.5 LTS` (`aarch64`), Swift `6.4.3` (`swift-6.4.3-RELEASE`), `libc6:arm64 2.39-0ubuntu8.12`, header-inlined SLEEF `3.9.0` (`/usr/local/include/sleefinline_advsimd.h`, compiled with Clang `-O3`), `libmpfr-dev:arm64 4.2.1-1build1.1`
- **Benchmark Harness:** `-c release`, paired median-of-5 runs timed with `CLOCK_THREAD_CPUTIME_ID` (alternating Swift/baseline trial order, with up to 2 retries after a 50 ms pause if below `0.90x`), throughput reported in `M eval/s` (million `Double` lane evaluations/s; `SwiftSIMDMath` vs baseline). Every run benchmarks and gates **all three widths** (`SIMD2<Double>`, `SIMD4<Double>`, `SIMD8<Double>` — 135 evaluations per mode). Coherent mode cycles through `1,024`-vector (`64 KB` L1-resident) fast-path tables, while `--divergent` mode cycles through `1,024`-vector L1-resident tables with seeded per-lane random regime selection across cold/slow paths and mixed special values.

### Per-Width Throughput Summary

| Width | macOS Coherent (geomean / min / max) | macOS Divergent (geomean / min / max) | Linux Coherent (geomean / min / max) | Linux Divergent (geomean / min / max) |
|---|---:|---:|---:|---:|
| `SIMD2<Double>` (45 ops) | **1.41x** (0.98x / 3.90x) | **1.36x** (0.97x / 2.91x) | **2.08x** (0.97x / 11.38x) | **1.87x** (0.97x / 4.14x) |
| `SIMD4<Double>` (45 ops) | **1.27x** (0.99x / 2.31x) | **1.24x** (0.99x / 2.67x) | **2.01x** (0.90x / 9.24x) | **1.81x** (0.98x / 3.78x) |
| `SIMD8<Double>` (45 ops) | **1.21x** (0.98x / 2.03x) | **1.22x** (0.99x / 2.54x) | **1.88x** (0.96x / 5.19x) | **1.72x** (0.88x / 3.57x) |
| **All Widths (135 evals)** | **1.29x** (0.98x / 3.90x) | **1.27x** (0.97x / 2.91x) | **1.99x** (0.90x / 11.38x) | **1.80x** (0.88x / 4.14x) |

### Coherent Fast-Path Throughput (All 45 Ops × All 3 Widths)

| Operation | Max ULP (Contract) | 0-ULP % | macOS `SIMD2` | macOS `SIMD4` | macOS `SIMD8` | Linux Ref | Linux `SIMD2` | Linux `SIMD4` | Linux `SIMD8` |
|---|---:|---:|---:|---:|---:|:---:|---:|---:|---:|
| `exp` | 1 (`<= 1`) | 78.61% | **1.62x** (876 vs 539) | **1.29x** (891 vs 692) | **1.34x** (927 vs 694) | SLEEF | **1.10x** (883 vs 802) | **1.09x** (885 vs 812) | **1.09x** (892 vs 818) |
| `exp2` | 1 (`<= 1`) | 92.86% | **1.79x** (1003 vs 561) | **1.41x** (1020 vs 724) | **1.42x** (1030 vs 723) | SLEEF | **1.13x** (1008 vs 895) | **1.11x** (1007 vs 904) | **1.10x** (996 vs 902) |
| `exp10` | 1 (`<= 1`) | 91.73% | **1.47x** (885 vs 602) | **1.30x** (883 vs 677) | **1.36x** (923 vs 678) | SLEEF | **1.02x** (888 vs 873) | **1.00x** (878 vs 877) | **0.96x** (868 vs 900) |
| `expm1` | 2 (`<= 2`) | 95.35% | **1.12x** (627 vs 561) | **1.04x** (720 vs 689) | **1.17x** (804 vs 686) | SLEEF | **2.24x** (597 vs 267) | **2.56x** (698 vs 273) | **2.56x** (720 vs 281) |
| `log` | 1 (`<= 1`) | 99.89% | **1.47x** (839 vs 571) | **1.31x** (840 vs 642) | **1.22x** (779 vs 640) | SLEEF | **2.35x** (842 vs 358) | **2.24x** (831 vs 370) | **1.88x** (747 vs 397) |
| `log2` | 1 (`<= 1`) | 99.89% | **1.47x** (818 vs 556) | **1.12x** (816 vs 730) | **1.04x** (740 vs 711) | SLEEF | **2.36x** (811 vs 344) | **2.29x** (802 vs 350) | **1.92x** (720 vs 376) |
| `log10` | 1 (`<= 1`) | 99.89% | **1.27x** (730 vs 574) | **1.13x** (724 vs 643) | **1.04x** (660 vs 637) | SLEEF | **2.07x** (718 vs 347) | **1.97x** (717 vs 363) | **1.69x** (653 vs 387) |
| `log1p` | 1 (`<= 1`) | 90.97% | **1.34x** (666 vs 497) | **1.25x** (666 vs 534) | **1.18x** (618 vs 523) | SLEEF | **1.87x** (646 vs 345) | **1.83x** (651 vs 355) | **1.73x** (606 vs 349) |
| `sin` | 2 (`<= 2`) | 85.27% | **1.95x** (912 vs 468) | **1.25x** (907 vs 724) | **1.14x** (829 vs 728) | SLEEF | **2.14x** (898 vs 419) | **2.12x** (895 vs 422) | **1.89x** (806 vs 427) |
| `cos` | 2 (`<= 2`) | 85.27% | **1.44x** (893 vs 619) | **1.30x** (878 vs 673) | **1.18x** (804 vs 680) | SLEEF | **2.38x** (872 vs 367) | **2.32x** (863 vs 372) | **2.07x** (778 vs 377) |
| `tan` | 2 (`<= 2`) | 84.43% | **1.69x** (933 vs 551) | **1.30x** (915 vs 701) | **1.20x** (841 vs 702) | SLEEF | **3.27x** (885 vs 270) | **3.25x** (900 vs 277) | **2.96x** (833 vs 282) |
| `asin` | 2 (`<= 2`) | 86.95% | **1.64x** (935 vs 571) | **1.44x** (923 vs 640) | **1.49x** (959 vs 645) | SLEEF | **1.86x** (777 vs 417) | **1.76x** (733 vs 416) | **1.59x** (710 vs 447) |
| `acos` | 1 (`<= 2`) | 80.28% | **1.39x** (814 vs 587) | **1.37x** (816 vs 597) | **1.38x** (829 vs 599) | SLEEF | **2.04x** (685 vs 337) | **1.94x** (676 vs 348) | **1.77x** (657 vs 370) |
| `atan` | 2 (`<= 2`) | 99.96% | **1.61x** (839 vs 523) | **1.46x** (827 vs 566) | **1.30x** (735 vs 566) | SLEEF | **2.71x** (828 vs 306) | **2.60x** (809 vs 311) | **1.91x** (684 vs 359) |
| `sinpi` | 2 (`<= 2`) | 99.67% | **2.26x** (1275 vs 564) | **1.46x** (1271 vs 868) | **1.46x** (1279 vs 876) | SLEEF | **4.08x** (1214 vs 297) | **3.72x** (1211 vs 325) | **3.40x** (1217 vs 358) |
| `cospi` | 2 (`<= 2`) | 98.89% | **2.35x** (1312 vs 559) | **1.48x** (1298 vs 877) | **1.49x** (1311 vs 880) | SLEEF | **4.13x** (1247 vs 302) | **3.79x** (1246 vs 329) | **3.51x** (1259 vs 359) |
| `tanpi` | 2 (`<= 2`) | 98.68% | **1.32x** (790 vs 597) | **1.02x** (812 vs 794) | **1.02x** (818 vs 800) | SLEEF | **3.50x** (779 vs 223) | **3.36x** (772 vs 230) | **2.98x** (750 vs 252) |
| `abs` | 0 | 100.00% | **0.98x** (3248 vs 3302) | **1.05x** (6119 vs 5819) | **0.99x** (11494 vs 11589) | SLEEF | **1.00x** (3322 vs 3327) | **1.00x** (6069 vs 6072) | **1.00x** (11410 vs 11418) |
| `cbrt` | 1 (`<= 1`) | 100.00% | **1.20x** (503 vs 419) | **1.28x** (536 vs 420) | **1.14x** (480 vs 420) | SLEEF | **2.74x** (492 vs 179) | **2.64x** (508 vs 193) | **2.08x** (469 vs 226) |
| `sign` | 0 | 100.00% | **1.00x** (2988 vs 2980) | **1.10x** (5940 vs 5380) | **1.22x** (6641 vs 5459) | NEON | **1.00x** (3070 vs 3057) | **1.10x** (5949 vs 5412) | **1.20x** (6626 vs 5523) |
| `fract` | 0 | 100.00% | **0.99x** (3090 vs 3116) | **1.01x** (5955 vs 5914) | **1.00x** (8048 vs 8069) | NEON | **0.99x** (3066 vs 3111) | **1.00x** (5982 vs 5975) | **1.00x** (8055 vs 8055) |
| `sinh` | 2 (`<= 2`) | 83.01% | **1.47x** (835 vs 568) | **1.23x** (823 vs 672) | **1.12x** (753 vs 673) | SLEEF | **3.26x** (802 vs 246) | **3.23x** (809 vs 250) | **2.79x** (729 vs 261) |
| `cosh` | 2 (`<= 2`) | 73.08% | **1.57x** (976 vs 621) | **1.40x** (985 vs 702) | **1.30x** (917 vs 706) | SLEEF | **3.72x** (945 vs 254) | **3.73x** (958 vs 256) | **3.25x** (876 vs 269) |
| `tanh` | 2 (`<= 2`) | 99.51% | **1.03x** (515 vs 500) | **1.05x** (555 vs 530) | **1.06x** (560 vs 528) | SLEEF | **2.48x** (498 vs 201) | **2.43x** (528 vs 217) | **2.42x** (542 vs 224) |
| `asinh` | 2 (`<= 2`) | 99.84% | **2.63x** (472 vs 179) | **2.31x** (419 vs 181) | **2.03x** (367 vs 181) | SLEEF | **3.93x** (479 vs 122) | **3.06x** (407 vs 133) | **2.35x** (356 vs 151) |
| `acosh` | 2 (`<= 2`) | 89.59% | **1.98x** (369 vs 186) | **1.94x** (372 vs 192) | **1.77x** (337 vs 190) | SLEEF | **2.30x** (302 vs 131) | **2.14x** (300 vs 140) | **1.85x** (297 vs 160) |
| `atanh` | 2 (`<= 2`) | 80.63% | **1.82x** (525 vs 289) | **1.78x** (542 vs 305) | **1.67x** (509 vs 304) | SLEEF | **2.78x** (550 vs 198) | **2.43x** (530 vs 218) | **2.07x** (490 vs 237) |
| `erf` | 2 (`<= 2`) | 95.93% | **1.40x** (192 vs 137) | **1.95x** (307 vs 157) | **1.68x** (278 vs 165) | SLEEF | **2.38x** (184 vs 77) | **2.68x** (304 vs 113) | **2.45x** (273 vs 112) |
| `erfc` | 6 (`<= 6`) | 57.69% | **1.19x** (166 vs 140) | **1.69x** (263 vs 156) | **1.55x** (252 vs 162) | SLEEF | **3.15x** (158 vs 50) | **5.29x** (266 vs 50) | **4.89x** (248 vs 51) |
| `tgamma` | 4 (`<= 4`) | 70.76% | **2.50x** (431 vs 173) | **1.97x** (376 vs 191) | **1.74x** (184 vs 105) | SLEEF | **11.38x** (430 vs 38) | **9.24x** (364 vs 39) | **4.20x** (164 vs 39) |
| `lgamma` | 4 (`<= 4`) | 69.36% | **1.21x** (239 vs 197) | **1.09x** (222 vs 203) | **0.98x** (212 vs 215) | SLEEF | **5.20x** (216 vs 42) | **4.98x** (208 vs 42) | **4.77x** (198 vs 42) |
| `pow` | 2 (`<= 2`) | 80.43% | **1.11x** (310 vs 279) | **1.05x** (273 vs 259) | **1.05x** (273 vs 260) | SLEEF | **2.94x** (268 vs 91) | **2.63x** (244 vs 93) | **2.65x** (247 vs 93) |
| `atan2` | 2 (`<= 2`) | 99.82% | **1.36x** (480 vs 353) | **1.13x** (424 vs 375) | **1.03x** (390 vs 380) | SLEEF | **2.33x** (472 vs 203) | **1.97x** (428 vs 218) | **1.49x** (377 vs 252) |
| `hypot` | 1 (`<= 1`) | 93.25% | **3.90x** (2200 vs 564) | **1.60x** (2002 vs 1255) | **1.02x** (1828 vs 1787) | SLEEF | **6.71x** (2208 vs 329) | **5.80x** (1992 vs 343) | **5.19x** (1853 vs 357) |
| `min` | 0 | 100.00% | **1.00x** (3225 vs 3220) | **1.01x** (5980 vs 5940) | **1.00x** (11305 vs 11343) | SLEEF | **1.08x** (3289 vs 3053) | **1.02x** (5857 vs 5715) | **1.63x** (9912 vs 6097) |
| `max` | 0 | 100.00% | **0.99x** (3177 vs 3219) | **1.00x** (5920 vs 5937) | **1.00x** (11327 vs 11295) | SLEEF | **1.06x** (3350 vs 3162) | **1.03x** (5856 vs 5706) | **1.65x** (10306 vs 6264) |
| `minimum` | 0 | 100.00% | **1.00x** (3220 vs 3225) | **1.00x** (5776 vs 5782) | **1.00x** (11344 vs 11333) | NEON | **1.03x** (3245 vs 3143) | **1.01x** (5887 vs 5852) | **1.00x** (10437 vs 10416) |
| `maximum` | 0 | 100.00% | **1.00x** (3268 vs 3269) | **1.00x** (5790 vs 5809) | **1.00x** (11315 vs 11333) | NEON | **1.03x** (3280 vs 3174) | **1.01x** (5928 vs 5848) | **1.00x** (10421 vs 10371) |
| `step` | 0 | 100.00% | **0.98x** (3156 vs 3205) | **0.99x** (5575 vs 5654) | **1.00x** (10748 vs 10766) | NEON | **1.03x** (3162 vs 3082) | **1.00x** (5859 vs 5864) | **1.01x** (9774 vs 9706) |
| `clamp` | 0 | 100.00% | **1.00x** (3069 vs 3074) | **1.00x** (5728 vs 5721) | **1.00x** (5032 vs 5030) | NEON | **1.01x** (3140 vs 3094) | **0.92x** (5059 vs 5469) | **1.05x** (3671 vs 3504) |
| `clampPropagating` | 0 | 100.00% | **1.00x** (3075 vs 3085) | **1.00x** (5756 vs 5773) | **1.00x** (5033 vs 5016) | NEON | **1.01x** (3064 vs 3037) | **0.91x** (5021 vs 5538) | **1.02x** (3516 vs 3454) |
| `mix` | 0 | 100.00% | **1.05x** (3111 vs 2968) | **1.05x** (5779 vs 5521) | **0.98x** (5059 vs 5167) | NEON | **1.01x** (3134 vs 3095) | **0.90x** (4917 vs 5456) | **1.01x** (3596 vs 3549) |
| `smoothstep` | 0 | 100.00% | **1.00x** (2499 vs 2495) | **1.01x** (2992 vs 2972) | **1.00x** (2982 vs 2990) | NEON | **0.97x** (2596 vs 2682) | **0.94x** (2928 vs 3101) | **0.97x** (2803 vs 2892) |
| `sincos` | 2 (`<= 2`) | 74.60% | **1.89x** (788 vs 416) | **1.61x** (745 vs 462) | **1.45x** (685 vs 472) | SLEEF | **2.18x** (770 vs 353) | **2.09x** (735 vs 352) | **1.89x** (663 vs 352) |
| `sincospi` | 1 (`<= 2`) | 99.70% | **1.70x** (706 vs 416) | **1.25x** (719 vs 576) | **1.22x** (724 vs 591) | SLEEF | **2.92x** (668 vs 229) | **2.89x** (685 vs 237) | **2.70x** (677 vs 251) |

> **Note on Linux header-inlined SLEEF & NEON baselines:** Both `SwiftSIMDMath` (`@inlinable` / `@inline(__always)`) and `SLEEF 3.9.0` (`sleefinline_advsimd.h`, `-O3`) are fully inlined directly into the benchmark loops with zero dynamic library calls (`0.90x–1.20x` across the 9 `NEON` hardware/branchless baselines). On `min` and `max`, SLEEF's `Sleef_fmind2` / `Sleef_fmaxd2` includes explicit NaN/signed-zero masking, whereas `SwiftSIMDMath` lowers directly to single-instruction NEON `fminnm` / `fmaxnm` (`0.98x–1.01x` vs Apple `<simd/simd.h>`).

### Divergent Multi-Regime Throughput (Seeded Random Per-Lane Regimes, All 3 Widths)

The `--divergent` suite replaces uniform fast-path sweeps with `1,024`-vector (`64 KB` L1-resident) tables where each lane is independently sampled from a seeded PRNG across multiple numerical regimes (fast-path, large-argument Payne-Hanek/reduction paths, near-singularity/asymptotic branches, and subnormal/special-value lanes), triggering branchless cold-path masking on every `SIMD2`/`SIMD4`/`SIMD8` step.

| Operation | macOS `SIMD2` | macOS `SIMD4` | macOS `SIMD8` | Linux Ref | Linux `SIMD2` | Linux `SIMD4` | Linux `SIMD8` |
|---|---:|---:|---:|:---:|---:|---:|---:|
| `exp` | **1.58x** (896 vs 566) | **1.28x** (888 vs 693) | **1.34x** (929 vs 693) | SLEEF | **1.10x** (887 vs 803) | **1.09x** (883 vs 812) | **1.11x** (892 vs 807) |
| `exp2` | **1.78x** (1002 vs 561) | **1.41x** (1024 vs 725) | **1.43x** (1035 vs 725) | SLEEF | **1.12x** (1010 vs 899) | **1.11x** (1009 vs 909) | **1.12x** (996 vs 890) |
| `exp10` | **1.46x** (880 vs 602) | **1.31x** (885 vs 678) | **1.36x** (927 vs 680) | SLEEF | **1.02x** (889 vs 875) | **1.00x** (881 vs 882) | **0.98x** (883 vs 897) |
| `expm1` | **1.11x** (632 vs 569) | **1.06x** (723 vs 684) | **1.17x** (798 vs 681) | SLEEF | **2.25x** (597 vs 265) | **2.54x** (714 vs 281) | **2.56x** (718 vs 280) |
| `log` | **1.63x** (847 vs 521) | **1.50x** (849 vs 567) | **1.39x** (776 vs 556) | SLEEF | **2.36x** (843 vs 358) | **2.24x** (841 vs 375) | **1.89x** (748 vs 397) |
| `log2` | **1.46x** (820 vs 561) | **1.28x** (804 vs 626) | **1.21x** (749 vs 617) | SLEEF | **2.41x** (819 vs 340) | **2.32x** (817 vs 353) | **1.93x** (717 vs 372) |
| `log10` | **1.44x** (725 vs 505) | **1.34x** (724 vs 540) | **1.19x** (657 vs 550) | SLEEF | **2.07x** (720 vs 348) | **1.99x** (719 vs 362) | **1.73x** (663 vs 382) |
| `log1p` | **1.32x** (657 vs 497) | **1.24x** (660 vs 531) | **1.18x** (620 vs 527) | SLEEF | **1.87x** (647 vs 346) | **1.85x** (666 vs 359) | **1.72x** (605 vs 352) |
| `sin` | **1.36x** (314 vs 231) | **1.27x** (310 vs 244) | **1.25x** (304 vs 244) | SLEEF | **1.20x** (306 vs 254) | **1.19x** (308 vs 258) | **1.13x** (294 vs 259) |
| `cos` | **1.36x** (311 vs 229) | **1.29x** (314 vs 244) | **1.27x** (304 vs 240) | SLEEF | **1.36x** (303 vs 223) | **1.35x** (307 vs 227) | **1.29x** (292 vs 227) |
| `tan` | **1.27x** (330 vs 259) | **1.18x** (324 vs 275) | **1.18x** (318 vs 269) | SLEEF | **1.84x** (313 vs 170) | **1.79x** (309 vs 172) | **1.73x** (302 vs 174) |
| `asin` | **1.64x** (937 vs 572) | **1.45x** (931 vs 643) | **1.48x** (957 vs 646) | SLEEF | **1.87x** (780 vs 418) | **1.77x** (734 vs 416) | **1.60x** (711 vs 445) |
| `acos` | **1.38x** (815 vs 589) | **1.37x** (822 vs 600) | **1.38x** (829 vs 599) | SLEEF | **2.04x** (684 vs 336) | **1.95x** (676 vs 347) | **1.79x** (657 vs 367) |
| `atan` | **1.60x** (835 vs 521) | **1.47x** (830 vs 565) | **1.30x** (734 vs 566) | SLEEF | **2.71x** (835 vs 308) | **2.61x** (810 vs 311) | **1.92x** (686 vs 356) |
| `sinpi` | **2.27x** (1269 vs 560) | **1.46x** (1275 vs 872) | **1.45x** (1272 vs 876) | SLEEF | **4.08x** (1220 vs 299) | **3.71x** (1214 vs 327) | **3.41x** (1216 vs 356) |
| `cospi` | **2.35x** (1317 vs 560) | **1.48x** (1300 vs 881) | **1.50x** (1320 vs 881) | SLEEF | **4.10x** (1248 vs 304) | **3.78x** (1247 vs 329) | **3.53x** (1261 vs 357) |
| `tanpi` | **1.33x** (802 vs 605) | **1.03x** (824 vs 797) | **1.03x** (828 vs 801) | SLEEF | **3.50x** (782 vs 223) | **3.37x** (761 vs 226) | **2.99x** (755 vs 253) |
| `abs` | **0.99x** (3326 vs 3343) | **1.06x** (6018 vs 5688) | **0.99x** (11560 vs 11661) | SLEEF | **1.00x** (3310 vs 3309) | **1.00x** (6075 vs 6069) | **1.00x** (11752 vs 11763) |
| `cbrt` | **1.25x** (511 vs 408) | **1.27x** (533 vs 419) | **1.15x** (481 vs 420) | SLEEF | **2.73x** (499 vs 183) | **2.64x** (513 vs 194) | **2.06x** (457 vs 222) |
| `sign` | **1.02x** (3032 vs 2986) | **1.09x** (5804 vs 5344) | **1.21x** (6643 vs 5486) | NEON | **1.00x** (3094 vs 3090) | **1.10x** (5953 vs 5423) | **1.20x** (6512 vs 5446) |
| `fract` | **1.00x** (3179 vs 3173) | **1.01x** (5850 vs 5799) | **1.00x** (8138 vs 8116) | NEON | **1.00x** (3070 vs 3073) | **1.00x** (6180 vs 6173) | **1.00x** (8099 vs 8094) |
| `sinh` | **1.48x** (838 vs 568) | **1.24x** (830 vs 671) | **1.12x** (752 vs 672) | SLEEF | **3.28x** (813 vs 248) | **3.22x** (812 vs 252) | **2.81x** (727 vs 258) |
| `cosh` | **1.58x** (982 vs 622) | **1.41x** (993 vs 703) | **1.30x** (913 vs 705) | SLEEF | **3.71x** (948 vs 255) | **3.72x** (958 vs 257) | **3.25x** (875 vs 269) |
| `tanh` | **1.03x** (519 vs 504) | **1.05x** (560 vs 533) | **1.05x** (556 vs 530) | SLEEF | **2.48x** (501 vs 202) | **2.45x** (532 vs 218) | **2.42x** (543 vs 224) |
| `asinh` | **1.39x** (252 vs 182) | **1.35x** (250 vs 185) | **1.30x** (239 vs 184) | SLEEF | **2.04x** (245 vs 120) | **1.79x** (240 vs 134) | **1.51x** (228 vs 151) |
| `acosh` | **1.77x** (330 vs 187) | **1.70x** (335 vs 197) | **1.58x** (305 vs 193) | SLEEF | **2.18x** (291 vs 133) | **2.01x** (281 vs 140) | **1.68x** (271 vs 161) |
| `atanh` | **1.82x** (526 vs 289) | **1.79x** (547 vs 305) | **1.70x** (518 vs 305) | SLEEF | **2.77x** (552 vs 199) | **2.40x** (526 vs 219) | **2.10x** (498 vs 237) |
| `erf` | **2.91x** (360 vs 124) | **2.67x** (334 vs 125) | **2.54x** (308 vs 121) | SLEEF | **4.14x** (351 vs 85) | **3.72x** (322 vs 87) | **3.44x** (300 vs 87) |
| `erfc` | **1.53x** (192 vs 126) | **1.52x** (194 vs 128) | **1.47x** (185 vs 126) | SLEEF | **3.69x** (189 vs 51) | **3.76x** (190 vs 51) | **3.57x** (182 vs 51) |
| `tgamma` | **1.41x** (126 vs 89) | **1.40x** (125 vs 89) | **1.41x** (126 vs 89) | SLEEF | **3.57x** (127 vs 36) | **3.49x** (126 vs 36) | **3.48x** (126 vs 36) |
| `lgamma` | **1.02x** (146 vs 144) | **0.99x** (143 vs 145) | **0.99x** (138 vs 139) | SLEEF | **3.58x** (138 vs 39) | **3.50x** (136 vs 39) | **3.44x** (133 vs 39) |
| `pow` | **1.14x** (217 vs 190) | **1.05x** (201 vs 192) | **1.06x** (202 vs 191) | SLEEF | **2.11x** (195 vs 92) | **1.98x** (184 vs 93) | **1.96x** (187 vs 95) |
| `atan2` | **1.38x** (490 vs 356) | **1.13x** (430 vs 382) | **1.03x** (386 vs 377) | SLEEF | **2.31x** (482 vs 209) | **1.98x** (429 vs 217) | **1.51x** (378 vs 251) |
| `hypot` | **2.02x** (1026 vs 508) | **1.19x** (1029 vs 866) | **1.21x** (1021 vs 846) | SLEEF | **3.06x** (1008 vs 329) | **2.91x** (1013 vs 348) | **2.76x** (979 vs 355) |
| `min` | **0.98x** (3350 vs 3427) | **1.00x** (5986 vs 5989) | **1.00x** (11330 vs 11314) | SLEEF | **1.08x** (3304 vs 3052) | **1.03x** (5883 vs 5714) | **1.59x** (9678 vs 6097) |
| `max` | **1.00x** (3358 vs 3365) | **0.99x** (5950 vs 5981) | **1.00x** (11354 vs 11347) | SLEEF | **1.07x** (3275 vs 3066) | **1.03x** (5915 vs 5733) | **1.56x** (9383 vs 6023) |
| `minimum` | **0.97x** (3269 vs 3362) | **1.00x** (5947 vs 5959) | **1.00x** (11269 vs 11262) | NEON | **1.04x** (3297 vs 3179) | **1.00x** (5896 vs 5883) | **1.17x** (10552 vs 9048) |
| `maximum` | **0.99x** (3362 vs 3383) | **1.00x** (5963 vs 5986) | **1.00x** (11272 vs 11279) | NEON | **1.03x** (3279 vs 3184) | **1.01x** (5911 vs 5881) | **1.05x** (10286 vs 9763) |
| `step` | **1.01x** (3258 vs 3214) | **1.00x** (5754 vs 5767) | **1.00x** (10700 vs 10703) | NEON | **1.03x** (3175 vs 3095) | **1.00x** (5838 vs 5867) | **1.09x** (10424 vs 9569) |
| `clamp` | **1.01x** (3187 vs 3149) | **1.00x** (5803 vs 5821) | **1.00x** (5093 vs 5086) | NEON | **1.00x** (3096 vs 3086) | **0.98x** (4804 vs 4922) | **0.97x** (4143 vs 4275) |
| `clampPropagating` | **1.00x** (3144 vs 3150) | **1.00x** (5798 vs 5800) | **1.00x** (5098 vs 5093) | NEON | **1.01x** (3079 vs 3058) | **0.98x** (4883 vs 4973) | **0.97x** (4097 vs 4216) |
| `mix` | **1.02x** (3053 vs 2982) | **1.04x** (5761 vs 5538) | **0.99x** (5116 vs 5161) | NEON | **1.01x** (3069 vs 3038) | **1.00x** (4809 vs 4798) | **0.88x** (4085 vs 4629) |
| `smoothstep` | **1.00x** (2476 vs 2478) | **1.00x** (2980 vs 2973) | **1.00x** (2966 vs 2965) | NEON | **0.97x** (2579 vs 2656) | **0.98x** (2890 vs 2960) | **0.98x** (2850 vs 2905) |
| `sincos` | **1.76x** (301 vs 170) | **1.66x** (298 vs 179) | **1.49x** (272 vs 182) | SLEEF | **1.34x** (292 vs 218) | **1.34x** (292 vs 218) | **0.95x** (206 vs 217) |
| `sincospi` | **1.69x** (706 vs 418) | **1.24x** (714 vs 577) | **1.23x** (717 vs 584) | SLEEF | **2.91x** (664 vs 228) | **2.90x** (685 vs 236) | **2.67x** (676 vs 253) |

> **Note on divergent Linux baselines:** Across all 3 widths, the 9 `NEON` baselines run `0.88x–1.20x` (reflecting minor L1 buffer indexing differences on multi-input ternary ops), while the 36 header-inlined `SLEEF 3.9.0` operations range from `0.95x` up to `4.14x` (**2.08x** geometric mean).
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

# Run divergent multi-regime 1,024-vector benchmark (mixed branches & cold paths)
swift run -c release --package-path Tools/SIMDBench SIMDBench --divergent

# Custom ratio threshold
swift run -c release --package-path Tools/SIMDBench SIMDBench --min-ratio 0.90
```

## License

Released under the [MIT License](LICENSE).
