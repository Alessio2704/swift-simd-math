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
- **Linux ARM64 Throughput vs Header-Inlined SLEEF `3.9.0` (`sleefinline_advsimd.h`, `-O3`) / NEON (`135/135` across `SIMD2`, `SIMD4`, `SIMD8`):** **2.00x** geometric mean speedup in coherent sweeps (**2.37x** across the 36 SLEEF-backed operations; `min 0.92x`, `max 11.39x`) and **1.80x** in divergent multi-regime workloads (**2.08x** across the 36 SLEEF-backed operations; `min 0.97x`, `max 4.12x`), with every width passing the `>= 0.90x` gate on all 45 operations. *(Against Ubuntu's default dynamically linked `libsleef.so`, the geometric mean speedup is `~2.5x`.)*

### Reproducibility Environment

- **Hardware:** Apple M4 Pro (12 CPU cores, 24 GB RAM / `25769803776` bytes, `arm64` / `aarch64`)
- **macOS:** macOS `26.7.3` (Build `25G342`), Apple Swift `6.4.2` (`swiftlang-6.4.2.1.9 clang-2100.4.1.1`), `gmp 6.3.0`, `mpfr 4.2.2`
- **Linux ARM64 (Docker `aarch64` on M4 Pro):** Ubuntu `24.04.5 LTS` (`aarch64`), Swift `6.4.3` (`swift-6.4.3-RELEASE`), `libc6:arm64 2.39-0ubuntu8.12`, header-inlined SLEEF `3.9.0` (`/usr/local/include/sleefinline_advsimd.h`, compiled with Clang `-O3`), `libmpfr-dev:arm64 4.2.1-1build1.1`
- **Benchmark Harness:** `-c release`, paired median-of-5 runs timed with `CLOCK_THREAD_CPUTIME_ID` (alternating Swift/baseline trial order, with up to 2 retries after a 50 ms pause if below `0.90x`, keeping the best ratio), throughput reported in `M eval/s` (million `Double` lane evaluations/s; `SwiftSIMDMath` vs baseline). Every run benchmarks and gates **all three widths** (`SIMD2<Double>`, `SIMD4<Double>`, `SIMD8<Double>` — 135 evaluations per mode). Coherent mode cycles through `1,024`-vector (`64 KB` L1-resident) fast-path tables, while `--divergent` mode cycles through `1,024`-vector L1-resident tables with seeded per-lane random regime selection across cold/slow paths and mixed special values.

### Per-Width Throughput Summary

| Width | macOS Coherent (geomean / min / max) | macOS Divergent (geomean / min / max) | Linux Coherent (geomean / min / max) | Linux Divergent (geomean / min / max) |
|---|---:|---:|---:|---:|
| `SIMD2<Double>` (45 ops) | **1.41x** (0.98x / 3.90x) | **1.36x** (0.97x / 2.91x) | **2.08x** (0.97x / 11.39x) | **1.86x** (0.97x / 4.12x) |
| `SIMD4<Double>` (45 ops) | **1.27x** (0.99x / 2.31x) | **1.24x** (0.99x / 2.67x) | **2.03x** (0.99x / 9.17x) | **1.81x** (0.99x / 3.79x) |
| `SIMD8<Double>` (45 ops) | **1.21x** (0.98x / 2.03x) | **1.22x** (0.99x / 2.54x) | **1.88x** (0.92x / 5.17x) | **1.73x** (0.97x / 3.53x) |
| **All Widths (135 evals)** | **1.29x** (0.98x / 3.90x) | **1.27x** (0.97x / 2.91x) | **2.00x** (0.92x / 11.39x) | **1.80x** (0.97x / 4.12x) |

### Coherent Fast-Path Throughput (All 45 Ops × All 3 Widths)

| Operation | Max ULP (Contract) | 0-ULP % | macOS `SIMD2` | macOS `SIMD4` | macOS `SIMD8` | Linux Ref | Linux `SIMD2` | Linux `SIMD4` | Linux `SIMD8` |
|---|---:|---:|---:|---:|---:|:---:|---:|---:|---:|
| `exp` | 1 (`<= 1`) | 78.61% | **1.62x** (876 vs 539) | **1.29x** (891 vs 692) | **1.34x** (927 vs 694) | SLEEF | **1.10x** (897 vs 815) | **1.09x** (892 vs 821) | **1.10x** (891 vs 810) |
| `exp2` | 1 (`<= 1`) | 92.86% | **1.79x** (1003 vs 561) | **1.41x** (1020 vs 724) | **1.42x** (1030 vs 723) | SLEEF | **1.12x** (1020 vs 911) | **1.11x** (1015 vs 914) | **1.11x** (997 vs 901) |
| `exp10` | 1 (`<= 1`) | 91.73% | **1.47x** (885 vs 602) | **1.30x** (883 vs 677) | **1.36x** (923 vs 678) | SLEEF | **1.01x** (899 vs 891) | **1.00x** (885 vs 884) | **0.96x** (872 vs 909) |
| `expm1` | 2 (`<= 2`) | 95.35% | **1.12x** (627 vs 561) | **1.04x** (720 vs 689) | **1.17x** (804 vs 686) | SLEEF | **2.22x** (587 vs 264) | **2.55x** (701 vs 275) | **2.54x** (726 vs 286) |
| `log` | 1 (`<= 1`) | 99.89% | **1.47x** (839 vs 571) | **1.31x** (840 vs 642) | **1.22x** (779 vs 640) | SLEEF | **2.36x** (831 vs 352) | **2.25x** (850 vs 378) | **1.88x** (755 vs 402) |
| `log2` | 1 (`<= 1`) | 99.89% | **1.47x** (818 vs 556) | **1.12x** (816 vs 730) | **1.04x** (740 vs 711) | SLEEF | **2.39x** (808 vs 338) | **2.30x** (819 vs 356) | **1.94x** (728 vs 375) |
| `log10` | 1 (`<= 1`) | 99.89% | **1.27x** (730 vs 574) | **1.13x** (724 vs 643) | **1.04x** (660 vs 637) | SLEEF | **2.10x** (736 vs 351) | **1.99x** (727 vs 365) | **1.70x** (656 vs 387) |
| `log1p` | 1 (`<= 1`) | 90.97% | **1.34x** (666 vs 497) | **1.25x** (666 vs 534) | **1.18x** (618 vs 523) | SLEEF | **1.89x** (651 vs 344) | **1.83x** (656 vs 358) | **1.72x** (609 vs 354) |
| `sin` | 2 (`<= 2`) | 85.27% | **1.95x** (912 vs 468) | **1.25x** (907 vs 724) | **1.14x** (829 vs 728) | SLEEF | **2.16x** (894 vs 413) | **2.10x** (896 vs 426) | **1.88x** (808 vs 430) |
| `cos` | 2 (`<= 2`) | 85.27% | **1.44x** (893 vs 619) | **1.30x** (878 vs 673) | **1.18x** (804 vs 680) | SLEEF | **2.43x** (884 vs 363) | **2.31x** (868 vs 376) | **2.06x** (781 vs 379) |
| `tan` | 2 (`<= 2`) | 84.43% | **1.69x** (933 vs 551) | **1.30x** (915 vs 701) | **1.20x** (841 vs 702) | SLEEF | **3.22x** (894 vs 277) | **3.24x** (913 vs 281) | **2.96x** (835 vs 282) |
| `asin` | 2 (`<= 2`) | 86.95% | **1.64x** (935 vs 571) | **1.44x** (923 vs 640) | **1.49x** (959 vs 645) | SLEEF | **1.89x** (793 vs 421) | **1.76x** (734 vs 417) | **1.56x** (710 vs 454) |
| `acos` | 1 (`<= 2`) | 80.28% | **1.39x** (814 vs 587) | **1.37x** (816 vs 597) | **1.38x** (829 vs 599) | SLEEF | **2.03x** (695 vs 342) | **1.95x** (681 vs 350) | **1.79x** (657 vs 367) |
| `atan` | 2 (`<= 2`) | 99.96% | **1.61x** (839 vs 523) | **1.46x** (827 vs 566) | **1.30x** (735 vs 566) | SLEEF | **2.82x** (839 vs 298) | **2.61x** (818 vs 313) | **1.98x** (708 vs 358) |
| `sinpi` | 2 (`<= 2`) | 99.67% | **2.26x** (1275 vs 564) | **1.46x** (1271 vs 868) | **1.46x** (1279 vs 876) | SLEEF | **4.09x** (1261 vs 308) | **3.70x** (1240 vs 335) | **3.40x** (1219 vs 359) |
| `cospi` | 2 (`<= 2`) | 98.89% | **2.35x** (1312 vs 559) | **1.48x** (1298 vs 877) | **1.49x** (1311 vs 880) | SLEEF | **4.13x** (1276 vs 309) | **3.77x** (1250 vs 332) | **3.53x** (1285 vs 364) |
| `tanpi` | 2 (`<= 2`) | 98.68% | **1.32x** (790 vs 597) | **1.02x** (812 vs 794) | **1.02x** (818 vs 800) | SLEEF | **3.48x** (787 vs 226) | **3.38x** (772 vs 228) | **2.99x** (760 vs 254) |
| `abs` | 0 | 100.00% | **0.98x** (3248 vs 3302) | **1.05x** (6119 vs 5819) | **0.99x** (11494 vs 11589) | SLEEF | **1.00x** (3371 vs 3354) | **1.00x** (6212 vs 6225) | **1.00x** (11567 vs 11549) |
| `cbrt` | 1 (`<= 1`) | 100.00% | **1.20x** (503 vs 419) | **1.28x** (536 vs 420) | **1.14x** (480 vs 420) | SLEEF | **2.73x** (491 vs 180) | **2.63x** (517 vs 196) | **2.14x** (473 vs 221) |
| `sign` | 0 | 100.00% | **1.00x** (2988 vs 2980) | **1.10x** (5940 vs 5380) | **1.22x** (6641 vs 5459) | NEON | **1.00x** (3120 vs 3115) | **1.11x** (6053 vs 5446) | **1.19x** (6846 vs 5742) |
| `fract` | 0 | 100.00% | **0.99x** (3090 vs 3116) | **1.01x** (5955 vs 5914) | **1.00x** (8048 vs 8069) | NEON | **1.00x** (3047 vs 3047) | **1.00x** (6066 vs 6060) | **1.00x** (8259 vs 8241) |
| `sinh` | 2 (`<= 2`) | 83.01% | **1.47x** (835 vs 568) | **1.23x** (823 vs 672) | **1.12x** (753 vs 673) | SLEEF | **3.35x** (843 vs 251) | **3.22x** (817 vs 254) | **2.81x** (731 vs 260) |
| `cosh` | 2 (`<= 2`) | 73.08% | **1.57x** (976 vs 621) | **1.40x** (985 vs 702) | **1.30x** (917 vs 706) | SLEEF | **3.71x** (947 vs 255) | **3.72x** (964 vs 259) | **3.28x** (881 vs 268) |
| `tanh` | 2 (`<= 2`) | 99.51% | **1.03x** (515 vs 500) | **1.05x** (555 vs 530) | **1.06x** (560 vs 528) | SLEEF | **2.45x** (504 vs 206) | **2.42x** (531 vs 219) | **2.38x** (539 vs 227) |
| `asinh` | 2 (`<= 2`) | 99.84% | **2.63x** (472 vs 179) | **2.31x** (419 vs 181) | **2.03x** (367 vs 181) | SLEEF | **3.95x** (476 vs 120) | **3.05x** (411 vs 135) | **2.36x** (359 vs 152) |
| `acosh` | 2 (`<= 2`) | 89.59% | **1.98x** (369 vs 186) | **1.94x** (372 vs 192) | **1.77x** (337 vs 190) | SLEEF | **2.40x** (327 vs 136) | **2.16x** (305 vs 141) | **1.86x** (299 vs 161) |
| `atanh` | 2 (`<= 2`) | 80.63% | **1.82x** (525 vs 289) | **1.78x** (542 vs 305) | **1.67x** (509 vs 304) | SLEEF | **2.75x** (566 vs 206) | **2.45x** (536 vs 218) | **2.12x** (502 vs 237) |
| `erf` | 2 (`<= 2`) | 95.93% | **1.40x** (192 vs 137) | **1.95x** (307 vs 157) | **1.68x** (278 vs 165) | SLEEF | **2.35x** (184 vs 79) | **2.63x** (301 vs 114) | **2.42x** (271 vs 112) |
| `erfc` | 6 (`<= 6`) | 57.69% | **1.19x** (166 vs 140) | **1.69x** (263 vs 156) | **1.55x** (252 vs 162) | SLEEF | **3.17x** (158 vs 50) | **5.16x** (262 vs 51) | **4.85x** (250 vs 51) |
| `tgamma` | 4 (`<= 4`) | 70.76% | **2.50x** (431 vs 173) | **1.97x** (376 vs 191) | **1.74x** (184 vs 105) | SLEEF | **11.39x** (441 vs 39) | **9.17x** (362 vs 39) | **4.33x** (170 vs 39) |
| `lgamma` | 4 (`<= 4`) | 69.36% | **1.21x** (239 vs 197) | **1.09x** (222 vs 203) | **0.98x** (212 vs 215) | SLEEF | **5.31x** (225 vs 42) | **4.98x** (209 vs 42) | **4.72x** (199 vs 42) |
| `pow` | 2 (`<= 2`) | 80.43% | **1.11x** (310 vs 279) | **1.05x** (273 vs 259) | **1.05x** (273 vs 260) | SLEEF | **2.92x** (270 vs 92) | **2.61x** (245 vs 94) | **2.58x** (250 vs 97) |
| `atan2` | 2 (`<= 2`) | 99.82% | **1.36x** (480 vs 353) | **1.13x** (424 vs 375) | **1.03x** (390 vs 380) | SLEEF | **2.30x** (480 vs 209) | **1.98x** (433 vs 219) | **1.51x** (384 vs 254) |
| `hypot` | 1 (`<= 1`) | 93.25% | **3.90x** (2200 vs 564) | **1.60x** (2002 vs 1255) | **1.02x** (1828 vs 1787) | SLEEF | **6.57x** (2211 vs 336) | **5.76x** (2029 vs 352) | **5.17x** (1886 vs 365) |
| `min` | 0 | 100.00% | **1.00x** (3225 vs 3220) | **1.01x** (5980 vs 5940) | **1.00x** (11305 vs 11343) | SLEEF | **1.06x** (3301 vs 3103) | **1.04x** (5903 vs 5691) | **1.65x** (10063 vs 6114) |
| `max` | 0 | 100.00% | **0.99x** (3177 vs 3219) | **1.00x** (5920 vs 5937) | **1.00x** (11327 vs 11295) | SLEEF | **1.07x** (3306 vs 3087) | **1.03x** (5927 vs 5754) | **1.66x** (10180 vs 6149) |
| `minimum` | 0 | 100.00% | **1.00x** (3220 vs 3225) | **1.00x** (5776 vs 5782) | **1.00x** (11344 vs 11333) | NEON | **1.04x** (3370 vs 3253) | **1.00x** (5957 vs 5970) | **1.03x** (10325 vs 10030) |
| `maximum` | 0 | 100.00% | **1.00x** (3268 vs 3269) | **1.00x** (5790 vs 5809) | **1.00x** (11315 vs 11333) | NEON | **1.03x** (3376 vs 3290) | **1.01x** (5962 vs 5875) | **1.01x** (10240 vs 10090) |
| `step` | 0 | 100.00% | **0.98x** (3156 vs 3205) | **0.99x** (5575 vs 5654) | **1.00x** (10748 vs 10766) | NEON | **1.02x** (3238 vs 3166) | **0.99x** (5945 vs 5979) | **1.01x** (9796 vs 9681) |
| `clamp` | 0 | 100.00% | **1.00x** (3069 vs 3074) | **1.00x** (5728 vs 5721) | **1.00x** (5032 vs 5030) | NEON | **1.01x** (3128 vs 3103) | **1.06x** (6053 vs 5731) | **0.94x** (4335 vs 4609) |
| `clampPropagating` | 0 | 100.00% | **1.00x** (3075 vs 3085) | **1.00x** (5756 vs 5773) | **1.00x** (5033 vs 5016) | NEON | **1.01x** (3127 vs 3091) | **1.04x** (5900 vs 5663) | **0.94x** (4366 vs 4660) |
| `mix` | 0 | 100.00% | **1.05x** (3111 vs 2968) | **1.05x** (5779 vs 5521) | **0.98x** (5059 vs 5167) | NEON | **1.01x** (3130 vs 3113) | **1.04x** (5865 vs 5650) | **0.92x** (4333 vs 4727) |
| `smoothstep` | 0 | 100.00% | **1.00x** (2499 vs 2495) | **1.01x** (2992 vs 2972) | **1.00x** (2982 vs 2990) | NEON | **0.97x** (2626 vs 2706) | **0.99x** (3073 vs 3120) | **0.99x** (2811 vs 2842) |
| `sincos` | 2 (`<= 2`) | 74.60% | **1.89x** (788 vs 416) | **1.61x** (745 vs 462) | **1.45x** (685 vs 472) | SLEEF | **2.20x** (779 vs 354) | **2.09x** (736 vs 353) | **1.88x** (662 vs 352) |
| `sincospi` | 1 (`<= 2`) | 99.70% | **1.70x** (706 vs 416) | **1.25x** (719 vs 576) | **1.22x** (724 vs 591) | SLEEF | **2.93x** (670 vs 229) | **2.90x** (691 vs 238) | **2.65x** (677 vs 255) |

> **Note on Linux header-inlined SLEEF & NEON baselines:** Both `SwiftSIMDMath` (`@inlinable` / `@inline(__always)`) and `SLEEF 3.9.0` (`sleefinline_advsimd.h`, `-O3`) are fully inlined directly into the benchmark loops with zero dynamic library calls (`0.92x–1.19x` across the 9 `NEON` hardware/branchless baselines). On `min` and `max`, SLEEF's `Sleef_fmind2` / `Sleef_fmaxd2` includes explicit NaN/signed-zero masking, whereas `SwiftSIMDMath` lowers directly to single-instruction NEON `fminnm` / `fmaxnm` (`0.98x–1.01x` vs Apple `<simd/simd.h>`).

### Divergent Multi-Regime Throughput (Seeded Random Per-Lane Regimes, All 3 Widths)

The `--divergent` suite replaces uniform fast-path sweeps with `1,024`-vector (`64 KB` L1-resident) tables where each lane is independently sampled from a seeded PRNG across multiple numerical regimes (fast-path, large-argument Payne-Hanek/reduction paths, near-singularity/asymptotic branches, and subnormal/special-value lanes), triggering branchless cold-path masking on every `SIMD2`/`SIMD4`/`SIMD8` step.

| Operation | macOS `SIMD2` | macOS `SIMD4` | macOS `SIMD8` | Linux Ref | Linux `SIMD2` | Linux `SIMD4` | Linux `SIMD8` |
|---|---:|---:|---:|:---:|---:|---:|---:|
| `exp` | **1.58x** (896 vs 566) | **1.28x** (888 vs 693) | **1.34x** (929 vs 693) | SLEEF | **1.11x** (895 vs 809) | **1.09x** (893 vs 819) | **1.10x** (896 vs 814) |
| `exp2` | **1.78x** (1002 vs 561) | **1.41x** (1024 vs 725) | **1.43x** (1035 vs 725) | SLEEF | **1.12x** (1013 vs 901) | **1.11x** (1017 vs 918) | **1.11x** (995 vs 898) |
| `exp10` | **1.46x** (880 vs 602) | **1.31x** (885 vs 678) | **1.36x** (927 vs 680) | SLEEF | **1.02x** (899 vs 884) | **0.99x** (889 vs 900) | **0.98x** (883 vs 904) |
| `expm1` | **1.11x** (632 vs 569) | **1.06x** (723 vs 684) | **1.17x** (798 vs 681) | SLEEF | **2.27x** (603 vs 265) | **2.55x** (704 vs 276) | **2.56x** (722 vs 282) |
| `log` | **1.63x** (847 vs 521) | **1.50x** (849 vs 567) | **1.39x** (776 vs 556) | SLEEF | **2.34x** (848 vs 363) | **2.25x** (849 vs 377) | **1.85x** (756 vs 408) |
| `log2` | **1.46x** (820 vs 561) | **1.28x** (804 vs 626) | **1.21x** (749 vs 617) | SLEEF | **2.39x** (819 vs 342) | **2.32x** (827 vs 357) | **1.93x** (725 vs 376) |
| `log10` | **1.44x** (725 vs 505) | **1.34x** (724 vs 540) | **1.19x** (657 vs 550) | SLEEF | **2.09x** (740 vs 353) | **1.99x** (726 vs 365) | **1.69x** (657 vs 388) |
| `log1p` | **1.32x** (657 vs 497) | **1.24x** (660 vs 531) | **1.18x** (620 vs 527) | SLEEF | **1.88x** (657 vs 350) | **1.84x** (659 vs 358) | **1.72x** (608 vs 353) |
| `sin` | **1.36x** (314 vs 231) | **1.27x** (310 vs 244) | **1.25x** (304 vs 244) | SLEEF | **1.16x** (306 vs 265) | **1.17x** (311 vs 265) | **1.12x** (296 vs 264) |
| `cos` | **1.36x** (311 vs 229) | **1.29x** (314 vs 244) | **1.27x** (304 vs 240) | SLEEF | **1.35x** (304 vs 225) | **1.33x** (304 vs 229) | **1.28x** (294 vs 231) |
| `tan` | **1.27x** (330 vs 259) | **1.18x** (324 vs 275) | **1.18x** (318 vs 269) | SLEEF | **1.83x** (315 vs 172) | **1.79x** (312 vs 174) | **1.73x** (304 vs 175) |
| `asin` | **1.64x** (937 vs 572) | **1.45x** (931 vs 643) | **1.48x** (957 vs 646) | SLEEF | **1.86x** (784 vs 420) | **1.77x** (740 vs 419) | **1.60x** (712 vs 446) |
| `acos` | **1.38x** (815 vs 589) | **1.37x** (822 vs 600) | **1.38x** (829 vs 599) | SLEEF | **2.04x** (693 vs 340) | **1.94x** (674 vs 347) | **1.79x** (657 vs 367) |
| `atan` | **1.60x** (835 vs 521) | **1.47x** (830 vs 565) | **1.30x** (734 vs 566) | SLEEF | **2.72x** (843 vs 310) | **2.60x** (817 vs 314) | **1.92x** (688 vs 358) |
| `sinpi` | **2.27x** (1269 vs 560) | **1.46x** (1275 vs 872) | **1.45x** (1272 vs 876) | SLEEF | **4.03x** (1227 vs 305) | **3.69x** (1220 vs 330) | **3.36x** (1217 vs 362) |
| `cospi` | **2.35x** (1317 vs 560) | **1.48x** (1300 vs 881) | **1.50x** (1320 vs 881) | SLEEF | **4.08x** (1254 vs 308) | **3.79x** (1257 vs 332) | **3.50x** (1265 vs 362) |
| `tanpi` | **1.33x** (802 vs 605) | **1.03x** (824 vs 797) | **1.03x** (828 vs 801) | SLEEF | **3.47x** (781 vs 225) | **3.37x** (768 vs 228) | **3.04x** (772 vs 254) |
| `abs` | **0.99x** (3326 vs 3343) | **1.06x** (6018 vs 5688) | **0.99x** (11560 vs 11661) | SLEEF | **1.00x** (3406 vs 3411) | **1.00x** (6254 vs 6256) | **1.00x** (11433 vs 11480) |
| `cbrt` | **1.25x** (511 vs 408) | **1.27x** (533 vs 419) | **1.15x** (481 vs 420) | SLEEF | **2.67x** (496 vs 186) | **2.64x** (516 vs 195) | **2.06x** (462 vs 224) |
| `sign` | **1.02x** (3032 vs 2986) | **1.09x** (5804 vs 5344) | **1.21x** (6643 vs 5486) | NEON | **1.01x** (3122 vs 3105) | **1.11x** (6060 vs 5445) | **1.19x** (6545 vs 5479) |
| `fract` | **1.00x** (3179 vs 3173) | **1.01x** (5850 vs 5799) | **1.00x** (8138 vs 8116) | NEON | **1.00x** (3138 vs 3137) | **1.00x** (6035 vs 6026) | **1.01x** (8198 vs 8143) |
| `sinh` | **1.48x** (838 vs 568) | **1.24x** (830 vs 671) | **1.12x** (752 vs 672) | SLEEF | **3.29x** (825 vs 251) | **3.24x** (822 vs 254) | **2.79x** (729 vs 261) |
| `cosh` | **1.58x** (982 vs 622) | **1.41x** (993 vs 703) | **1.30x** (913 vs 705) | SLEEF | **3.71x** (957 vs 258) | **3.71x** (963 vs 259) | **3.28x** (884 vs 269) |
| `tanh` | **1.03x** (519 vs 504) | **1.05x** (560 vs 533) | **1.05x** (556 vs 530) | SLEEF | **2.48x** (504 vs 204) | **2.43x** (534 vs 220) | **2.41x** (542 vs 225) |
| `asinh` | **1.39x** (252 vs 182) | **1.35x** (250 vs 185) | **1.30x** (239 vs 184) | SLEEF | **2.04x** (248 vs 122) | **1.79x** (242 vs 135) | **1.49x** (229 vs 153) |
| `acosh` | **1.77x** (330 vs 187) | **1.70x** (335 vs 197) | **1.58x** (305 vs 193) | SLEEF | **2.19x** (293 vs 134) | **2.01x** (286 vs 142) | **1.69x** (271 vs 160) |
| `atanh` | **1.82x** (526 vs 289) | **1.79x** (547 vs 305) | **1.70x** (518 vs 305) | SLEEF | **2.74x** (556 vs 203) | **2.45x** (537 vs 219) | **2.09x** (499 vs 239) |
| `erf` | **2.91x** (360 vs 124) | **2.67x** (334 vs 125) | **2.54x** (308 vs 121) | SLEEF | **4.12x** (356 vs 86) | **3.67x** (320 vs 87) | **3.39x** (300 vs 88) |
| `erfc` | **1.53x** (192 vs 126) | **1.52x** (194 vs 128) | **1.47x** (185 vs 126) | SLEEF | **3.76x** (189 vs 50) | **3.75x** (191 vs 51) | **3.53x** (182 vs 52) |
| `tgamma` | **1.41x** (126 vs 89) | **1.40x** (125 vs 89) | **1.41x** (126 vs 89) | SLEEF | **3.59x** (128 vs 36) | **3.48x** (128 vs 37) | **3.41x** (127 vs 37) |
| `lgamma` | **1.02x** (146 vs 144) | **0.99x** (143 vs 145) | **0.99x** (138 vs 139) | SLEEF | **3.59x** (140 vs 39) | **3.49x** (136 vs 39) | **3.43x** (134 vs 39) |
| `pow` | **1.14x** (217 vs 190) | **1.05x** (201 vs 192) | **1.06x** (202 vs 191) | SLEEF | **2.05x** (190 vs 93) | **1.91x** (180 vs 94) | **1.93x** (183 vs 95) |
| `atan2` | **1.38x** (490 vs 356) | **1.13x** (430 vs 382) | **1.03x** (386 vs 377) | SLEEF | **2.31x** (478 vs 207) | **1.97x** (435 vs 221) | **1.51x** (381 vs 252) |
| `hypot` | **2.02x** (1026 vs 508) | **1.19x** (1029 vs 866) | **1.21x** (1021 vs 846) | SLEEF | **3.05x** (1016 vs 333) | **2.90x** (1014 vs 349) | **2.74x** (984 vs 359) |
| `min` | **0.98x** (3350 vs 3427) | **1.00x** (5986 vs 5989) | **1.00x** (11330 vs 11314) | SLEEF | **1.07x** (3358 vs 3127) | **1.03x** (5952 vs 5758) | **1.69x** (10760 vs 6363) |
| `max` | **1.00x** (3358 vs 3365) | **0.99x** (5950 vs 5981) | **1.00x** (11354 vs 11347) | SLEEF | **1.08x** (3344 vs 3103) | **1.04x** (6012 vs 5803) | **1.70x** (10788 vs 6357) |
| `minimum` | **0.97x** (3269 vs 3362) | **1.00x** (5947 vs 5959) | **1.00x** (11269 vs 11262) | NEON | **1.02x** (3371 vs 3290) | **1.01x** (5895 vs 5846) | **1.01x** (11043 vs 10921) |
| `maximum` | **0.99x** (3362 vs 3383) | **1.00x** (5963 vs 5986) | **1.00x** (11272 vs 11279) | NEON | **1.03x** (3368 vs 3267) | **1.01x** (5966 vs 5894) | **0.98x** (10968 vs 11149) |
| `step` | **1.01x** (3258 vs 3214) | **1.00x** (5754 vs 5767) | **1.00x** (10700 vs 10703) | NEON | **1.02x** (3209 vs 3134) | **1.00x** (5897 vs 5887) | **1.00x** (10586 vs 10536) |
| `clamp` | **1.01x** (3187 vs 3149) | **1.00x** (5803 vs 5821) | **1.00x** (5093 vs 5086) | NEON | **1.01x** (3145 vs 3110) | **1.03x** (5279 vs 5130) | **1.03x** (4055 vs 3936) |
| `clampPropagating` | **1.00x** (3144 vs 3150) | **1.00x** (5798 vs 5800) | **1.00x** (5098 vs 5093) | NEON | **1.01x** (3130 vs 3100) | **1.04x** (5262 vs 5061) | **1.03x** (3999 vs 3886) |
| `mix` | **1.02x** (3053 vs 2982) | **1.04x** (5761 vs 5538) | **0.99x** (5116 vs 5161) | NEON | **1.00x** (3118 vs 3128) | **1.02x** (5166 vs 5066) | **1.02x** (4161 vs 4069) |
| `smoothstep` | **1.00x** (2476 vs 2478) | **1.00x** (2980 vs 2973) | **1.00x** (2966 vs 2965) | NEON | **0.97x** (2599 vs 2685) | **0.99x** (2979 vs 3011) | **0.97x** (2865 vs 2964) |
| `sincos` | **1.76x** (301 vs 170) | **1.66x** (298 vs 179) | **1.49x** (272 vs 182) | SLEEF | **1.33x** (294 vs 221) | **1.30x** (286 vs 220) | **1.22x** (266 vs 218) |
| `sincospi` | **1.69x** (706 vs 418) | **1.24x** (714 vs 577) | **1.23x** (717 vs 584) | SLEEF | **2.91x** (672 vs 231) | **2.90x** (692 vs 239) | **2.65x** (680 vs 256) |

> **Note on divergent Linux baselines:** Across all 3 widths, the 9 `NEON` baselines run `0.97x–1.19x`, while the 36 header-inlined `SLEEF 3.9.0` operations range from `0.98x` up to `4.12x` (**2.08x** geometric mean).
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
