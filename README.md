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

- **GNU MPFR Exhaustive Audit (`MPFRAudit --exhaustive`):** `ALL CERTIFIED PASS` across **452,500,499** evaluations (45 ops + 5 reference oracles) in `100.07 s`. Every 8-lane sample batch evaluates and cross-checks **all three vector widths (`SIMD2<Double>`, `SIMD4<Double>`, `SIMD8<Double>`)**, passing with `wErr: 0` (bit-exact cross-width identity) and `spErr: 0` (IEEE-754 special-value errors).
- **macOS ARM64 Throughput vs Apple `<simd/simd.h>` (`135/135` across `SIMD2`, `SIMD4`, `SIMD8`):** **1.25x** geometric mean speedup in coherent sweeps (`min 0.94x`, `max 4.44x`) and **1.23x** in divergent multi-regime workloads (`min 0.91x`, `max 3.60x`), with every width passing the `>= 0.90x` gate on all 45 operations.
- **Linux ARM64 Throughput vs Header-Inlined SLEEF `3.9.0` (`sleefinline_advsimd.h`, `-O3`) / NEON (`135/135` across `SIMD2`, `SIMD4`, `SIMD8`):** **1.82x** geometric mean speedup in coherent sweeps (**2.11x** across the 36 SLEEF-backed operations; `min 0.79x`, `max 10.01x`) and **1.96x** in divergent multi-regime workloads (**2.30x** across the 36 SLEEF-backed operations; `min 0.72x`, `max 6.49x`), with every width passing the `>= 0.70x` gate on all 45 operations. *(Against Ubuntu's default dynamically linked `libsleef.so`, the geometric mean speedup is `~2.5x`.)*

### Reproducibility Environment

- **Hardware:** Apple M4 Pro (12 CPU cores, 24 GB RAM / `25769803776` bytes, `arm64` / `aarch64`)
- **macOS:** macOS `26.7.3` (Build `25G342`), Apple Swift `6.4.2` (`swiftlang-6.4.2.1.9 clang-2100.4.1.1`), `gmp 6.3.0`, `mpfr 4.2.2`
- **Linux ARM64 (Docker `aarch64` on M4 Pro):** Ubuntu `24.04.5 LTS` (`aarch64`), Swift `6.4.3` (`swift-6.4.3-RELEASE`), `libc6:arm64 2.39-0ubuntu8.12`, header-inlined SLEEF `3.9.0` (`/usr/local/include/sleefinline_advsimd.h`, compiled with Clang `-O3`), `libmpfr-dev:arm64 4.2.1-1build1.1`
- **Benchmark Harness:** `-c release`, paired median-of-5 runs timed with `CLOCK_THREAD_CPUTIME_ID`, throughput reported in `M eval/s` (million `Double` lane evaluations/s; `SwiftSIMDMath` vs baseline). Every run benchmarks and gates **all three widths** (`SIMD2<Double>`, `SIMD4<Double>`, `SIMD8<Double>` — 135 evaluations per mode). Coherent mode sweeps fast-path inputs (`cur += 1e-9`), while `--divergent` mode cycles through `1,024`-vector (`64 KB` L1-resident) tables with seeded per-lane random regime selection across cold/slow paths and mixed special values.

### Per-Width Throughput Summary

| Width | macOS Coherent (geomean / min / max) | macOS Divergent (geomean / min / max) | Linux Coherent (geomean / min / max) | Linux Divergent (geomean / min / max) |
|---|---:|---:|---:|---:|
| `SIMD2<Double>` (45 ops) | **1.36x** (0.94x / 4.44x) | **1.26x** (0.92x / 3.60x) | **1.72x** (0.79x / 9.28x) | **1.76x** (0.72x / 6.22x) |
| `SIMD4<Double>` (45 ops) | **1.20x** (0.97x / 2.21x) | **1.21x** (0.91x / 2.82x) | **1.91x** (0.85x / 10.01x) | **2.07x** (0.83x / 6.49x) |
| `SIMD8<Double>` (45 ops) | **1.21x** (0.96x / 2.09x) | **1.21x** (0.99x / 2.39x) | **1.83x** (0.82x / 4.60x) | **2.08x** (0.81x / 4.83x) |
| **All Widths (135 evals)** | **1.25x** (0.94x / 4.44x) | **1.23x** (0.91x / 3.60x) | **1.82x** (0.79x / 10.01x) | **1.96x** (0.72x / 6.49x) |

### Coherent Fast-Path Throughput (All 45 Ops × All 3 Widths)

| Operation | Max ULP (Contract) | 0-ULP % | macOS `SIMD2` | macOS `SIMD4` | macOS `SIMD8` | Linux Ref | Linux `SIMD2` | Linux `SIMD4` | Linux `SIMD8` |
|---|---:|---:|---:|---:|---:|:---:|---:|---:|---:|
| `exp` | 1 (`<= 1`) | 78.51% | **2.23x** (890 vs 400) | **1.57x** (1035 vs 659) | **1.50x** (945 vs 628) | SLEEF | **1.11x** (775 vs 700) | **1.18x** (898 vs 762) | **1.14x** (900 vs 791) |
| `exp2` | 1 (`<= 1`) | 91.97% | **2.89x** (1163 vs 402) | **1.44x** (981 vs 683) | **1.67x** (1115 vs 666) | SLEEF | **0.99x** (783 vs 791) | **1.14x** (984 vs 862) | **1.15x** (1010 vs 875) |
| `exp10` | 1 (`<= 1`) | 89.48% | **1.71x** (679 vs 398) | **1.10x** (712 vs 648) | **1.19x** (748 vs 626) | SLEEF | **0.79x** (609 vs 772) | **0.85x** (708 vs 833) | **0.82x** (717 vs 878) |
| `expm1` | 2 (`<= 2`) | 95.35% | **1.00x** (590 vs 590) | **1.03x** (674 vs 654) | **1.08x** (674 vs 627) | SLEEF | **2.23x** (566 vs 254) | **2.66x** (670 vs 252) | **2.41x** (664 vs 275) |
| `log` | 1 (`<= 1`) | 99.90% | **1.95x** (777 vs 398) | **1.25x** (741 vs 592) | **1.24x** (777 vs 628) | SLEEF | **1.96x** (702 vs 359) | **1.99x** (725 vs 364) | **1.91x** (747 vs 391) |
| `log2` | 1 (`<= 1`) | 99.90% | **1.87x** (743 vs 397) | **1.07x** (725 vs 679) | **1.12x** (749 vs 670) | SLEEF | **2.02x** (675 vs 335) | **2.14x** (717 vs 335) | **1.96x** (738 vs 377) |
| `log10` | 1 (`<= 1`) | 99.89% | **1.65x** (653 vs 397) | **1.17x** (690 vs 590) | **1.21x** (733 vs 606) | SLEEF | **1.74x** (588 vs 338) | **1.97x** (677 vs 343) | **1.90x** (702 vs 369) |
| `log1p` | 1 (`<= 1`) | 90.97% | **1.27x** (504 vs 396) | **1.16x** (574 vs 497) | **1.17x** (566 vs 485) | SLEEF | **1.43x** (459 vs 322) | **1.66x** (562 vs 339) | **1.66x** (557 vs 336) |
| `sin` | 2 (`<= 2`) | 85.36% | **1.57x** (623 vs 397) | **1.03x** (705 vs 683) | **1.08x** (754 vs 700) | SLEEF | **1.36x** (538 vs 397) | **1.60x** (696 vs 434) | **1.79x** (750 vs 418) |
| `cos` | 2 (`<= 2`) | 85.32% | **1.53x** (608 vs 397) | **1.08x** (692 vs 641) | **1.10x** (736 vs 666) | SLEEF | **1.49x** (530 vs 356) | **1.84x** (688 vs 374) | **1.98x** (727 vs 367) |
| `tan` | 2 (`<= 2`) | 97.21% | **1.77x** (711 vs 401) | **1.13x** (727 vs 642) | **1.04x** (701 vs 672) | SLEEF | **2.12x** (563 vs 266) | **2.55x** (708 vs 278) | **2.59x** (703 vs 272) |
| `asin` | 2 (`<= 2`) | 86.95% | **1.33x** (814 vs 610) | **1.44x** (890 vs 618) | **1.45x** (862 vs 593) | SLEEF | **1.29x** (518 vs 403) | **1.86x** (747 vs 402) | **1.69x** (749 vs 443) |
| `acos` | 1 (`<= 2`) | 80.32% | **1.27x** (728 vs 573) | **1.36x** (781 vs 574) | **1.20x** (691 vs 577) | SLEEF | **1.47x** (486 vs 330) | **2.03x** (671 vs 331) | **1.75x** (616 vs 353) |
| `atan` | 2 (`<= 2`) | 99.97% | **1.00x** (426 vs 427) | **1.23x** (663 vs 537) | **1.21x** (652 vs 539) | SLEEF | **1.61x** (480 vs 299) | **2.13x** (647 vs 304) | **2.00x** (644 vs 322) |
| `sinpi` | 2 (`<= 2`) | 99.42% | **2.28x** (927 vs 406) | **1.10x** (887 vs 803) | **1.15x** (977 vs 847) | SLEEF | **2.54x** (747 vs 294) | **2.85x** (891 vs 313) | **2.75x** (940 vs 342) |
| `cospi` | 2 (`<= 2`) | 97.98% | **2.27x** (942 vs 414) | **1.10x** (903 vs 822) | **1.23x** (1009 vs 818) | SLEEF | **2.51x** (753 vs 300) | **2.88x** (905 vs 314) | **2.68x** (936 vs 350) |
| `tanpi` | 2 (`<= 2`) | 97.65% | **1.04x** (426 vs 411) | **1.06x** (802 vs 754) | **1.11x** (850 vs 765) | SLEEF | **2.34x** (502 vs 214) | **3.49x** (784 vs 225) | **3.43x** (817 vs 238) |
| `abs` | 0 | 100.00% | **0.99x** (3424 vs 3462) | **1.05x** (6168 vs 5891) | **0.99x** (9716 vs 9818) | SLEEF | **0.98x** (3515 vs 3597) | **1.00x** (5992 vs 5964) | **0.98x** (9631 vs 9825) |
| `cbrt` | 1 (`<= 1`) | 100.00% | **1.05x** (407 vs 387) | **1.34x** (532 vs 398) | **1.32x** (526 vs 399) | SLEEF | **2.30x** (410 vs 178) | **2.64x** (516 vs 196) | **2.43x** (518 vs 213) |
| `sign` | 0 | 100.00% | **1.06x** (3049 vs 2873) | **1.16x** (5343 vs 4612) | **1.18x** (5228 vs 4425) | NEON | **1.03x** (3103 vs 3002) | **1.16x** (5409 vs 4650) | **1.18x** (5517 vs 4672) |
| `fract` | 0 | 100.00% | **1.00x** (3175 vs 3174) | **1.00x** (5458 vs 5432) | **0.96x** (5888 vs 6125) | NEON | **0.85x** (2772 vs 3250) | **1.03x** (5682 vs 5520) | **0.97x** (6243 vs 6409) |
| `sinh` | 2 (`<= 2`) | 84.02% | **0.98x** (539 vs 553) | **0.97x** (618 vs 636) | **1.00x** (608 vs 605) | SLEEF | **2.13x** (516 vs 242) | **2.58x** (623 vs 242) | **2.35x** (614 vs 262) |
| `cosh` | 2 (`<= 2`) | 69.73% | **1.82x** (727 vs 399) | **1.20x** (795 vs 664) | **1.34x** (852 vs 635) | SLEEF | **2.61x** (635 vs 243) | **3.01x** (775 vs 257) | **2.80x** (758 vs 271) |
| `tanh` | 2 (`<= 2`) | 99.51% | **1.72x** (684 vs 397) | **0.98x** (489 vs 498) | **1.16x** (565 vs 486) | SLEEF | **3.13x** (612 vs 195) | **2.16x** (469 vs 217) | **2.39x** (541 vs 226) |
| `asinh` | 2 (`<= 2`) | 99.86% | **1.88x** (320 vs 171) | **1.96x** (345 vs 176) | **2.09x** (363 vs 173) | SLEEF | **2.69x** (315 vs 117) | **2.70x** (340 vs 126) | **2.41x** (366 vs 152) |
| `acosh` | 2 (`<= 2`) | 89.60% | **1.67x** (298 vs 178) | **1.90x** (352 vs 186) | **1.84x** (338 vs 184) | SLEEF | **1.99x** (258 vs 130) | **2.32x** (310 vs 133) | **2.03x** (319 vs 158) |
| `atanh` | 2 (`<= 2`) | 80.69% | **1.38x** (379 vs 274) | **1.60x** (470 vs 293) | **1.60x** (472 vs 294) | SLEEF | **1.99x** (387 vs 194) | **2.26x** (471 vs 209) | **2.07x** (478 vs 231) |
| `erf` | 2 (`<= 2`) | 94.17% | **1.25x** (168 vs 134) | **1.64x** (267 vs 162) | **1.62x** (266 vs 164) | SLEEF | **2.28x** (176 vs 77) | **2.31x** (258 vs 111) | **2.20x** (243 vs 111) |
| `erfc` | 6 (`<= 6`) | 52.44% | **1.09x** (151 vs 139) | **1.51x** (241 vs 160) | **1.48x** (239 vs 162) | SLEEF | **3.29x** (162 vs 49) | **4.64x** (236 vs 51) | **4.55x** (232 vs 51) |
| `tgamma` | 4 (`<= 4`) | 66.05% | **1.99x** (337 vs 169) | **2.11x** (391 vs 185) | **1.54x** (158 vs 103) | SLEEF | **9.28x** (347 vs 37) | **10.01x** (385 vs 38) | **4.02x** (157 vs 39) |
| `lgamma` | 4 (`<= 4`) | 70.42% | **0.96x** (189 vs 197) | **1.01x** (207 vs 205) | **1.01x** (203 vs 201) | SLEEF | **4.56x** (182 vs 40) | **4.65x** (193 vs 41) | **4.60x** (190 vs 41) |
| `pow` | 2 (`<= 2`) | 78.47% | **0.94x** (249 vs 264) | **1.13x** (279 vs 247) | **1.46x** (359 vs 246) | SLEEF | **3.15x** (281 vs 89) | **3.58x** (326 vs 91) | **3.48x** (319 vs 92) |
| `atan2` | 2 (`<= 2`) | 99.82% | **1.03x** (343 vs 333) | **1.05x** (382 vs 365) | **1.11x** (395 vs 356) | SLEEF | **1.68x** (380 vs 227) | **1.53x** (382 vs 249) | **1.33x** (382 vs 287) |
| `hypot` | 1 (`<= 1`) | 93.25% | **4.44x** (1688 vs 380) | **2.21x** (1924 vs 870) | **1.25x** (1929 vs 1540) | SLEEF | **5.01x** (1688 vs 337) | **6.26x** (2148 vs 343) | **4.31x** (1565 vs 363) |
| `min` | 0 | 100.00% | **1.00x** (3489 vs 3491) | **1.00x** (6242 vs 6226) | **0.96x** (9297 vs 9684) | SLEEF | **1.12x** (3572 vs 3199) | **1.08x** (6080 vs 5605) | **1.54x** (9868 vs 6407) |
| `max` | 0 | 100.00% | **0.99x** (3536 vs 3564) | **0.99x** (6017 vs 6050) | **0.99x** (9506 vs 9580) | SLEEF | **1.11x** (3571 vs 3218) | **1.10x** (6115 vs 5541) | **1.54x** (9859 vs 6398) |
| `minimum` | 0 | 100.00% | **1.00x** (3595 vs 3584) | **0.99x** (6097 vs 6128) | **1.00x** (9696 vs 9681) | NEON | **1.01x** (3647 vs 3604) | **0.99x** (6031 vs 6071) | **0.97x** (9782 vs 10079) |
| `maximum` | 0 | 100.00% | **1.00x** (3591 vs 3575) | **1.00x** (6150 vs 6140) | **1.05x** (9966 vs 9458) | NEON | **1.00x** (3582 vs 3594) | **1.00x** (6099 vs 6118) | **0.97x** (9898 vs 10253) |
| `step` | 0 | 100.00% | **1.03x** (3261 vs 3175) | **0.99x** (5444 vs 5485) | **0.99x** (7936 vs 7982) | NEON | **1.00x** (3477 vs 3468) | **0.98x** (5521 vs 5634) | **1.01x** (8218 vs 8166) |
| `clamp` | 0 | 100.00% | **1.03x** (3302 vs 3206) | **1.00x** (5571 vs 5590) | **0.99x** (7849 vs 7960) | NEON | **1.00x** (3526 vs 3509) | **1.01x** (5603 vs 5569) | **1.00x** (8207 vs 8191) |
| `clampPropagating` | 0 | 100.00% | **1.00x** (3301 vs 3300) | **1.00x** (5551 vs 5547) | **1.00x** (8043 vs 8073) | NEON | **1.01x** (3540 vs 3500) | **1.00x** (5597 vs 5604) | **1.00x** (8240 vs 8242) |
| `mix` | 0 | 100.00% | **1.06x** (3201 vs 3021) | **1.00x** (5391 vs 5400) | **1.22x** (7073 vs 5788) | NEON | **0.99x** (3188 vs 3209) | **1.00x** (5560 vs 5563) | **1.00x** (7950 vs 7943) |
| `smoothstep` | 0 | 100.00% | **1.01x** (1889 vs 1869) | **0.99x** (2746 vs 2780) | **1.01x** (2953 vs 2926) | NEON | **1.00x** (2057 vs 2057) | **0.99x** (3110 vs 3133) | **1.03x** (2976 vs 2881) |
| `sincos` | 2 (`<= 2`) | 74.72% | **1.44x** (576 vs 401) | **1.45x** (670 vs 460) | **1.40x** (644 vs 459) | SLEEF | **1.33x** (442 vs 333) | **1.68x** (576 vs 343) | **1.88x** (642 vs 341) |
| `sincospi` | 1 (`<= 2`) | 99.46% | **1.08x** (570 vs 529) | **1.05x** (593 vs 568) | **1.07x** (607 vs 567) | SLEEF | **2.14x** (477 vs 223) | **2.51x** (557 vs 222) | **2.37x** (588 vs 248) |

> **Note on Linux header-inlined SLEEF & NEON baselines:** Both `SwiftSIMDMath` (`@inlinable` / `@inline(__always)`) and `SLEEF 3.9.0` (`sleefinline_advsimd.h`, `-O3`) are fully inlined directly into the benchmark loops with zero dynamic library calls (`0.85x–1.18x` across the 9 `NEON` hardware/branchless baselines). On `min` and `max`, SLEEF's `Sleef_fmind2` / `Sleef_fmaxd2` includes explicit NaN/signed-zero masking, whereas `SwiftSIMDMath` lowers directly to single-instruction NEON `fminnm` / `fmaxnm` (`0.98x–1.01x` vs Apple `<simd/simd.h>`).

### Divergent Multi-Regime Throughput (Seeded Random Per-Lane Regimes, All 3 Widths)

The `--divergent` suite replaces uniform fast-path sweeps with `1,024`-vector (`64 KB` L1-resident) tables where each lane is independently sampled from a seeded PRNG across multiple numerical regimes (fast-path, large-argument Payne-Hanek/reduction paths, near-singularity/asymptotic branches, and subnormal/special-value lanes), triggering branchless cold-path masking on every `SIMD2`/`SIMD4`/`SIMD8` step.

| Operation | macOS `SIMD2` | macOS `SIMD4` | macOS `SIMD8` | Linux Ref | Linux `SIMD2` | Linux `SIMD4` | Linux `SIMD8` |
|---|---:|---:|---:|:---:|---:|---:|---:|
| `exp` | **1.98x** (1102 vs 557) | **1.70x** (1119 vs 659) | **1.53x** (1015 vs 663) | SLEEF | **1.04x** (845 vs 815) | **1.15x** (922 vs 802) | **1.16x** (932 vs 806) |
| `exp2` | **2.29x** (1276 vs 557) | **1.48x** (1015 vs 688) | **1.65x** (1174 vs 710) | SLEEF | **0.90x** (804 vs 896) | **1.17x** (1045 vs 894) | **1.43x** (1052 vs 736) |
| `exp10` | **1.42x** (796 vs 561) | **1.09x** (696 vs 641) | **1.23x** (799 vs 649) | SLEEF | **0.72x** (628 vs 867) | **0.83x** (721 vs 866) | **0.81x** (728 vs 896) |
| `expm1` | **1.02x** (613 vs 603) | **1.00x** (655 vs 657) | **1.07x** (719 vs 673) | SLEEF | **2.23x** (580 vs 260) | **2.53x** (683 vs 270) | **2.44x** (682 vs 280) |
| `log` | **1.51x** (850 vs 564) | **1.21x** (714 vs 592) | **1.25x** (800 vs 638) | SLEEF | **2.04x** (718 vs 352) | **1.99x** (738 vs 371) | **3.60x** (754 vs 210) |
| `log2` | **1.47x** (804 vs 546) | **1.07x** (718 vs 670) | **1.11x** (772 vs 695) | SLEEF | **2.08x** (696 vs 335) | **2.09x** (723 vs 345) | **2.01x** (724 vs 361) |
| `log10` | **1.26x** (698 vs 553) | **1.17x** (686 vs 587) | **1.17x** (744 vs 637) | SLEEF | **1.77x** (616 vs 348) | **2.38x** (713 vs 300) | **3.24x** (704 vs 217) |
| `log1p` | **1.08x** (526 vs 485) | **1.15x** (561 vs 488) | **1.18x** (578 vs 492) | SLEEF | **1.38x** (470 vs 342) | **1.63x** (579 vs 355) | **1.58x** (557 vs 351) |
| `sin` | **1.20x** (664 vs 552) | **1.05x** (684 vs 652) | **1.10x** (788 vs 715) | SLEEF | **2.14x** (545 vs 255) | **2.79x** (719 vs 258) | **2.93x** (762 vs 260) |
| `cos` | **1.17x** (653 vs 560) | **1.08x** (681 vs 630) | **1.15x** (766 vs 666) | SLEEF | **2.42x** (535 vs 221) | **3.09x** (701 vs 227) | **3.24x** (738 vs 228) |
| `tan` | **1.37x** (755 vs 549) | **1.16x** (740 vs 636) | **1.06x** (732 vs 693) | SLEEF | **3.36x** (570 vs 170) | **4.31x** (738 vs 171) | **4.08x** (701 vs 172) |
| `asin` | **1.53x** (927 vs 608) | **1.48x** (918 vs 622) | **1.51x** (940 vs 622) | SLEEF | **1.23x** (508 vs 413) | **3.66x** (746 vs 204) | **2.26x** (747 vs 330) |
| `acos` | **1.42x** (814 vs 572) | **1.42x** (813 vs 572) | **1.19x** (710 vs 596) | SLEEF | **1.51x** (506 vs 335) | **4.17x** (692 vs 166) | **2.91x** (615 vs 211) |
| `atan` | **1.01x** (521 vs 517) | **1.24x** (660 vs 533) | **1.23x** (670 vs 545) | SLEEF | **1.65x** (509 vs 308) | **4.19x** (638 vs 152) | **2.97x** (656 vs 221) |
| `sinpi` | **1.93x** (1057 vs 547) | **1.16x** (944 vs 816) | **1.18x** (1009 vs 857) | SLEEF | **2.54x** (763 vs 300) | **2.88x** (925 vs 322) | **2.71x** (959 vs 354) |
| `cospi` | **1.74x** (1055 vs 608) | **1.15x** (947 vs 824) | **1.28x** (1071 vs 838) | SLEEF | **2.59x** (781 vs 302) | **2.90x** (957 vs 330) | **2.71x** (961 vs 355) |
| `tanpi` | **0.93x** (553 vs 592) | **1.08x** (820 vs 758) | **1.14x** (880 vs 774) | SLEEF | **2.47x** (552 vs 223) | **6.20x** (781 vs 126) | **3.53x** (812 vs 230) |
| `abs` | **0.98x** (3371 vs 3435) | **0.99x** (5556 vs 5599) | **1.00x** (11238 vs 11284) | SLEEF | **0.91x** (3052 vs 3345) | **0.97x** (5869 vs 6061) | **0.97x** (11077 vs 11364) |
| `cbrt` | **1.07x** (433 vs 406) | **1.35x** (531 vs 394) | **1.31x** (534 vs 408) | SLEEF | **2.34x** (422 vs 180) | **2.65x** (509 vs 192) | **2.34x** (522 vs 223) |
| `sign` | **1.01x** (2930 vs 2905) | **1.09x** (5666 vs 5221) | **1.21x** (6427 vs 5295) | NEON | **1.00x** (3057 vs 3052) | **1.11x** (5968 vs 5391) | **1.19x** (6487 vs 5473) |
| `fract` | **1.00x** (3135 vs 3129) | **1.02x** (5739 vs 5632) | **1.00x** (7964 vs 7995) | NEON | **0.99x** (2985 vs 3019) | **0.99x** (5878 vs 5940) | **0.94x** (7576 vs 8039) |
| `sinh` | **0.96x** (561 vs 584) | **0.99x** (593 vs 599) | **1.03x** (661 vs 642) | SLEEF | **2.10x** (517 vs 247) | **2.38x** (598 vs 252) | **3.23x** (629 vs 195) |
| `cosh` | **1.43x** (790 vs 552) | **1.21x** (787 vs 653) | **1.31x** (885 vs 673) | SLEEF | **2.54x** (643 vs 254) | **6.49x** (800 vs 123) | **4.83x** (780 vs 162) |
| `tanh` | **1.10x** (541 vs 493) | **1.02x** (516 vs 505) | **1.02x** (528 vs 519) | SLEEF | **2.46x** (493 vs 201) | **2.41x** (523 vs 217) | **2.21x** (495 vs 224) |
| `asinh` | **1.78x** (319 vs 180) | **2.15x** (373 vs 173) | **2.11x** (382 vs 181) | SLEEF | **2.52x** (300 vs 119) | **2.80x** (376 vs 134) | **2.52x** (376 vs 149) |
| `acosh` | **1.36x** (251 vs 185) | **1.60x** (295 vs 185) | **1.58x** (296 vs 187) | SLEEF | **1.70x** (223 vs 131) | **2.03x** (277 vs 137) | **2.03x** (276 vs 136) |
| `atanh` | **1.40x** (401 vs 286) | **1.62x** (467 vs 288) | **1.64x** (475 vs 291) | SLEEF | **1.98x** (390 vs 197) | **2.21x** (474 vs 214) | **2.08x** (479 vs 230) |
| `erf` | **2.23x** (281 vs 126) | **2.39x** (292 vs 122) | **2.39x** (285 vs 119) | SLEEF | **3.75x** (317 vs 84) | **3.21x** (275 vs 86) | **3.10x** (271 vs 87) |
| `erfc` | **1.38x** (169 vs 122) | **1.46x** (179 vs 123) | **1.47x** (179 vs 122) | SLEEF | **3.73x** (184 vs 49) | **3.45x** (173 vs 50) | **3.38x** (171 vs 51) |
| `tgamma` | **1.22x** (105 vs 86) | **1.23x** (106 vs 86) | **1.21x** (104 vs 86) | SLEEF | **3.34x** (118 vs 35) | **2.97x** (108 vs 36) | **2.94x** (107 vs 36) |
| `lgamma` | **0.92x** (128 vs 139) | **0.91x** (130 vs 143) | **0.99x** (125 vs 127) | SLEEF | **3.16x** (121 vs 38) | **3.24x** (126 vs 39) | **3.23x** (124 vs 38) |
| `pow` | **1.05x** (252 vs 241) | **1.18x** (292 vs 249) | **1.44x** (359 vs 249) | SLEEF | **2.93x** (267 vs 91) | **2.30x** (212 vs 92) | **3.38x** (311 vs 92) |
| `atan2` | **1.11x** (387 vs 347) | **1.11x** (404 vs 364) | **1.11x** (403 vs 362) | SLEEF | **1.91x** (393 vs 205) | **1.74x** (375 vs 215) | **1.54x** (384 vs 249) |
| `hypot` | **3.60x** (2009 vs 559) | **2.82x** (2261 vs 803) | **1.25x** (1887 vs 1510) | SLEEF | **6.22x** (2044 vs 329) | **6.20x** (2120 vs 342) | **4.28x** (1504 vs 351) |
| `min` | **1.01x** (3163 vs 3139) | **1.00x** (5872 vs 5861) | **1.00x** (6822 vs 6829) | SLEEF | **1.09x** (3274 vs 3009) | **1.05x** (5983 vs 5680) | **1.59x** (9632 vs 6064) |
| `max` | **1.00x** (3301 vs 3287) | **0.99x** (5792 vs 5874) | **1.00x** (6756 vs 6776) | SLEEF | **1.09x** (3289 vs 3014) | **1.04x** (5887 vs 5684) | **1.68x** (10265 vs 6094) |
| `minimum` | **0.97x** (3112 vs 3219) | **1.01x** (5869 vs 5806) | **1.00x** (6704 vs 6704) | NEON | **1.04x** (3288 vs 3158) | **1.01x** (5874 vs 5841) | **1.15x** (10594 vs 9239) |
| `maximum` | **1.00x** (3180 vs 3194) | **1.01x** (5875 vs 5845) | **1.00x** (6690 vs 6713) | NEON | **1.08x** (3249 vs 3006) | **1.00x** (5822 vs 5820) | **1.07x** (10412 vs 9732) |
| `step` | **0.99x** (3122 vs 3149) | **0.99x** (5531 vs 5570) | **1.01x** (6711 vs 6648) | NEON | **1.02x** (3096 vs 3041) | **1.00x** (5781 vs 5805) | **1.12x** (10265 vs 9139) |
| `clamp` | **1.00x** (3015 vs 3010) | **0.99x** (5729 vs 5758) | **1.00x** (4934 vs 4933) | NEON | **1.01x** (3062 vs 3031) | **1.06x** (5196 vs 4915) | **1.12x** (4264 vs 3820) |
| `clampPropagating` | **1.00x** (3053 vs 3043) | **1.01x** (5755 vs 5714) | **1.02x** (5078 vs 5003) | NEON | **1.01x** (3046 vs 3017) | **1.01x** (5051 vs 4981) | **1.12x** (4199 vs 3746) |
| `mix` | **1.02x** (3035 vs 2964) | **1.05x** (5647 vs 5400) | **0.99x** (4646 vs 4716) | NEON | **1.01x** (3046 vs 3009) | **1.02x** (5052 vs 4958) | **1.08x** (4472 vs 4132) |
| `smoothstep` | **0.99x** (2398 vs 2419) | **1.00x** (2977 vs 2962) | **1.00x** (2872 vs 2875) | NEON | **0.97x** (2543 vs 2623) | **0.99x** (2891 vs 2927) | **0.99x** (2845 vs 2861) |
| `sincos` | **1.38x** (601 vs 436) | **1.55x** (731 vs 472) | **1.45x** (672 vs 464) | SLEEF | **2.16x** (451 vs 209) | **2.75x** (588 vs 214) | **3.08x** (664 vs 216) |
| `sincospi` | **1.10x** (586 vs 531) | **1.01x** (593 vs 588) | **1.09x** (641 vs 589) | SLEEF | **2.07x** (465 vs 225) | **2.51x** (581 vs 232) | **2.63x** (627 vs 239) |

> **Note on divergent Linux baselines:** Across all 3 widths, the 9 `NEON` baselines run `0.94x–1.19x` (reflecting minor L1 buffer indexing differences on multi-input ternary ops), while the 36 header-inlined `SLEEF 3.9.0` operations range from `0.72x` up to `6.49x` (**2.30x** geometric mean).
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
