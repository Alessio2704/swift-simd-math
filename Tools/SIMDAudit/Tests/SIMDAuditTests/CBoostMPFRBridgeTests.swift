import CBoostMPFRBridge
import CMPFRBridge
import Testing

@Suite("CBoostMPFRBridge: 50-Digit Boost.Math + MPFR Identities & Edge Cases")
struct CBoostMPFRBridgeTests {
    @Test("erfinv and erfcinv match exact boundaries, signed zeros, and round-trip identities")
    func verifyErfInvAndErfcInv() {
        #expect(boost_mpfr_erfinv(0.0).bitPattern == (0.0).bitPattern)
        #expect(boost_mpfr_erfinv(-0.0).bitPattern == (-0.0).bitPattern)
        #expect(boost_mpfr_erfinv(1.0) == .infinity)
        #expect(boost_mpfr_erfinv(-1.0) == -.infinity)
        #expect(boost_mpfr_erfinv(1.5).isNaN)
        #expect(boost_mpfr_erfinv(-1.5).isNaN)
        #expect(boost_mpfr_erfinv(.nan).isNaN)
        #expect(Swift.abs(mpfr_ieee754_erf(boost_mpfr_erfinv(0.5)) - 0.5) <= 1.0e-15)
        #expect(Swift.abs(mpfr_ieee754_erf(boost_mpfr_erfinv(-0.85)) - (-0.85)) <= 1.0e-15)
        let nearOne = boost_mpfr_erfinv(1.0.nextDown)
        #expect(nearOne > 5.8 && nearOne < 6.0)

        #expect(boost_mpfr_erfcinv(0.0) == .infinity)
        #expect(boost_mpfr_erfcinv(-0.0) == .infinity)
        #expect(boost_mpfr_erfcinv(1.0).bitPattern == (0.0).bitPattern)
        #expect(boost_mpfr_erfcinv(2.0) == -.infinity)
        #expect(boost_mpfr_erfcinv(-0.1).isNaN)
        #expect(boost_mpfr_erfcinv(2.1).isNaN)
        #expect(boost_mpfr_erfcinv(.nan).isNaN)
        #expect(Swift.abs(mpfr_ieee754_erfc(boost_mpfr_erfcinv(1.0e-6)) - 1.0e-6) <= 1.0e-20)
        let tailX = boost_mpfr_erfcinv(1.0e-100)
        #expect(tailX > 15.0 && tailX < 15.1)
        #expect(Swift.abs(mpfr_ieee754_erfc(tailX) - 1.0e-100) / 1.0e-100 <= 1.0e-13)
    }

    @Test("lbeta matches exact Beta values, symmetry, and IEEE-754 edge cases")
    func verifyLBeta() {
        #expect(boost_mpfr_lbeta(1.0, 1.0).bitPattern == (0.0).bitPattern)
        #expect(Swift.abs(boost_mpfr_lbeta(2.0, 3.0) - mpfr_ieee754_log(1.0 / 12.0)) <= 1.0e-15)
        #expect(boost_mpfr_lbeta(0.5, 0.5).bitPattern == mpfr_ieee754_log(.pi).bitPattern)
        #expect(boost_mpfr_lbeta(2.5, 7.5) == boost_mpfr_lbeta(7.5, 2.5))
        #expect(boost_mpfr_lbeta(.infinity, 2.0) == -.infinity)
        #expect(boost_mpfr_lbeta(2.0, .infinity) == -.infinity)
        #expect(boost_mpfr_lbeta(0.0, 2.0).isNaN)
        #expect(boost_mpfr_lbeta(-1.0, 2.0).isNaN)
        #expect(boost_mpfr_lbeta(.nan, 2.0).isNaN)
    }

    @Test("Regularized incomplete gamma and inverses satisfy exact identities and edge cases")
    func verifyIncompleteGammaAndInverses() {
        #expect(boost_mpfr_gamma_p(0.0, 2.0).bitPattern == (0.0).bitPattern)
        #expect(boost_mpfr_gamma_p(-1.0, 2.0).bitPattern == (0.0).bitPattern)
        #expect(boost_mpfr_gamma_p(.infinity, 2.0) == 1.0)
        #expect(boost_mpfr_gamma_p(1.0, 0.0).isNaN)
        #expect(boost_mpfr_gamma_p(1.0, .infinity).isNaN)

        #expect(boost_mpfr_gamma_q(0.0, 2.0) == 1.0)
        #expect(boost_mpfr_gamma_q(.infinity, 2.0).bitPattern == (0.0).bitPattern)
        #expect(Swift.abs(boost_mpfr_gamma_p(3.5, 2.5) + boost_mpfr_gamma_q(3.5, 2.5) - 1.0) <= 1.0e-15)
        #expect(Swift.abs(boost_mpfr_gamma_p(2.0, 1.0) - (-mpfr_ieee754_expm1(-2.0))) <= 1.0e-15)

        #expect(boost_mpfr_gamma_p_inv(0.0, 2.0).bitPattern == (0.0).bitPattern)
        #expect(boost_mpfr_gamma_p_inv(1.0, 2.0) == .infinity)
        #expect(boost_mpfr_gamma_p_inv(-0.1, 2.0).isNaN)
        #expect(boost_mpfr_gamma_p_inv(1.1, 2.0).isNaN)
        #expect(Swift.abs(boost_mpfr_gamma_p_inv(0.5, 1.0) - mpfr_ieee754_log(2.0)) <= 1.0e-15)

        #expect(boost_mpfr_gamma_q_inv(0.0, 2.0) == .infinity)
        #expect(boost_mpfr_gamma_q_inv(1.0, 2.0).bitPattern == (0.0).bitPattern)
        #expect(boost_mpfr_gamma_q_inv(-0.1, 2.0).isNaN)
        #expect(boost_mpfr_gamma_q_inv(1.1, 2.0).isNaN)
        #expect(Swift.abs(boost_mpfr_gamma_q_inv(0.5, 1.0) - mpfr_ieee754_log(2.0)) <= 1.0e-15)
    }

    @Test("Regularized incomplete beta and inverse satisfy exact identities and edge cases")
    func verifyIncompleteBetaAndInverse() {
        #expect(boost_mpfr_ibeta(0.0, 2.0, 3.0).bitPattern == (0.0).bitPattern)
        #expect(boost_mpfr_ibeta(1.0, 2.0, 3.0) == 1.0)
        #expect(boost_mpfr_ibeta(0.5, 0.0, 3.0).isNaN)
        #expect(boost_mpfr_ibeta(0.5, 2.0, .infinity).isNaN)
        #expect(Swift.abs(boost_mpfr_ibeta(0.3, 2.0, 5.0) + boost_mpfr_ibeta(0.7, 5.0, 2.0) - 1.0) <= 1.0e-15)
        #expect(Swift.abs(boost_mpfr_ibeta(0.4, 1.0, 1.0) - 0.4) <= 1.0e-15)

        #expect(boost_mpfr_ibeta_inv(0.0, 2.0, 3.0).bitPattern == (0.0).bitPattern)
        #expect(boost_mpfr_ibeta_inv(1.0, 2.0, 3.0) == 1.0)
        #expect(boost_mpfr_ibeta_inv(-0.1, 2.0, 3.0).isNaN)
        #expect(boost_mpfr_ibeta_inv(1.1, 2.0, 3.0).isNaN)
        let x = boost_mpfr_ibeta_inv(0.3, 2.0, 5.0)
        #expect(Swift.abs(boost_mpfr_ibeta(x, 2.0, 5.0) - 0.3) <= 1.0e-15)
    }

    @Test("boost_mpfr_ibeta is isolated from CMPFRBridge TLS binary64 exponent range")
    func verifyExponentScopeIsolation() {
        let subnormalBefore = mpfr_ieee754_exp(-744.44)
        #expect(subnormalBefore > 0.0 && subnormalBefore < Double.leastNormalMagnitude)

        let actual = boost_mpfr_ibeta(0.004356382974997016, 155.06912656393183, 158.34165046605835)
        let expectedBits: UInt64 = 0x071B_AB7F_4C97_A353
        let ulp =
            actual.bitPattern >= expectedBits ? actual.bitPattern - expectedBits : expectedBits - actual.bitPattern
        #expect(actual > 0.0)
        #expect(ulp <= 1)

        let subnormalAfter = mpfr_ieee754_exp(-744.44)
        #expect(subnormalAfter.bitPattern == subnormalBefore.bitPattern)
    }
}
