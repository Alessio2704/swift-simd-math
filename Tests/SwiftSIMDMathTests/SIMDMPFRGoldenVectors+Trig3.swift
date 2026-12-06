import SwiftSIMDMathTestSupport

// MARK: - MPFR-Certified Unary Golden Vectors (Trig & Pi-Trig) (Part 3)

extension SIMDUnaryOperation {
    static let atanGoldenVectors: [UnaryGoldenVector] = [
        UnaryGoldenVector(
            inputBits: 0xFFEF_FFFF_FFFF_FFFF, expectedBits: 0xBFF9_21FB_5444_2D18, maxULP: 2, label: "anchor-0"),
        UnaryGoldenVector(
            inputBits: 0xC003_504F_333F_9DE6, expectedBits: 0xBFF2_D97C_7F33_21D2, maxULP: 2, label: "anchor-1"),
        UnaryGoldenVector(
            inputBits: 0xBFDA_8279_99FC_EF31, expectedBits: 0xBFD9_21FB_5444_2D17, maxULP: 2, label: "anchor-2"),
        UnaryGoldenVector(
            inputBits: 0x8000_0000_0000_0000, expectedBits: 0x8000_0000_0000_0000, maxULP: 2, label: "anchor-3"),
        UnaryGoldenVector(
            inputBits: 0x0000_0000_0000_0000, expectedBits: 0x0000_0000_0000_0000, maxULP: 2, label: "anchor-4"),
        UnaryGoldenVector(
            inputBits: 0x3FDA_8279_99FC_EF31, expectedBits: 0x3FD9_21FB_5444_2D17, maxULP: 2, label: "anchor-5"),
        UnaryGoldenVector(
            inputBits: 0x4003_504F_333F_9DE6, expectedBits: 0x3FF2_D97C_7F33_21D2, maxULP: 2, label: "anchor-6"),
        UnaryGoldenVector(
            inputBits: 0x7FEF_FFFF_FFFF_FFFF, expectedBits: 0x3FF9_21FB_5444_2D18, maxULP: 2, label: "anchor-7"),
        UnaryGoldenVector(
            inputBits: 0x3FDB_D21E_1BB5_CBD6, expectedBits: 0x3FDA_3E61_C98E_CBB5, maxULP: 2, label: "worst-0"),
        UnaryGoldenVector(
            inputBits: 0xBFDB_D21E_1BB5_CBD6, expectedBits: 0xBFDA_3E61_C98E_CBB5, maxULP: 2, label: "worst-1"),
        UnaryGoldenVector(
            inputBits: 0x3FAE_65C3_7311_11B0, expectedBits: 0x3FAE_5CA3_C19D_5850, maxULP: 2, label: "worst-2"),
        UnaryGoldenVector(
            inputBits: 0x4003_504F_333F_9DE3, expectedBits: 0x3FF2_D97C_7F33_21D1, maxULP: 2, label: "worst-3"),
        UnaryGoldenVector(
            inputBits: 0x4044_48CC_36B5_0EF6, expectedBits: 0x3FF8_BD09_A942_72A5, maxULP: 2, label: "worst-4"),
        UnaryGoldenVector(
            inputBits: 0xBFAE_65C3_7311_11B0, expectedBits: 0xBFAE_5CA3_C19D_5850, maxULP: 2, label: "worst-5"),
        UnaryGoldenVector(
            inputBits: 0xC003_504F_333F_9DE3, expectedBits: 0xBFF2_D97C_7F33_21D1, maxULP: 2, label: "worst-6"),
        UnaryGoldenVector(
            inputBits: 0xC044_48CC_36B5_0EF6, expectedBits: 0xBFF8_BD09_A942_72A5, maxULP: 2, label: "worst-7")
    ]

    static let sinpiGoldenVectors: [UnaryGoldenVector] = [
        UnaryGoldenVector(
            inputBits: 0xFFEF_FFFF_FFFF_FFFF, expectedBits: 0x8000_0000_0000_0000, maxULP: 2, label: "anchor-0"),
        UnaryGoldenVector(
            inputBits: 0xC340_0000_0000_0000, expectedBits: 0x8000_0000_0000_0000, maxULP: 2, label: "anchor-1"),
        UnaryGoldenVector(
            inputBits: 0xC330_0000_0000_0001, expectedBits: 0x8000_0000_0000_0000, maxULP: 2, label: "anchor-2"),
        UnaryGoldenVector(
            inputBits: 0xC330_0000_0000_0000, expectedBits: 0x8000_0000_0000_0000, maxULP: 2, label: "anchor-3"),
        UnaryGoldenVector(
            inputBits: 0xC32F_FFFF_FFFF_FFFF, expectedBits: 0x3FF0_0000_0000_0000, maxULP: 2, label: "anchor-4"),
        UnaryGoldenVector(
            inputBits: 0xC004_0000_0000_0000, expectedBits: 0xBFF0_0000_0000_0000, maxULP: 2, label: "anchor-5"),
        UnaryGoldenVector(
            inputBits: 0xBFF8_0000_0000_0000, expectedBits: 0x3FF0_0000_0000_0000, maxULP: 2, label: "anchor-6"),
        UnaryGoldenVector(
            inputBits: 0xBFF0_0000_0000_0000, expectedBits: 0x8000_0000_0000_0000, maxULP: 2, label: "anchor-7"),
        UnaryGoldenVector(
            inputBits: 0xBFE0_0000_0000_0000, expectedBits: 0xBFF0_0000_0000_0000, maxULP: 2, label: "anchor-8"),
        UnaryGoldenVector(
            inputBits: 0xBFD0_0000_0000_0000, expectedBits: 0xBFE6_A09E_667F_3BCD, maxULP: 2, label: "anchor-9"),
        UnaryGoldenVector(
            inputBits: 0x8000_0000_0000_0001, expectedBits: 0x8000_0000_0000_0003, maxULP: 2, label: "anchor-10"),
        UnaryGoldenVector(
            inputBits: 0x8000_0000_0000_0000, expectedBits: 0x8000_0000_0000_0000, maxULP: 2, label: "anchor-11"),
        UnaryGoldenVector(
            inputBits: 0x0000_0000_0000_0000, expectedBits: 0x0000_0000_0000_0000, maxULP: 2, label: "anchor-12"),
        UnaryGoldenVector(
            inputBits: 0x0000_0000_0000_0001, expectedBits: 0x0000_0000_0000_0003, maxULP: 2, label: "anchor-13"),
        UnaryGoldenVector(
            inputBits: 0x3FD0_0000_0000_0000, expectedBits: 0x3FE6_A09E_667F_3BCD, maxULP: 2, label: "anchor-14"),
        UnaryGoldenVector(
            inputBits: 0x3FE0_0000_0000_0000, expectedBits: 0x3FF0_0000_0000_0000, maxULP: 2, label: "anchor-15"),
        UnaryGoldenVector(
            inputBits: 0x3FF0_0000_0000_0000, expectedBits: 0x0000_0000_0000_0000, maxULP: 2, label: "anchor-16"),
        UnaryGoldenVector(
            inputBits: 0x3FF8_0000_0000_0000, expectedBits: 0xBFF0_0000_0000_0000, maxULP: 2, label: "anchor-17"),
        UnaryGoldenVector(
            inputBits: 0x4004_0000_0000_0000, expectedBits: 0x3FF0_0000_0000_0000, maxULP: 2, label: "anchor-18"),
        UnaryGoldenVector(
            inputBits: 0x430F_FFFF_FFFF_FFFF, expectedBits: 0xBFD8_7DE2_A6AE_A963, maxULP: 2, label: "anchor-19"),
        UnaryGoldenVector(
            inputBits: 0x4310_0000_0000_0000, expectedBits: 0x0000_0000_0000_0000, maxULP: 2, label: "anchor-20"),
        UnaryGoldenVector(
            inputBits: 0x432F_FFFF_FFFF_FFFF, expectedBits: 0xBFF0_0000_0000_0000, maxULP: 2, label: "anchor-21"),
        UnaryGoldenVector(
            inputBits: 0x4330_0000_0000_0000, expectedBits: 0x0000_0000_0000_0000, maxULP: 2, label: "anchor-22"),
        UnaryGoldenVector(
            inputBits: 0x4330_0000_0000_0001, expectedBits: 0x0000_0000_0000_0000, maxULP: 2, label: "anchor-23"),
        UnaryGoldenVector(
            inputBits: 0x4340_0000_0000_0000, expectedBits: 0x0000_0000_0000_0000, maxULP: 2, label: "anchor-24"),
        UnaryGoldenVector(
            inputBits: 0x7FEF_FFFF_FFFF_FFFF, expectedBits: 0x0000_0000_0000_0000, maxULP: 2, label: "anchor-25"),
        UnaryGoldenVector(
            inputBits: 0x3FDF_4849_D5EB_9672, expectedBits: 0x3FEF_FAEA_F7D7_C9E5, maxULP: 2, label: "worst-0"),
        UnaryGoldenVector(
            inputBits: 0x400C_11E3_80D8_0D84, expectedBits: 0xBFEF_FCEA_7800_2104, maxULP: 2, label: "worst-1"),
        UnaryGoldenVector(
            inputBits: 0x404B_40DA_A900_0490, expectedBits: 0x3FEF_FE33_3049_9C63, maxULP: 2, label: "worst-2"),
        UnaryGoldenVector(
            inputBits: 0x4088_F3F7_228E_A658, expectedBits: 0x3FEF_FF3E_1805_FBB6, maxULP: 2, label: "worst-3"),
        UnaryGoldenVector(
            inputBits: 0xBFDF_4849_D5EB_9672, expectedBits: 0xBFEF_FAEA_F7D7_C9E5, maxULP: 2, label: "worst-4"),
        UnaryGoldenVector(
            inputBits: 0xC00C_11E3_80D8_0D84, expectedBits: 0x3FEF_FCEA_7800_2104, maxULP: 2, label: "worst-5"),
        UnaryGoldenVector(
            inputBits: 0xC04B_40DA_A900_0490, expectedBits: 0xBFEF_FE33_3049_9C63, maxULP: 2, label: "worst-6"),
        UnaryGoldenVector(
            inputBits: 0xC088_F3F7_228E_A658, expectedBits: 0xBFEF_FF3E_1805_FBB6, maxULP: 2, label: "worst-7")
    ]

    static let cospiGoldenVectors: [UnaryGoldenVector] = [
        UnaryGoldenVector(
            inputBits: 0xFFEF_FFFF_FFFF_FFFF, expectedBits: 0x3FF0_0000_0000_0000, maxULP: 2, label: "anchor-0"),
        UnaryGoldenVector(
            inputBits: 0xC340_0000_0000_0000, expectedBits: 0x3FF0_0000_0000_0000, maxULP: 2, label: "anchor-1"),
        UnaryGoldenVector(
            inputBits: 0xC330_0000_0000_0001, expectedBits: 0xBFF0_0000_0000_0000, maxULP: 2, label: "anchor-2"),
        UnaryGoldenVector(
            inputBits: 0xC330_0000_0000_0000, expectedBits: 0x3FF0_0000_0000_0000, maxULP: 2, label: "anchor-3"),
        UnaryGoldenVector(
            inputBits: 0xC32F_FFFF_FFFF_FFFF, expectedBits: 0x0000_0000_0000_0000, maxULP: 2, label: "anchor-4"),
        UnaryGoldenVector(
            inputBits: 0xC004_0000_0000_0000, expectedBits: 0x0000_0000_0000_0000, maxULP: 2, label: "anchor-5"),
        UnaryGoldenVector(
            inputBits: 0xBFF8_0000_0000_0000, expectedBits: 0x0000_0000_0000_0000, maxULP: 2, label: "anchor-6"),
        UnaryGoldenVector(
            inputBits: 0xBFF0_0000_0000_0000, expectedBits: 0xBFF0_0000_0000_0000, maxULP: 2, label: "anchor-7"),
        UnaryGoldenVector(
            inputBits: 0xBFE0_0000_0000_0000, expectedBits: 0x0000_0000_0000_0000, maxULP: 2, label: "anchor-8"),
        UnaryGoldenVector(
            inputBits: 0xBFD0_0000_0000_0000, expectedBits: 0x3FE6_A09E_667F_3BCD, maxULP: 2, label: "anchor-9"),
        UnaryGoldenVector(
            inputBits: 0x8000_0000_0000_0001, expectedBits: 0x3FF0_0000_0000_0000, maxULP: 2, label: "anchor-10"),
        UnaryGoldenVector(
            inputBits: 0x8000_0000_0000_0000, expectedBits: 0x3FF0_0000_0000_0000, maxULP: 2, label: "anchor-11"),
        UnaryGoldenVector(
            inputBits: 0x0000_0000_0000_0000, expectedBits: 0x3FF0_0000_0000_0000, maxULP: 2, label: "anchor-12"),
        UnaryGoldenVector(
            inputBits: 0x0000_0000_0000_0001, expectedBits: 0x3FF0_0000_0000_0000, maxULP: 2, label: "anchor-13"),
        UnaryGoldenVector(
            inputBits: 0x3FD0_0000_0000_0000, expectedBits: 0x3FE6_A09E_667F_3BCD, maxULP: 2, label: "anchor-14"),
        UnaryGoldenVector(
            inputBits: 0x3FE0_0000_0000_0000, expectedBits: 0x0000_0000_0000_0000, maxULP: 2, label: "anchor-15"),
        UnaryGoldenVector(
            inputBits: 0x3FF0_0000_0000_0000, expectedBits: 0xBFF0_0000_0000_0000, maxULP: 2, label: "anchor-16"),
        UnaryGoldenVector(
            inputBits: 0x3FF8_0000_0000_0000, expectedBits: 0x0000_0000_0000_0000, maxULP: 2, label: "anchor-17"),
        UnaryGoldenVector(
            inputBits: 0x4004_0000_0000_0000, expectedBits: 0x0000_0000_0000_0000, maxULP: 2, label: "anchor-18"),
        UnaryGoldenVector(
            inputBits: 0x430F_FFFF_FFFF_FFFF, expectedBits: 0x3FED_906B_CF32_8D46, maxULP: 2, label: "anchor-19"),
        UnaryGoldenVector(
            inputBits: 0x4310_0000_0000_0000, expectedBits: 0x3FF0_0000_0000_0000, maxULP: 2, label: "anchor-20"),
        UnaryGoldenVector(
            inputBits: 0x432F_FFFF_FFFF_FFFF, expectedBits: 0x0000_0000_0000_0000, maxULP: 2, label: "anchor-21"),
        UnaryGoldenVector(
            inputBits: 0x4330_0000_0000_0000, expectedBits: 0x3FF0_0000_0000_0000, maxULP: 2, label: "anchor-22"),
        UnaryGoldenVector(
            inputBits: 0x4330_0000_0000_0001, expectedBits: 0xBFF0_0000_0000_0000, maxULP: 2, label: "anchor-23"),
        UnaryGoldenVector(
            inputBits: 0x4340_0000_0000_0000, expectedBits: 0x3FF0_0000_0000_0000, maxULP: 2, label: "anchor-24"),
        UnaryGoldenVector(
            inputBits: 0x7FEF_FFFF_FFFF_FFFF, expectedBits: 0x3FF0_0000_0000_0000, maxULP: 2, label: "anchor-25"),
        UnaryGoldenVector(
            inputBits: 0x3E42_E7DA_0C52_422A, expectedBits: 0x3FEF_FFFF_FFFF_FFFD, maxULP: 2, label: "worst-0"),
        UnaryGoldenVector(
            inputBits: 0x3E82_3EF4_D989_A67E, expectedBits: 0x3FEF_FFFF_FFFF_FCCB, maxULP: 2, label: "worst-1"),
        UnaryGoldenVector(
            inputBits: 0x3ECF_BEFF_6F10_A882, expectedBits: 0x3FEF_FFFF_FFF6_4952, maxULP: 2, label: "worst-2"),
        UnaryGoldenVector(
            inputBits: 0x3F0A_5953_DA6E_0F42, expectedBits: 0x3FEF_FFFF_F94E_F75F, maxULP: 2, label: "worst-3"),
        UnaryGoldenVector(
            inputBits: 0xBE42_E7DA_0C52_422A, expectedBits: 0x3FEF_FFFF_FFFF_FFFD, maxULP: 2, label: "worst-4"),
        UnaryGoldenVector(
            inputBits: 0xBE82_3EF4_D989_A67E, expectedBits: 0x3FEF_FFFF_FFFF_FCCB, maxULP: 2, label: "worst-5"),
        UnaryGoldenVector(
            inputBits: 0xBECF_BEFF_6F10_A882, expectedBits: 0x3FEF_FFFF_FFF6_4952, maxULP: 2, label: "worst-6"),
        UnaryGoldenVector(
            inputBits: 0xBF0A_5953_DA6E_0F42, expectedBits: 0x3FEF_FFFF_F94E_F75F, maxULP: 2, label: "worst-7")
    ]
}
