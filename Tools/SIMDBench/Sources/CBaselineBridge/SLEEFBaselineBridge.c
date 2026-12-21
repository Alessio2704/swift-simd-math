#if (defined(__linux__) || defined(_WIN32)) && (defined(__aarch64__) || defined(_M_ARM64) || defined(__x86_64__) || defined(_M_X64))

#include "BaselineBridge.h"
#include <math.h>
#include <stdint.h>
#include <string.h>

#if defined(__aarch64__) || defined(_M_ARM64)
#include <arm_neon.h>
#include <sleefinline_advsimd.h>

typedef float64x2_t bench_v2d;
typedef vdouble2_advsimd_sleef bench_v2d_dual;

#define BENCH_V2D_ZERO() vdupq_n_f64(0.0)
#define BENCH_V2D_LOAD(p) vld1q_f64(p)
#define BENCH_V2D_STORE(p, v) vst1q_f64((p), (v))
#define BENCH_V2D_ADD(a, b) vaddq_f64((a), (b))
#define BENCH_SLEEF_FN(prefix) prefix##advsimd

static inline bench_v2d baseline_tanpi_f64(bench_v2d v) {
    bench_v2d_dual sc = Sleef_sincospid2_u05advsimd(v);
    return vdivq_f64(sc.x, sc.y);
}

static inline bench_v2d baseline_rsqrt_f64(bench_v2d v) {
    return vdivq_f64(vdupq_n_f64(1.0), vsqrtq_f64(v));
}

static inline bench_v2d baseline_sign_f64(bench_v2d v) {
    const bench_v2d zero = vdupq_n_f64(0.0);
    const bench_v2d one = vdupq_n_f64(1.0);
    const bench_v2d neg_one = vdupq_n_f64(-1.0);
    uint64x2_t gt = vcgtq_f64(v, zero);
    uint64x2_t lt = vcltq_f64(v, zero);
    return vbslq_f64(gt, one, vbslq_f64(lt, neg_one, zero));
}

static inline bench_v2d baseline_fract_f64(bench_v2d v) {
    const bench_v2d max_fract = vdupq_n_f64(0x1.fffffffffffffp-1);
    return vminq_f64(vsubq_f64(v, vrndmq_f64(v)), max_fract);
}

static inline bench_v2d baseline_step_f64(bench_v2d x, bench_v2d edge) {
    return vbslq_f64(vcltq_f64(x, edge), vdupq_n_f64(0.0), vdupq_n_f64(1.0));
}

static inline bench_v2d baseline_min_f64(bench_v2d a, bench_v2d b) {
    return vminq_f64(a, b);
}

static inline bench_v2d baseline_max_f64(bench_v2d a, bench_v2d b) {
    return vmaxq_f64(a, b);
}

static inline bench_v2d baseline_clamp_f64(bench_v2d x, bench_v2d lo, bench_v2d hi) {
    return vminq_f64(vmaxq_f64(x, lo), hi);
}

static inline bench_v2d baseline_mix_f64(bench_v2d a, bench_v2d b, bench_v2d t) {
    return vfmaq_f64(a, t, vsubq_f64(b, a));
}

static inline bench_v2d baseline_smoothstep_f64(bench_v2d x, bench_v2d e0, bench_v2d e1) {
    const bench_v2d zero = vdupq_n_f64(0.0);
    const bench_v2d one = vdupq_n_f64(1.0);
    const bench_v2d two = vdupq_n_f64(2.0);
    const bench_v2d three = vdupq_n_f64(3.0);
    bench_v2d t = vdivq_f64(vsubq_f64(x, e0), vsubq_f64(e1, e0));
    t = vminq_f64(vmaxq_f64(t, zero), one);
    bench_v2d t2 = vmulq_f64(t, t);
    bench_v2d hermite = vfmsq_f64(three, two, t);
    return vmulq_f64(t2, hermite);
}

#elif defined(__x86_64__) || defined(_M_X64)
#include <immintrin.h>
#include <sleefinline_avx2128.h>

typedef __m128d bench_v2d;
typedef vdouble2_avx2128_sleef bench_v2d_dual;

#define BENCH_V2D_ZERO() _mm_set1_pd(0.0)
#define BENCH_V2D_LOAD(p) _mm_loadu_pd(p)
#define BENCH_V2D_STORE(p, v) _mm_storeu_pd((p), (v))
#define BENCH_V2D_ADD(a, b) _mm_add_pd((a), (b))
#define BENCH_SLEEF_FN(prefix) prefix##avx2128

static inline bench_v2d baseline_tanpi_f64(bench_v2d v) {
    bench_v2d_dual sc = Sleef_sincospid2_u05avx2128(v);
    return _mm_div_pd(sc.x, sc.y);
}

static inline bench_v2d baseline_rsqrt_f64(bench_v2d v) {
    return _mm_div_pd(_mm_set1_pd(1.0), _mm_sqrt_pd(v));
}

static inline bench_v2d baseline_sign_f64(bench_v2d v) {
    const bench_v2d zero = _mm_set1_pd(0.0);
    const bench_v2d one = _mm_set1_pd(1.0);
    const bench_v2d neg_one = _mm_set1_pd(-1.0);
    bench_v2d gt = _mm_cmp_pd(v, zero, _CMP_GT_OQ);
    bench_v2d lt = _mm_cmp_pd(v, zero, _CMP_LT_OQ);
    return _mm_blendv_pd(_mm_blendv_pd(zero, neg_one, lt), one, gt);
}

static inline bench_v2d baseline_min_f64(bench_v2d a, bench_v2d b) {
    bench_v2d nan_mask = _mm_cmp_pd(a, b, _CMP_UNORD_Q);
    bench_v2d min_ab = _mm_min_pd(a, b);
    bench_v2d min_ba = _mm_min_pd(b, a);
    bench_v2d eq_zero = _mm_cmp_pd(a, _mm_set1_pd(0.0), _CMP_EQ_OQ);
    bench_v2d res = _mm_blendv_pd(min_ab, _mm_or_pd(min_ab, min_ba), eq_zero);
    return _mm_blendv_pd(res, _mm_set1_pd(NAN), nan_mask);
}

static inline bench_v2d baseline_max_f64(bench_v2d a, bench_v2d b) {
    bench_v2d nan_mask = _mm_cmp_pd(a, b, _CMP_UNORD_Q);
    bench_v2d max_ab = _mm_max_pd(a, b);
    bench_v2d max_ba = _mm_max_pd(b, a);
    bench_v2d eq_zero = _mm_cmp_pd(a, _mm_set1_pd(0.0), _CMP_EQ_OQ);
    bench_v2d res = _mm_blendv_pd(max_ab, _mm_and_pd(max_ab, max_ba), eq_zero);
    return _mm_blendv_pd(res, _mm_set1_pd(NAN), nan_mask);
}

static inline bench_v2d baseline_fract_f64(bench_v2d v) {
    const bench_v2d max_fract = _mm_set1_pd(0x1.fffffffffffffp-1);
    return baseline_min_f64(_mm_sub_pd(v, _mm_floor_pd(v)), max_fract);
}

static inline bench_v2d baseline_step_f64(bench_v2d x, bench_v2d edge) {
    bench_v2d lt = _mm_cmp_pd(x, edge, _CMP_LT_OQ);
    return _mm_andnot_pd(lt, _mm_set1_pd(1.0));
}

static inline bench_v2d baseline_clamp_f64(bench_v2d x, bench_v2d lo, bench_v2d hi) {
    return baseline_min_f64(baseline_max_f64(x, lo), hi);
}

static inline bench_v2d baseline_mix_f64(bench_v2d a, bench_v2d b, bench_v2d t) {
    return _mm_fmadd_pd(t, _mm_sub_pd(b, a), a);
}

static inline bench_v2d baseline_smoothstep_f64(bench_v2d x, bench_v2d e0, bench_v2d e1) {
    const bench_v2d zero = _mm_set1_pd(0.0);
    const bench_v2d one = _mm_set1_pd(1.0);
    const bench_v2d two = _mm_set1_pd(2.0);
    const bench_v2d three = _mm_set1_pd(3.0);
    bench_v2d t = _mm_div_pd(_mm_sub_pd(x, e0), _mm_sub_pd(e1, e0));
    t = baseline_min_f64(baseline_max_f64(t, zero), one);
    bench_v2d t2 = _mm_mul_pd(t, t);
    bench_v2d hermite = _mm_fnmadd_pd(two, t, three);
    return _mm_mul_pd(t2, hermite);
}

#endif

#define DEFINE_SLEEF_UNARY_BUF(NAME, FN)                                       \
    void bench_baseline_buf_##NAME(                                            \
        int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV \
    ) {                                                                        \
        if (lanes == 2) {                                                      \
            bench_v2d a0 = BENCH_V2D_ZERO();                                   \
            for (int64_t i = 0; i < iters; ++i) {                              \
                const double *p = table + ((i & mask) * 2);                    \
                a0 = BENCH_V2D_ADD(a0, FN(BENCH_V2D_LOAD(p + 0)));             \
            }                                                                  \
            BENCH_V2D_STORE(outV + 0, a0);                                     \
            return;                                                            \
        }                                                                      \
        if (lanes == 4) {                                                      \
            bench_v2d a0 = BENCH_V2D_ZERO(), a1 = BENCH_V2D_ZERO();            \
            for (int64_t i = 0; i < iters; ++i) {                              \
                const double *p = table + ((i & mask) * 4);                    \
                a0 = BENCH_V2D_ADD(a0, FN(BENCH_V2D_LOAD(p + 0)));             \
                a1 = BENCH_V2D_ADD(a1, FN(BENCH_V2D_LOAD(p + 2)));             \
            }                                                                  \
            BENCH_V2D_STORE(outV + 0, a0);                                     \
            BENCH_V2D_STORE(outV + 2, a1);                                     \
            return;                                                            \
        }                                                                      \
        bench_v2d a0 = BENCH_V2D_ZERO(), a1 = BENCH_V2D_ZERO();                \
        bench_v2d a2 = BENCH_V2D_ZERO(), a3 = BENCH_V2D_ZERO();                \
        for (int64_t i = 0; i < iters; ++i) {                                  \
            const double *p = table + ((i & mask) * 8);                        \
            a0 = BENCH_V2D_ADD(a0, FN(BENCH_V2D_LOAD(p + 0)));                 \
            a1 = BENCH_V2D_ADD(a1, FN(BENCH_V2D_LOAD(p + 2)));                 \
            a2 = BENCH_V2D_ADD(a2, FN(BENCH_V2D_LOAD(p + 4)));                 \
            a3 = BENCH_V2D_ADD(a3, FN(BENCH_V2D_LOAD(p + 6)));                 \
        }                                                                      \
        BENCH_V2D_STORE(outV + 0, a0);                                         \
        BENCH_V2D_STORE(outV + 2, a1);                                         \
        BENCH_V2D_STORE(outV + 4, a2);                                         \
        BENCH_V2D_STORE(outV + 6, a3);                                         \
    }

#define DEFINE_SLEEF_BINARY_BUF(NAME, FN)                                      \
    void bench_baseline_buf_##NAME(                                            \
        int64_t lanes, int64_t iters, int64_t mask,                            \
        const double *aTable, const double *bTable, double *outV               \
    ) {                                                                        \
        if (lanes == 2) {                                                      \
            bench_v2d a0 = BENCH_V2D_ZERO();                                   \
            for (int64_t i = 0; i < iters; ++i) {                              \
                int64_t off = (i & mask) * 2;                                  \
                a0 = BENCH_V2D_ADD(                                            \
                    a0, FN(BENCH_V2D_LOAD(aTable + off), BENCH_V2D_LOAD(bTable + off)) \
                );                                                             \
            }                                                                  \
            BENCH_V2D_STORE(outV + 0, a0);                                     \
            return;                                                            \
        }                                                                      \
        if (lanes == 4) {                                                      \
            bench_v2d a0 = BENCH_V2D_ZERO(), a1 = BENCH_V2D_ZERO();            \
            for (int64_t i = 0; i < iters; ++i) {                              \
                int64_t off = (i & mask) * 4;                                  \
                const double *pa = aTable + off, *pb = bTable + off;           \
                a0 = BENCH_V2D_ADD(                                            \
                    a0, FN(BENCH_V2D_LOAD(pa + 0), BENCH_V2D_LOAD(pb + 0))     \
                );                                                             \
                a1 = BENCH_V2D_ADD(                                            \
                    a1, FN(BENCH_V2D_LOAD(pa + 2), BENCH_V2D_LOAD(pb + 2))     \
                );                                                             \
            }                                                                  \
            BENCH_V2D_STORE(outV + 0, a0);                                     \
            BENCH_V2D_STORE(outV + 2, a1);                                     \
            return;                                                            \
        }                                                                      \
        bench_v2d a0 = BENCH_V2D_ZERO(), a1 = BENCH_V2D_ZERO();                \
        bench_v2d a2 = BENCH_V2D_ZERO(), a3 = BENCH_V2D_ZERO();                \
        for (int64_t i = 0; i < iters; ++i) {                                  \
            int64_t off = (i & mask) * 8;                                      \
            const double *pa = aTable + off, *pb = bTable + off;               \
            a0 = BENCH_V2D_ADD(a0, FN(BENCH_V2D_LOAD(pa + 0), BENCH_V2D_LOAD(pb + 0))); \
            a1 = BENCH_V2D_ADD(a1, FN(BENCH_V2D_LOAD(pa + 2), BENCH_V2D_LOAD(pb + 2))); \
            a2 = BENCH_V2D_ADD(a2, FN(BENCH_V2D_LOAD(pa + 4), BENCH_V2D_LOAD(pb + 4))); \
            a3 = BENCH_V2D_ADD(a3, FN(BENCH_V2D_LOAD(pa + 6), BENCH_V2D_LOAD(pb + 6))); \
        }                                                                      \
        BENCH_V2D_STORE(outV + 0, a0);                                         \
        BENCH_V2D_STORE(outV + 2, a1);                                         \
        BENCH_V2D_STORE(outV + 4, a2);                                         \
        BENCH_V2D_STORE(outV + 6, a3);                                         \
    }

#define DEFINE_SLEEF_TERNARY_BUF(NAME, FN)                                     \
    void bench_baseline_buf_##NAME(                                            \
        int64_t lanes, int64_t iters, int64_t mask,                            \
        const double *aTable, const double *bTable, const double *cTable, double *outV \
    ) {                                                                        \
        if (lanes == 2) {                                                      \
            bench_v2d a0 = BENCH_V2D_ZERO();                                   \
            for (int64_t i = 0; i < iters; ++i) {                              \
                int64_t off = (i & mask) * 2;                                  \
                a0 = BENCH_V2D_ADD(                                            \
                    a0,                                                        \
                    FN(BENCH_V2D_LOAD(aTable + off), BENCH_V2D_LOAD(bTable + off), BENCH_V2D_LOAD(cTable + off)) \
                );                                                             \
            }                                                                  \
            BENCH_V2D_STORE(outV + 0, a0);                                     \
            return;                                                            \
        }                                                                      \
        if (lanes == 4) {                                                      \
            bench_v2d a0 = BENCH_V2D_ZERO(), a1 = BENCH_V2D_ZERO();            \
            for (int64_t i = 0; i < iters; ++i) {                              \
                int64_t off = (i & mask) * 4;                                  \
                const double *pa = aTable + off, *pb = bTable + off, *pc = cTable + off; \
                a0 = BENCH_V2D_ADD(                                            \
                    a0, FN(BENCH_V2D_LOAD(pa + 0), BENCH_V2D_LOAD(pb + 0), BENCH_V2D_LOAD(pc + 0)) \
                );                                                             \
                a1 = BENCH_V2D_ADD(                                            \
                    a1, FN(BENCH_V2D_LOAD(pa + 2), BENCH_V2D_LOAD(pb + 2), BENCH_V2D_LOAD(pc + 2)) \
                );                                                             \
            }                                                                  \
            BENCH_V2D_STORE(outV + 0, a0);                                     \
            BENCH_V2D_STORE(outV + 2, a1);                                     \
            return;                                                            \
        }                                                                      \
        bench_v2d a0 = BENCH_V2D_ZERO(), a1 = BENCH_V2D_ZERO();                \
        bench_v2d a2 = BENCH_V2D_ZERO(), a3 = BENCH_V2D_ZERO();                \
        for (int64_t i = 0; i < iters; ++i) {                                  \
            int64_t off = (i & mask) * 8;                                      \
            const double *pa = aTable + off, *pb = bTable + off, *pc = cTable + off; \
            a0 = BENCH_V2D_ADD(a0, FN(BENCH_V2D_LOAD(pa + 0), BENCH_V2D_LOAD(pb + 0), BENCH_V2D_LOAD(pc + 0))); \
            a1 = BENCH_V2D_ADD(a1, FN(BENCH_V2D_LOAD(pa + 2), BENCH_V2D_LOAD(pb + 2), BENCH_V2D_LOAD(pc + 2))); \
            a2 = BENCH_V2D_ADD(a2, FN(BENCH_V2D_LOAD(pa + 4), BENCH_V2D_LOAD(pb + 4), BENCH_V2D_LOAD(pc + 4))); \
            a3 = BENCH_V2D_ADD(a3, FN(BENCH_V2D_LOAD(pa + 6), BENCH_V2D_LOAD(pb + 6), BENCH_V2D_LOAD(pc + 6))); \
        }                                                                      \
        BENCH_V2D_STORE(outV + 0, a0);                                         \
        BENCH_V2D_STORE(outV + 2, a1);                                         \
        BENCH_V2D_STORE(outV + 4, a2);                                         \
        BENCH_V2D_STORE(outV + 6, a3);                                         \
    }

#define DEFINE_SLEEF_DUAL_UNARY_BUF(NAME, FN)                                  \
    void bench_baseline_buf_##NAME(                                            \
        int64_t lanes, int64_t iters, int64_t mask,                            \
        const double *table, double *outFirst, double *outSecond                \
    ) {                                                                        \
        if (lanes == 2) {                                                      \
            bench_v2d s0 = BENCH_V2D_ZERO(), c0 = BENCH_V2D_ZERO();            \
            for (int64_t i = 0; i < iters; ++i) {                              \
                const double *p = table + ((i & mask) * 2);                    \
                bench_v2d_dual r0 = FN(BENCH_V2D_LOAD(p + 0));                 \
                s0 = BENCH_V2D_ADD(s0, r0.x);                                  \
                c0 = BENCH_V2D_ADD(c0, r0.y);                                  \
            }                                                                  \
            BENCH_V2D_STORE(outFirst + 0, s0);                                 \
            BENCH_V2D_STORE(outSecond + 0, c0);                                \
            return;                                                            \
        }                                                                      \
        if (lanes == 4) {                                                      \
            bench_v2d s0 = BENCH_V2D_ZERO(), s1 = BENCH_V2D_ZERO();            \
            bench_v2d c0 = BENCH_V2D_ZERO(), c1 = BENCH_V2D_ZERO();            \
            for (int64_t i = 0; i < iters; ++i) {                              \
                const double *p = table + ((i & mask) * 4);                    \
                bench_v2d_dual r0 = FN(BENCH_V2D_LOAD(p + 0));                 \
                bench_v2d_dual r1 = FN(BENCH_V2D_LOAD(p + 2));                 \
                s0 = BENCH_V2D_ADD(s0, r0.x);                                  \
                c0 = BENCH_V2D_ADD(c0, r0.y);                                  \
                s1 = BENCH_V2D_ADD(s1, r1.x);                                  \
                c1 = BENCH_V2D_ADD(c1, r1.y);                                  \
            }                                                                  \
            BENCH_V2D_STORE(outFirst + 0, s0);                                 \
            BENCH_V2D_STORE(outFirst + 2, s1);                                 \
            BENCH_V2D_STORE(outSecond + 0, c0);                                \
            BENCH_V2D_STORE(outSecond + 2, c1);                                \
            return;                                                            \
        }                                                                      \
        bench_v2d s0 = BENCH_V2D_ZERO(), s1 = BENCH_V2D_ZERO();                \
        bench_v2d s2 = BENCH_V2D_ZERO(), s3 = BENCH_V2D_ZERO();                \
        bench_v2d c0 = BENCH_V2D_ZERO(), c1 = BENCH_V2D_ZERO();                \
        bench_v2d c2 = BENCH_V2D_ZERO(), c3 = BENCH_V2D_ZERO();                \
        for (int64_t i = 0; i < iters; ++i) {                                  \
            const double *p = table + ((i & mask) * 8);                        \
            bench_v2d_dual r0 = FN(BENCH_V2D_LOAD(p + 0));                     \
            bench_v2d_dual r1 = FN(BENCH_V2D_LOAD(p + 2));                     \
            bench_v2d_dual r2 = FN(BENCH_V2D_LOAD(p + 4));                     \
            bench_v2d_dual r3 = FN(BENCH_V2D_LOAD(p + 6));                     \
            s0 = BENCH_V2D_ADD(s0, r0.x);                                      \
            c0 = BENCH_V2D_ADD(c0, r0.y);                                      \
            s1 = BENCH_V2D_ADD(s1, r1.x);                                      \
            c1 = BENCH_V2D_ADD(c1, r1.y);                                      \
            s2 = BENCH_V2D_ADD(s2, r2.x);                                      \
            c2 = BENCH_V2D_ADD(c2, r2.y);                                      \
            s3 = BENCH_V2D_ADD(s3, r3.x);                                      \
            c3 = BENCH_V2D_ADD(c3, r3.y);                                      \
        }                                                                      \
        BENCH_V2D_STORE(outFirst + 0, s0);                                     \
        BENCH_V2D_STORE(outFirst + 2, s1);                                     \
        BENCH_V2D_STORE(outFirst + 4, s2);                                     \
        BENCH_V2D_STORE(outFirst + 6, s3);                                     \
        BENCH_V2D_STORE(outSecond + 0, c0);                                    \
        BENCH_V2D_STORE(outSecond + 2, c1);                                    \
        BENCH_V2D_STORE(outSecond + 4, c2);                                    \
        BENCH_V2D_STORE(outSecond + 6, c3);                                    \
    }

DEFINE_SLEEF_UNARY_BUF(exp, BENCH_SLEEF_FN(Sleef_expd2_u10))
DEFINE_SLEEF_UNARY_BUF(exp2, BENCH_SLEEF_FN(Sleef_exp2d2_u10))
DEFINE_SLEEF_UNARY_BUF(exp10, BENCH_SLEEF_FN(Sleef_exp10d2_u10))
DEFINE_SLEEF_UNARY_BUF(expm1, BENCH_SLEEF_FN(Sleef_expm1d2_u10))
DEFINE_SLEEF_UNARY_BUF(log, BENCH_SLEEF_FN(Sleef_logd2_u10))
DEFINE_SLEEF_UNARY_BUF(log2, BENCH_SLEEF_FN(Sleef_log2d2_u10))
DEFINE_SLEEF_UNARY_BUF(log10, BENCH_SLEEF_FN(Sleef_log10d2_u10))
DEFINE_SLEEF_UNARY_BUF(log1p, BENCH_SLEEF_FN(Sleef_log1pd2_u10))
DEFINE_SLEEF_UNARY_BUF(sin, BENCH_SLEEF_FN(Sleef_sind2_u10))
DEFINE_SLEEF_UNARY_BUF(cos, BENCH_SLEEF_FN(Sleef_cosd2_u10))
DEFINE_SLEEF_UNARY_BUF(tan, BENCH_SLEEF_FN(Sleef_tand2_u10))
DEFINE_SLEEF_UNARY_BUF(asin, BENCH_SLEEF_FN(Sleef_asind2_u10))
DEFINE_SLEEF_UNARY_BUF(acos, BENCH_SLEEF_FN(Sleef_acosd2_u10))
DEFINE_SLEEF_UNARY_BUF(atan, BENCH_SLEEF_FN(Sleef_atand2_u10))
DEFINE_SLEEF_UNARY_BUF(sinpi, BENCH_SLEEF_FN(Sleef_sinpid2_u05))
DEFINE_SLEEF_UNARY_BUF(cospi, BENCH_SLEEF_FN(Sleef_cospid2_u05))
DEFINE_SLEEF_UNARY_BUF(tanpi, baseline_tanpi_f64)
DEFINE_SLEEF_UNARY_BUF(abs, BENCH_SLEEF_FN(Sleef_fabsd2_))
DEFINE_SLEEF_UNARY_BUF(cbrt, BENCH_SLEEF_FN(Sleef_cbrtd2_u10))
DEFINE_SLEEF_UNARY_BUF(rsqrt, baseline_rsqrt_f64)
DEFINE_SLEEF_UNARY_BUF(sign, baseline_sign_f64)
DEFINE_SLEEF_UNARY_BUF(fract, baseline_fract_f64)
DEFINE_SLEEF_UNARY_BUF(sinh, BENCH_SLEEF_FN(Sleef_sinhd2_u10))
DEFINE_SLEEF_UNARY_BUF(cosh, BENCH_SLEEF_FN(Sleef_coshd2_u10))
DEFINE_SLEEF_UNARY_BUF(tanh, BENCH_SLEEF_FN(Sleef_tanhd2_u10))
DEFINE_SLEEF_UNARY_BUF(asinh, BENCH_SLEEF_FN(Sleef_asinhd2_u10))
DEFINE_SLEEF_UNARY_BUF(acosh, BENCH_SLEEF_FN(Sleef_acoshd2_u10))
DEFINE_SLEEF_UNARY_BUF(atanh, BENCH_SLEEF_FN(Sleef_atanhd2_u10))
DEFINE_SLEEF_UNARY_BUF(erf, BENCH_SLEEF_FN(Sleef_erfd2_u10))
DEFINE_SLEEF_UNARY_BUF(erfc, BENCH_SLEEF_FN(Sleef_erfcd2_u15))
DEFINE_SLEEF_UNARY_BUF(tgamma, BENCH_SLEEF_FN(Sleef_tgammad2_u10))
DEFINE_SLEEF_UNARY_BUF(lgamma, BENCH_SLEEF_FN(Sleef_lgammad2_u10))

DEFINE_SLEEF_BINARY_BUF(pow, BENCH_SLEEF_FN(Sleef_powd2_u10))
DEFINE_SLEEF_BINARY_BUF(atan2, BENCH_SLEEF_FN(Sleef_atan2d2_u10))
DEFINE_SLEEF_BINARY_BUF(hypot, BENCH_SLEEF_FN(Sleef_hypotd2_u05))
DEFINE_SLEEF_BINARY_BUF(min, baseline_min_f64)
DEFINE_SLEEF_BINARY_BUF(max, baseline_max_f64)
DEFINE_SLEEF_BINARY_BUF(step, baseline_step_f64)

DEFINE_SLEEF_TERNARY_BUF(clamp, baseline_clamp_f64)
DEFINE_SLEEF_TERNARY_BUF(mix, baseline_mix_f64)
DEFINE_SLEEF_TERNARY_BUF(smoothstep, baseline_smoothstep_f64)

DEFINE_SLEEF_DUAL_UNARY_BUF(sincos, BENCH_SLEEF_FN(Sleef_sincosd2_u10))
DEFINE_SLEEF_DUAL_UNARY_BUF(sincospi, BENCH_SLEEF_FN(Sleef_sincospid2_u05))

#endif
