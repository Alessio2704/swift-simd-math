#ifndef SLEEF_BENCH_BRIDGE_H
#define SLEEF_BENCH_BRIDGE_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

// MARK: - Unary (31)

void sleef_bench_exp(int64_t iters, const double *init8, double *out8);
void sleef_bench_exp2(int64_t iters, const double *init8, double *out8);
void sleef_bench_exp10(int64_t iters, const double *init8, double *out8);
void sleef_bench_expm1(int64_t iters, const double *init8, double *out8);
void sleef_bench_log(int64_t iters, const double *init8, double *out8);
void sleef_bench_log2(int64_t iters, const double *init8, double *out8);
void sleef_bench_log10(int64_t iters, const double *init8, double *out8);
void sleef_bench_log1p(int64_t iters, const double *init8, double *out8);
void sleef_bench_sin(int64_t iters, const double *init8, double *out8);
void sleef_bench_cos(int64_t iters, const double *init8, double *out8);
void sleef_bench_tan(int64_t iters, const double *init8, double *out8);
void sleef_bench_asin(int64_t iters, const double *init8, double *out8);
void sleef_bench_acos(int64_t iters, const double *init8, double *out8);
void sleef_bench_atan(int64_t iters, const double *init8, double *out8);
void sleef_bench_sinpi(int64_t iters, const double *init8, double *out8);
void sleef_bench_cospi(int64_t iters, const double *init8, double *out8);
void sleef_bench_tanpi(int64_t iters, const double *init8, double *out8);
void sleef_bench_abs(int64_t iters, const double *init8, double *out8);
void sleef_bench_cbrt(int64_t iters, const double *init8, double *out8);
void sleef_bench_sign(int64_t iters, const double *init8, double *out8);
void sleef_bench_fract(int64_t iters, const double *init8, double *out8);
void sleef_bench_sinh(int64_t iters, const double *init8, double *out8);
void sleef_bench_cosh(int64_t iters, const double *init8, double *out8);
void sleef_bench_tanh(int64_t iters, const double *init8, double *out8);
void sleef_bench_asinh(int64_t iters, const double *init8, double *out8);
void sleef_bench_acosh(int64_t iters, const double *init8, double *out8);
void sleef_bench_atanh(int64_t iters, const double *init8, double *out8);
void sleef_bench_erf(int64_t iters, const double *init8, double *out8);
void sleef_bench_erfc(int64_t iters, const double *init8, double *out8);
void sleef_bench_tgamma(int64_t iters, const double *init8, double *out8);
void sleef_bench_lgamma(int64_t iters, const double *init8, double *out8);

// MARK: - Binary (6)

void sleef_bench_pow(int64_t iters, const double *init8, const double *b8, double *out8);
void sleef_bench_atan2(int64_t iters, const double *init8, const double *b8, double *out8);
void sleef_bench_hypot(int64_t iters, const double *init8, const double *b8, double *out8);
void sleef_bench_min(int64_t iters, const double *init8, const double *b8, double *out8);
void sleef_bench_max(int64_t iters, const double *init8, const double *b8, double *out8);
void sleef_bench_step(int64_t iters, const double *init8, const double *b8, double *out8);

// MARK: - Ternary (3)

void sleef_bench_clamp(int64_t iters, const double *init8, const double *b8, const double *c8, double *out8);
void sleef_bench_mix(int64_t iters, const double *init8, const double *b8, const double *c8, double *out8);
void sleef_bench_smoothstep(int64_t iters, const double *init8, const double *b8, const double *c8, double *out8);

// MARK: - Dual-Unary (2)

void sleef_bench_sincos(int64_t iters, const double *init8, double *out8);
void sleef_bench_sincospi(int64_t iters, const double *init8, double *out8);

#ifdef __cplusplus
}
#endif

#endif
