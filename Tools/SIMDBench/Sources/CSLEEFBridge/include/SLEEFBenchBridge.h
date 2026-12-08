#ifndef SLEEF_BENCH_BRIDGE_H
#define SLEEF_BENCH_BRIDGE_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

// MARK: - Unary (31)

void sleef_bench_exp(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_exp2(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_exp10(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_expm1(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_log(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_log2(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_log10(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_log1p(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_sin(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_cos(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_tan(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_asin(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_acos(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_atan(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_sinpi(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_cospi(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_tanpi(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_abs(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_cbrt(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_sign(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_fract(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_sinh(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_cosh(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_tanh(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_asinh(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_acosh(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_atanh(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_erf(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_erfc(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_tgamma(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_lgamma(int64_t lanes, int64_t iters, const double *initV, double *outV);

// MARK: - Binary (8)

void sleef_bench_pow(int64_t lanes, int64_t iters, const double *initV, const double *bV, double *outV);
void sleef_bench_atan2(int64_t lanes, int64_t iters, const double *initV, const double *bV, double *outV);
void sleef_bench_hypot(int64_t lanes, int64_t iters, const double *initV, const double *bV, double *outV);
void sleef_bench_min(int64_t lanes, int64_t iters, const double *initV, const double *bV, double *outV);
void sleef_bench_max(int64_t lanes, int64_t iters, const double *initV, const double *bV, double *outV);
void sleef_bench_minimum(int64_t lanes, int64_t iters, const double *initV, const double *bV, double *outV);
void sleef_bench_maximum(int64_t lanes, int64_t iters, const double *initV, const double *bV, double *outV);
void sleef_bench_step(int64_t lanes, int64_t iters, const double *initV, const double *bV, double *outV);

// MARK: - Ternary (4)

void sleef_bench_clamp(
    int64_t lanes, int64_t iters, const double *initV, const double *bV, const double *cV, double *outV);
void sleef_bench_clampPropagating(
    int64_t lanes, int64_t iters, const double *initV, const double *bV, const double *cV, double *outV);
void sleef_bench_mix(
    int64_t lanes, int64_t iters, const double *initV, const double *bV, const double *cV, double *outV);
void sleef_bench_smoothstep(
    int64_t lanes, int64_t iters, const double *initV, const double *bV, const double *cV, double *outV);

// MARK: - Dual-Unary (2)

void sleef_bench_sincos(int64_t lanes, int64_t iters, const double *initV, double *outV);
void sleef_bench_sincospi(int64_t lanes, int64_t iters, const double *initV, double *outV);

// MARK: - Divergent Ring-Buffer Unary (31)

void sleef_bench_buf_exp(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_exp2(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_exp10(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_expm1(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_log(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_log2(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_log10(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_log1p(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_sin(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_cos(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_tan(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_asin(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_acos(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_atan(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_sinpi(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_cospi(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_tanpi(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_abs(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_cbrt(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_sign(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_fract(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_sinh(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_cosh(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_tanh(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_asinh(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_acosh(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_atanh(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_erf(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_erfc(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_tgamma(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_lgamma(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);

// MARK: - Divergent Ring-Buffer Binary (8)

void sleef_bench_buf_pow(
    int64_t lanes, int64_t iters, int64_t mask, const double *aTable, const double *bTable, double *outV);
void sleef_bench_buf_atan2(
    int64_t lanes, int64_t iters, int64_t mask, const double *aTable, const double *bTable, double *outV);
void sleef_bench_buf_hypot(
    int64_t lanes, int64_t iters, int64_t mask, const double *aTable, const double *bTable, double *outV);
void sleef_bench_buf_min(
    int64_t lanes, int64_t iters, int64_t mask, const double *aTable, const double *bTable, double *outV);
void sleef_bench_buf_max(
    int64_t lanes, int64_t iters, int64_t mask, const double *aTable, const double *bTable, double *outV);
void sleef_bench_buf_minimum(
    int64_t lanes, int64_t iters, int64_t mask, const double *aTable, const double *bTable, double *outV);
void sleef_bench_buf_maximum(
    int64_t lanes, int64_t iters, int64_t mask, const double *aTable, const double *bTable, double *outV);
void sleef_bench_buf_step(
    int64_t lanes, int64_t iters, int64_t mask, const double *aTable, const double *bTable, double *outV);

// MARK: - Divergent Ring-Buffer Ternary (4)

void sleef_bench_buf_clamp(
    int64_t lanes, int64_t iters, int64_t mask,
    const double *aTable, const double *bTable, const double *cTable, double *outV);
void sleef_bench_buf_clampPropagating(
    int64_t lanes, int64_t iters, int64_t mask,
    const double *aTable, const double *bTable, const double *cTable, double *outV);
void sleef_bench_buf_mix(
    int64_t lanes, int64_t iters, int64_t mask,
    const double *aTable, const double *bTable, const double *cTable, double *outV);
void sleef_bench_buf_smoothstep(
    int64_t lanes, int64_t iters, int64_t mask,
    const double *aTable, const double *bTable, const double *cTable, double *outV);

// MARK: - Divergent Ring-Buffer Dual-Unary (2)

void sleef_bench_buf_sincos(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void sleef_bench_buf_sincospi(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);

#ifdef __cplusplus
}
#endif

#endif
