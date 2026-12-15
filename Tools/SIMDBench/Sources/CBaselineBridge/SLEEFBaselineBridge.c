#if defined(__linux__)

#include "BaselineBridge.h"
#include <math.h>
#include <stdint.h>

#if defined(__aarch64__) || defined(__arm64__)
#include <arm_neon.h>
#include <sleefinline_advsimd.h>

static inline float64x2_t neon_tanpi_f64(float64x2_t v) {
    vdouble2_advsimd_sleef sc = Sleef_sincospid2_u05advsimd(v);
    return vdivq_f64(sc.x, sc.y);
}

static inline float64x2_t neon_sign_f64(float64x2_t v) {
    const float64x2_t zero = vdupq_n_f64(0.0);
    const float64x2_t one = vdupq_n_f64(1.0);
    const float64x2_t neg_one = vdupq_n_f64(-1.0);
    uint64x2_t gt = vcgtq_f64(v, zero);
    uint64x2_t lt = vcltq_f64(v, zero);
    return vbslq_f64(gt, one, vbslq_f64(lt, neg_one, zero));
}

static inline float64x2_t neon_fract_f64(float64x2_t v) {
    const float64x2_t max_fract = vdupq_n_f64(0x1.fffffffffffffp-1);
    return vminnmq_f64(vsubq_f64(v, vrndmq_f64(v)), max_fract);
}

static inline float64x2_t neon_step_f64(float64x2_t x, float64x2_t edge) {
    return vbslq_f64(vcltq_f64(x, edge), vdupq_n_f64(0.0), vdupq_n_f64(1.0));
}

static inline float64x2_t neon_clamp_f64(float64x2_t x, float64x2_t lo, float64x2_t hi) {
    return vminnmq_f64(vmaxnmq_f64(x, lo), hi);
}

static inline float64x2_t neon_minimum_f64(float64x2_t a, float64x2_t b) {
    return vminq_f64(a, b);
}

static inline float64x2_t neon_maximum_f64(float64x2_t a, float64x2_t b) {
    return vmaxq_f64(a, b);
}

static inline float64x2_t neon_clamp_propagating_f64(float64x2_t x, float64x2_t lo, float64x2_t hi) {
    return vminq_f64(vmaxq_f64(x, lo), hi);
}

static inline float64x2_t neon_mix_f64(float64x2_t a, float64x2_t b, float64x2_t t) {
    return vfmaq_f64(a, t, vsubq_f64(b, a));
}

static inline float64x2_t neon_smoothstep_f64(float64x2_t x, float64x2_t e0, float64x2_t e1) {
    const float64x2_t zero = vdupq_n_f64(0.0);
    const float64x2_t one = vdupq_n_f64(1.0);
    const float64x2_t two = vdupq_n_f64(2.0);
    const float64x2_t three = vdupq_n_f64(3.0);
    float64x2_t t = vdivq_f64(vsubq_f64(x, e0), vsubq_f64(e1, e0));
    t = vminnmq_f64(vmaxnmq_f64(t, zero), one);
    float64x2_t t2 = vmulq_f64(t, t);
    float64x2_t hermite = vfmsq_f64(three, two, t);
    return vmulq_f64(t2, hermite);
}

#define DEFINE_SLEEF_UNARY_BUF(NAME, FN)                                   \
    void bench_baseline_buf_##NAME(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV) { \
        if (lanes == 2) {                                                  \
            float64x2_t a0 = vdupq_n_f64(0.0);                             \
            for (int64_t i = 0; i < iters; ++i) {                          \
                const double *p = table + ((i & mask) * 2);                \
                a0 = vaddq_f64(a0, FN(vld1q_f64(p + 0)));                  \
            }                                                              \
            vst1q_f64(outV + 0, a0);                                       \
            return;                                                        \
        }                                                                  \
        if (lanes == 4) {                                                  \
            float64x2_t a0 = vdupq_n_f64(0.0), a1 = vdupq_n_f64(0.0);      \
            for (int64_t i = 0; i < iters; ++i) {                          \
                const double *p = table + ((i & mask) * 4);                \
                a0 = vaddq_f64(a0, FN(vld1q_f64(p + 0)));                  \
                a1 = vaddq_f64(a1, FN(vld1q_f64(p + 2)));                  \
            }                                                              \
            vst1q_f64(outV + 0, a0);                                       \
            vst1q_f64(outV + 2, a1);                                       \
            return;                                                        \
        }                                                                  \
        float64x2_t a0 = vdupq_n_f64(0.0), a1 = vdupq_n_f64(0.0);          \
        float64x2_t a2 = vdupq_n_f64(0.0), a3 = vdupq_n_f64(0.0);          \
        for (int64_t i = 0; i < iters; ++i) {                              \
            const double *p = table + ((i & mask) * 8);                    \
            a0 = vaddq_f64(a0, FN(vld1q_f64(p + 0)));                      \
            a1 = vaddq_f64(a1, FN(vld1q_f64(p + 2)));                      \
            a2 = vaddq_f64(a2, FN(vld1q_f64(p + 4)));                      \
            a3 = vaddq_f64(a3, FN(vld1q_f64(p + 6)));                      \
        }                                                                  \
        vst1q_f64(outV + 0, a0);                                           \
        vst1q_f64(outV + 2, a1);                                           \
        vst1q_f64(outV + 4, a2);                                           \
        vst1q_f64(outV + 6, a3);                                           \
    }

#define DEFINE_SLEEF_BINARY_BUF(NAME, FN)                                  \
    void bench_baseline_buf_##NAME(                                        \
        int64_t lanes, int64_t iters, int64_t mask, const double *aTable, const double *bTable, double *outV \
    ) {                                                                    \
        if (lanes == 2) {                                                  \
            float64x2_t a0 = vdupq_n_f64(0.0);                             \
            for (int64_t i = 0; i < iters; ++i) {                          \
                int64_t off = (i & mask) * 2;                              \
                a0 = vaddq_f64(a0, FN(vld1q_f64(aTable + off), vld1q_f64(bTable + off))); \
            }                                                              \
            vst1q_f64(outV + 0, a0);                                       \
            return;                                                        \
        }                                                                  \
        if (lanes == 4) {                                                  \
            float64x2_t a0 = vdupq_n_f64(0.0), a1 = vdupq_n_f64(0.0);      \
            for (int64_t i = 0; i < iters; ++i) {                          \
                int64_t off = (i & mask) * 4;                              \
                const double *pa = aTable + off, *pb = bTable + off;       \
                a0 = vaddq_f64(a0, FN(vld1q_f64(pa + 0), vld1q_f64(pb + 0))); \
                a1 = vaddq_f64(a1, FN(vld1q_f64(pa + 2), vld1q_f64(pb + 2))); \
            }                                                              \
            vst1q_f64(outV + 0, a0);                                       \
            vst1q_f64(outV + 2, a1);                                       \
            return;                                                        \
        }                                                                  \
        float64x2_t a0 = vdupq_n_f64(0.0), a1 = vdupq_n_f64(0.0);          \
        float64x2_t a2 = vdupq_n_f64(0.0), a3 = vdupq_n_f64(0.0);          \
        for (int64_t i = 0; i < iters; ++i) {                              \
            int64_t off = (i & mask) * 8;                                  \
            const double *pa = aTable + off;                               \
            const double *pb = bTable + off;                               \
            a0 = vaddq_f64(a0, FN(vld1q_f64(pa + 0), vld1q_f64(pb + 0)));  \
            a1 = vaddq_f64(a1, FN(vld1q_f64(pa + 2), vld1q_f64(pb + 2)));  \
            a2 = vaddq_f64(a2, FN(vld1q_f64(pa + 4), vld1q_f64(pb + 4)));  \
            a3 = vaddq_f64(a3, FN(vld1q_f64(pa + 6), vld1q_f64(pb + 6)));  \
        }                                                                  \
        vst1q_f64(outV + 0, a0);                                           \
        vst1q_f64(outV + 2, a1);                                           \
        vst1q_f64(outV + 4, a2);                                           \
        vst1q_f64(outV + 6, a3);                                           \
    }

#define DEFINE_SLEEF_TERNARY_BUF(NAME, FN)                                 \
    void bench_baseline_buf_##NAME(                                        \
        int64_t lanes, int64_t iters, int64_t mask,                        \
        const double *aTable, const double *bTable, const double *cTable, double *outV \
    ) {                                                                    \
        if (lanes == 2) {                                                  \
            float64x2_t a0 = vdupq_n_f64(0.0);                             \
            for (int64_t i = 0; i < iters; ++i) {                          \
                int64_t off = (i & mask) * 2;                              \
                a0 = vaddq_f64(a0, FN(vld1q_f64(aTable + off), vld1q_f64(bTable + off), vld1q_f64(cTable + off))); \
            }                                                              \
            vst1q_f64(outV + 0, a0);                                       \
            return;                                                        \
        }                                                                  \
        if (lanes == 4) {                                                  \
            float64x2_t a0 = vdupq_n_f64(0.0), a1 = vdupq_n_f64(0.0);      \
            for (int64_t i = 0; i < iters; ++i) {                          \
                int64_t off = (i & mask) * 4;                              \
                const double *pa = aTable + off, *pb = bTable + off, *pc = cTable + off; \
                a0 = vaddq_f64(a0, FN(vld1q_f64(pa + 0), vld1q_f64(pb + 0), vld1q_f64(pc + 0))); \
                a1 = vaddq_f64(a1, FN(vld1q_f64(pa + 2), vld1q_f64(pb + 2), vld1q_f64(pc + 2))); \
            }                                                              \
            vst1q_f64(outV + 0, a0);                                       \
            vst1q_f64(outV + 2, a1);                                       \
            return;                                                        \
        }                                                                  \
        float64x2_t a0 = vdupq_n_f64(0.0), a1 = vdupq_n_f64(0.0);          \
        float64x2_t a2 = vdupq_n_f64(0.0), a3 = vdupq_n_f64(0.0);          \
        for (int64_t i = 0; i < iters; ++i) {                              \
            int64_t off = (i & mask) * 8;                                  \
            const double *pa = aTable + off;                               \
            const double *pb = bTable + off;                               \
            const double *pc = cTable + off;                               \
            a0 = vaddq_f64(a0, FN(vld1q_f64(pa + 0), vld1q_f64(pb + 0), vld1q_f64(pc + 0))); \
            a1 = vaddq_f64(a1, FN(vld1q_f64(pa + 2), vld1q_f64(pb + 2), vld1q_f64(pc + 2))); \
            a2 = vaddq_f64(a2, FN(vld1q_f64(pa + 4), vld1q_f64(pb + 4), vld1q_f64(pc + 4))); \
            a3 = vaddq_f64(a3, FN(vld1q_f64(pa + 6), vld1q_f64(pb + 6), vld1q_f64(pc + 6))); \
        }                                                                  \
        vst1q_f64(outV + 0, a0);                                           \
        vst1q_f64(outV + 2, a1);                                           \
        vst1q_f64(outV + 4, a2);                                           \
        vst1q_f64(outV + 6, a3);                                           \
    }

#define DEFINE_SLEEF_DUAL_UNARY_BUF(NAME, FN)                              \
    void bench_baseline_buf_##NAME(                                        \
        int64_t lanes, int64_t iters, int64_t mask,                        \
        const double *table, double *outFirst, double *outSecond           \
    ) {                                                                    \
        if (lanes == 2) {                                                  \
            float64x2_t s0 = vdupq_n_f64(0.0), c0 = vdupq_n_f64(0.0);      \
            for (int64_t i = 0; i < iters; ++i) {                          \
                const double *p = table + ((i & mask) * 2);                \
                vdouble2_advsimd_sleef r0 = FN(vld1q_f64(p + 0));          \
                s0 = vaddq_f64(s0, r0.x);                                  \
                c0 = vaddq_f64(c0, r0.y);                                  \
            }                                                              \
            vst1q_f64(outFirst + 0, s0);                                   \
            vst1q_f64(outSecond + 0, c0);                                  \
            return;                                                        \
        }                                                                  \
        if (lanes == 4) {                                                  \
            float64x2_t s0 = vdupq_n_f64(0.0), s1 = vdupq_n_f64(0.0);      \
            float64x2_t c0 = vdupq_n_f64(0.0), c1 = vdupq_n_f64(0.0);      \
            for (int64_t i = 0; i < iters; ++i) {                          \
                const double *p = table + ((i & mask) * 4);                \
                vdouble2_advsimd_sleef r0 = FN(vld1q_f64(p + 0));          \
                vdouble2_advsimd_sleef r1 = FN(vld1q_f64(p + 2));          \
                s0 = vaddq_f64(s0, r0.x);                                  \
                c0 = vaddq_f64(c0, r0.y);                                  \
                s1 = vaddq_f64(s1, r1.x);                                  \
                c1 = vaddq_f64(c1, r1.y);                                  \
            }                                                              \
            vst1q_f64(outFirst + 0, s0);                                   \
            vst1q_f64(outFirst + 2, s1);                                   \
            vst1q_f64(outSecond + 0, c0);                                  \
            vst1q_f64(outSecond + 2, c1);                                  \
            return;                                                        \
        }                                                                  \
        float64x2_t s0 = vdupq_n_f64(0.0), s1 = vdupq_n_f64(0.0);          \
        float64x2_t s2 = vdupq_n_f64(0.0), s3 = vdupq_n_f64(0.0);          \
        float64x2_t c0 = vdupq_n_f64(0.0), c1 = vdupq_n_f64(0.0);          \
        float64x2_t c2 = vdupq_n_f64(0.0), c3 = vdupq_n_f64(0.0);          \
        for (int64_t i = 0; i < iters; ++i) {                              \
            const double *p = table + ((i & mask) * 8);                    \
            vdouble2_advsimd_sleef r0 = FN(vld1q_f64(p + 0));              \
            vdouble2_advsimd_sleef r1 = FN(vld1q_f64(p + 2));              \
            vdouble2_advsimd_sleef r2 = FN(vld1q_f64(p + 4));              \
            vdouble2_advsimd_sleef r3 = FN(vld1q_f64(p + 6));              \
            s0 = vaddq_f64(s0, r0.x);                                      \
            c0 = vaddq_f64(c0, r0.y);                                      \
            s1 = vaddq_f64(s1, r1.x);                                      \
            c1 = vaddq_f64(c1, r1.y);                                      \
            s2 = vaddq_f64(s2, r2.x);                                      \
            c2 = vaddq_f64(c2, r2.y);                                      \
            s3 = vaddq_f64(s3, r3.x);                                      \
            c3 = vaddq_f64(c3, r3.y);                                      \
        }                                                                  \
        vst1q_f64(outFirst + 0, s0);                                       \
        vst1q_f64(outFirst + 2, s1);                                       \
        vst1q_f64(outFirst + 4, s2);                                       \
        vst1q_f64(outFirst + 6, s3);                                       \
        vst1q_f64(outSecond + 0, c0);                                      \
        vst1q_f64(outSecond + 2, c1);                                      \
        vst1q_f64(outSecond + 4, c2);                                      \
        vst1q_f64(outSecond + 6, c3);                                      \
    }

#else

#define DEFINE_SLEEF_UNARY_BUF(NAME, FN)                                   \
    void bench_baseline_buf_##NAME(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV) { \
        (void)iters; (void)mask; (void)table;                              \
        for (int64_t i = 0; i < lanes; ++i) { outV[i] = 0.0; }             \
    }

#define DEFINE_SLEEF_BINARY_BUF(NAME, FN)                                  \
    void bench_baseline_buf_##NAME(                                        \
        int64_t lanes, int64_t iters, int64_t mask, const double *aTable, const double *bTable, double *outV \
    ) {                                                                    \
        (void)iters; (void)mask; (void)aTable; (void)bTable;               \
        for (int64_t i = 0; i < lanes; ++i) { outV[i] = 0.0; }             \
    }

#define DEFINE_SLEEF_TERNARY_BUF(NAME, FN)                                 \
    void bench_baseline_buf_##NAME(                                        \
        int64_t lanes, int64_t iters, int64_t mask,                        \
        const double *aTable, const double *bTable, const double *cTable, double *outV \
    ) {                                                                    \
        (void)iters; (void)mask; (void)aTable; (void)bTable; (void)cTable; \
        for (int64_t i = 0; i < lanes; ++i) { outV[i] = 0.0; }             \
    }

#define DEFINE_SLEEF_DUAL_UNARY_BUF(NAME, FN)                              \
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

DEFINE_SLEEF_UNARY_BUF(exp, Sleef_expd2_u10advsimd)
DEFINE_SLEEF_UNARY_BUF(exp2, Sleef_exp2d2_u10advsimd)
DEFINE_SLEEF_UNARY_BUF(exp10, Sleef_exp10d2_u10advsimd)
DEFINE_SLEEF_UNARY_BUF(expm1, Sleef_expm1d2_u10advsimd)
DEFINE_SLEEF_UNARY_BUF(log, Sleef_logd2_u10advsimd)
DEFINE_SLEEF_UNARY_BUF(log2, Sleef_log2d2_u10advsimd)
DEFINE_SLEEF_UNARY_BUF(log10, Sleef_log10d2_u10advsimd)
DEFINE_SLEEF_UNARY_BUF(log1p, Sleef_log1pd2_u10advsimd)
DEFINE_SLEEF_UNARY_BUF(sin, Sleef_sind2_u10advsimd)
DEFINE_SLEEF_UNARY_BUF(cos, Sleef_cosd2_u10advsimd)
DEFINE_SLEEF_UNARY_BUF(tan, Sleef_tand2_u10advsimd)
DEFINE_SLEEF_UNARY_BUF(asin, Sleef_asind2_u10advsimd)
DEFINE_SLEEF_UNARY_BUF(acos, Sleef_acosd2_u10advsimd)
DEFINE_SLEEF_UNARY_BUF(atan, Sleef_atand2_u10advsimd)
DEFINE_SLEEF_UNARY_BUF(sinpi, Sleef_sinpid2_u05advsimd)
DEFINE_SLEEF_UNARY_BUF(cospi, Sleef_cospid2_u05advsimd)
DEFINE_SLEEF_UNARY_BUF(tanpi, neon_tanpi_f64)
DEFINE_SLEEF_UNARY_BUF(abs, Sleef_fabsd2_advsimd)
DEFINE_SLEEF_UNARY_BUF(cbrt, Sleef_cbrtd2_u10advsimd)
DEFINE_SLEEF_UNARY_BUF(sign, neon_sign_f64)
DEFINE_SLEEF_UNARY_BUF(fract, neon_fract_f64)
DEFINE_SLEEF_UNARY_BUF(sinh, Sleef_sinhd2_u10advsimd)
DEFINE_SLEEF_UNARY_BUF(cosh, Sleef_coshd2_u10advsimd)
DEFINE_SLEEF_UNARY_BUF(tanh, Sleef_tanhd2_u10advsimd)
DEFINE_SLEEF_UNARY_BUF(asinh, Sleef_asinhd2_u10advsimd)
DEFINE_SLEEF_UNARY_BUF(acosh, Sleef_acoshd2_u10advsimd)
DEFINE_SLEEF_UNARY_BUF(atanh, Sleef_atanhd2_u10advsimd)
DEFINE_SLEEF_UNARY_BUF(erf, Sleef_erfd2_u10advsimd)
DEFINE_SLEEF_UNARY_BUF(erfc, Sleef_erfcd2_u15advsimd)
DEFINE_SLEEF_UNARY_BUF(tgamma, Sleef_tgammad2_u10advsimd)
DEFINE_SLEEF_UNARY_BUF(lgamma, Sleef_lgammad2_u10advsimd)

DEFINE_SLEEF_BINARY_BUF(pow, Sleef_powd2_u10advsimd)
DEFINE_SLEEF_BINARY_BUF(atan2, Sleef_atan2d2_u10advsimd)
DEFINE_SLEEF_BINARY_BUF(hypot, Sleef_hypotd2_u05advsimd)
DEFINE_SLEEF_BINARY_BUF(min, Sleef_fmind2_advsimd)
DEFINE_SLEEF_BINARY_BUF(max, Sleef_fmaxd2_advsimd)
DEFINE_SLEEF_BINARY_BUF(minimum, neon_minimum_f64)
DEFINE_SLEEF_BINARY_BUF(maximum, neon_maximum_f64)
DEFINE_SLEEF_BINARY_BUF(step, neon_step_f64)

DEFINE_SLEEF_TERNARY_BUF(clamp, neon_clamp_f64)
DEFINE_SLEEF_TERNARY_BUF(clampPropagating, neon_clamp_propagating_f64)
DEFINE_SLEEF_TERNARY_BUF(mix, neon_mix_f64)
DEFINE_SLEEF_TERNARY_BUF(smoothstep, neon_smoothstep_f64)

DEFINE_SLEEF_DUAL_UNARY_BUF(sincos, Sleef_sincosd2_u10advsimd)
DEFINE_SLEEF_DUAL_UNARY_BUF(sincospi, Sleef_sincospid2_u05advsimd)

#endif
