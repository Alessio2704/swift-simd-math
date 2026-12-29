#include "BoostMPFRBridge.h"

#include <boost/math/policies/policy.hpp>
#include <boost/math/special_functions/erf.hpp>
#include <boost/multiprecision/mpfr.hpp>
#include <mpfr.h>
#include <cmath>
#include <limits>

namespace {

using mp50 = boost::multiprecision::number<boost::multiprecision::mpfr_float_backend<50>>;

using ignore_policy = boost::math::policies::policy<
    boost::math::policies::domain_error<boost::math::policies::ignore_error>,
    boost::math::policies::pole_error<boost::math::policies::ignore_error>,
    boost::math::policies::overflow_error<boost::math::policies::ignore_error>,
    boost::math::policies::underflow_error<boost::math::policies::ignore_error>,
    boost::math::policies::denorm_error<boost::math::policies::ignore_error>,
    boost::math::policies::evaluation_error<boost::math::policies::ignore_error>,
    boost::math::policies::digits10<50>>;

inline double quiet_nan() {
    return std::numeric_limits<double>::quiet_NaN();
}

inline double pos_inf() {
    return std::numeric_limits<double>::infinity();
}

inline double neg_inf() {
    return -std::numeric_limits<double>::infinity();
}

inline double to_double(const mp50 &val) {
    return val.template convert_to<double>();
}

struct MPFRExponentScope {
    mpfr_exp_t saved_emin;
    mpfr_exp_t saved_emax;

    MPFRExponentScope() noexcept
        : saved_emin(mpfr_get_emin()), saved_emax(mpfr_get_emax()) {
        if (saved_emin != MPFR_EMIN_DEFAULT) {
            mpfr_set_emin(MPFR_EMIN_DEFAULT);
        }
        if (saved_emax != MPFR_EMAX_DEFAULT) {
            mpfr_set_emax(MPFR_EMAX_DEFAULT);
        }
    }

    ~MPFRExponentScope() noexcept {
        if (saved_emin != MPFR_EMIN_DEFAULT) {
            mpfr_set_emin(saved_emin);
        }
        if (saved_emax != MPFR_EMAX_DEFAULT) {
            mpfr_set_emax(saved_emax);
        }
    }
};

}  // namespace

// Boost.Math with mp50 does not implement IEEE-754 special-value propagation (+/-Inf, signed -0.0,
// poles under ignore_error). Boundary guards below define the contract, while 50-digit Boost.Math
// + MPFR certifies all interior finite values.
extern "C" {

double boost_mpfr_erfinv(double x) {
    if (std::isnan(x) || x < -1.0 || x > 1.0) {
        return quiet_nan();
    }
    if (x == 0.0) {
        return x;  // preserve signed zero
    }
    if (x == 1.0) {
        return pos_inf();
    }
    if (x == -1.0) {
        return neg_inf();
    }
    try {
        const MPFRExponentScope exp_guard;
        return to_double(boost::math::erf_inv(mp50(x), ignore_policy()));
    } catch (...) {
        return quiet_nan();
    }
}

}  // extern "C"
