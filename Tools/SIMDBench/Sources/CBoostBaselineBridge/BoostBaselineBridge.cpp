#include "BoostBaselineBridge.h"

#include <boost/math/policies/policy.hpp>
#include <boost/math/special_functions/beta.hpp>
#include <boost/math/special_functions/erf.hpp>
#include <boost/math/special_functions/gamma.hpp>
#include <cmath>
#include <limits>
#include <stdint.h>

namespace {

using bench_policy = boost::math::policies::policy<
    boost::math::policies::promote_double<false>,
    boost::math::policies::domain_error<boost::math::policies::ignore_error>,
    boost::math::policies::pole_error<boost::math::policies::ignore_error>,
    boost::math::policies::overflow_error<boost::math::policies::ignore_error>,
    boost::math::policies::underflow_error<boost::math::policies::ignore_error>,
    boost::math::policies::denorm_error<boost::math::policies::ignore_error>,
    boost::math::policies::evaluation_error<boost::math::policies::ignore_error>>;

inline double boost_erfinv(double x) {
    return boost::math::erf_inv(x, bench_policy());
}

inline double boost_erfcinv(double x) {
    return boost::math::erfc_inv(x, bench_policy());
}

inline double boost_lbeta(double a, double b) {
    const double val = boost::math::beta(a, b, bench_policy());
    if (val >= std::numeric_limits<double>::min() && std::isfinite(val)) {
        return std::log(val);
    }
    return boost::math::lgamma(a, bench_policy())
        + boost::math::lgamma(b, bench_policy())
        - boost::math::lgamma(a + b, bench_policy());
}

inline double boost_gamma_p(double x, double shape) {
    return boost::math::gamma_p(shape, x, bench_policy());
}

inline double boost_gamma_q(double x, double shape) {
    return boost::math::gamma_q(shape, x, bench_policy());
}

inline double boost_gamma_p_inv(double p, double shape) {
    return boost::math::gamma_p_inv(shape, p, bench_policy());
}

inline double boost_gamma_q_inv(double q, double shape) {
    return boost::math::gamma_q_inv(shape, q, bench_policy());
}

inline double boost_ibeta(double x, double a, double b) {
    return boost::math::ibeta(a, b, x, bench_policy());
}

inline double boost_ibeta_inv(double p, double a, double b) {
    return boost::math::ibeta_inv(a, b, p, bench_policy());
}

}  // namespace

#define DEFINE_BOOST_UNARY_BUF(NAME, FN)                                                                             \
    void bench_boost_buf_##NAME(int64_t lanes, int64_t iters, int64_t mask, const double *table, double *outV) {     \
        double acc[8] = {0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0};                                                    \
        for (int64_t i = 0; i < iters; ++i) {                                                                        \
            const double *p = table + ((i & mask) * lanes);                                                          \
            for (int64_t k = 0; k < lanes; ++k) {                                                                    \
                acc[k] += FN(p[k]);                                                                                  \
            }                                                                                                        \
        }                                                                                                            \
        for (int64_t k = 0; k < lanes; ++k) {                                                                        \
            outV[k] = acc[k];                                                                                        \
        }                                                                                                            \
    }

#define DEFINE_BOOST_BINARY_BUF(NAME, FN)                                                                            \
    void bench_boost_buf_##NAME(                                                                                     \
        int64_t lanes, int64_t iters, int64_t mask, const double *aTable, const double *bTable, double *outV         \
    ) {                                                                                                              \
        double acc[8] = {0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0};                                                    \
        for (int64_t i = 0; i < iters; ++i) {                                                                        \
            const int64_t off = (i & mask) * lanes;                                                                  \
            const double *pa = aTable + off;                                                                         \
            const double *pb = bTable + off;                                                                         \
            for (int64_t k = 0; k < lanes; ++k) {                                                                    \
                acc[k] += FN(pa[k], pb[k]);                                                                          \
            }                                                                                                        \
        }                                                                                                            \
        for (int64_t k = 0; k < lanes; ++k) {                                                                        \
            outV[k] = acc[k];                                                                                        \
        }                                                                                                            \
    }

#define DEFINE_BOOST_TERNARY_BUF(NAME, FN)                                                                           \
    void bench_boost_buf_##NAME(                                                                                     \
        int64_t lanes, int64_t iters, int64_t mask,                                                                  \
        const double *aTable, const double *bTable, const double *cTable, double *outV                               \
    ) {                                                                                                              \
        double acc[8] = {0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0};                                                    \
        for (int64_t i = 0; i < iters; ++i) {                                                                        \
            const int64_t off = (i & mask) * lanes;                                                                  \
            const double *pa = aTable + off;                                                                         \
            const double *pb = bTable + off;                                                                         \
            const double *pc = cTable + off;                                                                         \
            for (int64_t k = 0; k < lanes; ++k) {                                                                    \
                acc[k] += FN(pa[k], pb[k], pc[k]);                                                                   \
            }                                                                                                        \
        }                                                                                                            \
        for (int64_t k = 0; k < lanes; ++k) {                                                                        \
            outV[k] = acc[k];                                                                                        \
        }                                                                                                            \
    }

extern "C" {

DEFINE_BOOST_UNARY_BUF(erfinv, boost_erfinv)
DEFINE_BOOST_UNARY_BUF(erfcinv, boost_erfcinv)

DEFINE_BOOST_BINARY_BUF(lbeta, boost_lbeta)
DEFINE_BOOST_BINARY_BUF(gamma_p, boost_gamma_p)
DEFINE_BOOST_BINARY_BUF(gamma_q, boost_gamma_q)
DEFINE_BOOST_BINARY_BUF(gamma_p_inv, boost_gamma_p_inv)
DEFINE_BOOST_BINARY_BUF(gamma_q_inv, boost_gamma_q_inv)

DEFINE_BOOST_TERNARY_BUF(ibeta, boost_ibeta)
DEFINE_BOOST_TERNARY_BUF(ibeta_inv, boost_ibeta_inv)

}  // extern "C"
