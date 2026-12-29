#include "BoostMPFRBridge.h"

#include <boost/math/policies/policy.hpp>
#include <boost/math/special_functions/beta.hpp>
#include <boost/math/special_functions/erf.hpp>
#include <boost/math/special_functions/gamma.hpp>
#include <boost/multiprecision/mpfr.hpp>
#include <mpfr.h>
#include <cmath>
#include <limits>

namespace {

using mp30 = boost::multiprecision::number<boost::multiprecision::mpfr_float_backend<30>>;

using ignore_policy = boost::math::policies::policy<
    boost::math::policies::domain_error<boost::math::policies::ignore_error>,
    boost::math::policies::pole_error<boost::math::policies::ignore_error>,
    boost::math::policies::overflow_error<boost::math::policies::ignore_error>,
    boost::math::policies::underflow_error<boost::math::policies::ignore_error>,
    boost::math::policies::denorm_error<boost::math::policies::ignore_error>,
    boost::math::policies::evaluation_error<boost::math::policies::ignore_error>,
    boost::math::policies::digits10<30>>;

inline double quiet_nan() {
    return std::numeric_limits<double>::quiet_NaN();
}

inline double pos_inf() {
    return std::numeric_limits<double>::infinity();
}

inline double neg_inf() {
    return -std::numeric_limits<double>::infinity();
}

inline double to_double(const mp30 &val) {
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

// Boost.Math with mp30 (30-digit / 100-bit MPFR = 47 guard bits above binary64, 2 limbs) does not
// implement IEEE-754 special-value propagation (+/-Inf, signed -0.0, poles under ignore_error) or
// CDF clamping (x <= 0 / x >= 1). Boundary guards below define the contract, while 30-digit
// Boost.Math + MPFR certifies all interior finite values.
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
        return to_double(boost::math::erf_inv(mp30(x), ignore_policy()));
    } catch (...) {
        return quiet_nan();
    }
}

double boost_mpfr_erfcinv(double x) {
    if (std::isnan(x) || x < 0.0 || x > 2.0) {
        return quiet_nan();
    }
    if (x == 0.0) {
        return pos_inf();
    }
    if (x == 1.0) {
        return 0.0;
    }
    if (x == 2.0) {
        return neg_inf();
    }
    try {
        const MPFRExponentScope exp_guard;
        return to_double(boost::math::erfc_inv(mp30(x), ignore_policy()));
    } catch (...) {
        return quiet_nan();
    }
}

double boost_mpfr_lbeta(double a, double b) {
    if (std::isnan(a) || std::isnan(b) || a <= 0.0 || b <= 0.0) {
        return quiet_nan();
    }
    if (std::isinf(a) || std::isinf(b)) {
        return neg_inf();
    }
    try {
        const MPFRExponentScope exp_guard;
        const mp30 ma(a);
        const mp30 mb(b);
        return to_double(
            boost::math::lgamma(ma, ignore_policy()) +
            boost::math::lgamma(mb, ignore_policy()) -
            boost::math::lgamma(ma + mb, ignore_policy()));
    } catch (...) {
        return quiet_nan();
    }
}

double boost_mpfr_gamma_p(double x, double shape) {
    if (std::isnan(x) || std::isnan(shape) || shape <= 0.0 || std::isinf(shape)) {
        return quiet_nan();
    }
    if (x <= 0.0) {
        return 0.0;
    }
    if (std::isinf(x)) {
        return 1.0;
    }
    try {
        const MPFRExponentScope exp_guard;
        return to_double(boost::math::gamma_p(mp30(shape), mp30(x), ignore_policy()));
    } catch (...) {
        return quiet_nan();
    }
}

double boost_mpfr_gamma_q(double x, double shape) {
    if (std::isnan(x) || std::isnan(shape) || shape <= 0.0 || std::isinf(shape)) {
        return quiet_nan();
    }
    if (x <= 0.0) {
        return 1.0;
    }
    if (std::isinf(x)) {
        return 0.0;
    }
    try {
        const MPFRExponentScope exp_guard;
        return to_double(boost::math::gamma_q(mp30(shape), mp30(x), ignore_policy()));
    } catch (...) {
        return quiet_nan();
    }
}

double boost_mpfr_gamma_p_inv(double p, double shape) {
    if (std::isnan(p) || std::isnan(shape) || p < 0.0 || p > 1.0 || shape <= 0.0 || std::isinf(shape)) {
        return quiet_nan();
    }
    if (p == 0.0) {
        return 0.0;
    }
    if (p == 1.0) {
        return pos_inf();
    }
    if (shape == 1.0) {
        const MPFRExponentScope exp_guard;
        return to_double(-boost::math::log1p(-mp30(p), ignore_policy()));
    }
    try {
        const MPFRExponentScope exp_guard;
        return to_double(boost::math::gamma_p_inv(mp30(shape), mp30(p), ignore_policy()));
    } catch (...) {
        return quiet_nan();
    }
}

double boost_mpfr_gamma_q_inv(double q, double shape) {
    if (std::isnan(q) || std::isnan(shape) || q < 0.0 || q > 1.0 || shape <= 0.0 || std::isinf(shape)) {
        return quiet_nan();
    }
    if (q == 0.0) {
        return pos_inf();
    }
    if (q == 1.0) {
        return 0.0;
    }
    try {
        const MPFRExponentScope exp_guard;
        return to_double(boost::math::gamma_q_inv(mp30(shape), mp30(q), ignore_policy()));
    } catch (...) {
        return quiet_nan();
    }
}

double boost_mpfr_ibeta(double x, double a, double b) {
    if (std::isnan(x) || std::isnan(a) || std::isnan(b) || a <= 0.0 || b <= 0.0 || std::isinf(a) || std::isinf(b)) {
        return quiet_nan();
    }
    if (x <= 0.0) {
        return 0.0;
    }
    if (x >= 1.0) {
        return 1.0;
    }
    try {
        const MPFRExponentScope exp_guard;
        return to_double(boost::math::ibeta(mp30(a), mp30(b), mp30(x), ignore_policy()));
    } catch (...) {
        return quiet_nan();
    }
}

double boost_mpfr_ibeta_inv(double p, double a, double b) {
    if (std::isnan(p) || std::isnan(a) || std::isnan(b) || p < 0.0 || p > 1.0 ||
        a <= 0.0 || b <= 0.0 || std::isinf(a) || std::isinf(b)) {
        return quiet_nan();
    }
    if (p == 0.0) {
        return 0.0;
    }
    if (p == 1.0) {
        return 1.0;
    }
    try {
        const MPFRExponentScope exp_guard;
        return to_double(boost::math::ibeta_inv(mp30(a), mp30(b), mp30(p), ignore_policy()));
    } catch (...) {
        return quiet_nan();
    }
}

}  // extern "C"
