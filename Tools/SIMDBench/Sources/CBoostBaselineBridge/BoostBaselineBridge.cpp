#include "BoostBaselineBridge.h"

#include <boost/math/policies/policy.hpp>
#include <boost/math/special_functions/erf.hpp>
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

extern "C" {

DEFINE_BOOST_UNARY_BUF(erfinv, boost_erfinv)

}  // extern "C"
