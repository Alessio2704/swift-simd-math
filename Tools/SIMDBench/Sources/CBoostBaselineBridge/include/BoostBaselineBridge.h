#ifndef SIMD_BENCH_BOOST_BASELINE_BRIDGE_H
#define SIMD_BENCH_BOOST_BASELINE_BRIDGE_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

// MARK: - Ring-Buffer Unary (2)

void bench_boost_buf_erfinv(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);
void bench_boost_buf_erfcinv(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);

// MARK: - Ring-Buffer Binary (5)

void bench_boost_buf_lbeta(
    int64_t lanes, int64_t iters, int64_t mask, const double *aTable, const double *bTable, double *outV);
void bench_boost_buf_gamma_p(
    int64_t lanes, int64_t iters, int64_t mask, const double *aTable, const double *bTable, double *outV);
void bench_boost_buf_gamma_q(
    int64_t lanes, int64_t iters, int64_t mask, const double *aTable, const double *bTable, double *outV);
void bench_boost_buf_gamma_p_inv(
    int64_t lanes, int64_t iters, int64_t mask, const double *aTable, const double *bTable, double *outV);
void bench_boost_buf_gamma_q_inv(
    int64_t lanes, int64_t iters, int64_t mask, const double *aTable, const double *bTable, double *outV);

// MARK: - Ring-Buffer Ternary (2)

void bench_boost_buf_ibeta(
    int64_t lanes, int64_t iters, int64_t mask,
    const double *aTable, const double *bTable, const double *cTable, double *outV);
void bench_boost_buf_ibeta_inv(
    int64_t lanes, int64_t iters, int64_t mask,
    const double *aTable, const double *bTable, const double *cTable, double *outV);

#ifdef __cplusplus
}
#endif

#endif
