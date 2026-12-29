#ifndef BOOST_MPFR_BRIDGE_H
#define BOOST_MPFR_BRIDGE_H

#ifdef __cplusplus
extern "C" {
#endif

double boost_mpfr_erfinv(double x);
double boost_mpfr_erfcinv(double x);

double boost_mpfr_lbeta(double a, double b);
double boost_mpfr_gamma_p(double x, double shape);
double boost_mpfr_gamma_q(double x, double shape);
double boost_mpfr_gamma_p_inv(double p, double shape);
double boost_mpfr_gamma_q_inv(double q, double shape);

double boost_mpfr_ibeta(double x, double a, double b);
double boost_mpfr_ibeta_inv(double p, double a, double b);

#ifdef __cplusplus
}
#endif

#endif
