import CBoostMPFRBridge
import CMPFRBridge
import Testing

@Suite("CBoostMPFRBridge Verification")
struct CBoostMPFRBridgeTests {
    @Test("boost_mpfr_erfinv matches exact IEEE-754 edge cases and round-trip accuracy")
    func verifyErfInv() {
        #expect(boost_mpfr_erfinv(0.0).bitPattern == (0.0).bitPattern)
        #expect(boost_mpfr_erfinv(-0.0).bitPattern == (-0.0).bitPattern)
        #expect(boost_mpfr_erfinv(1.0) == .infinity)
        #expect(boost_mpfr_erfinv(-1.0) == -.infinity)
        #expect(boost_mpfr_erfinv(-1.1).isNaN)
        #expect(boost_mpfr_erfinv(1.1).isNaN)
        #expect(boost_mpfr_erfinv(.infinity).isNaN)
        #expect(boost_mpfr_erfinv(-.infinity).isNaN)
        #expect(boost_mpfr_erfinv(.nan).isNaN)

        for x in [0.5, -0.85, 0.999999] {
            let y = boost_mpfr_erfinv(x)
            #expect(Swift.abs(mpfr_ieee754_erf(y) - x) <= 1.0e-15)
        }
        let edge = boost_mpfr_erfinv(1.0.nextDown)
        #expect(edge.isFinite && edge > 5.8 && edge < 6.0)
    }

    @Test("boost_mpfr_erfinv is isolated from CMPFRBridge TLS binary64 exponent range")
    func verifyExponentScopeIsolation() {
        let subnormalBefore = mpfr_ieee754_exp(-744.44)
        #expect(subnormalBefore > 0.0 && subnormalBefore < Double.leastNormalMagnitude)

        #expect(boost_mpfr_erfinv(0.999999).isFinite)
        #expect(boost_mpfr_erfinv(1.0.nextDown).isFinite)
        #expect(boost_mpfr_erfinv(Double.leastNonzeroMagnitude) > 0.0)

        let subnormalAfter = mpfr_ieee754_exp(-744.44)
        #expect(subnormalAfter.bitPattern == subnormalBefore.bitPattern)
    }
}
