#include "BoostMPFRBridge.h"

#include <boost/math/policies/policy.hpp>
#include <boost/math/special_functions/beta.hpp>
#include <boost/math/special_functions/erf.hpp>
#include <boost/math/special_functions/gamma.hpp>
#include <boost/multiprecision/mpfr.hpp>
#include <mpfr.h>
#include <cmath>
#include <limits>
#include <type_traits>

namespace {

using mp30 = boost::multiprecision::number<
    boost::multiprecision::mpfr_float_backend<30, boost::multiprecision::allocate_stack>>;

using ignore_policy = boost::math::policies::policy<
    boost::math::policies::domain_error<boost::math::policies::ignore_error>,
    boost::math::policies::pole_error<boost::math::policies::ignore_error>,
    boost::math::policies::overflow_error<boost::math::policies::ignore_error>,
    boost::math::policies::underflow_error<boost::math::policies::ignore_error>,
    boost::math::policies::denorm_error<boost::math::policies::ignore_error>,
    boost::math::policies::evaluation_error<boost::math::policies::ignore_error>,
    boost::math::policies::digits10<30>>;

using throw_eval_policy = boost::math::policies::policy<
    boost::math::policies::domain_error<boost::math::policies::ignore_error>,
    boost::math::policies::pole_error<boost::math::policies::ignore_error>,
    boost::math::policies::overflow_error<boost::math::policies::ignore_error>,
    boost::math::policies::underflow_error<boost::math::policies::ignore_error>,
    boost::math::policies::denorm_error<boost::math::policies::ignore_error>,
    boost::math::policies::evaluation_error<boost::math::policies::throw_on_error>,
    boost::math::policies::max_series_iterations<5000>,
    boost::math::policies::max_root_iterations<400>,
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

mp30 gamma_p_mp30(const mp30 &a, const mp30 &x, bool is_upper) {
    if (a >= mp30("1e38")) {
        if (x < a) {
            return is_upper ? mp30(1) : mp30(0);
        }
        if (x > a) {
            return is_upper ? mp30(0) : mp30(1);
        }
        return mp30(0.5);
    }
    if (a >= mp30("1e5")) {
        const mp30 sigma = (x - a) / a;
        const mp30 abs_sigma = abs(sigma);
        const mp30 y = abs_sigma < mp30(0.25)
            ? a * (sigma - boost::math::log1p(sigma, ignore_policy()))
            : (x - a) - a * (log(x) - log(a));
        if (y > mp30(760)) {
            const bool lower_tail = x < a;
            return (lower_tail != is_upper) ? mp30(0) : mp30(1);
        }
        if (abs_sigma <= mp30(0.20)) {
            // Bypass Boost gamma.hpp's `fabs(a - 50) / x < 1` dispatch which skips Temme at large `a`.
            // Boost.Math replaced the `std::integral_constant*` tag with `boost::math::integral_constant&`
            // when introducing GPU support (`BOOST_MATH_GPU_ENABLED`).
#if defined(BOOST_MATH_GPU_ENABLED)
            mp30 r = boost::math::detail::igamma_temme_large(
                a, x, ignore_policy(), boost::math::integral_constant<int, 113>());
#else
            mp30 r = boost::math::detail::igamma_temme_large(
                a, x, ignore_policy(), static_cast<std::integral_constant<int, 113> const *>(nullptr));
#endif
            if ((x >= a) != is_upper) {
                r = mp30(1) - r;
            }
            if (r < mp30(0)) return mp30(0);
            if (r > mp30(1)) return mp30(1);
            return r;
        }
    }
    return is_upper
        ? boost::math::gamma_q(a, x, ignore_policy())
        : boost::math::gamma_p(a, x, ignore_policy());
}

mp30 gamma_inv_log_bisect(const mp30 &a, const mp30 &target, bool is_upper) {
    const mp30 log_min = log(mp30(std::numeric_limits<double>::denorm_min()));
    const mp30 log_max = log(mp30(std::numeric_limits<double>::max()));
    mp30 lo = log_min;
    mp30 hi = log_max;

    // Tighten lower bracket using asymptotic small-x estimate for P(a, x) ~ x^a / Gamma(a + 1).
    if (!is_upper && target < mp30(0.5)) {
        const mp30 est = (log(target) + boost::math::lgamma(a + mp30(1), ignore_policy())) / a;
        if (est < log_min - mp30(2)) {
            return mp30(0);
        }
        if (est > log_min + mp30(4) && est < log_max - mp30(4)) {
            lo = est - mp30(4);
            hi = est + mp30(4);
        }
    }

    auto eval_err = [&](const mp30 &t) -> mp30 {
        const mp30 x = exp(t);
        const mp30 val = gamma_p_mp30(a, x, is_upper);
        return is_upper ? (target - val) : (val - target);
    };

    if (eval_err(lo) >= mp30(0)) {
        return exp(lo);
    }
    if (eval_err(hi) <= mp30(0)) {
        return exp(hi);
    }
    for (int i = 0; i < 160; ++i) {
        const mp30 mid = (lo + hi) * mp30(0.5);
        const mp30 err = eval_err(mid);
        if (err < mp30(0)) {
            lo = mid;
        } else {
            hi = mid;
        }
        if (hi - lo <= mp30("1e-24") * (mp30(1) + abs(mid))) {
            break;
        }
    }
    return exp((lo + hi) * mp30(0.5));
}

mp30 gamma_inv_large_shape(const mp30 &a, const mp30 &target, bool is_upper) {
    const bool upper_tail = is_upper ? (target <= mp30(0.5)) : (target > mp30(0.5));
    const mp30 tail = (target <= mp30(0.5)) ? target : (mp30(1) - target);
    const mp30 clamped_tail = tail < mp30("1e-330") ? mp30("1e-330") : tail;
    const mp30 z_mag = sqrt(mp30(2)) * boost::math::erfc_inv(mp30(2) * clamped_tail, ignore_policy());
    const mp30 z = upper_tail ? z_mag : -z_mag;

    const mp30 sqrt_a = sqrt(a);
    const mp30 inv_sqrt_a = mp30(1) / sqrt_a;
    const mp30 inv_a = inv_sqrt_a * inv_sqrt_a;
    const mp30 z2 = z * z;
    const mp30 z3 = z * z2;
    const mp30 z4 = z2 * z2;
    const mp30 z5 = z * z4;
    mp30 x = a + z * sqrt_a + (z2 - mp30(1)) / mp30(3)
        + (z3 - mp30(7) * z) * inv_sqrt_a / mp30(36)
        - (mp30(3) * z4 + mp30(7) * z2 - mp30(16)) * inv_a / mp30(810)
        + (mp30(9) * z5 + mp30(256) * z3 - mp30(433) * z) * inv_a * inv_sqrt_a / mp30(38880);
    if (x <= mp30(0)) {
        return gamma_inv_log_bisect(a, target, is_upper);
    }

    const mp30 step_span = mp30(16) * sqrt_a;
    mp30 lo = (x > step_span) ? (x - step_span) : (x * mp30(0.5));
    mp30 hi = x + step_span;
    for (int i = 0; i < 64; ++i) {
        const mp30 fx = gamma_p_mp30(a, x, is_upper);
        const mp30 f = is_upper ? (target - fx) : (fx - target);
        if (abs(f) <= mp30("1e-24") * target) {
            break;
        }
        if (f < mp30(0)) {
            lo = x;
        } else {
            hi = x;
        }
        const mp30 sigma = (x - a) / a;
        const mp30 y = abs(sigma) < mp30(0.25)
            ? a * (sigma - boost::math::log1p(sigma, ignore_policy()))
            : (x - a) - a * (log(x) - log(a));
        const mp30 log_pdf = -y - mp30(0.5) * log(mp30(2) * boost::math::constants::pi<mp30>() * a)
            - log(x / a) - mp30(1) / (mp30(12) * a);
        const mp30 pdf = exp(log_pdf);
        mp30 next = (lo + hi) * mp30(0.5);
        if (pdf > mp30(0)) {
            const mp30 delta = f / pdf;
            if (abs(delta) <= mp30("1e-24") * x) {
                x -= delta;
                break;
            }
            const mp30 cand = x - delta;
            if (cand > lo && cand < hi) {
                next = cand;
            }
        }
        if (abs(next - x) <= mp30("1e-24") * x) {
            x = next;
            break;
        }
        x = next;
    }
    return x;
}

mp30 gamma_inv_mp30(const mp30 &ma, const mp30 &mt, bool is_upper) {
    if (ma == mp30(1)) {
        return is_upper ? (-log(mt)) : (-boost::math::log1p(-mt, ignore_policy()));
    }
    if (ma >= mp30("1e38")) {
        return ma;
    }
    if (ma >= mp30("1e5")) {
        return gamma_inv_large_shape(ma, mt, is_upper);
    }
    if (ma < mp30(0.25)) {
        const mp30 p_lower = is_upper ? (mp30(1) - mt) : mt;
        if (p_lower > mp30(0)) {
            const mp30 ln_p = is_upper ? boost::math::log1p(-mt, ignore_policy()) : log(mt);
            const mp30 lg1a_over_a = (ma < mp30("1e-8"))
                ? (-boost::math::constants::euler<mp30>()
                    + ma * (boost::math::constants::pi<mp30>() * boost::math::constants::pi<mp30>() / mp30(12)
                        - ma * (boost::math::constants::zeta_three<mp30>() / mp30(3))))
                : (boost::math::lgamma(mp30(1) + ma, ignore_policy()) / ma);
            const mp30 ln_x0 = ln_p / ma + lg1a_over_a;
            if (ln_x0 < mp30(-750)) {
                return mp30(0);
            }
            if (ln_x0 < mp30(-40)) {
                const mp30 x0 = exp(ln_x0);
                return x0 * exp(x0 / (ma + mp30(1)));
            }
        }
    }
    try {
        return is_upper
            ? boost::math::gamma_q_inv(ma, mt, throw_eval_policy())
            : boost::math::gamma_p_inv(ma, mt, throw_eval_policy());
    } catch (...) {
        return gamma_inv_log_bisect(ma, mt, is_upper);
    }
}

inline bool is_poisson_limit(const mp30 &small_s, const mp30 &big_s) {
    if (big_s >= mp30("1e38") && small_s < mp30("1e38")) return true;
    if (big_s < mp30("1e12") || small_s >= mp30("1e38")) return false;
    const mp30 m = small_s > mp30(1) ? small_s : mp30(1);
    return (m < mp30("1e-4") * big_s) && (m * m * sqrt(m) < mp30("1e-18") * big_s * big_s);
}

mp30 stirling_rem_mp30(const mp30 &t) {
    const mp30 inv = mp30(1) / t;
    const mp30 w = inv * inv;
    return inv * (mp30(1) / mp30(12)
        - w * (mp30(1) / mp30(360)
            - w * (mp30(1) / mp30(1260)
                - w * (mp30(1) / mp30(1680)
                    - w * (mp30(1) / mp30(1188)
                        - w * (mp30(691) / mp30(360360)))))));
}

mp30 ibeta_temme_mp30(const mp30 &a, const mp30 &b, const mp30 &x) {
    const mp30 y = mp30(1) - x;
    const mp30 sum = a + b;
    const mp30 mu = a / sum;
    const bool swapped = x > mu;
    const mp30 sa = swapped ? b : a;
    const mp30 sb = swapped ? a : b;
    const mp30 sx = swapped ? y : x;
    const mp30 sy = swapped ? x : y;
    const mp30 r0 = sa / sum;
    const mp30 r1 = sb / sum;
    const mp30 h = mp30(2) * sa * r1;
    const mp30 lam = sa * sy - sb * sx;
    const mp30 u = -lam / sa;
    const mp30 v = lam / sb;
    mp30 z2 = sa * (u - boost::math::log1p(u, ignore_policy()))
        + sb * (v - boost::math::log1p(v, ignore_policy()));
    if (z2 < mp30(0)) z2 = mp30(0);
    if (z2 > mp30(1000)) {
        return swapped ? mp30(1) : mp30(0);
    }
    const mp30 z = sqrt(z2);
    constexpr int order = 20;
    constexpr int S = order + 2;
    mp30 bk[S];
    mp30 r1p = r1, r0p = r0;
    for (int k = 3; k <= order + 1; ++k) {
        r1p *= r1;
        r0p *= r0;
        bk[k] = (mp30(2) / mp30(k)) * (r1p + ((k & 1) == 0 ? r0p : -r0p));
    }
    mp30 cm[S];
    cm[1] = mp30(1);
    mp30 powTab[S][S];
    powTab[2][2] = mp30(1);
    for (int m = 2; m <= order; ++m) {
        const int deg = m + 1;
        for (int k = 3; k <= deg; ++k) {
            if (k == deg) {
                powTab[k][deg] = mp30(1);
            } else {
                mp30 acc(0);
                for (int j = k - 1; j < deg; ++j) acc += powTab[k - 1][j] * cm[deg - j];
                powTab[k][deg] = acc;
            }
        }
        mp30 rhs(0);
        for (int j = 2; j < deg - 1; ++j) rhs += cm[j] * cm[deg - j];
        for (int k = 3; k <= deg; ++k) rhs += bk[k] * powTab[k][deg];
        cm[m] = -mp30(0.5) * rhs;
        mp30 acc2(0);
        for (int j = 1; j < deg; ++j) acc2 += cm[j] * cm[deg - j];
        powTab[2][deg] = acc2;
    }
    mp30 dn[order + 1];
    dn[0] = mp30(1);
    for (int n = 1; n <= order; ++n) {
        mp30 acc(0);
        for (int j = 1; j <= n; ++j) acc += cm[j + 1] * dn[n - j];
        dn[n] = -acc;
    }
    const mp30 alpha = mp30(2) / sqrt(h);
    const mp30 sqrt_pi = sqrt(boost::math::constants::pi<mp30>());
    mp30 iPrev = mp30(0.5) * sqrt_pi * boost::math::erfc(z, ignore_policy()) * exp(z2);
    mp30 iCurr = mp30(0.5);
    mp30 zPow = mp30(1);
    mp30 aPow = mp30(1);
    mp30 total = iPrev;
    for (int n = 1; n <= order; ++n) {
        aPow *= alpha;
        mp30 iVal;
        if (n == 1) {
            iVal = iCurr;
        } else {
            zPow *= z;
            iVal = mp30(0.5) * zPow + mp30(0.5 * (n - 1)) * iPrev;
            iPrev = iCurr;
            iCurr = iVal;
        }
        total += dn[n] * aPow * iVal;
    }
    const mp30 sd = stirling_rem_mp30(sa) + stirling_rem_mp30(sb) - stirling_rem_mp30(sum);
    mp30 raw = (exp(-z2 - sd) / sqrt_pi) * total;
    if (raw < mp30(0)) raw = mp30(0);
    if (raw > mp30(1)) raw = mp30(1);
    return swapped ? (mp30(1) - raw) : raw;
}

// Exact, assumption-free tail upper bound for all a > 0, b > 0 and x != mu = a / (a + b):
// Integrating t^(a-1)(1-t)^(b-1) <= (d/dt [t^a (1-t)^b]) / (a - (a+b)x) on (0, x] (and symmetrically
// on [x, 1) when x > mu) plus Binet's Stirling remainder (theta(a+b) < theta(a) + theta(b)) proves
//   ln(tail) <= -z^2 + 0.5 * ln(a*b / (2*pi*(a+b))) - ln(|a*(1-x) - b*x|).
// Returning true only when this bound is < -750 proves tail < e^-750 < 0.5 * Double.leastNonzeroMagnitude.
bool ibeta_proven_tail_underflow(const mp30 &a, const mp30 &b, const mp30 &x, bool &lower_tail) {
    const mp30 sum = a + b;
    const mp30 y = mp30(1) - x;
    const mp30 lam = a * y - b * x;
    if (lam == mp30(0)) {
        return false;
    }
    lower_tail = (lam > mp30(0));
    const mp30 u = -lam / a;
    const mp30 v = lam / b;
    const mp30 term_a = abs(u) < mp30(0.25)
        ? a * (u - boost::math::log1p(u, ignore_policy()))
        : a * (u - log((sum * x) / a));
    const mp30 term_b = abs(v) < mp30(0.25)
        ? b * (v - boost::math::log1p(v, ignore_policy()))
        : b * (v - log((sum * y) / b));
    const mp30 z2 = term_a + term_b;
    const mp30 log_prefactor = mp30(0.5) * (
        log(a) + log(b) - log(sum) - log(mp30(2) * boost::math::constants::pi<mp30>()));
    const mp30 log_upper_bound = -z2 + log_prefactor - log(abs(lam));
    return log_upper_bound < mp30(-750);
}

mp30 ibeta_mp30(const mp30 &a, const mp30 &b, const mp30 &x) {
    if (a >= mp30("1e38") && b >= mp30("1e38")) {
        const mp30 mu = a / (a + b);
        if (x < mu) return mp30(0);
        if (x > mu) return mp30(1);
        return mp30(0.5);
    }
    if (is_poisson_limit(b, a)) {
        const mp30 neg_log_x = (x >= mp30(0.5))
            ? (-boost::math::log1p(x - mp30(1), ignore_policy()))
            : (-log(x));
        return gamma_p_mp30(b, (a + mp30(0.5) * (b - mp30(1))) * neg_log_x, true);
    }
    if (is_poisson_limit(a, b)) {
        return gamma_p_mp30(a, (b + mp30(0.5) * (a - mp30(1))) * (-boost::math::log1p(-x, ignore_policy())), false);
    }
    if (a >= mp30("1e5") && b >= mp30("1e5")) {
        const mp30 mu = a / (a + b);
        const mp30 om_mu = b / (a + b);
        const mp30 min_mu = mu < om_mu ? mu : om_mu;
        if (abs(x - mu) <= mp30(0.25) * min_mu) {
            return ibeta_temme_mp30(a, b, x);
        }
    }
    try {
        return boost::math::ibeta(a, b, x, throw_eval_policy());
    } catch (...) {
        bool lower_tail = false;
        if (ibeta_proven_tail_underflow(a, b, x, lower_tail)) {
            return lower_tail ? mp30(0) : mp30(1);
        }
        throw;
    }
}

mp30 ibetac_mp30(const mp30 &a, const mp30 &b, const mp30 &x) {
    if (a >= mp30("1e38") && b >= mp30("1e38")) {
        const mp30 mu = a / (a + b);
        if (x < mu) return mp30(1);
        if (x > mu) return mp30(0);
        return mp30(0.5);
    }
    if (is_poisson_limit(b, a)) {
        const mp30 neg_log_x = (x >= mp30(0.5))
            ? (-boost::math::log1p(x - mp30(1), ignore_policy()))
            : (-log(x));
        return gamma_p_mp30(b, (a + mp30(0.5) * (b - mp30(1))) * neg_log_x, false);
    }
    if (is_poisson_limit(a, b)) {
        return gamma_p_mp30(a, (b + mp30(0.5) * (a - mp30(1))) * (-boost::math::log1p(-x, ignore_policy())), true);
    }
    if (a >= mp30("1e5") && b >= mp30("1e5")) {
        const mp30 mu = a / (a + b);
        const mp30 om_mu = b / (a + b);
        const mp30 min_mu = mu < om_mu ? mu : om_mu;
        if (abs(x - mu) <= mp30(0.25) * min_mu) {
            return ibeta_temme_mp30(b, a, mp30(1) - x);
        }
    }
    try {
        return boost::math::ibetac(a, b, x, throw_eval_policy());
    } catch (...) {
        bool lower_tail = false;
        if (ibeta_proven_tail_underflow(a, b, x, lower_tail)) {
            return lower_tail ? mp30(1) : mp30(0);
        }
        throw;
    }
}

mp30 ibeta_inv_log_bisect_lo(const mp30 &a, const mp30 &b, const mp30 &p) {
    const bool use_comp = p > mp30(0.5);
    const mp30 q = use_comp ? (mp30(1) - p) : p;
    auto is_lt_p = [&](const mp30 &x) -> bool {
        return use_comp ? (ibetac_mp30(a, b, x) > q) : (ibeta_mp30(a, b, x) < p);
    };
    const mp30 half_min = mp30(std::numeric_limits<double>::denorm_min()) * mp30(0.5);
    if (!is_lt_p(half_min)) {
        return mp30(0);
    }
    mp30 lo = log(half_min);
    mp30 hi = log(mp30(0.5));
    for (int i = 0; i < 160; ++i) {
        const mp30 mid = (lo + hi) * mp30(0.5);
        if (is_lt_p(exp(mid))) {
            lo = mid;
        } else {
            hi = mid;
        }
        if (hi - lo <= mp30("1e-24") * (mp30(1) + abs(mid))) {
            break;
        }
    }
    return exp((lo + hi) * mp30(0.5));
}

mp30 ibeta_inv_log_bisect(const mp30 &a, const mp30 &b, const mp30 &p) {
    const bool in_lo_half = (p > mp30(0.5))
        ? (ibetac_mp30(a, b, mp30(0.5)) <= (mp30(1) - p))
        : (ibeta_mp30(a, b, mp30(0.5)) >= p);
    if (in_lo_half) {
        return ibeta_inv_log_bisect_lo(a, b, p);
    }
    if (p > mp30(0.5)) {
        return mp30(1) - ibeta_inv_log_bisect_lo(b, a, mp30(1) - p);
    }
    // Root is in (0.5, 1) while p <= 0.5: bisect y = 1 - x directly without forming 1 - p.
    const mp30 half_eps = mp30("1e-24");
    if (ibeta_mp30(a, b, mp30(1) - half_eps) <= p) {
        return mp30(1);
    }
    mp30 lo = log(half_eps);
    mp30 hi = log(mp30(0.5));
    for (int i = 0; i < 160; ++i) {
        const mp30 mid = (lo + hi) * mp30(0.5);
        const mp30 val = ibeta_mp30(a, b, mp30(1) - exp(mid));
        if (val > p) {
            lo = mid;
        } else {
            hi = mid;
        }
        if (hi - lo <= mp30("1e-24") * (mp30(1) + abs(mid))) {
            break;
        }
    }
    return mp30(1) - exp((lo + hi) * mp30(0.5));
}

mp30 ibeta_inv_large_ab(const mp30 &a, const mp30 &b, const mp30 &p) {
    const mp30 sum = a + b;
    const mp30 mu = a / sum;
    const mp30 var = (mu * (mp30(1) - mu)) / sum;
    const mp30 sigma = sqrt(var);
    const bool upper_tail = p > mp30(0.5);
    const mp30 tail = upper_tail ? (mp30(1) - p) : p;
    const mp30 z_mag = sqrt(mp30(2)) * boost::math::erfc_inv(mp30(2) * (tail < mp30("1e-330") ? mp30("1e-330") : tail), ignore_policy());
    const mp30 z = upper_tail ? z_mag : -z_mag;
    mp30 lo = mu + (z - mp30(1)) * sigma;
    mp30 hi = mu + (z + mp30(1)) * sigma;
    if (lo <= mp30(0)) lo = mp30("1e-320");
    if (hi >= mp30(1)) hi = mp30(1) - mp30("1e-30");
    while (lo > mp30(0) && ibeta_mp30(a, b, lo) > p) {
        lo -= sigma;
        if (lo <= mp30(0)) { lo = mp30("1e-320"); break; }
    }
    while (hi < mp30(1) && ibeta_mp30(a, b, hi) < p) {
        hi += sigma;
        if (hi >= mp30(1)) { hi = mp30(1) - mp30("1e-30"); break; }
    }
    for (int i = 0; i < 120; ++i) {
        const mp30 mid = (lo + hi) * mp30(0.5);
        const mp30 val = ibeta_mp30(a, b, mid);
        if (val < p) {
            lo = mid;
        } else {
            hi = mid;
        }
        if (hi - lo <= mp30("1e-24") * mid) {
            break;
        }
    }
    return (lo + hi) * mp30(0.5);
}

}  // namespace

// Boost.Math with mp30 (30-digit / 101-bit MPFR = 48 guard bits above binary64, 2 limbs) does not
// implement IEEE-754 special-value propagation (+/-Inf, signed -0.0, poles under ignore_error) or
// CDF clamping (x <= 0 / x >= 1). Boundary guards below define the contract, while 30-digit
// Boost.Math + MPFR (with analytic/log-bisect fallbacks on extreme tails) certifies all interior values.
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
        const double lo_d = std::fmin(a, b);
        const double hi_d = std::fmax(a, b);
        const mp30 mlo(lo_d);
        const mp30 mhi(hi_d);
        if (hi_d >= 1.0e12 && lo_d <= 0.25 * hi_d) {
            // Exact cancellation-free identity: lgamma(lo) - lo*ln(hi+lo) + (hi+lo-0.5)*ln(1 + lo/hi) ...
            // using r = lo / hi <= 0.25 avoids losing 300+ digits when lgamma(hi) >> lgamma(lo).
            const mp30 r = mlo / mhi;
            const mp30 ln1pr = boost::math::log1p(r, ignore_policy());
            const mp30 ln_sum = log(mhi) + ln1pr;
            const mp30 s = mhi + mlo;
            const mp30 s_inv = mp30(1) / s;
            const mp30 h_inv = mp30(1) / mhi;
            const mp30 stir_diff = (s_inv / mp30(12) - (s_inv * s_inv * s_inv) / mp30(360))
                - (h_inv / mp30(12) - (h_inv * h_inv * h_inv) / mp30(360));
            return to_double(
                boost::math::lgamma(mlo, ignore_policy())
                - mlo * ln_sum
                - (mhi - mp30(0.5)) * ln1pr
                + mlo
                - stir_diff);
        }
        return to_double(
            boost::math::lgamma(mlo, ignore_policy()) +
            boost::math::lgamma(mhi, ignore_policy()) -
            boost::math::lgamma(mlo + mhi, ignore_policy()));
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
        return to_double(gamma_p_mp30(mp30(shape), mp30(x), false));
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
        return to_double(gamma_p_mp30(mp30(shape), mp30(x), true));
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
    try {
        const MPFRExponentScope exp_guard;
        const mp30 mp(p);
        const mp30 ma(shape);
        return to_double(gamma_inv_mp30(ma, mp, false));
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
        const mp30 mq(q);
        const mp30 ma(shape);
        return to_double(gamma_inv_mp30(ma, mq, true));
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
        const mp30 ma(a);
        const mp30 mb(b);
        const mp30 mx(x);
        return to_double(ibeta_mp30(ma, mb, mx));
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
    if (p == 0.5 && a == b) {
        return 0.5;
    }
    try {
        const MPFRExponentScope exp_guard;
        const mp30 mp(p);
        const mp30 ma(a);
        const mp30 mb(b);
        if (a == 1.0) {
            return to_double(-boost::math::expm1(boost::math::log1p(-mp, ignore_policy()) / mb, ignore_policy()));
        }
        if (b == 1.0) {
            return to_double(pow(mp, mp30(1) / ma));
        }
        if (a >= 1e38 && b >= 1e38) {
            return to_double(ma / (ma + mb));
        }
        if (is_poisson_limit(ma, mb)) {
            const mp30 g = gamma_inv_mp30(ma, mp, false);
            return to_double(-boost::math::expm1(-g / (mb + mp30(0.5) * (ma - mp30(1))), ignore_policy()));
        }
        if (is_poisson_limit(mb, ma)) {
            const mp30 g = gamma_inv_mp30(mb, mp, true);
            return to_double(exp(-g / (ma + mp30(0.5) * (mb - mp30(1)))));
        }
        if (a >= 1e6 && b >= 1e6) {
            return to_double(ibeta_inv_large_ab(ma, mb, mp));
        }
        const mp30 min_ab = ma < mb ? ma : mb;
        const mp30 max_ab = ma > mb ? ma : mb;
        if (min_ab < mp30("1e-28") || min_ab < mp30("1e-26") * max_ab) {
            return to_double(ibeta_inv_log_bisect(ma, mb, mp));
        }
        try {
            mp30 r = boost::math::ibeta_inv(ma, mb, mp, throw_eval_policy());
            // Boost 1.93+ triggers `ibeta_inv_small_x_estimate` for `min(p, 1 - p) < 1e-20` and can
            // feed that estimate into `halley_iterate`, where precision digits can drop and return
            // a 1-bit power-of-two without throwing. Verify the residual in that tail regime and
            // fall back to 30-digit log-space bisection whenever Boost loses precision.
            if (mp < mp30("1e-18") || (mp30(1) - mp) < mp30("1e-18")) {
                const bool use_comp = mp > mp30(0.5);
                const mp30 target = use_comp ? (mp30(1) - mp) : mp;
                const mp30 check = use_comp ? ibetac_mp30(ma, mb, r) : ibeta_mp30(ma, mb, r);
                if (abs(check - target) > mp30("1e-18") * target) {
                    r = ibeta_inv_log_bisect(ma, mb, mp);
                }
            }
            return to_double(r);
        } catch (...) {
            return to_double(ibeta_inv_log_bisect(ma, mb, mp));
        }
    } catch (...) {
        return quiet_nan();
    }
}

}  // extern "C"
