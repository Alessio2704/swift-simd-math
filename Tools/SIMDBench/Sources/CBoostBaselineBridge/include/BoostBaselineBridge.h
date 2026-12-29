#ifndef SIMD_BENCH_BOOST_BASELINE_BRIDGE_H
#define SIMD_BENCH_BOOST_BASELINE_BRIDGE_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

// MARK: - Ring-Buffer Unary (1)

void bench_boost_buf_erfinv(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV);

#ifdef __cplusplus
}
#endif

#endif
