#include "MPFRIEEE754Bridge.h"
#include <mpfr.h>

#if MPFR_VERSION < MPFR_VERSION_NUM(4, 2, 0)
#error "GNU MPFR >= 4.2.0 is required"
#endif

static _Thread_local int tls_ready = 0;
static _Thread_local mpfr_t tls_x;
static _Thread_local mpfr_t tls_y;
static _Thread_local mpfr_t tls_r;

static inline void ensure_ieee754_tls(void) {
    if (!tls_ready) {
        mpfr_set_emin(-1073);
        mpfr_set_emax(1024);
        mpfr_init2(tls_x, 53);
        mpfr_init2(tls_y, 53);
        mpfr_init2(tls_r, 53);
        tls_ready = 1;
    }
}

static inline double finish_ieee754(int ternary) {
    mpfr_subnormalize(tls_r, ternary, MPFR_RNDN);
    return mpfr_get_d(tls_r, MPFR_RNDN);
}

#define DEFINE_MPFR_UNARY(NAME, MPFR_FN)                  \
    double mpfr_ieee754_##NAME(double x) {                \
        ensure_ieee754_tls();                             \
        mpfr_set_d(tls_x, x, MPFR_RNDN);                  \
        int t = MPFR_FN(tls_r, tls_x, MPFR_RNDN);         \
        return finish_ieee754(t);                         \
    }

#define DEFINE_MPFR_BINARY(NAME, MPFR_FN)                 \
    double mpfr_ieee754_##NAME(double a, double b) {      \
        ensure_ieee754_tls();                             \
        mpfr_set_d(tls_x, a, MPFR_RNDN);                  \
        mpfr_set_d(tls_y, b, MPFR_RNDN);                  \
        int t = MPFR_FN(tls_r, tls_x, tls_y, MPFR_RNDN);  \
        return finish_ieee754(t);                         \
    }

#define DEFINE_MPFR_DUAL_UNARY(NAME, FIRST_FN, SECOND_FN)             \
    void mpfr_ieee754_##NAME(double x, double *out_1, double *out_2) { \
        *out_1 = FIRST_FN(x);                                         \
        *out_2 = SECOND_FN(x);                                        \
    }

const char *mpfr_ieee754_version(void) {
    return mpfr_get_version();
}

DEFINE_MPFR_UNARY(exp, mpfr_exp)
DEFINE_MPFR_UNARY(exp2, mpfr_exp2)
DEFINE_MPFR_UNARY(exp10, mpfr_exp10)
DEFINE_MPFR_UNARY(expm1, mpfr_expm1)
DEFINE_MPFR_UNARY(log, mpfr_log)
DEFINE_MPFR_UNARY(log2, mpfr_log2)
DEFINE_MPFR_UNARY(log10, mpfr_log10)
DEFINE_MPFR_UNARY(log1p, mpfr_log1p)

DEFINE_MPFR_UNARY(sin, mpfr_sin)
DEFINE_MPFR_UNARY(cos, mpfr_cos)
DEFINE_MPFR_UNARY(tan, mpfr_tan)
DEFINE_MPFR_UNARY(asin, mpfr_asin)
DEFINE_MPFR_UNARY(acos, mpfr_acos)
DEFINE_MPFR_UNARY(atan, mpfr_atan)

DEFINE_MPFR_UNARY(cbrt, mpfr_cbrt)

double mpfr_ieee754_rsqrt(double x) {
    // IEEE 754-2019 §9.2.1 requires rsqrt(-0.0) == -Inf; MPFR 4.2.2 mpfr_rec_sqrt(-0.0) returns +Inf.
    if (x == 0.0) {
        return 1.0 / x;
    }
    ensure_ieee754_tls();
    mpfr_set_d(tls_x, x, MPFR_RNDN);
    int t = mpfr_rec_sqrt(tls_r, tls_x, MPFR_RNDN);
    return finish_ieee754(t);
}
DEFINE_MPFR_UNARY(sinh, mpfr_sinh)
DEFINE_MPFR_UNARY(cosh, mpfr_cosh)
DEFINE_MPFR_UNARY(tanh, mpfr_tanh)
DEFINE_MPFR_UNARY(asinh, mpfr_asinh)
DEFINE_MPFR_UNARY(acosh, mpfr_acosh)
DEFINE_MPFR_UNARY(atanh, mpfr_atanh)
DEFINE_MPFR_UNARY(erf, mpfr_erf)
DEFINE_MPFR_UNARY(erfc, mpfr_erfc)
DEFINE_MPFR_UNARY(tgamma, mpfr_gamma)

double mpfr_ieee754_lgamma(double x) {
    ensure_ieee754_tls();
    mpfr_set_d(tls_x, x, MPFR_RNDN);
    int signp = 0;
    int t = mpfr_lgamma(tls_r, &signp, tls_x, MPFR_RNDN);
    return finish_ieee754(t);
}

DEFINE_MPFR_UNARY(sinpi, mpfr_sinpi)
DEFINE_MPFR_UNARY(cospi, mpfr_cospi)
DEFINE_MPFR_UNARY(tanpi, mpfr_tanpi)

DEFINE_MPFR_BINARY(pow, mpfr_pow)
DEFINE_MPFR_BINARY(atan2, mpfr_atan2)
DEFINE_MPFR_BINARY(hypot, mpfr_hypot)

DEFINE_MPFR_DUAL_UNARY(sincos, mpfr_ieee754_sin, mpfr_ieee754_cos)
DEFINE_MPFR_DUAL_UNARY(sincospi, mpfr_ieee754_sinpi, mpfr_ieee754_cospi)
