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

    @Test("All 7 Boost MPFR special-function oracles handle extreme IEEE-754 shapes and tails cleanly")
    func verifyExtremeIEEE754Corners() {
        let minSub = Double.leastNonzeroMagnitude
        let maxFin = Double.greatestFiniteMagnitude

        // lbeta across full IEEE-754 range
        #expect(boost_mpfr_lbeta(maxFin, maxFin) == -.infinity)
        #expect(boost_mpfr_lbeta(1.0e308, 1.0e308).isFinite)
        #expect(boost_mpfr_lbeta(minSub, minSub).isFinite)
        #expect(boost_mpfr_lbeta(minSub, maxFin).isFinite)

        // gamma_p / gamma_q at large and tiny shapes
        #expect(Swift.abs(boost_mpfr_gamma_p(1.0e6, 1.0e6) - 0.5001329807608725) <= 1.0e-14)
        #expect(boost_mpfr_gamma_p(1.0e100, 1.0e100) == 0.5)
        #expect(boost_mpfr_gamma_q(1.0e100, 1.0e100) == 0.5)
        #expect(boost_mpfr_gamma_p(1.0, minSub) == 1.0)
        #expect(boost_mpfr_gamma_q(1.0, minSub) == 0.0)

        // gamma_p_inv / gamma_q_inv at extreme tails and shapes
        #expect(Swift.abs(boost_mpfr_gamma_p_inv(1.0e-200, 1.0) - 1.0e-200) / 1.0e-200 <= 1.0e-14)
        #expect(Swift.abs(boost_mpfr_gamma_q_inv(1.0e-200, 1.0) - (-mpfr_ieee754_log(1.0e-200))) <= 1.0e-13)
        let gpLarge = boost_mpfr_gamma_p_inv(0.5, 1.0e6)
        #expect(Swift.abs(boost_mpfr_gamma_p(gpLarge, 1.0e6) - 0.5) <= 1.0e-12)
        #expect(boost_mpfr_gamma_p_inv(1.0e-6, 1.0e100) == 1.0e100)
        #expect(boost_mpfr_gamma_q_inv(1.0e-6, 1.0e100) == 1.0e100)

        // ibeta / ibeta_inv at extreme shapes and tails
        #expect(Swift.abs(boost_mpfr_ibeta(0.501, 1.0e6, 1.0e6) - 0.9976611505930685) <= 1.0e-14)
        #expect(boost_mpfr_ibeta(0.5, 1.0e100, 1.0e100) == 0.5)
        #expect(boost_mpfr_ibeta(0.5, maxFin, maxFin) == 0.5)
        #expect(boost_mpfr_ibeta_inv(1.0e-6, 1.0e20, 1.0e20).isFinite)
        #expect(boost_mpfr_ibeta_inv(1.0e-6, 1.0e100, 1.0e100) == 0.5)
        let biTail = boost_mpfr_ibeta_inv(1.0e-200, 2.0, 1.0e-12)
        #expect(biTail.isFinite && biTail > 0.0)
        #expect(boost_mpfr_ibeta_inv(1.0.nextDown, 2.0, 3.0).isFinite)
        #expect(boost_mpfr_ibeta_inv(minSub, 1.0, 5.0).isFinite)
        let biRatioTiny = boost_mpfr_ibeta_inv(0.5, 1.0e-25, 1.0e11)
        #expect(biRatioTiny.isFinite && biRatioTiny >= 0.0 && biRatioTiny <= 1.0)
        let biShapeTiny = boost_mpfr_ibeta_inv(0.5, 1.0e-40, 2.0)
        #expect(biShapeTiny.isFinite && biShapeTiny >= 0.0 && biShapeTiny <= 1.0)
        let biDeepTail = boost_mpfr_ibeta_inv(6.093379484925139e-130, 64_097.97200579357, 7_918_456_422.651216)
        let biDeepExpected = 7.3446266331326347e-06
        #expect(Swift.abs(biDeepTail - biDeepExpected) / biDeepExpected <= 1.0e-14)
        let biTinyAP = boost_mpfr_ibeta_inv(0.9999999999999998, 1.7841939040286086e-18, 214_564_325.9927831)
        let biTinyAExpected = 2.3410207671320589e-63
        #expect(Swift.abs(biTinyAP - biTinyAExpected) / biTinyAExpected <= 1.0e-14)
        let biBoost193Sub = boost_mpfr_ibeta_inv(
            Double(bitPattern: 0x0000_0000_0010_79DA),
            Double(bitPattern: 0x4011_6B21_384F_6887),
            Double(bitPattern: 0x3C40_4434_2A91_AC8C)
        )
        let biBoost193SubExpected = Double(bitPattern: 0x31AF_F858_1452_81D6)
        #expect(Swift.abs(biBoost193Sub - biBoost193SubExpected) / biBoost193SubExpected <= 1.0e-14)
        let biBoost193Tail = boost_mpfr_ibeta_inv(
            Double(bitPattern: 0x0D81_1779_F6A2_9802),
            Double(bitPattern: 0x3FF5_23DD_DC63_693F),
            Double(bitPattern: 0x3F13_DD99_8D18_7013)
        )
        let biBoost193TailExpected = Double(bitPattern: 0x1A6E_FD1D_6C4D_6A0E)
        #expect(Swift.abs(biBoost193Tail - biBoost193TailExpected) / biBoost193TailExpected <= 1.0e-14)
        let pMid = Double(bitPattern: 0x0F18_6F09_4E44_25B1)
        let aMid = Double(bitPattern: 0x4012_C428_A397_16CC)
        let bMid = Double(bitPattern: 0x3CD1_74DA_EC7D_2164)
        let biBoost193Mid = boost_mpfr_ibeta_inv(pMid, aMid, bMid)
        let backMid = boost_mpfr_ibeta(biBoost193Mid, aMid, bMid)
        #expect(Swift.abs(backMid - pMid) / pMid <= 1.0e-13)
    }

    @Test("Stitch boundaries match independent 50-digit Boost and 500-digit MPFR references")
    func verifyStitchBoundaries() {
        func checkRel(_ actual: Double, _ expected: Double, tol: Double = 1.0e-14) {
            #expect(Swift.abs(actual - expected) / Swift.abs(expected) <= tol)
        }

        // ibeta_temme_mp30 across a, b = 1e5
        checkRel(boost_mpfr_ibeta(0.501, 99_999.0, 99_999.0), 0.81445205949997179)
        checkRel(boost_mpfr_ibeta(0.501, 100_001.0, 100_001.0), 0.81445445137415129)
        checkRel(boost_mpfr_ibeta(0.334, 100_001.0, 200_001.0), 0.78038095601070856)
        checkRel(boost_mpfr_ibeta(0.286, 200_000.0, 500_000.0), 0.70174372665234497)
        // Use exact binary64 complements (9/32 + 23/32 == 1.0) so rounding error * PDF doesn't dominate.
        let symSum = boost_mpfr_ibeta(0.28125, 200_000.0, 500_000.0) + boost_mpfr_ibeta(0.71875, 500_000.0, 200_000.0)
        #expect(Swift.abs(symSum - 1.0) <= 1.0e-14)

        // is_poisson_limit across big = 1e12
        checkRel(boost_mpfr_ibeta(2.0e-12, 2.5, 0.99e12), 0.44481073584381686)
        checkRel(boost_mpfr_ibeta(2.0e-12, 2.5, 1.01e12), 0.45632856873009575)
        checkRel(boost_mpfr_ibeta(1.0 - 2.0e-12, 0.99e12, 2.5), 0.55520193906666904)
        checkRel(boost_mpfr_ibeta(1.0 - 2.0e-12, 1.01e12, 2.5), 0.54368423359236095)

        // gamma_p across a = 1e5
        checkRel(boost_mpfr_gamma_p(100_200.0, 99_999.0), 0.73769310510857844)
        checkRel(boost_mpfr_gamma_p(100_200.0, 100_001.0), 0.73562885271161216)

        // lbeta log1p branch vs 500-digit MPFR lgamma
        checkRel(boost_mpfr_lbeta(1.0e-5, 1.0e100), 11.510617107802831)
        checkRel(boost_mpfr_lbeta(1.0e11, 1.01e12), -336_048_292_159.31238)

        // Proven extreme-tail underflow (outside 0.25 * min_mu at a = b = 1e6)
        #expect(boost_mpfr_ibeta(0.01, 1.0e6, 1.0e6) == 0.0)
        #expect(boost_mpfr_ibeta(0.99, 1.0e6, 1.0e6) == 1.0)
    }
}
