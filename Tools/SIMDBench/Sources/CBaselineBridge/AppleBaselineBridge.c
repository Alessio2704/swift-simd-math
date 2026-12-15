#if defined(__APPLE__)

#include "BaselineBridge.h"
#include <stdint.h>
#include <string.h>

#if defined(__aarch64__) || defined(__arm64__)
#include <simd/simd.h>

static inline simd_double2 apple_load_d2(const double *p) {
    simd_double2 v;
    memcpy(&v, p, sizeof(v));
    return v;
}

static inline void apple_store_d2(double *p, simd_double2 v) {
    memcpy(p, &v, sizeof(v));
}

typedef struct {
    simd_double2 first;
    simd_double2 second;
} apple_d2_pair;

static inline simd_double2 apple_step_d2(simd_double2 x, simd_double2 edge) {
    return simd_step(edge, x);
}

static inline simd_double2 apple_smoothstep_d2(simd_double2 x, simd_double2 edge0, simd_double2 edge1) {
    return simd_smoothstep(edge0, edge1, x);
}

static inline apple_d2_pair apple_sincos_d2(simd_double2 x) {
    apple_d2_pair out;
    sincos(x, &out.first, &out.second);
    return out;
}

static inline apple_d2_pair apple_sincospi_d2(simd_double2 x) {
    apple_d2_pair out;
    sincospi(x, &out.first, &out.second);
    return out;
}

#define DEFINE_APPLE_UNARY_BUF(NAME, FN)                                   \
    void bench_baseline_buf_##NAME(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV) { \
        if (lanes == 2) {                                                  \
            simd_double2 a0 = (simd_double2){0.0, 0.0};                    \
            for (int64_t i = 0; i < iters; ++i) {                          \
                const double *p = table + ((i & mask) * 2);                \
                a0 += FN(apple_load_d2(p + 0));                            \
            }                                                              \
            apple_store_d2(outV + 0, a0);                                  \
            return;                                                        \
        }                                                                  \
        if (lanes == 4) {                                                  \
            simd_double2 a0 = (simd_double2){0.0, 0.0};                    \
            simd_double2 a1 = (simd_double2){0.0, 0.0};                    \
            for (int64_t i = 0; i < iters; ++i) {                          \
                const double *p = table + ((i & mask) * 4);                \
                a0 += FN(apple_load_d2(p + 0));                            \
                a1 += FN(apple_load_d2(p + 2));                            \
            }                                                              \
            apple_store_d2(outV + 0, a0);                                  \
            apple_store_d2(outV + 2, a1);                                  \
            return;                                                        \
        }                                                                  \
        simd_double2 a0 = (simd_double2){0.0, 0.0};                        \
        simd_double2 a1 = (simd_double2){0.0, 0.0};                        \
        simd_double2 a2 = (simd_double2){0.0, 0.0};                        \
        simd_double2 a3 = (simd_double2){0.0, 0.0};                        \
        for (int64_t i = 0; i < iters; ++i) {                              \
            const double *p = table + ((i & mask) * 8);                    \
            a0 += FN(apple_load_d2(p + 0));                                \
            a1 += FN(apple_load_d2(p + 2));                                \
            a2 += FN(apple_load_d2(p + 4));                                \
            a3 += FN(apple_load_d2(p + 6));                                \
        }                                                                  \
        apple_store_d2(outV + 0, a0);                                      \
        apple_store_d2(outV + 2, a1);                                      \
        apple_store_d2(outV + 4, a2);                                      \
        apple_store_d2(outV + 6, a3);                                      \
    }

#define DEFINE_APPLE_BINARY_BUF(NAME, FN)                                  \
    void bench_baseline_buf_##NAME(                                        \
        int64_t lanes, int64_t iters, int64_t mask, const double *aTable, const double *bTable, double *outV \
    ) {                                                                    \
        if (lanes == 2) {                                                  \
            simd_double2 a0 = (simd_double2){0.0, 0.0};                    \
            for (int64_t i = 0; i < iters; ++i) {                          \
                int64_t off = (i & mask) * 2;                              \
                a0 += FN(apple_load_d2(aTable + off), apple_load_d2(bTable + off)); \
            }                                                              \
            apple_store_d2(outV + 0, a0);                                  \
            return;                                                        \
        }                                                                  \
        if (lanes == 4) {                                                  \
            simd_double2 a0 = (simd_double2){0.0, 0.0};                    \
            simd_double2 a1 = (simd_double2){0.0, 0.0};                    \
            for (int64_t i = 0; i < iters; ++i) {                          \
                int64_t off = (i & mask) * 4;                              \
                const double *pa = aTable + off, *pb = bTable + off;       \
                a0 += FN(apple_load_d2(pa + 0), apple_load_d2(pb + 0));    \
                a1 += FN(apple_load_d2(pa + 2), apple_load_d2(pb + 2));    \
            }                                                              \
            apple_store_d2(outV + 0, a0);                                  \
            apple_store_d2(outV + 2, a1);                                  \
            return;                                                        \
        }                                                                  \
        simd_double2 a0 = (simd_double2){0.0, 0.0};                        \
        simd_double2 a1 = (simd_double2){0.0, 0.0};                        \
        simd_double2 a2 = (simd_double2){0.0, 0.0};                        \
        simd_double2 a3 = (simd_double2){0.0, 0.0};                        \
        for (int64_t i = 0; i < iters; ++i) {                              \
            int64_t off = (i & mask) * 8;                                  \
            const double *pa = aTable + off;                               \
            const double *pb = bTable + off;                               \
            a0 += FN(apple_load_d2(pa + 0), apple_load_d2(pb + 0));        \
            a1 += FN(apple_load_d2(pa + 2), apple_load_d2(pb + 2));        \
            a2 += FN(apple_load_d2(pa + 4), apple_load_d2(pb + 4));        \
            a3 += FN(apple_load_d2(pa + 6), apple_load_d2(pb + 6));        \
        }                                                                  \
        apple_store_d2(outV + 0, a0);                                      \
        apple_store_d2(outV + 2, a1);                                      \
        apple_store_d2(outV + 4, a2);                                      \
        apple_store_d2(outV + 6, a3);                                      \
    }

#define DEFINE_APPLE_TERNARY_BUF(NAME, FN)                                 \
    void bench_baseline_buf_##NAME(                                        \
        int64_t lanes, int64_t iters, int64_t mask,                        \
        const double *aTable, const double *bTable, const double *cTable, double *outV \
    ) {                                                                    \
        if (lanes == 2) {                                                  \
            simd_double2 a0 = (simd_double2){0.0, 0.0};                    \
            for (int64_t i = 0; i < iters; ++i) {                          \
                int64_t off = (i & mask) * 2;                              \
                a0 += FN(apple_load_d2(aTable + off), apple_load_d2(bTable + off), apple_load_d2(cTable + off)); \
            }                                                              \
            apple_store_d2(outV + 0, a0);                                  \
            return;                                                        \
        }                                                                  \
        if (lanes == 4) {                                                  \
            simd_double2 a0 = (simd_double2){0.0, 0.0};                    \
            simd_double2 a1 = (simd_double2){0.0, 0.0};                    \
            for (int64_t i = 0; i < iters; ++i) {                          \
                int64_t off = (i & mask) * 4;                              \
                const double *pa = aTable + off, *pb = bTable + off, *pc = cTable + off; \
                a0 += FN(apple_load_d2(pa + 0), apple_load_d2(pb + 0), apple_load_d2(pc + 0)); \
                a1 += FN(apple_load_d2(pa + 2), apple_load_d2(pb + 2), apple_load_d2(pc + 2)); \
            }                                                              \
            apple_store_d2(outV + 0, a0);                                  \
            apple_store_d2(outV + 2, a1);                                  \
            return;                                                        \
        }                                                                  \
        simd_double2 a0 = (simd_double2){0.0, 0.0};                        \
        simd_double2 a1 = (simd_double2){0.0, 0.0};                        \
        simd_double2 a2 = (simd_double2){0.0, 0.0};                        \
        simd_double2 a3 = (simd_double2){0.0, 0.0};                        \
        for (int64_t i = 0; i < iters; ++i) {                              \
            int64_t off = (i & mask) * 8;                                  \
            const double *pa = aTable + off;                               \
            const double *pb = bTable + off;                               \
            const double *pc = cTable + off;                               \
            a0 += FN(apple_load_d2(pa + 0), apple_load_d2(pb + 0), apple_load_d2(pc + 0)); \
            a1 += FN(apple_load_d2(pa + 2), apple_load_d2(pb + 2), apple_load_d2(pc + 2)); \
            a2 += FN(apple_load_d2(pa + 4), apple_load_d2(pb + 4), apple_load_d2(pc + 4)); \
            a3 += FN(apple_load_d2(pa + 6), apple_load_d2(pb + 6), apple_load_d2(pc + 6)); \
        }                                                                  \
        apple_store_d2(outV + 0, a0);                                      \
        apple_store_d2(outV + 2, a1);                                      \
        apple_store_d2(outV + 4, a2);                                      \
        apple_store_d2(outV + 6, a3);                                      \
    }

#define DEFINE_APPLE_DUAL_UNARY_BUF(NAME, FN)                              \
    void bench_baseline_buf_##NAME(                                        \
        int64_t lanes, int64_t iters, int64_t mask,                        \
        const double *table, double *outFirst, double *outSecond           \
    ) {                                                                    \
        if (lanes == 2) {                                                  \
            simd_double2 s0 = (simd_double2){0.0, 0.0};                    \
            simd_double2 c0 = (simd_double2){0.0, 0.0};                    \
            for (int64_t i = 0; i < iters; ++i) {                          \
                const double *p = table + ((i & mask) * 2);                \
                apple_d2_pair r0 = FN(apple_load_d2(p + 0));               \
                s0 += r0.first;                                            \
                c0 += r0.second;                                           \
            }                                                              \
            apple_store_d2(outFirst + 0, s0);                              \
            apple_store_d2(outSecond + 0, c0);                             \
            return;                                                        \
        }                                                                  \
        if (lanes == 4) {                                                  \
            simd_double2 s0 = (simd_double2){0.0, 0.0};                    \
            simd_double2 s1 = (simd_double2){0.0, 0.0};                    \
            simd_double2 c0 = (simd_double2){0.0, 0.0};                    \
            simd_double2 c1 = (simd_double2){0.0, 0.0};                    \
            for (int64_t i = 0; i < iters; ++i) {                          \
                const double *p = table + ((i & mask) * 4);                \
                apple_d2_pair r0 = FN(apple_load_d2(p + 0));               \
                apple_d2_pair r1 = FN(apple_load_d2(p + 2));               \
                s0 += r0.first;                                            \
                c0 += r0.second;                                           \
                s1 += r1.first;                                            \
                c1 += r1.second;                                           \
            }                                                              \
            apple_store_d2(outFirst + 0, s0);                              \
            apple_store_d2(outFirst + 2, s1);                              \
            apple_store_d2(outSecond + 0, c0);                             \
            apple_store_d2(outSecond + 2, c1);                             \
            return;                                                        \
        }                                                                  \
        simd_double2 s0 = (simd_double2){0.0, 0.0};                        \
        simd_double2 s1 = (simd_double2){0.0, 0.0};                        \
        simd_double2 s2 = (simd_double2){0.0, 0.0};                        \
        simd_double2 s3 = (simd_double2){0.0, 0.0};                        \
        simd_double2 c0 = (simd_double2){0.0, 0.0};                        \
        simd_double2 c1 = (simd_double2){0.0, 0.0};                        \
        simd_double2 c2 = (simd_double2){0.0, 0.0};                        \
        simd_double2 c3 = (simd_double2){0.0, 0.0};                        \
        for (int64_t i = 0; i < iters; ++i) {                              \
            const double *p = table + ((i & mask) * 8);                    \
            apple_d2_pair r0 = FN(apple_load_d2(p + 0));                   \
            apple_d2_pair r1 = FN(apple_load_d2(p + 2));                   \
            apple_d2_pair r2 = FN(apple_load_d2(p + 4));                   \
            apple_d2_pair r3 = FN(apple_load_d2(p + 6));                   \
            s0 += r0.first;                                                \
            c0 += r0.second;                                               \
            s1 += r1.first;                                                \
            c1 += r1.second;                                               \
            s2 += r2.first;                                                \
            c2 += r2.second;                                               \
            s3 += r3.first;                                                \
            c3 += r3.second;                                               \
        }                                                                  \
        apple_store_d2(outFirst + 0, s0);                                  \
        apple_store_d2(outFirst + 2, s1);                                  \
        apple_store_d2(outFirst + 4, s2);                                  \
        apple_store_d2(outFirst + 6, s3);                                  \
        apple_store_d2(outSecond + 0, c0);                                 \
        apple_store_d2(outSecond + 2, c1);                                 \
        apple_store_d2(outSecond + 4, c2);                                 \
        apple_store_d2(outSecond + 6, c3);                                 \
    }

#else

#define DEFINE_APPLE_UNARY_BUF(NAME, FN)                                   \
    void bench_baseline_buf_##NAME(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV) { \
        (void)iters; (void)mask; (void)table;                              \
        for (int64_t i = 0; i < lanes; ++i) { outV[i] = 0.0; }             \
    }

#define DEFINE_APPLE_BINARY_BUF(NAME, FN)                                  \
    void bench_baseline_buf_##NAME(                                        \
        int64_t lanes, int64_t iters, int64_t mask, const double *aTable, const double *bTable, double *outV \
    ) {                                                                    \
        (void)iters; (void)mask; (void)aTable; (void)bTable;               \
        for (int64_t i = 0; i < lanes; ++i) { outV[i] = 0.0; }             \
    }

#define DEFINE_APPLE_TERNARY_BUF(NAME, FN)                                 \
    void bench_baseline_buf_##NAME(                                        \
        int64_t lanes, int64_t iters, int64_t mask,                        \
        const double *aTable, const double *bTable, const double *cTable, double *outV \
    ) {                                                                    \
        (void)iters; (void)mask; (void)aTable; (void)bTable; (void)cTable; \
        for (int64_t i = 0; i < lanes; ++i) { outV[i] = 0.0; }             \
    }

#define DEFINE_APPLE_DUAL_UNARY_BUF(NAME, FN)                              \
    void bench_baseline_buf_##NAME(                                        \
        int64_t lanes, int64_t iters, int64_t mask,                        \
        const double *table, double *outFirst, double *outSecond           \
    ) {                                                                    \
        (void)iters; (void)mask; (void)table;                              \
        for (int64_t i = 0; i < lanes; ++i) {                              \
            outFirst[i] = 0.0;                                             \
            outSecond[i] = 0.0;                                            \
        }                                                                  \
    }

#endif

DEFINE_APPLE_UNARY_BUF(exp, exp)
DEFINE_APPLE_UNARY_BUF(exp2, exp2)
DEFINE_APPLE_UNARY_BUF(exp10, exp10)
DEFINE_APPLE_UNARY_BUF(expm1, expm1)
DEFINE_APPLE_UNARY_BUF(log, log)
DEFINE_APPLE_UNARY_BUF(log2, log2)
DEFINE_APPLE_UNARY_BUF(log10, log10)
DEFINE_APPLE_UNARY_BUF(log1p, log1p)
DEFINE_APPLE_UNARY_BUF(sin, sin)
DEFINE_APPLE_UNARY_BUF(cos, cos)
DEFINE_APPLE_UNARY_BUF(tan, tan)
DEFINE_APPLE_UNARY_BUF(asin, asin)
DEFINE_APPLE_UNARY_BUF(acos, acos)
DEFINE_APPLE_UNARY_BUF(atan, atan)
DEFINE_APPLE_UNARY_BUF(sinpi, sinpi)
DEFINE_APPLE_UNARY_BUF(cospi, cospi)
DEFINE_APPLE_UNARY_BUF(tanpi, tanpi)
DEFINE_APPLE_UNARY_BUF(abs, simd_abs)
DEFINE_APPLE_UNARY_BUF(cbrt, cbrt)
DEFINE_APPLE_UNARY_BUF(sign, simd_sign)
DEFINE_APPLE_UNARY_BUF(fract, simd_fract)
DEFINE_APPLE_UNARY_BUF(sinh, sinh)
DEFINE_APPLE_UNARY_BUF(cosh, cosh)
DEFINE_APPLE_UNARY_BUF(tanh, tanh)
DEFINE_APPLE_UNARY_BUF(asinh, asinh)
DEFINE_APPLE_UNARY_BUF(acosh, acosh)
DEFINE_APPLE_UNARY_BUF(atanh, atanh)
DEFINE_APPLE_UNARY_BUF(erf, erf)
DEFINE_APPLE_UNARY_BUF(erfc, erfc)
DEFINE_APPLE_UNARY_BUF(tgamma, tgamma)
DEFINE_APPLE_UNARY_BUF(lgamma, lgamma)

DEFINE_APPLE_BINARY_BUF(pow, pow)
DEFINE_APPLE_BINARY_BUF(atan2, atan2)
DEFINE_APPLE_BINARY_BUF(hypot, hypot)
DEFINE_APPLE_BINARY_BUF(min, simd_min)
DEFINE_APPLE_BINARY_BUF(max, simd_max)
DEFINE_APPLE_BINARY_BUF(minimum, simd_min)
DEFINE_APPLE_BINARY_BUF(maximum, simd_max)
DEFINE_APPLE_BINARY_BUF(step, apple_step_d2)

DEFINE_APPLE_TERNARY_BUF(clamp, simd_clamp)
DEFINE_APPLE_TERNARY_BUF(clampPropagating, simd_clamp)
DEFINE_APPLE_TERNARY_BUF(mix, simd_mix)
DEFINE_APPLE_TERNARY_BUF(smoothstep, apple_smoothstep_d2)

DEFINE_APPLE_DUAL_UNARY_BUF(sincos, apple_sincos_d2)
DEFINE_APPLE_DUAL_UNARY_BUF(sincospi, apple_sincospi_d2)

#endif
