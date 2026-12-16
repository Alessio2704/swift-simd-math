// MARK: - Shared 64-Byte-Aligned Lookup Tables (Adapted from ARM Optimized Routines, MIT OR Apache-2.0 WITH LLVM-exception)

@usableFromInline
struct ExpTableEntry: Sendable {
    @usableFromInline
    let sbits: Double
    @usableFromInline
    let tail: Double

    @inline(__always)
    init(_ sbits: UInt64, _ tail: Double) {
        self.sbits = Double(bitPattern: sbits)
        self.tail = tail
    }
}

@usableFromInline
struct ExpTablePointerBox: @unchecked Sendable {
    @usableFromInline
    let pointer: UnsafePointer<ExpTableEntry>

    @inline(__always)
    init(_ pointer: UnsafePointer<ExpTableEntry>) {
        self.pointer = pointer
    }
}

extension SIMDMath {
    @usableFromInline
    static let expTablePointer: ExpTablePointerBox = {
        let count = 128
        let raw = UnsafeMutableRawPointer.allocate(
            byteCount: count * MemoryLayout<ExpTableEntry>.stride,
            alignment: 64
        )
        let start = raw.bindMemory(to: ExpTableEntry.self, capacity: count)
        _ = UnsafeMutableBufferPointer(start: start, count: count).initialize(fromContentsOf: Self.expTableEntries)
        return ExpTablePointerBox(UnsafePointer(start))
    }()

    /// 128-entry `2^(j / 128)` table with `(sbits, tail)` where `sbits = bits(rounded) - (j << 45)` and `tail = (exact - rounded) / rounded`.
    private static let expTableEntries: [ExpTableEntry] = [
        ExpTableEntry(0x3FF0_0000_0000_0000, 0x0.0p+0), ExpTableEntry(0x3FEF_F63D_A9FB_3335, 0x1.b3b4f1a88bf6ep-54),
        ExpTableEntry(0x3FEF_EC9A_3E77_8061, -0x1.160139cd8dc5dp-56),
        ExpTableEntry(0x3FEF_E315_E86E_7F85, -0x1.05e7a108766d1p-54),
        ExpTableEntry(0x3FEF_D9B0_D315_8574, 0x1.cd2523567f613p-55),
        ExpTableEntry(0x3FEF_D06B_29DD_F6DE, -0x1.bce8023f98efap-55),
        ExpTableEntry(0x3FEF_C745_1875_9BC8, 0x1.0f74e61e6c861p-57),
        ExpTableEntry(0x3FEF_BE3E_CAC6_F383, 0x1.0a3e45b33d399p-54),
        ExpTableEntry(0x3FEF_B558_6CF9_890F, 0x1.79aa65d837b6dp-54),
        ExpTableEntry(0x3FEF_AC92_2B72_47F7, 0x1.eb51a92fdeffcp-55),
        ExpTableEntry(0x3FEF_A3EC_32D3_D1A2, 0x1.ebe3d702f9cd1p-60),
        ExpTableEntry(0x3FEF_9B66_AFFE_D31B, -0x1.a033489906e0bp-57),
        ExpTableEntry(0x3FEF_9301_D012_5B51, -0x1.556522a2fbd0ep-54),
        ExpTableEntry(0x3FEF_8ABD_C06C_31CC, -0x1.080ef8c4eea55p-58),
        ExpTableEntry(0x3FEF_829A_AEA9_2DE0, -0x1.1c923b9d5f416p-54),
        ExpTableEntry(0x3FEF_7A98_C8A5_8E51, 0x1.0d3e3e95c55afp-55),
        ExpTableEntry(0x3FEF_72B8_3C7D_517B, -0x1.01b15eaa59348p-55),
        ExpTableEntry(0x3FEF_6AF9_388C_8DEA, -0x1.f1ff055de323dp-55),
        ExpTableEntry(0x3FEF_635B_EB6F_CB75, 0x1.b898c3f1353bfp-55),
        ExpTableEntry(0x3FEF_5BE0_8404_5CD4, -0x1.6d99c7611eb26p-54),
        ExpTableEntry(0x3FEF_5487_3168_B9AA, 0x1.aecf73e3a2f60p-54),
        ExpTableEntry(0x3FEF_4D50_22FC_D91D, -0x1.fe782cb86389dp-55),
        ExpTableEntry(0x3FEF_463B_8862_8CD6, 0x1.a6f4144a6c38dp-55),
        ExpTableEntry(0x3FEF_3F49_917D_DC96, 0x1.07a05b0e4047dp-55),
        ExpTableEntry(0x3FEF_387A_6E75_6238, 0x1.68efde3a8a894p-54),
        ExpTableEntry(0x3FEF_31CE_4FB2_A63F, 0x1.75e18f274487dp-55),
        ExpTableEntry(0x3FEF_2B45_65E2_7CDD, 0x1.0472b981fe7f2p-55),
        ExpTableEntry(0x3FEF_24DF_E1F5_6381, -0x1.6b87b3f71085ep-54),
        ExpTableEntry(0x3FEF_1E9D_F51F_DEE1, 0x1.2f7e16d09ab31p-55),
        ExpTableEntry(0x3FEF_187F_D0DA_D990, -0x1.d219b1a6fbffap-60),
        ExpTableEntry(0x3FEF_1285_A6E4_030B, 0x1.b3782720c0ab4p-55),
        ExpTableEntry(0x3FEF_0CAF_A93E_2F56, 0x1.e149289cecb8fp-57),
        ExpTableEntry(0x3FEF_06FE_0A31_B715, 0x1.34d754db0abb6p-55),
        ExpTableEntry(0x3FEF_0170_FC4C_D831, 0x1.64201e2ac744cp-55),
        ExpTableEntry(0x3FEE_FC08_B264_16FF, 0x1.fdd395dd3f84ap-55),
        ExpTableEntry(0x3FEE_F6C5_5F92_9FF1, -0x1.6a3803b8e5b04p-55),
        ExpTableEntry(0x3FEE_F1A7_373A_A9CB, -0x1.24aedcc4b5068p-54),
        ExpTableEntry(0x3FEE_ECAE_6D05_D866, -0x1.907f81b512d8ep-54),
        ExpTableEntry(0x3FEE_E7DB_34E5_9FF7, -0x1.1d1e83e9436d2p-56),
        ExpTableEntry(0x3FEE_E32D_C313_A8E5, -0x1.91919b3ce1b15p-54),
        ExpTableEntry(0x3FEE_DEA6_4C12_3422, 0x1.59f48a72a4c6dp-55),
        ExpTableEntry(0x3FEE_DA45_04AC_801C, -0x1.312607a28698ap-54),
        ExpTableEntry(0x3FEE_D60A_21F7_2E2A, -0x1.8a78f4817895bp-58),
        ExpTableEntry(0x3FEE_D1F5_D950_A897, -0x1.c2c9b67499a1bp-56),
        ExpTableEntry(0x3FEE_CE08_6061_892D, 0x1.363ed60c2ac11p-59),
        ExpTableEntry(0x3FEE_CA41_ED1D_0057, 0x1.666093b0664efp-54),
        ExpTableEntry(0x3FEE_C6A2_B5C1_3CD0, 0x1.ecce1daa10379p-57),
        ExpTableEntry(0x3FEE_C32A_F0D7_D3DE, 0x1.3ff8e3f0f1230p-54),
        ExpTableEntry(0x3FEE_BFDA_D536_2A27, 0x1.690cebb7aafb0p-56),
        ExpTableEntry(0x3FEE_BCB2_99FD_DD0D, 0x1.31dbdeb54e077p-54),
        ExpTableEntry(0x3FEE_B9B2_769D_2CA7, -0x1.f94340071a38ep-55),
        ExpTableEntry(0x3FEE_B6DA_A2CF_6642, -0x1.7deccdc93a349p-55),
        ExpTableEntry(0x3FEE_B42B_569D_4F82, -0x1.8dec6bd0f385fp-56),
        ExpTableEntry(0x3FEE_B1A4_CA5D_920F, -0x1.61246ec7b5cf6p-55),
        ExpTableEntry(0x3FEE_AF47_36B5_27DA, 0x1.3350518fdd78ep-54),
        ExpTableEntry(0x3FEE_AD12_D497_C7FD, 0x1.b98b72f8a9b05p-56),
        ExpTableEntry(0x3FEE_AB07_DD48_5429, 0x1.063e1e21c5409p-54),
        ExpTableEntry(0x3FEE_A926_8A59_46B7, 0x1.4c7855019c6eap-60),
        ExpTableEntry(0x3FEE_A76F_15AD_2148, 0x1.432e62b64c035p-54),
        ExpTableEntry(0x3FEE_A5E1_B976_DC09, -0x1.ce44a6199769fp-55),
        ExpTableEntry(0x3FEE_A47E_B03A_5585, -0x1.c33c53bef4da8p-55),
        ExpTableEntry(0x3FEE_A346_34CC_C320, -0x1.45378892be9aep-55),
        ExpTableEntry(0x3FEE_A238_8255_2225, -0x1.3cedd78565858p-54),
        ExpTableEntry(0x3FEE_A155_D44C_A973, 0x1.710aa807e1964p-58),
        ExpTableEntry(0x3FEE_A09E_667F_3BCD, -0x1.3b3efbf5e2228p-54),
        ExpTableEntry(0x3FEE_A012_750B_DABF, -0x1.a12ad8734b982p-57),
        ExpTableEntry(0x3FEE_9FB2_3C65_1A2F, -0x1.367efb86da9eep-57),
        ExpTableEntry(0x3FEE_9F7D_F951_9484, -0x1.0dc3d54e08851p-55),
        ExpTableEntry(0x3FEE_9F75_E8EC_5F74, -0x1.81f647e5a3ecfp-56),
        ExpTableEntry(0x3FEE_9F9A_48A5_8174, -0x1.6ee4ac08b7db0p-55),
        ExpTableEntry(0x3FEE_9FEB_5642_67C9, -0x1.619321e55e68ap-55),
        ExpTableEntry(0x3FEE_A069_4FDE_5D3F, 0x1.09ccb5e09d4d3p-54),
        ExpTableEntry(0x3FEE_A114_73EB_0187, -0x1.b32dcb94da51dp-56),
        ExpTableEntry(0x3FEE_A1ED_0130_C132, 0x1.4ecfd5467c06bp-54),
        ExpTableEntry(0x3FEE_A2F3_36CF_4E62, 0x1.5ebe1abd66c55p-57),
        ExpTableEntry(0x3FEE_A427_543E_1A12, -0x1.8a1c52fb3cf42p-55),
        ExpTableEntry(0x3FEE_A589_994C_CE13, -0x1.369b6f13b3734p-54),
        ExpTableEntry(0x3FEE_A71A_4623_C7AD, -0x1.05e843a19ff1ep-55),
        ExpTableEntry(0x3FEE_A8D9_9B44_92ED, -0x1.4d450d872576ep-54),
        ExpTableEntry(0x3FEE_AAC7_D98A_6699, 0x1.0ad675b0e8a00p-54),
        ExpTableEntry(0x3FEE_ACE5_422A_A0DB, 0x1.db72fc1f0eab4p-55),
        ExpTableEntry(0x3FEE_AF32_16B5_448C, -0x1.5b6609cc5e7ffp-57),
        ExpTableEntry(0x3FEE_B1AE_9915_7736, 0x1.bf68359f35f44p-56),
        ExpTableEntry(0x3FEE_B45B_0B91_FFC6, -0x1.3091fa71e3d83p-54),
        ExpTableEntry(0x3FEE_B737_B0CD_C5E5, -0x1.da9b88b6c1e29p-58),
        ExpTableEntry(0x3FEE_BA44_CBC8_520F, -0x1.c23f97c90b959p-57),
        ExpTableEntry(0x3FEE_BD82_9FDE_4E50, -0x1.2434322f4f9aap-54),
        ExpTableEntry(0x3FEE_C0F1_70CA_07BA, -0x1.5ca6cd7668e4bp-55),
        ExpTableEntry(0x3FEE_C491_82A3_F090, 0x1.1affc2b91ce27p-56),
        ExpTableEntry(0x3FEE_C863_19E3_2323, 0x1.dd235e10a73bbp-57),
        ExpTableEntry(0x3FEE_CC66_7B5D_E565, -0x1.7c50422622263p-55),
        ExpTableEntry(0x3FEE_D09B_EC4A_2D33, 0x1.b1c86e3e231d5p-55),
        ExpTableEntry(0x3FEE_D503_B23E_255D, -0x1.1bbd1d3bcbb15p-54),
        ExpTableEntry(0x3FEE_D99E_1330_B358, 0x1.0cc319cee31d2p-54),
        ExpTableEntry(0x3FEE_DE6B_5579_FDBF, 0x1.469846e735ab3p-55),
        ExpTableEntry(0x3FEE_E36B_BFD3_F37A, -0x1.2dfcd978e9db4p-55),
        ExpTableEntry(0x3FEE_E89F_995A_D3AD, 0x1.c1a7792cb3387p-55),
        ExpTableEntry(0x3FEE_EE07_298D_B666, -0x1.07b8f4ad1d9fap-54),
        ExpTableEntry(0x3FEE_F3A2_B84F_15FB, -0x1.5c3d956dcaebap-58),
        ExpTableEntry(0x3FEE_F972_8DE5_593A, -0x1.0a40e3da6f640p-54),
        ExpTableEntry(0x3FEE_FF76_F2FB_5E47, -0x1.8d6f438ad9334p-57),
        ExpTableEntry(0x3FEF_05B0_30A1_064A, -0x1.1eee26b588a35p-54),
        ExpTableEntry(0x3FEF_0C1E_904B_C1D2, 0x1.4ffd70a5fddcdp-56),
        ExpTableEntry(0x3FEF_12C2_5BD7_1E09, -0x1.1bdfbfa9298acp-54),
        ExpTableEntry(0x3FEF_199B_DD85_529C, 0x1.36eae30af0cb3p-56),
        ExpTableEntry(0x3FEF_20AB_5FFF_D07A, 0x1.ee3325c9ffd94p-55),
        ExpTableEntry(0x3FEF_27F1_2E57_D14B, 0x1.4e08fd10959acp-55),
        ExpTableEntry(0x3FEF_2F6D_9406_E7B5, 0x1.3cdaf384e1a67p-57),
        ExpTableEntry(0x3FEF_3720_DCEF_9069, 0x1.76b2c6c921968p-57),
        ExpTableEntry(0x3FEF_3F0B_555D_C3FA, -0x1.08a1883ccb5d2p-55),
        ExpTableEntry(0x3FEF_472D_4A07_897C, -0x1.fad5d3ffffa6fp-55),
        ExpTableEntry(0x3FEF_4F87_080D_89F2, -0x1.00dae3875a949p-54),
        ExpTableEntry(0x3FEF_5818_DCFB_A487, 0x1.4a385a63d07a7p-56),
        ExpTableEntry(0x3FEF_60E3_16C9_8398, -0x1.2919e2040220fp-55),
        ExpTableEntry(0x3FEF_69E6_03DB_3285, 0x1.e5a50d5c192acp-55),
        ExpTableEntry(0x3FEF_7321_F301_B460, 0x1.43a59ac016b4bp-55),
        ExpTableEntry(0x3FEF_7C97_337B_9B5F, -0x1.2d52107b43e1fp-55),
        ExpTableEntry(0x3FEF_8646_14F5_A129, -0x1.92ab93b470dc9p-55),
        ExpTableEntry(0x3FEF_902E_E78B_3FF6, 0x1.4b604603a88d3p-56),
        ExpTableEntry(0x3FEF_9A51_FBC7_4C83, 0x1.3c5ec519d7271p-55),
        ExpTableEntry(0x3FEF_A4AF_A2A4_90DA, -0x1.ff7128fd391f0p-55),
        ExpTableEntry(0x3FEF_AF48_2D8E_67F1, -0x1.dae98e223747dp-55),
        ExpTableEntry(0x3FEF_BA1B_EE61_5A27, 0x1.ec3bc41aa2008p-55),
        ExpTableEntry(0x3FEF_C52B_376B_BA97, 0x1.42b94c3a9eb32p-55),
        ExpTableEntry(0x3FEF_D076_5B6E_4540, 0x1.a64a931d185eep-55),
        ExpTableEntry(0x3FEF_DBFD_AD9C_BE14, -0x1.e37bae43be3edp-55),
        ExpTableEntry(0x3FEF_E7C1_819E_90D8, 0x1.7893b4d91cd9dp-56),
        ExpTableEntry(0x3FEF_F3C2_2B8F_71F1, 0x1.305c14160cc89p-58)
    ]
}

@usableFromInline
struct LogTableEntry: Sendable {
    @usableFromInline
    let invC: Double
    @usableFromInline
    let logC: Double

    @inline(__always)
    init(_ invC: Double, _ logC: Double) {
        self.invC = invC
        self.logC = logC
    }
}

@usableFromInline
struct LogTablePointerBox: @unchecked Sendable {
    @usableFromInline
    let pointer: UnsafePointer<LogTableEntry>

    @inline(__always)
    init(_ pointer: UnsafePointer<LogTableEntry>) {
        self.pointer = pointer
    }
}

extension SIMDMath {
    @usableFromInline
    static let logTablePointer: LogTablePointerBox = {
        let count = 128
        let raw = UnsafeMutableRawPointer.allocate(
            byteCount: count * MemoryLayout<LogTableEntry>.stride,
            alignment: 64
        )
        let start = raw.bindMemory(to: LogTableEntry.self, capacity: count)
        _ = UnsafeMutableBufferPointer(start: start, count: count).initialize(fromContentsOf: Self.logTableEntries)
        return LogTablePointerBox(UnsafePointer(start))
    }()

    /// 128-entry 16-byte Gal accurate table for `log`/`log2`/`log10` (`|z * invC - 1| <= 0.0039`, `ln(1/invC)` within `2^-56.8` of `logC`).
    private static let logTableEntries: [LogTableEntry] = [
        LogTableEntry(0x1.6a133d0d8ef57p+0, -0x1.62fe995db20e7p-2),
        LogTableEntry(0x1.6815f2f482d8ep+0, -0x1.5d5a48dc99eacp-2),
        LogTableEntry(0x1.661e39bef4c8bp+0, -0x1.57bde25a41cc2p-2),
        LogTableEntry(0x1.642bfa31918bap+0, -0x1.52294fc1be497p-2),
        LogTableEntry(0x1.623f1d91a3dcep+0, -0x1.4c9c7b5a22e12p-2),
        LogTableEntry(0x1.60578da18e4b7p+0, -0x1.47174fc45514cp-2),
        LogTableEntry(0x1.5e75349d79ab2p+0, -0x1.4199b7f93225cp-2),
        LogTableEntry(0x1.5c97fd382d203p+0, -0x1.3c239f47ec8e4p-2),
        LogTableEntry(0x1.5abfd297c4ae3p+0, -0x1.36b4f153c7963p-2),
        LogTableEntry(0x1.58eca052cbb56p+0, -0x1.314d9a12b90acp-2),
        LogTableEntry(0x1.571e526d337f3p+0, -0x1.2bed85cb66237p-2),
        LogTableEntry(0x1.5554d55587554p+0, -0x1.2694a1139bb91p-2),
        LogTableEntry(0x1.539015e221291p+0, -0x1.2142d8ce904bcp-2),
        LogTableEntry(0x1.51d0014e81dd8p+0, -0x1.1bf81a2b59dafp-2),
        LogTableEntry(0x1.50148538bef44p+0, -0x1.16b452a36fba5p-2),
        LogTableEntry(0x1.4e5d8f9eefc2ap+0, -0x1.11776ff8f7749p-2),
        LogTableEntry(0x1.4cab0edcc4330p+0, -0x1.0c4160355db71p-2),
        LogTableEntry(0x1.4afcf1a92ff8ap+0, -0x1.071211a7fe3bap-2),
        LogTableEntry(0x1.4953271414884p+0, -0x1.01e972e4993acp-2),
        LogTableEntry(0x1.47ad9e840d616p+0, -0x1.f98ee5840a229p-3),
        LogTableEntry(0x1.460c47b4466f1p+0, -0x1.ef5800b1a7039p-3),
        LogTableEntry(0x1.446f12b26471dp+0, -0x1.e52e160408f76p-3),
        LogTableEntry(0x1.42d5efdc7af14p+0, -0x1.db1104ab73ad9p-3),
        LogTableEntry(0x1.4140cfdf152e5p+0, -0x1.d100ac53fd609p-3),
        LogTableEntry(0x1.3fafa3b355841p+0, -0x1.c6fced235e7c8p-3),
        LogTableEntry(0x1.3e225c9cfece1p+0, -0x1.bd05a7b5e8c1fp-3),
        LogTableEntry(0x1.3c98ec28cc829p+0, -0x1.b31abd1d2bedap-3),
        LogTableEntry(0x1.3b13442a8f78ap+0, -0x1.a93c0edcd77bcp-3),
        LogTableEntry(0x1.399156bb8ce0bp+0, -0x1.9f697ee8fffb1p-3),
        LogTableEntry(0x1.38131638d7e94p+0, -0x1.95a2efa400a39p-3),
        LogTableEntry(0x1.36987541aa668p+0, -0x1.8be843dc1440fp-3),
        LogTableEntry(0x1.352166b5dba08p+0, -0x1.82395ec973270p-3),
        LogTableEntry(0x1.33adddb468e54p+0, -0x1.7896240ca9fc0p-3),
        LogTableEntry(0x1.323dcd99dde3fp+0, -0x1.6efe77abdea63p-3),
        LogTableEntry(0x1.30d129ff01d2ap+0, -0x1.65723e11a29c4p-3),
        LogTableEntry(0x1.2f67e6b771aeep+0, -0x1.5bf15c0b1170ap-3),
        LogTableEntry(0x1.2e01f7d028df1p+0, -0x1.527bb6c53fc66p-3),
        LogTableEntry(0x1.2c9f518e4f314p+0, -0x1.491133cc4722ap-3),
        LogTableEntry(0x1.2b3fe86deb411p+0, -0x1.3fb1b90965e3ap-3),
        LogTableEntry(0x1.29e3b1208b252p+0, -0x1.365d2cc0a7f34p-3),
        LogTableEntry(0x1.288aa08c2d74bp+0, -0x1.2d1375901551ap-3),
        LogTableEntry(0x1.2734abca05298p+0, -0x1.23d47a6db43a4p-3),
        LogTableEntry(0x1.25e1c82550617p+0, -0x1.1aa022a5dcdaap-3),
        LogTableEntry(0x1.2491eb1a3f930p+0, -0x1.117655d9d1813p-3),
        LogTableEntry(0x1.23450a54dba6dp+0, -0x1.0856fbfe2331fp-3),
        LogTableEntry(0x1.21fb1bafffac5p+0, -0x1.fe83fab2e8db9p-4),
        LogTableEntry(0x1.20b4153447c85p+0, -0x1.ec6e85058d731p-4),
        LogTableEntry(0x1.1f6fed170afddp+0, -0x1.da6d68bfd4cfcp-4),
        LogTableEntry(0x1.1e2e99b974424p+0, -0x1.c88078494a32dp-4),
        LogTableEntry(0x1.1cf011a77c10ep+0, -0x1.b6a786a1a4726p-4),
        LogTableEntry(0x1.1bb44b970932fp+0, -0x1.a4e2675ee99cdp-4),
        LogTableEntry(0x1.1a7b3e66fdd4ep+0, -0x1.9330eeaa2fe75p-4),
        LogTableEntry(0x1.1944e11e5c4fep+0, -0x1.8192f13d6afadp-4),
        LogTableEntry(0x1.18112aeb68517p+0, -0x1.70084460bfd0bp-4),
        LogTableEntry(0x1.16e01322d5f04p+0, -0x1.5e90bde85f168p-4),
        LogTableEntry(0x1.15b1913ef8fb3p+0, -0x1.4d2c343221c51p-4),
        LogTableEntry(0x1.14859cdef96f7p+0, -0x1.3bda7e2330a53p-4),
        LogTableEntry(0x1.135c2dc600880p+0, -0x1.2a9b7324fdf35p-4),
        LogTableEntry(0x1.12353bda8b2f0p+0, -0x1.196eeb242a873p-4),
        LogTableEntry(0x1.1110bf25a305fp+0, -0x1.0854be8db8a7dp-4),
        LogTableEntry(0x1.0feeafd22f3a0p+0, -0x1.ee998c9acca54p-5),
        LogTableEntry(0x1.0ecf062c2f8acp+0, -0x1.ccadb7950ec00p-5),
        LogTableEntry(0x1.0db1baa02456cp+0, -0x1.aae5b1ce99434p-5),
        LogTableEntry(0x1.0c96c5ba559d0p+0, -0x1.89412ffbc9c24p-5),
        LogTableEntry(0x1.0b7e20262bce2p+0, -0x1.67bfe7bce77f7p-5),
        LogTableEntry(0x1.0a67c2ad9a228p+0, -0x1.46618f9bc3039p-5),
        LogTableEntry(0x1.0953a63877421p+0, -0x1.2525df06d7919p-5),
        LogTableEntry(0x1.0841c3cbdf8bdp+0, -0x1.040c8e4d2cf57p-5),
        LogTableEntry(0x1.07321489af05cp+0, -0x1.c62aad396ce40p-6),
        LogTableEntry(0x1.062491afd58edp+0, -0x1.847fe3f788908p-6),
        LogTableEntry(0x1.05193497e23e0p+0, -0x1.43183691936ccp-6),
        LogTableEntry(0x1.040ff6b65b3f0p+0, -0x1.01f31c670d4a5p-6),
        LogTableEntry(0x1.0308d19a52f5dp+0, -0x1.82201cf559b8ep-7),
        LogTableEntry(0x1.0203beecca1a6p+0, -0x1.00dd0ecbac810p-7),
        LogTableEntry(0x1.0100b8703b28ap+0, -0x1.00380d5641cfbp-8), LogTableEntry(0x1.0000000000000p+0, 0x0.0p+0),
        LogTableEntry(0x1.fc06d493022efp-1, 0x1.fe9188c4cc950p-8),
        LogTableEntry(0x1.f81e6ac3d4356p-1, 0x1.fc516f6a805a9p-7),
        LogTableEntry(0x1.f44546ef6c607p-1, 0x1.7bb4dd65e8588p-6),
        LogTableEntry(0x1.f07b1038fd67fp-1, 0x1.f84c99985e0d5p-6),
        LogTableEntry(0x1.ecbf706ff00e9p-1, 0x1.39f9ce5fa543ep-5),
        LogTableEntry(0x1.e91213f647cc2p-1, 0x1.7756c10a99bb5p-5),
        LogTableEntry(0x1.e572a9a84c5e9p-1, 0x1.b43ee81e1b729p-5),
        LogTableEntry(0x1.e1e0e2c52e595p-1, 0x1.f0b3fced7e3c7p-5),
        LogTableEntry(0x1.de5c72d8c1daap-1, 0x1.165bd78c7174fp-4),
        LogTableEntry(0x1.dae50fa62c371p-1, 0x1.3425d26aad3dfp-4),
        LogTableEntry(0x1.d77a7113729f0p-1, 0x1.51b8bd99933c7p-4),
        LogTableEntry(0x1.d41c511600ce8p-1, 0x1.6f15632fed514p-4),
        LogTableEntry(0x1.d0ca6b9fe47edp-1, 0x1.8c3c88f422180p-4),
        LogTableEntry(0x1.cd847e8df24b9p-1, 0x1.a92ef07af57c6p-4),
        LogTableEntry(0x1.ca4a4996928aap-1, 0x1.c5ed574605eb7p-4),
        LogTableEntry(0x1.c71b8e3953d76p-1, 0x1.e27876e0bc9abp-4),
        LogTableEntry(0x1.c3f80faf345ccp-1, 0x1.fed104fbed182p-4),
        LogTableEntry(0x1.c0df92db64d5ap-1, 0x1.0d7bd9c505df1p-3),
        LogTableEntry(0x1.bdd1de3ce7540p-1, 0x1.1b76986c2577ep-3),
        LogTableEntry(0x1.baceb9e09dcf6p-1, 0x1.295913d417cbep-3),
        LogTableEntry(0x1.b7d5ef53e5008p-1, 0x1.37239fa435c7cp-3),
        LogTableEntry(0x1.b4e74997cd23ap-1, 0x1.44d68dd612285p-3),
        LogTableEntry(0x1.b2029514cf236p-1, 0x1.52722ec0d2a4ap-3),
        LogTableEntry(0x1.af279f8eeba19p-1, 0x1.5ff6d1247fc04p-3),
        LogTableEntry(0x1.ac56381a5b340p-1, 0x1.6d64c2347bd54p-3),
        LogTableEntry(0x1.a98e2f10a4b30p-1, 0x1.7abc4da1d4c7cp-3),
        LogTableEntry(0x1.a6cf5606173f4p-1, 0x1.87fdbda568ea5p-3),
        LogTableEntry(0x1.a4197fbfb657cp-1, 0x1.95295b0986a05p-3),
        LogTableEntry(0x1.a16c80298d4e3p-1, 0x1.a23f6d33256a5p-3),
        LogTableEntry(0x1.9ec82c4d4a2e3p-1, 0x1.af403a2b425f3p-3),
        LogTableEntry(0x1.9c2c5a494ae18p-1, 0x1.bc2c06a77eb67p-3),
        LogTableEntry(0x1.9998e14803060p-1, 0x1.c903161269dfcp-3),
        LogTableEntry(0x1.970d997786c2dp-1, 0x1.d5c5aa946a7f4p-3),
        LogTableEntry(0x1.948a5c01b6e80p-1, 0x1.e274051acb7cfp-3),
        LogTableEntry(0x1.920f03045b9ccp-1, 0x1.ef0e65605ab8ap-3),
        LogTableEntry(0x1.8f9b6989d0b3ep-1, 0x1.fb9509f45ba6ap-3),
        LogTableEntry(0x1.8d2f6b81cea83p-1, 0x1.0404182105b81p-2),
        LogTableEntry(0x1.8acae5ba822c1p-1, 0x1.0a340a4bd7bdcp-2),
        LogTableEntry(0x1.886db5d9e4e95p-1, 0x1.105a7916b287fp-2),
        LogTableEntry(0x1.8617ba575a4c3p-1, 0x1.16778195cb632p-2),
        LogTableEntry(0x1.83c8d2756b467p-1, 0x1.1c8b4058e747ep-2),
        LogTableEntry(0x1.8180de3bdf853p-1, 0x1.2295d16e49b3bp-2),
        LogTableEntry(0x1.7f3fbe71e261ap-1, 0x1.28975065fa525p-2),
        LogTableEntry(0x1.7d0554988d54cp-1, 0x1.2e8fd8546fb6dp-2),
        LogTableEntry(0x1.7ad182e57881dp-1, 0x1.347f83d596c53p-2),
        LogTableEntry(0x1.78a42c3d8966ep-1, 0x1.3a666d0f9e798p-2),
        LogTableEntry(0x1.767d342ff6222p-1, 0x1.4044adb59c23cp-2),
        LogTableEntry(0x1.745c7ef16e8dfp-1, 0x1.461a5f0a2b954p-2),
        LogTableEntry(0x1.7241f1577125ep-1, 0x1.4be799e1f7559p-2),
        LogTableEntry(0x1.702d70d3bb55fp-1, 0x1.51ac76a652411p-2),
        LogTableEntry(0x1.6e1ee37001edcp-1, 0x1.57690d5763182p-2),
        LogTableEntry(0x1.6c162fc99cc3bp-1, 0x1.5d1d758ec9a1ap-2)
    ]
}
