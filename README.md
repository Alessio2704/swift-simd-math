# swift-simd-math

[![CI](https://github.com/Alessio2704/swift-simd-math/actions/workflows/ci.yml/badge.svg)](https://github.com/Alessio2704/swift-simd-math/actions/workflows/ci.yml)

ARM64-first, zero-dependency, pure-Swift vectorized double-precision (`SIMD2<Double>`, `SIMD4<Double>`, `SIMD8<Double>`) math library (`SwiftSIMDMath`) verified against GNU MPFR.

## Features

- **ARM64-first, zero external dependencies** — pure Swift Standard Library (`Swift 6.0+`) in `SwiftSIMDMath` and `SwiftSIMDMathTests`. Every algorithm, lookup table layout, and 128-bit `SIMD2<Double>` kernel is designed and hand-tuned for ARM64 (Apple Silicon, Linux NEON, and Windows ARM64 NEON). Because the library relies exclusively on portable Swift Standard Library primitives (no inline assembly or external C math dependencies), it also compiles and runs natively on Linux and Windows `x86_64` with identical IEEE-754 and `<= 2 ULP` MPFR-certified correctness as a natural side effect—however, `x86_64` throughput is secondary, varies across Intel and AMD microarchitectures, and is not targeted by `x86_64`-specific tuning or micro-optimizations. *(On Linux and Windows, pass `-Xcc -fno-math-errno` so Swift lowers `SIMD.squareRoot()` directly to packed hardware `fsqrt`/`vsqrtpd` instead of scalar `sqrt` with `glibc`/`UCRT` `errno` branches; on `x86_64`, also pass `-Xswiftc -target-cpu -Xswiftc haswell` or newer so Swift lowers `addingProduct` to hardware FMA instead of scalar `libm fma()`.)*
- **43 operations across 4 categories** (129 public vector entrypoints across `SIMD2<Double>`, `SIMD4<Double>`, and `SIMD8<Double>`):
  - **Unary (32):** `exp`, `exp2`, `exp10`, `expm1`, `log`, `log2`, `log10`, `log1p`, `sin`, `cos`, `tan`, `asin`, `acos`, `atan`, `sinpi`, `cospi`, `tanpi`, `abs`, `cbrt`, `rsqrt`, `sign`, `fract`, `sinh`, `cosh`, `tanh`, `asinh`, `acosh`, `atanh`, `erf`, `erfc`, `tgamma`, `lgamma`
  - **Binary (6):** `pow`, `atan2`, `hypot`, `min`, `max`, `step` *(with `min`/`max` following IEEE-754-2019 NaN-propagating `minimum`/`maximum`)*
  - **Ternary (3):** `clamp`, `mix`, `smoothstep` *(with `clamp` following IEEE-754-2019 NaN-propagating semantics)*
  - **Dual-Unary (2):** `sincos`, `sincospi`
- **Strict IEEE-754 semantics** across signed zeros, subnormals, infinities, quiet/signaling NaNs, and bit-identical lane behavior across `SIMD2`, `SIMD4`, and `SIMD8`.
- **Standalone GNU MPFR certification tool** (`Tools/SIMDAudit`) kept in an isolated Swift package so consumers never need `mpfr`/`gmp` installed.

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

- **GNU MPFR Exhaustive Audit (`SIMDAudit --exhaustive`):** `ALL CERTIFIED PASS` across **437,783,027** evaluations (43 ops, **all 43 operations `<= 2 ULP`**) in `118.70 s`. Every 8-lane sample batch evaluates and cross-checks **all three vector widths (`SIMD2<Double>`, `SIMD4<Double>`, `SIMD8<Double>`)**, passing with `wErr: 0` (bit-exact cross-width identity) and `spErr: 0` (IEEE-754 special-value errors).
- **macOS ARM64 Throughput vs Apple `<simd/simd.h>` (`129/129` across `SIMD2`, `SIMD4`, `SIMD8`):** **1.45x** geometric mean speedup in coherent sweeps (`min 0.95x`, `max 4.34x`) and **1.42x** in divergent multi-regime workloads (`min 0.95x`, `max 4.54x`), passing the universal default gate on all 43 operations.
- **Linux ARM64 Throughput vs Header-Inlined SLEEF `3.9.0` (`sleefinline_advsimd.h`, `-O3`) / NEON (`126/126` across `SIMD2`, `SIMD4`, `SIMD8` on AWS Graviton 4 `c8g.4xlarge`):** **2.11x** geometric mean speedup in coherent sweeps (**2.58x** across the 33 algorithmic operations; `min 0.77x`, `max 8.54x`) and **1.91x** in divergent multi-regime workloads (**2.28x** across the 33 algorithmic operations; `min 0.78x`, `max 8.22x`), passing the universal default gate on all 42 operations. *(Measured on the 42-op suite prior to `rsqrt`; Linux `rsqrt` rows pending re-benchmark.)*
- **Linux `x86_64` Throughput vs Header-Inlined 128-bit SLEEF `3.9.0` (`sleefinline_avx2128.h` `d2`, `-O3 -mavx2 -mfma`) / 128-bit AVX2 (secondary target; `126/126` across `SIMD2`, `SIMD4`, `SIMD8` on AWS Intel Xeon `c7i.4xlarge`, `-target-cpu haswell`):** **2.38x** geometric mean speedup in coherent sweeps (**2.63x** across the 33 algorithmic operations; `min 1.00x`, `max 12.83x`) and **2.15x** in divergent multi-regime workloads (**2.32x** across the 33 algorithmic operations; `min 0.99x`, `max 12.43x`). Note that coherent mode enforces the strict default `0.90x` gate across all platforms (including Linux `x86_64`), while `./scripts/check-test.sh` and GitHub Actions CI set the Linux/Windows `x86_64` `--divergent` throughput floor to `0.50x` (`--min-ratio 0.50`) because divergent `x86_64` cold/subnormal regimes are not targeted for `x86_64`-specific tuning and vary sharply across Intel vs. AMD Zen generations. *(Measured on the 42-op suite prior to `rsqrt`; Linux `rsqrt` rows pending re-benchmark.)*
- **Windows ARM64 & `x86_64` Support:** Verified natively on Windows 11 ARM64 (`Swift 6.4.4`, `SIMDAudit --exhaustive` `ALL CERTIFIED PASS` across all **437,783,027** evaluations; `SIMDBench` `129/129` vs header-inlined SLEEF `3.9.0` / NEON with **2.25x** geomean coherent and **2.01x** geomean divergent on a Windows 11 ARM64 VM on Apple Silicon) and wired into GitHub Actions CI across both `windows-11-arm` and `windows-latest` (`x86_64`).

### Reproducibility Environment

- **macOS ARM64 (Apple M4 Pro):** 12 CPU cores, 24 GB RAM (`25769803776` bytes, `arm64`), macOS `26.7.3` (Build `25G342`), Apple Swift `6.4.2` (`swiftlang-6.4.2.1.9 clang-2100.4.1.1`), `gmp 6.3.0`, `mpfr 4.2.2`
- **Linux ARM64 (AWS Graviton 4 `c8g.4xlarge`):** 16 vCPUs (`Neoverse-V2`), 32 GB RAM (`33012903936` bytes), Ubuntu `24.04.5 LTS` (`aarch64`), Swift `6.4.3` (`swift-6.4.3-RELEASE`), `libc6:arm64 2.39-0ubuntu8.13`, header-inlined SLEEF `3.9.0` (`/usr/local/include/sleefinline_advsimd.h`, compiled with Clang `-O3`), `libmpfr-dev:arm64 4.2.1-1build1.1`
- **Linux `x86_64` (AWS Intel Sapphire Rapids `c7i.4xlarge`):** 16 vCPUs (`Intel(R) Xeon(R) Platinum 8488C`), 32 GB RAM (`33081929728` bytes), Ubuntu `24.04.5 LTS` (`x86_64`), Swift `6.4.3` (`swift-6.4.3-RELEASE`, `-target-cpu haswell`), `libc6:amd64 2.39-0ubuntu8.13`, header-inlined SLEEF `3.9.0` (`/usr/local/include/sleefinline_avx2128.h`, compiled with Clang `-O3 -mavx2 -mfma`), `libmpfr-dev:amd64 4.2.1-1build1.1`
- **Benchmark Harness:** `-c release`, paired median-of-5 runs timed with `CLOCK_THREAD_CPUTIME_ID` (macOS/Linux) or `QueryPerformanceCounter` (Windows) (alternating Swift/baseline trial order; any parity-passing op below `0.90x` is queued for up to 2 deferred end-of-sweep retry passes after a 500 ms cooldown, updating to the paired median across retry passes), throughput reported in `M eval/s` (million `Double` lane evaluations/s; `SwiftSIMDMath` vs unified C baseline bridge). Every run benchmarks and gates **all three widths** (`SIMD2<Double>`, `SIMD4<Double>`, `SIMD8<Double>` — 129 evaluations per mode). Coherent mode cycles through `256`-vector (`16 KB` per `SIMD8` table / `<= 48 KB` across ternary inputs, L1D-resident) fast-path tables, while `--divergent` mode cycles through `256`-vector L1D-resident tables with seeded per-lane random regime selection across cold/slow paths and mixed special values.

### Per-Width Throughput Summary

| Width | macOS Coherent (geomean / min / max) | macOS Divergent (geomean / min / max) | ARM64 Coherent (geomean / min / max) | ARM64 Divergent (geomean / min / max) | x86_64 Coherent (geomean / min / max) | x86_64 Divergent (geomean / min / max) |
|---|---:|---:|---:|---:|---:|---:|
| `SIMD2<Double>` (43 ops)* | **1.56x** (0.99x / 4.34x) | **1.49x** (1.00x / 4.39x) | **2.30x** (0.99x / 8.54x) | **2.07x** (0.99x / 5.75x) | **2.14x** (1.00x / 11.53x) | **1.93x** (1.00x / 7.90x) |
| `SIMD4<Double>` (43 ops)* | **1.43x** (0.97x / 3.81x) | **1.39x** (0.98x / 4.37x) | **2.11x** (0.88x / 8.00x) | **1.91x** (0.88x / 6.98x) | **2.53x** (1.00x / 11.77x) | **2.27x** (1.00x / 11.64x) |
| `SIMD8<Double>` (43 ops)* | **1.37x** (0.95x / 3.68x) | **1.37x** (0.95x / 4.54x) | **1.92x** (0.77x / 8.23x) | **1.76x** (0.78x / 8.22x) | **2.48x** (1.25x / 12.83x) | **2.28x** (0.99x / 12.43x) |
| **All Widths (129 evals)**\* | **1.45x** (0.95x / 4.34x) | **1.42x** (0.95x / 4.54x) | **2.11x** (0.77x / 8.54x) | **1.91x** (0.78x / 8.22x) | **2.38x** (1.00x / 12.83x) | **2.15x** (0.99x / 12.43x) |

> *\*Linux ARM64 and `x86_64` columns reflect the 42-op baseline measured prior to adding `rsqrt`.*

### Coherent Fast-Path Throughput (macOS & Linux ARM64, All 43 Ops × All 3 Widths)

| Operation | Max ULP (Contract) | 0-ULP % | macOS `SIMD2` | macOS `SIMD4` | macOS `SIMD8` | ARM64 Ref | ARM64 `SIMD2` | ARM64 `SIMD4` | ARM64 `SIMD8` |
|---|---:|---:|---:|---:|---:|:---:|---:|---:|---:|
| `exp` | 1 (`<= 1`) | 99.91% | **2.02x** (877 vs 434) | **1.55x** (1037 vs 667) | **1.62x** (1094 vs 676) | SLEEF | **1.35x** (399 vs 294) | **1.38x** (448 vs 324) | **1.37x** (522 vs 381) |
| `exp2` | 1 (`<= 1`) | 99.89% | **2.03x** (1119 vs 552) | **1.55x** (1091 vs 703) | **1.60x** (1139 vs 713) | SLEEF | **1.25x** (458 vs 367) | **1.26x** (507 vs 403) | **1.30x** (561 vs 432) |
| `exp10` | 1 (`<= 1`) | 99.88% | **1.74x** (987 vs 568) | **1.51x** (996 vs 658) | **1.60x** (1059 vs 660) | SLEEF | **1.36x** (374 vs 276) | **1.32x** (420 vs 319) | **1.32x** (496 vs 376) |
| `expm1` | 2 (`<= 2`) | 99.35% | **1.38x** (911 vs 661) | **1.40x** (915 vs 656) | **1.45x** (970 vs 670) | SLEEF | **2.85x** (354 vs 124) | **2.71x** (394 vs 145) | **3.19x** (471 vs 148) |
| `log` | 1 (`<= 1`) | 99.90% | **1.65x** (935 vs 566) | **1.56x** (927 vs 595) | **1.41x** (858 vs 609) | SLEEF | **2.53x** (310 vs 123) | **2.01x** (312 vs 155) | **1.58x** (305 vs 193) |
| `log2` | 1 (`<= 1`) | 99.91% | **1.62x** (902 vs 555) | **1.29x** (893 vs 691) | **1.19x** (825 vs 694) | SLEEF | **2.65x** (304 vs 115) | **2.07x** (301 vs 145) | **1.63x** (294 vs 180) |
| `log10` | 1 (`<= 1`) | 99.91% | **1.54x** (871 vs 567) | **1.45x** (862 vs 594) | **1.31x** (788 vs 601) | SLEEF | **2.45x** (294 vs 120) | **1.96x** (291 vs 148) | **1.54x** (283 vs 184) |
| `log1p` | 1 (`<= 1`) | 90.97% | **1.39x** (681 vs 491) | **1.34x** (677 vs 505) | **1.27x** (636 vs 502) | SLEEF | **2.24x** (258 vs 115) | **2.19x** (257 vs 117) | **2.05x** (243 vs 119) |
| `sin` | 2 (`<= 2`) | 85.27% | **1.45x** (908 vs 626) | **1.29x** (905 vs 701) | **1.15x** (815 vs 709) | SLEEF | **1.84x** (344 vs 187) | **1.75x** (333 vs 190) | **1.67x** (320 vs 191) |
| `cos` | 2 (`<= 2`) | 85.27% | **1.57x** (891 vs 569) | **1.32x** (878 vs 663) | **1.19x** (795 vs 666) | SLEEF | **2.23x** (337 vs 151) | **2.17x** (328 vs 151) | **2.09x** (316 vs 151) |
| `tan` | 2 (`<= 2`) | 84.44% | **1.68x** (925 vs 552) | **1.41x** (910 vs 645) | **1.28x** (836 vs 655) | SLEEF | **2.91x** (347 vs 120) | **2.77x** (337 vs 121) | **2.66x** (327 vs 123) |
| `asin` | 2 (`<= 2`) | 86.95% | **1.51x** (937 vs 619) | **1.46x** (924 vs 632) | **1.47x** (933 vs 634) | SLEEF | **1.85x** (287 vs 155) | **1.81x** (298 vs 164) | **1.35x** (241 vs 179) |
| `acos` | 1 (`<= 2`) | 80.28% | **1.41x** (814 vs 575) | **1.38x** (815 vs 590) | **1.39x** (822 vs 592) | SLEEF | **2.20x** (267 vs 121) | **2.19x** (284 vs 130) | **1.66x** (237 vs 143) |
| `atan` | 2 (`<= 2`) | 99.96% | **1.59x** (841 vs 527) | **1.51x** (822 vs 544) | **1.32x** (727 vs 551) | SLEEF | **2.94x** (300 vs 102) | **2.24x** (315 vs 140) | **1.79x** (300 vs 168) |
| `sinpi` | 2 (`<= 2`) | 99.67% | **2.30x** (1263 vs 550) | **1.50x** (1269 vs 848) | **1.47x** (1274 vs 865) | SLEEF | **4.67x** (511 vs 109) | **3.87x** (535 vs 138) | **3.49x** (623 vs 178) |
| `cospi` | 2 (`<= 2`) | 98.89% | **2.34x** (1310 vs 561) | **1.49x** (1289 vs 863) | **1.50x** (1297 vs 865) | SLEEF | **4.20x** (480 vs 114) | **3.72x** (522 vs 140) | **3.66x** (641 vs 175) |
| `tanpi` | 2 (`<= 2`) | 98.75% | **1.56x** (880 vs 564) | **1.19x** (878 vs 740) | **1.20x** (905 vs 754) | SLEEF | **4.26x** (315 vs 74) | **3.10x** (337 vs 109) | **2.86x** (370 vs 129) |
| `abs` | 0 | 100.00% | **1.00x** (3450 vs 3452) | **0.99x** (5760 vs 5840) | **1.00x** (11385 vs 11416) | SLEEF | **1.00x** (2792 vs 2793) | **1.00x** (5585 vs 5585) | **1.00x** (9257 vs 9248) |
| `cbrt` | 1 (`<= 1`) | 100.00% | **1.19x** (496 vs 417) | **1.29x** (530 vs 411) | **1.16x** (477 vs 411) | SLEEF | **2.60x** (167 vs 64) | **2.24x** (190 vs 85) | **1.57x** (182 vs 116) |
| `rsqrt` | 1 (`<= 1`) | 73.97% | **1.00x** (2886 vs 2872) | **1.01x** (2854 vs 2827) | **1.00x** (2787 vs 2788) | NEON | — | — | — |
| `sign` | 0 | 100.00% | **1.04x** (3054 vs 2949) | **1.12x** (5975 vs 5352) | **1.21x** (6436 vs 5331) | NEON | **1.00x** (2791 vs 2793) | **1.20x** (4334 vs 3618) | **1.20x** (4460 vs 3723) |
| `fract` | 0 | 100.00% | **0.99x** (3120 vs 3147) | **1.01x** (5767 vs 5700) | **1.00x** (8021 vs 8042) | NEON | **1.00x** (2792 vs 2793) | **0.97x** (5406 vs 5584) | **1.00x** (5584 vs 5584) |
| `sinh` | 2 (`<= 2`) | 83.01% | **1.47x** (828 vs 562) | **1.27x** (818 vs 644) | **1.15x** (743 vs 644) | SLEEF | **2.75x** (319 vs 116) | **2.45x** (315 vs 128) | **2.25x** (302 vs 134) |
| `cosh` | 1 (`<= 2`) | 89.11% | **2.02x** (1110 vs 550) | **1.66x** (1135 vs 686) | **1.54x** (1074 vs 696) | SLEEF | **3.63x** (432 vs 119) | **3.36x** (435 vs 130) | **3.00x** (421 vs 140) |
| `tanh` | 2 (`<= 2`) | 98.65% | **1.55x** (771 vs 497) | **1.51x** (780 vs 517) | **1.28x** (655 vs 512) | SLEEF | **2.54x** (237 vs 94) | **2.70x** (294 vs 109) | **2.61x** (285 vs 109) |
| `asinh` | 2 (`<= 2`) | 99.84% | **2.69x** (482 vs 179) | **2.32x** (421 vs 182) | **2.05x** (367 vs 179) | SLEEF | **3.03x** (112 vs 37) | **1.79x** (106 vs 59) | **1.34x** (109 vs 82) |
| `acosh` | 2 (`<= 2`) | 89.59% | **1.99x** (371 vs 186) | **1.91x** (358 vs 188) | **1.89x** (355 vs 188) | SLEEF | **2.29x** (100 vs 43) | **1.67x** (106 vs 63) | **1.36x** (102 vs 75) |
| `atanh` | 2 (`<= 2`) | 80.63% | **1.82x** (529 vs 290) | **1.86x** (537 vs 288) | **1.74x** (512 vs 293) | SLEEF | **2.55x** (167 vs 65) | **1.62x** (162 vs 100) | **1.43x** (162 vs 113) |
| `erf` | 1 (`<= 2`) | 87.16% | **4.34x** (600 vs 138) | **3.81x** (592 vs 156) | **3.68x** (604 vs 164) | SLEEF | **5.81x** (196 vs 34) | **4.92x** (254 vs 52) | **5.35x** (266 vs 50) |
| `erfc` | 2 (`<= 2`) | 82.30% | **3.21x** (446 vs 139) | **3.03x** (478 vs 158) | **3.15x** (500 vs 159) | SLEEF | **5.75x** (141 vs 25) | **6.99x** (176 vs 25) | **8.23x** (209 vs 25) |
| `tgamma` | 2 (`<= 2`) | 78.10% | **2.28x** (395 vs 173) | **1.92x** (362 vs 188) | **1.82x** (184 vs 101) | SLEEF | **8.54x** (154 vs 18) | **8.00x** (147 vs 18) | **4.07x** (75 vs 18) |
| `lgamma` | 2 (`<= 2`) | 99.27% | **1.19x** (251 vs 211) | **1.66x** (324 vs 195) | **1.63x** (330 vs 202) | SLEEF | **4.51x** (86 vs 19) | **5.95x** (114 vs 19) | **6.22x** (119 vs 19) |
| `pow` | 2 (`<= 2`) | 80.43% | **1.32x** (366 vs 278) | **1.43x** (357 vs 250) | **1.40x** (352 vs 252) | SLEEF | **3.17x** (124 vs 39) | **3.12x** (122 vs 39) | **3.16x** (123 vs 39) |
| `atan2` | 2 (`<= 2`) | 99.82% | **1.45x** (505 vs 348) | **1.30x** (461 vs 356) | **1.45x** (515 vs 356) | SLEEF | **2.66x** (201 vs 76) | **2.11x** (201 vs 95) | **1.92x** (236 vs 123) |
| `hypot` | 1 (`<= 1`) | 93.25% | **3.95x** (2201 vs 557) | **1.88x** (1975 vs 1053) | **1.18x** (1820 vs 1540) | SLEEF | **6.13x** (675 vs 110) | **5.99x** (704 vs 117) | **4.90x** (766 vs 156) |
| `min` | 0 | 100.00% | **1.02x** (3259 vs 3183) | **1.02x** (5915 vs 5781) | **0.95x** (11206 vs 11796) | NEON | **1.00x** (2793 vs 2793) | **1.00x** (5586 vs 5584) | **0.98x** (6726 vs 6883) |
| `max` | 0 | 100.00% | **1.01x** (3335 vs 3314) | **1.00x** (5949 vs 5922) | **0.95x** (11241 vs 11844) | NEON | **1.00x** (2792 vs 2792) | **1.00x** (5584 vs 5584) | **0.97x** (6701 vs 6882) |
| `step` | 0 | 100.00% | **1.03x** (3144 vs 3039) | **0.97x** (5581 vs 5743) | **1.00x** (10721 vs 10683) | NEON | **1.00x** (2790 vs 2791) | **1.06x** (5583 vs 5253) | **1.00x** (5567 vs 5566) |
| `clamp` | 0 | 100.00% | **1.02x** (3003 vs 2942) | **1.02x** (5836 vs 5703) | **1.03x** (7786 vs 7526) | NEON | **1.00x** (2792 vs 2792) | **1.00x** (4467 vs 4468) | **1.00x** (4453 vs 4464) |
| `mix` | 0 | 100.00% | **1.01x** (2979 vs 2950) | **1.01x** (5824 vs 5757) | **1.00x** (7662 vs 7633) | NEON | **0.99x** (2731 vs 2754) | **1.03x** (4455 vs 4313) | **1.02x** (4381 vs 4290) |
| `smoothstep` | 0 | 100.00% | **0.99x** (2445 vs 2467) | **1.38x** (2998 vs 2179) | **1.37x** (3002 vs 2185) | NEON | **1.06x** (1022 vs 961) | **0.88x** (852 vs 968) | **0.77x** (699 vs 914) |
| `sincos` | 2 (`<= 2`) | 74.61% | **1.65x** (783 vs 475) | **1.56x** (741 vs 474) | **1.44x** (683 vs 475) | SLEEF | **2.05x** (295 vs 144) | **1.88x** (275 vs 146) | **1.92x** (283 vs 147) |
| `sincospi` | 1 (`<= 2`) | 99.70% | **1.18x** (704 vs 598) | **1.22x** (719 vs 589) | **1.23x** (721 vs 585) | SLEEF | **3.17x** (235 vs 74) | **2.86x** (311 vs 109) | **2.58x** (328 vs 127) |

> **Note on Linux ARM64 header-inlined SLEEF & NEON baselines:** Both `SwiftSIMDMath` (`@inlinable` / `@inline(__always)`) and `SLEEF 3.9.0` (`sleefinline_advsimd.h`, `-O3`) are fully inlined directly into the benchmark loops with zero dynamic library calls (`0.77x–1.20x` across the 8 `NEON` baselines, `1.25x–8.54x` across the 33 algorithmic `SLEEF` operations, and `0.99x–1.00x` on SLEEF-backed `abs`). `—` indicates pending Linux re-benchmark for `rsqrt`.

### Divergent Multi-Regime Throughput (macOS & Linux ARM64, All 3 Widths)

The `--divergent` suite replaces uniform fast-path sweeps with `256`-vector (`16 KB` per `SIMD8` table, `<= 48 KB` ternary L1D-resident) tables where each lane is independently sampled from a seeded PRNG across multiple numerical regimes (fast-path, large-argument Payne-Hanek/reduction paths, near-singularity/asymptotic branches, and subnormal/special-value lanes), triggering branchless cold-path masking on every `SIMD2`/`SIMD4`/`SIMD8` step.

| Operation | macOS `SIMD2` | macOS `SIMD4` | macOS `SIMD8` | ARM64 Ref | ARM64 `SIMD2` | ARM64 `SIMD4` | ARM64 `SIMD8` |
|---|---:|---:|---:|:---:|---:|---:|---:|
| `exp` | **1.87x** (1064 vs 569) | **1.56x** (1052 vs 674) | **1.61x** (1094 vs 679) | SLEEF | **1.35x** (398 vs 294) | **1.38x** (448 vs 325) | **1.37x** (521 vs 381) |
| `exp2` | **2.02x** (1115 vs 552) | **1.55x** (1102 vs 709) | **1.60x** (1141 vs 714) | SLEEF | **1.25x** (458 vs 367) | **1.26x** (508 vs 403) | **1.30x** (562 vs 432) |
| `exp10` | **1.74x** (991 vs 569) | **1.51x** (992 vs 658) | **1.60x** (1059 vs 664) | SLEEF | **1.35x** (374 vs 276) | **1.31x** (419 vs 319) | **1.32x** (496 vs 376) |
| `expm1` | **1.38x** (912 vs 658) | **1.39x** (915 vs 660) | **1.44x** (967 vs 670) | SLEEF | **2.85x** (354 vs 124) | **2.72x** (394 vs 145) | **3.18x** (470 vs 148) |
| `log` | **1.77x** (889 vs 503) | **1.69x** (897 vs 531) | **1.55x** (845 vs 546) | SLEEF | **2.52x** (310 vs 123) | **2.01x** (312 vs 155) | **1.58x** (305 vs 193) |
| `log2` | **1.54x** (857 vs 555) | **1.49x** (870 vs 586) | **1.36x** (810 vs 595) | SLEEF | **2.65x** (304 vs 115) | **2.07x** (301 vs 145) | **1.63x** (294 vs 181) |
| `log10` | **1.61x** (819 vs 510) | **1.58x** (840 vs 533) | **1.41x** (768 vs 547) | SLEEF | **2.45x** (294 vs 120) | **1.96x** (292 vs 149) | **1.54x** (283 vs 184) |
| `log1p` | **1.40x** (684 vs 489) | **1.36x** (686 vs 504) | **1.26x** (642 vs 508) | SLEEF | **2.20x** (254 vs 115) | **2.16x** (255 vs 118) | **2.04x** (241 vs 119) |
| `sin` | **1.35x** (321 vs 238) | **1.29x** (311 vs 241) | **1.27x** (309 vs 242) | SLEEF | **1.16x** (127 vs 109) | **1.13x** (124 vs 109) | **1.10x** (121 vs 111) |
| `cos` | **1.37x** (322 vs 235) | **1.31x** (313 vs 238) | **1.27x** (305 vs 241) | SLEEF | **1.36x** (125 vs 92) | **1.33x** (122 vs 92) | **1.30x** (120 vs 92) |
| `tan` | **1.30x** (340 vs 262) | **1.20x** (323 vs 269) | **1.18x** (318 vs 271) | SLEEF | **1.72x** (126 vs 73) | **1.68x** (123 vs 73) | **1.65x** (122 vs 74) |
| `asin` | **1.51x** (934 vs 617) | **1.46x** (920 vs 630) | **1.48x** (943 vs 639) | SLEEF | **1.85x** (287 vs 155) | **1.81x** (298 vs 164) | **1.35x** (241 vs 179) |
| `acos` | **1.42x** (813 vs 574) | **1.37x** (812 vs 592) | **1.37x** (816 vs 594) | SLEEF | **2.20x** (267 vs 121) | **2.19x** (284 vs 130) | **1.66x** (237 vs 143) |
| `atan` | **1.60x** (847 vs 529) | **1.52x** (823 vs 542) | **1.33x** (736 vs 551) | SLEEF | **2.93x** (301 vs 103) | **2.29x** (316 vs 138) | **1.82x** (301 vs 166) |
| `sinpi` | **2.29x** (1265 vs 553) | **1.50x** (1267 vs 844) | **1.46x** (1264 vs 864) | SLEEF | **4.68x** (511 vs 109) | **3.87x** (535 vs 138) | **3.49x** (623 vs 178) |
| `cospi` | **2.36x** (1304 vs 553) | **1.50x** (1290 vs 860) | **1.50x** (1299 vs 867) | SLEEF | **4.20x** (480 vs 114) | **3.70x** (519 vs 140) | **3.66x** (641 vs 175) |
| `tanpi` | **1.58x** (887 vs 561) | **1.18x** (875 vs 741) | **1.20x** (904 vs 755) | SLEEF | **4.26x** (315 vs 74) | **3.11x** (338 vs 109) | **2.87x** (371 vs 130) |
| `abs` | **1.00x** (3315 vs 3314) | **0.98x** (5801 vs 5896) | **1.00x** (11449 vs 11473) | SLEEF | **1.00x** (2792 vs 2792) | **1.00x** (5585 vs 5585) | **0.99x** (9114 vs 9238) |
| `cbrt` | **1.24x** (508 vs 409) | **1.29x** (531 vs 412) | **1.17x** (476 vs 408) | SLEEF | **2.60x** (167 vs 64) | **2.24x** (190 vs 85) | **1.57x** (182 vs 116) |
| `rsqrt` | **1.02x** (2810 vs 2745) | **1.01x** (2781 vs 2766) | **1.01x** (2899 vs 2876) | NEON | — | — | — |
| `sign` | **1.01x** (2963 vs 2930) | **1.12x** (5977 vs 5336) | **1.21x** (6555 vs 5415) | NEON | **1.00x** (2792 vs 2792) | **1.19x** (4311 vs 3622) | **1.20x** (4467 vs 3724) |
| `fract` | **1.00x** (3026 vs 3020) | **1.02x** (5820 vs 5730) | **1.00x** (8154 vs 8173) | NEON | **1.00x** (2792 vs 2792) | **0.99x** (5502 vs 5574) | **1.00x** (5585 vs 5585) |
| `sinh` | **1.47x** (825 vs 563) | **1.27x** (817 vs 645) | **1.15x** (755 vs 658) | SLEEF | **2.75x** (319 vs 116) | **2.45x** (314 vs 128) | **2.25x** (302 vs 134) |
| `cosh` | **2.02x** (1112 vs 550) | **1.66x** (1134 vs 685) | **1.55x** (1090 vs 702) | SLEEF | **3.63x** (432 vs 119) | **3.35x** (435 vs 130) | **3.00x** (421 vs 140) |
| `tanh` | **1.55x** (771 vs 497) | **1.50x** (779 vs 518) | **1.30x** (675 vs 518) | SLEEF | **2.54x** (237 vs 94) | **2.70x** (294 vs 109) | **2.60x** (283 vs 109) |
| `asinh` | **1.36x** (243 vs 178) | **1.32x** (237 vs 180) | **1.28x** (236 vs 184) | SLEEF | **2.10x** (78 vs 37) | **1.29x** (77 vs 59) | **0.94x** (78 vs 82) |
| `acosh` | **1.84x** (346 vs 188) | **1.73x** (325 vs 188) | **1.68x** (325 vs 193) | SLEEF | **2.29x** (99 vs 43) | **1.55x** (98 vs 63) | **1.27x** (95 vs 75) |
| `atanh` | **1.83x** (526 vs 287) | **1.87x** (541 vs 290) | **1.74x** (517 vs 297) | SLEEF | **2.51x** (165 vs 65) | **1.62x** (161 vs 100) | **1.42x** (161 vs 113) |
| `erf` | **4.39x** (584 vs 133) | **4.37x** (589 vs 135) | **4.54x** (607 vs 134) | SLEEF | **5.27x** (196 vs 37) | **6.57x** (254 vs 39) | **6.80x** (266 vs 39) |
| `erfc` | **3.32x** (446 vs 134) | **3.50x** (471 vs 135) | **3.80x** (502 vs 132) | SLEEF | **5.75x** (142 vs 25) | **6.98x** (175 vs 25) | **8.22x** (209 vs 25) |
| `tgamma` | **1.55x** (133 vs 86) | **1.55x** (133 vs 86) | **1.54x** (135 vs 88) | SLEEF | **3.47x** (56 vs 16) | **3.38x** (56 vs 17) | **3.39x** (56 vs 17) |
| `lgamma` | **1.41x** (200 vs 142) | **1.32x** (199 vs 151) | **1.40x** (200 vs 143) | SLEEF | **4.25x** (71 vs 17) | **4.20x** (72 vs 17) | **4.22x** (72 vs 17) |
| `pow` | **1.19x** (227 vs 191) | **1.12x** (211 vs 188) | **1.10x** (211 vs 192) | SLEEF | **2.10x** (82 vs 39) | **1.84x** (72 vs 39) | **1.93x** (75 vs 39) |
| `atan2` | **1.46x** (514 vs 351) | **1.30x** (468 vs 361) | **1.43x** (516 vs 362) | SLEEF | **2.64x** (199 vs 75) | **2.10x** (200 vs 95) | **1.90x** (233 vs 123) |
| `hypot` | **2.07x** (1016 vs 491) | **1.32x** (1038 vs 786) | **1.29x** (1011 vs 786) | SLEEF | **4.19x** (461 vs 110) | **3.82x** (449 vs 118) | **2.55x** (400 vs 157) |
| `min` | **1.03x** (3237 vs 3157) | **1.01x** (5874 vs 5820) | **0.95x** (11272 vs 11847) | NEON | **1.00x** (2793 vs 2793) | **1.00x** (5585 vs 5584) | **0.98x** (6462 vs 6570) |
| `max` | **1.02x** (3350 vs 3280) | **1.01x** (5881 vs 5842) | **0.95x** (11303 vs 11918) | NEON | **1.00x** (2793 vs 2793) | **1.00x** (5584 vs 5584) | **0.99x** (6501 vs 6571) |
| `step` | **1.03x** (3268 vs 3181) | **0.98x** (5660 vs 5764) | **1.00x** (10791 vs 10806) | NEON | **1.00x** (2789 vs 2791) | **1.06x** (5583 vs 5249) | **1.00x** (5560 vs 5568) |
| `clamp` | **1.02x** (3102 vs 3032) | **1.03x** (5852 vs 5706) | **1.03x** (7885 vs 7669) | NEON | **1.00x** (2792 vs 2793) | **1.00x** (4468 vs 4468) | **1.00x** (4278 vs 4292) |
| `mix` | **1.03x** (3122 vs 3028) | **1.01x** (5839 vs 5770) | **1.01x** (7749 vs 7645) | NEON | **0.99x** (2727 vs 2743) | **1.02x** (4410 vs 4306) | **1.02x** (4339 vs 4257) |
| `smoothstep` | **1.00x** (2437 vs 2431) | **1.40x** (2980 vs 2136) | **1.39x** (3067 vs 2212) | NEON | **1.05x** (1017 vs 973) | **0.88x** (851 vs 965) | **0.78x** (696 vs 895) |
| `sincos` | **1.67x** (312 vs 186) | **1.65x** (299 vs 181) | **1.55x** (281 vs 181) | SLEEF | **1.19x** (119 vs 100) | **1.15x** (115 vs 99) | **1.08x** (107 vs 100) |
| `sincospi` | **1.18x** (707 vs 598) | **1.22x** (722 vs 590) | **1.23x** (721 vs 588) | SLEEF | **3.17x** (235 vs 74) | **2.86x** (311 vs 109) | **2.58x** (328 vs 127) |

> **Note on divergent Linux ARM64 baselines:** Across all 3 widths, the 8 `NEON` baselines run `0.78x–1.20x`, while the 33 algorithmic header-inlined `SLEEF 3.9.0` operations reach up to `8.22x` (**2.28x** geometric mean). `—` indicates pending Linux re-benchmark for `rsqrt`.

### Linux x86_64 Throughput (Coherent & Divergent, All 43 Ops × All 3 Widths)

| Operation | Ref | Coherent `SIMD2` | Coherent `SIMD4` | Coherent `SIMD8` | Divergent `SIMD2` | Divergent `SIMD4` | Divergent `SIMD8` |
|---|:---:|---:|---:|---:|---:|---:|---:|
| `exp` | SLEEF | **1.32x** (551 vs 416) | **1.82x** (774 vs 425) | **1.73x** (778 vs 449) | **1.08x** (93 vs 87) | **1.30x** (117 vs 91) | **1.29x** (128 vs 99) |
| `exp2` | SLEEF | **1.18x** (576 vs 487) | **1.62x** (802 vs 495) | **1.53x** (766 vs 502) | **1.07x** (96 vs 90) | **1.25x** (123 vs 98) | **1.20x** (125 vs 104) |
| `exp10` | SLEEF | **1.15x** (519 vs 450) | **1.63x** (737 vs 453) | **1.70x** (795 vs 468) | **1.10x** (81 vs 74) | **1.39x** (115 vs 83) | **1.36x** (122 vs 89) |
| `expm1` | SLEEF | **3.20x** (462 vs 144) | **4.21x** (696 vs 165) | **4.46x** (738 vs 166) | **7.61x** (464 vs 61) | **10.92x** (684 vs 63) | **11.49x** (741 vs 64) |
| `log` | SLEEF | **2.06x** (383 vs 185) | **1.91x** (378 vs 198) | **1.85x** (384 vs 208) | **1.26x** (81 vs 64) | **1.16x** (81 vs 70) | **1.16x** (85 vs 73) |
| `log2` | SLEEF | **2.17x** (371 vs 171) | **2.00x** (365 vs 183) | **1.66x** (374 vs 225) | **1.25x** (78 vs 63) | **1.16x** (79 vs 68) | **1.03x** (82 vs 80) |
| `log10` | SLEEF | **2.01x** (359 vs 178) | **1.85x** (354 vs 192) | **1.58x** (359 vs 227) | **1.20x** (75 vs 63) | **1.06x** (77 vs 73) | **0.99x** (81 vs 82) |
| `log1p` | SLEEF | **1.80x** (331 vs 184) | **1.73x** (327 vs 190) | **1.68x** (322 vs 192) | **1.80x** (332 vs 184) | **1.71x** (323 vs 189) | **1.66x** (320 vs 192) |
| `sin` | SLEEF | **1.29x** (385 vs 299) | **1.23x** (376 vs 305) | **1.25x** (385 vs 309) | **1.07x** (179 vs 167) | **1.04x** (174 vs 167) | **1.06x** (178 vs 168) |
| `cos` | SLEEF | **1.38x** (374 vs 271) | **1.33x** (367 vs 276) | **1.35x** (374 vs 277) | **1.11x** (177 vs 159) | **1.07x** (173 vs 161) | **1.09x** (176 vs 162) |
| `tan` | SLEEF | **2.22x** (373 vs 168) | **2.15x** (366 vs 170) | **2.17x** (371 vs 171) | **1.76x** (175 vs 99) | **1.69x** (167 vs 99) | **1.74x** (174 vs 100) |
| `asin` | SLEEF | **1.75x** (394 vs 225) | **2.44x** (594 vs 243) | **2.43x** (604 vs 249) | **1.76x** (394 vs 224) | **2.37x** (575 vs 243) | **2.43x** (606 vs 249) |
| `acos` | SLEEF | **1.98x** (339 vs 171) | **2.85x** (535 vs 188) | **2.63x** (541 vs 206) | **1.90x** (325 vs 171) | **2.80x** (525 vs 187) | **2.62x** (541 vs 206) |
| `atan` | SLEEF | **2.08x** (372 vs 179) | **3.78x** (729 vs 193) | **2.49x** (493 vs 198) | **2.09x** (373 vs 178) | **3.68x** (707 vs 192) | **2.50x** (492 vs 197) |
| `sinpi` | SLEEF | **3.38x** (526 vs 155) | **5.11x** (838 vs 164) | **5.10x** (851 vs 167) | **3.37x** (526 vs 156) | **5.00x** (819 vs 164) | **5.16x** (862 vs 167) |
| `cospi` | SLEEF | **3.46x** (534 vs 154) | **5.21x** (839 vs 161) | **5.23x** (858 vs 164) | **3.45x** (531 vs 154) | **5.07x** (817 vs 161) | **5.28x** (861 vs 163) |
| `tanpi` | SLEEF | **2.53x** (317 vs 126) | **4.09x** (556 vs 136) | **4.18x** (580 vs 139) | **2.56x** (320 vs 125) | **4.01x** (544 vs 136) | **4.20x** (581 vs 139) |
| `abs` | SLEEF | **1.00x** (3755 vs 3748) | **1.00x** (7508 vs 7507) | **1.41x** (14135 vs 10036) | **1.00x** (3774 vs 3755) | **1.00x** (7482 vs 7509) | **1.41x** (14140 vs 10033) |
| `cbrt` | SLEEF | **1.82x** (185 vs 102) | **2.26x** (255 vs 112) | **2.45x** (279 vs 114) | **1.71x** (57 vs 33) | **2.10x** (78 vs 37) | **2.22x** (83 vs 37) |
| `rsqrt` | AVX2 | — | — | — | — | — | — |
| `sign` | AVX2 | **1.00x** (3084 vs 3069) | **2.02x** (6165 vs 3056) | **1.96x** (6060 vs 3092) | **1.01x** (3092 vs 3071) | **1.99x** (6122 vs 3077) | **1.96x** (6076 vs 3096) |
| `fract` | AVX2 | **3.00x** (3754 vs 1250) | **3.79x** (4901 vs 1292) | **3.95x** (5227 vs 1323) | **3.01x** (3772 vs 1253) | **4.02x** (5166 vs 1286) | **3.98x** (5236 vs 1317) |
| `sinh` | SLEEF | **2.48x** (367 vs 148) | **2.31x** (365 vs 158) | **2.28x** (370 vs 163) | **2.49x** (369 vs 148) | **2.24x** (355 vs 158) | **2.28x** (370 vs 162) |
| `cosh` | SLEEF | **4.05x** (602 vs 149) | **3.66x** (587 vs 161) | **3.62x** (597 vs 165) | **4.07x** (607 vs 149) | **3.53x** (566 vs 160) | **3.62x** (601 vs 166) |
| `tanh` | SLEEF | **2.71x** (325 vs 120) | **3.30x** (422 vs 128) | **3.32x** (438 vs 132) | **3.04x** (323 vs 106) | **4.01x** (415 vs 104) | **3.89x** (444 vs 114) |
| `asinh` | SLEEF | **3.29x** (191 vs 58) | **2.32x** (166 vs 71) | **2.53x** (178 vs 70) | **2.17x** (126 vs 58) | **1.71x** (122 vs 71) | **1.79x** (127 vs 71) |
| `acosh` | SLEEF | **2.12x** (152 vs 72) | **1.77x** (151 vs 85) | **1.81x** (153 vs 85) | **1.97x** (141 vs 72) | **1.60x** (137 vs 86) | **1.64x** (140 vs 85) |
| `atanh` | SLEEF | **2.18x** (236 vs 108) | **1.98x** (236 vs 120) | **1.94x** (236 vs 121) | **2.19x** (238 vs 109) | **1.95x** (234 vs 120) | **1.93x** (235 vs 122) |
| `erf` | SLEEF | **5.04x** (285 vs 57) | **4.67x** (379 vs 81) | **4.26x** (348 vs 82) | **4.69x** (287 vs 61) | **5.87x** (370 vs 63) | **5.57x** (350 vs 63) |
| `erfc` | SLEEF | **7.70x** (239 vs 31) | **11.77x** (368 vs 31) | **12.83x** (402 vs 31) | **7.90x** (230 vs 29) | **11.64x** (341 vs 29) | **12.43x** (369 vs 30) |
| `tgamma` | SLEEF | **11.53x** (268 vs 23) | **9.63x** (227 vs 24) | **4.17x** (99 vs 24) | **3.88x** (83 vs 21) | **3.79x** (81 vs 21) | **3.82x** (82 vs 22) |
| `lgamma` | SLEEF | **5.07x** (125 vs 25) | **6.67x** (164 vs 25) | **6.84x** (169 vs 25) | **4.92x** (109 vs 22) | **4.78x** (107 vs 22) | **4.78x** (107 vs 22) |
| `pow` | SLEEF | **2.97x** (173 vs 58) | **2.85x** (168 vs 59) | **2.91x** (173 vs 59) | **1.69x** (65 vs 38) | **1.61x** (62 vs 39) | **1.63x** (65 vs 40) |
| `atan2` | SLEEF | **1.69x** (184 vs 109) | **1.67x** (198 vs 119) | **1.66x** (204 vs 123) | **2.42x** (57 vs 23) | **2.60x** (60 vs 23) | **2.46x** (56 vs 23) |
| `hypot` | SLEEF | **5.88x** (899 vs 153) | **4.83x** (845 vs 175) | **5.04x** (877 vs 174) | **2.90x** (443 vs 153) | **2.50x** (436 vs 175) | **2.45x** (428 vs 175) |
| `min` | AVX2 | **1.02x** (1835 vs 1792) | **1.96x** (3488 vs 1781) | **2.00x** (3566 vs 1780) | **1.02x** (1830 vs 1788) | **1.97x** (3505 vs 1783) | **2.01x** (3590 vs 1790) |
| `max` | AVX2 | **1.03x** (1828 vs 1779) | **1.98x** (3511 vs 1776) | **2.00x** (3567 vs 1783) | **1.03x** (1830 vs 1781) | **1.98x** (3516 vs 1778) | **2.00x** (3587 vs 1791) |
| `step` | AVX2 | **1.00x** (3768 vs 3772) | **1.17x** (7511 vs 6441) | **1.58x** (11404 vs 7209) | **1.00x** (3742 vs 3747) | **1.17x** (7509 vs 6438) | **1.66x** (11465 vs 6891) |
| `clamp` | AVX2 | **1.00x** (856 vs 857) | **1.32x** (1170 vs 886) | **1.34x** (1201 vs 896) | **1.00x** (856 vs 856) | **1.31x** (1169 vs 889) | **1.34x** (1204 vs 899) |
| `mix` | AVX2 | **1.00x** (3755 vs 3756) | **1.42x** (7109 vs 5013) | **1.64x** (8260 vs 5025) | **1.00x** (3755 vs 3755) | **1.49x** (7389 vs 4968) | **1.42x** (7063 vs 4975) |
| `smoothstep` | AVX2 | **2.47x** (1332 vs 540) | **2.83x** (1599 vs 564) | **2.64x** (1556 vs 589) | **2.47x** (1333 vs 541) | **2.82x** (1597 vs 565) | **2.66x** (1576 vs 593) |
| `sincos` | SLEEF | **1.38x** (318 vs 231) | **1.33x** (309 vs 233) | **1.34x** (317 vs 236) | **1.20x** (164 vs 137) | **1.15x** (157 vs 137) | **1.18x** (165 vs 140) |
| `sincospi` | SLEEF | **1.87x** (238 vs 127) | **3.12x** (420 vs 135) | **2.85x** (399 vs 140) | **1.87x** (238 vs 127) | **2.97x** (401 vs 135) | **2.87x** (404 vs 141) |

> **Platform & baseline note (`x86_64`):** `SwiftSIMDMath` is an ARM64-first library whose algorithms, lookup tables, and 128-bit `SIMD2<Double>` kernels are hand-tuned for ARM64 and run natively on `x86_64` as a portability side effect of using pure Swift Standard Library primitives (no `x86_64`-specific micro-optimizations or 256-bit AVX2 / 512-bit AVX-512 kernel rewrites are planned). Accordingly, `x86_64` throughput numbers should be taken with a grain of salt: the Linux/Windows `x86_64` benchmark bridge evaluates header-inlined 128-bit `sleefinline_avx2128.h` (`d2` / `__m128d`) lanes unrolled 2×/4× rather than native 256-bit `avx2` (`d4`) or 512-bit `avx512f` (`d8`), and ratios vary across Intel vs. AMD microarchitectures (e.g., faster hardware subnormals on AMD EPYC expose `x86_64` lowering overhead on `SIMD2` `exp`/`exp2` divergent sweeps). Correctness (`<= 2 ULP` exhaustive MPFR certification and strict IEEE-754 parity) is enforced identically on every architecture, while `./scripts/check-test.sh` and GitHub Actions CI enforce the strict `0.90x` default gate on coherent sweeps across all platforms and on `--divergent` for ARM64 (macOS, Linux, and Windows), setting `x86_64` (Linux & Windows) `--divergent` to `--min-ratio 0.50` because divergent `x86_64` cold/subnormal paths are not optimized for `x86_64`. `—` indicates pending Linux re-benchmark for `rsqrt`.

## Verification & Testing

### Zero-Dependency Test Suite

```bash
swift test -c release
```

Includes:
- **Catalog Coverage Guard:** Verifies every `public` operation in `Sources/SwiftSIMDMath` is registered across all exhaustive enums and exposes every `SIMDVectorWidth` (`SIMD2`, `SIMD4`, `SIMD8`).
- **IEEE-754 Special-Value Matrices & Mixed-Lane Isolation:** Exhaustive Cartesian special-value matrices (`qNaN`, `sNaN`, `±∞`, `±0`, subnormals, poles) and mixed-lane poison isolation across `Double`, `SIMD2`, `SIMD4`, and `SIMD8`.
- **Mathematical Properties & Algebraic Identities:** Monotonicity across regime splits, exact odd/even parity, commutativity, Pythagorean `sin²+cos²=1`, clamp bounds/idempotence, and exact algebraic identities.
- **MPFR Golden Corpus Regression:** Replays GNU MPFR-certified exact 64-bit reference vectors (every op's curated domain anchors plus up to 8 distinct-regime worst-ULP inputs discovered during exhaustive certification) without requiring MPFR at test time.
- **Test-Harness Self-Tests:** Unit tests for the IEEE-754 matchers, source catalog parser, and metadata catalogs.

### Developer Setup (`scripts/setup.sh`)

Consuming `SwiftSIMDMath` via SwiftPM requires **zero** setup or system libraries. For contributors developing or running the full MPFR audit and lint hooks locally, run:

```bash
./scripts/setup.sh
```

This configures `git config core.hooksPath .githooks` and installs any missing developer tools (`pkg-config`, `gmp`, `mpfr`, plus header-inlined `SLEEF 3.9.0` at `/usr/local/include/sleefinline_advsimd.h` on Linux ARM64 or `/usr/local/include/sleefinline_avx2128.h` on Linux `x86_64`, and `swiftlint` / `periphery` on macOS). On Windows (Git Bash inside a Visual Studio Developer environment), `./scripts/setup.sh` installs prebuilt MSYS2 Clang-UCRT `gmp`/`mpfr` and builds header-inlined `SLEEF 3.9.0` (`sleefinline_advsimd.h` on ARM64 or `sleefinline_avx2128.h` on `x86_64`) into `C:\swift-simd-math-deps` (overridable via `SWIFT_SIMD_MATH_DEPS_DIR`). Both the git hooks and GitHub Actions CI delegate to `./scripts/check-build.sh` and `./scripts/check-test.sh`.

### Optional GNU MPFR Certification Tool (`Tools/SIMDAudit`)

After running `./scripts/setup.sh` (or installing `gmp`, `mpfr`, and `pkg-config` manually):

```bash
# Run MPFR tool unit tests
swift test -c release --package-path Tools/SIMDAudit

# Quick certification (10,000 samples/op, ~0.5 s — also run by pre-push hook)
swift run -c release --package-path Tools/SIMDAudit SIMDAudit --quick

# Full certification (100,000 samples/op, ~4.7 s)
swift run -c release --package-path Tools/SIMDAudit SIMDAudit

# Deep certification (1,000,000 samples/op = 43M+ evals, ~50 s)
swift run -c release --package-path Tools/SIMDAudit SIMDAudit --deep

# Exhaustive certification (10,000,000 samples/op = 437M+ evals, ~1.8 min — also run by CI) + regenerate golden corpus
swift run -c release --package-path Tools/SIMDAudit SIMDAudit \
  --exhaustive --emit-golden Tests/SwiftSIMDMathTests

# Custom sample budget
swift run -c release --package-path Tools/SIMDAudit SIMDAudit --samples 500000
```

Every 8-lane sample batch evaluates and cross-checks `SIMD2<Double>`, `SIMD4<Double>`, and `SIMD8<Double>` for bit-exact parity (`wErr: 0`). Passing `--emit-golden Tests/SwiftSIMDMathTests` writes every operation's curated `goldenAnchors` plus up to 8 distinct-regime worst-ULP inputs discovered during the sweep as exact 64-bit IEEE-754 hex bit patterns, automatically partitioning generated files to stay within strict lint limits and cleaning stale slices.

### Standalone Benchmark Tool (`Tools/SIMDBench`)

`Tools/SIMDBench` always benchmarks and gates all **129 entrypoints** (all 43 operations across `SIMD2<Double>`, `SIMD4<Double>`, and `SIMD8<Double>`) head-to-head against Apple `<simd/simd.h>` on macOS ARM64 (zero external dependencies), against header-inlined `SLEEF 3.9.0` (`sleefinline_advsimd.h`, `-O3`) + ARM64 NEON intrinsics on Linux/Windows ARM64, and against header-inlined 128-bit `SLEEF 3.9.0` (`sleefinline_avx2128.h` `d2`, `-O3 -mavx2 -mfma`) + 128-bit AVX2 intrinsics on Linux/Windows `x86_64` (via `./scripts/setup.sh`), enforcing a `0.90x` default gate (used by `./scripts/check-test.sh` and CI on macOS, Linux, and Windows ARM64, while Linux/Windows `x86_64` passes `--min-ratio 0.50` on `--divergent` and keeps `0.90x` on coherent) while verifying single-vector ULP and accumulator parity:

```bash
# Run SIMDBench coverage, 43-op baseline parity, and fault-injection unit tests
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
