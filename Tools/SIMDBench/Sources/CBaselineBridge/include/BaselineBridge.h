#ifndef SIMD_BENCH_BASELINE_BRIDGE_H
#define SIMD_BENCH_BASELINE_BRIDGE_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

// MARK: - Ring-Buffer Unary (31)

void bench_baseline_buf_exp(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_exp2(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_exp10(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_expm1(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_log(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_log2(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_log10(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_log1p(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_sin(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_cos(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_tan(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_asin(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_acos(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_atan(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_sinpi(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_cospi(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_tanpi(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_abs(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_cbrt(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_sign(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_fract(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_sinh(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_cosh(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_tanh(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_asinh(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_acosh(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_atanh(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_erf(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_erfc(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_tgamma(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_baseline_buf_lgamma(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);

// MARK: - Ring-Buffer Binary (8)

void bench_baseline_buf_pow(
    int64_t lanes, int64_t iters, int64_t mask, const double *aTable, const double *bTable, double *outV);
void bench_baseline_buf_atan2(
    int64_t lanes, int64_t iters, int64_t mask, const double *aTable, const double *bTable, double *outV);
void bench_baseline_buf_hypot(
    int64_t lanes, int64_t iters, int64_t mask, const double *aTable, const double *bTable, double *outV);
void bench_baseline_buf_min(
    int64_t lanes, int64_t iters, int64_t mask, const double *aTable, const double *bTable, double *outV);
void bench_baseline_buf_max(
    int64_t lanes, int64_t iters, int64_t mask, const double *aTable, const double *bTable, double *outV);
void bench_baseline_buf_minimum(
    int64_t lanes, int64_t iters, int64_t mask, const double *aTable, const double *bTable, double *outV);
void bench_baseline_buf_maximum(
    int64_t lanes, int64_t iters, int64_t mask, const double *aTable, const double *bTable, double *outV);
void bench_baseline_buf_step(
    int64_t lanes, int64_t iters, int64_t mask, const double *aTable, const double *bTable, double *outV);

// MARK: - Ring-Buffer Ternary (4)

void bench_baseline_buf_clamp(
    int64_t lanes, int64_t iters, int64_t mask,
    const double *aTable, const double *bTable, const double *cTable, double *outV);
void bench_baseline_buf_clampPropagating(
    int64_t lanes, int64_t iters, int64_t mask,
    const double *aTable, const double *bTable, const double *cTable, double *outV);
void bench_baseline_buf_mix(
    int64_t lanes, int64_t iters, int64_t mask,
    const double *aTable, const double *bTable, const double *cTable, double *outV);
void bench_baseline_buf_smoothstep(
    int64_t lanes, int64_t iters, int64_t mask,
    const double *aTable, const double *bTable, const double *cTable, double *outV);

// MARK: - Ring-Buffer Dual-Unary (2)

void bench_baseline_buf_sincos(
    int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outFirst, double *outSecond);
void bench_baseline_buf_sincospi(
    int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outFirst, double *outSecond);

#ifdef __cplusplus
}
#endif

#endif
