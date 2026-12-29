// swiftlint:disable file_length
// MARK: - Shared 64-Byte-Aligned Lookup Tables (Adapted from ARM Optimized Routines, MIT OR Apache-2.0 WITH LLVM-exception)

/// 128-entry `exp`/`exp2`/`exp10`/`expm1` table entry for `2^(j / 128)`.
@usableFromInline
struct ExpTableEntry: Sendable {
    /// Bit-packed `Double` storing `bits(rounded 2^(j / 128)) - (j << 45)` so exponent bits add directly.
    @usableFromInline
    let sbits: Double
    /// Relative rounding correction `(exact - rounded) / rounded` folded into the polynomial tail.
    @usableFromInline
    let tail: Double

    @inline(__always)
    init(_ sbits: UInt64, _ tail: Double) {
        self.sbits = Double(bitPattern: sbits)
        self.tail = tail
    }
}

/// 64-byte-aligned read-only lookup table pointer box (`@unchecked Sendable` for Swift 6 `static let` storage).
@usableFromInline
struct AlignedTablePointer<Entry>: @unchecked Sendable {
    @usableFromInline
    let pointer: UnsafePointer<Entry>

    @inline(__always)
    init(_ pointer: UnsafePointer<Entry>) {
        self.pointer = pointer
    }
}

extension SIMDMath {
    /// Allocates a 64-byte-aligned buffer initialized from `entries`.
    @usableFromInline
    static func allocateAlignedTable<Entry>(_ entries: [Entry]) -> UnsafePointer<Entry> {
        let count = entries.count
        let raw = UnsafeMutableRawPointer.allocate(
            byteCount: count * MemoryLayout<Entry>.stride,
            alignment: 64
        )
        let start = raw.bindMemory(to: Entry.self, capacity: count)
        _ = UnsafeMutableBufferPointer(start: start, count: count).initialize(fromContentsOf: entries)
        return UnsafePointer(start)
    }

    /// Allocates a contiguous 64-byte-aligned buffer holding `first` followed by `second`.
    @usableFromInline
    static func allocateAlignedTables<First, Second>(
        _ first: [First],
        _ second: [Second]
    ) -> (UnsafePointer<First>, UnsafePointer<Second>) {
        let firstBytes = first.count * MemoryLayout<First>.stride
        let secondOffset = (firstBytes + 63) & ~63
        let secondBytes = second.count * MemoryLayout<Second>.stride
        let raw = UnsafeMutableRawPointer.allocate(byteCount: secondOffset + secondBytes, alignment: 64)
        let firstStart = raw.bindMemory(to: First.self, capacity: first.count)
        _ = UnsafeMutableBufferPointer(start: firstStart, count: first.count).initialize(fromContentsOf: first)
        let secondStart = (raw + secondOffset).bindMemory(to: Second.self, capacity: second.count)
        _ = UnsafeMutableBufferPointer(start: secondStart, count: second.count).initialize(fromContentsOf: second)
        return (UnsafePointer(firstStart), UnsafePointer(secondStart))
    }

    /// Decodes a Base64-encoded lookup table into a 64-byte-aligned buffer.
    @usableFromInline
    static func decodeAlignedBase64Table<Entry>(_ base64: String, count: Int) -> UnsafePointer<Entry> {
        let byteCount = count * MemoryLayout<Entry>.stride
        let raw = UnsafeMutableRawPointer.allocate(byteCount: byteCount, alignment: 64)
        var written = 0
        var acc: UInt32 = 0
        var bits = 0
        for byte in base64.utf8 {
            let val: UInt32
            if byte >= 65, byte <= 90 {
                val = UInt32(byte - 65)
            } else if byte >= 97, byte <= 122 {
                val = UInt32(byte - 71)
            } else if byte >= 48, byte <= 57 {
                val = UInt32(byte + 4)
            } else if byte == 43 {
                val = 62
            } else if byte == 47 {
                val = 63
            } else {
                continue
            }
            acc = (acc << 6) | val
            bits += 6
            if bits >= 8 {
                bits -= 8
                raw.storeBytes(of: UInt8((acc >> bits) & 0xFF), toByteOffset: written, as: UInt8.self)
                written += 1
            }
        }
        return UnsafePointer(raw.bindMemory(to: Entry.self, capacity: count))
    }

    @usableFromInline
    static let expTablePointer = AlignedTablePointer(Self.allocateAlignedTable(Self.expTableEntries))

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

/// 128-entry Gal accurate-table entry for `log`/`log2`/`log10`.
@usableFromInline
struct LogTableEntry: Sendable {
    /// Approximate reciprocal `1 / c_j` for zero-division Gal reduction `r = z * invC - 1`.
    @usableFromInline
    let invC: Double
    /// High-precision `-ln(invC)` matching `ln(c_j)` to `>= 56.8` bits.
    @usableFromInline
    let logC: Double

    @inline(__always)
    init(_ invC: Double, _ logC: Double) {
        self.invC = invC
        self.logC = logC
    }
}

extension SIMDMath {
    @usableFromInline
    static let logTablePointer = AlignedTablePointer(Self.allocateAlignedTable(Self.logTableEntries))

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

// MARK: - Power Lookup Tables

/// 256-bucket Gal accurate-table entry for `pow` base-2 logarithm reduction.
@usableFromInline
struct PowLog: Sendable {
    /// Approximate reciprocal `1 / c_j` mapping reduced mantissas `m` into `u = m * invC - 1` (`|u| <= 2^-9`).
    @usableFromInline
    let invC: Double
    /// High-precision `-log2(invC)` tuned via Gal's accurate-tables method to `>= 72` bits.
    @usableFromInline
    let log2Hi: Double

    @inline(__always)
    init(_ invC: Double, _ log2Hi: Double) {
        self.invC = invC
        self.log2Hi = log2Hi
    }
}

@usableFromInline
struct PowTablePointers: @unchecked Sendable {
    @usableFromInline
    let log: UnsafePointer<PowLog>
    @usableFromInline
    let exp: UnsafePointer<Double>

    @inline(__always)
    init(log: UnsafePointer<PowLog>, exp: UnsafePointer<Double>) {
        self.log = log
        self.exp = exp
    }
}

extension SIMDMath {
    @usableFromInline
    static let powerTables: PowTablePointers = {
        let (log, exp) = Self.allocateAlignedTables(Self.powerLogTable, Self.powerExpTable)
        return PowTablePointers(log: log, exp: exp)
    }()

    /// 128-entry `2^(j / 128)` lookup table for `j in 0..<128` (`1 KB`, 8-byte stride).
    private static let powerExpTable: [Double] = [
        0x1.0000000000000p+0, 0x1.0163da9fb3335p+0, 0x1.02c9a3e778061p+0, 0x1.04315e86e7f85p+0,
        0x1.059b0d3158574p+0, 0x1.0706b29ddf6dep+0, 0x1.0874518759bc8p+0, 0x1.09e3ecac6f383p+0,
        0x1.0b5586cf9890fp+0, 0x1.0cc922b7247f7p+0, 0x1.0e3ec32d3d1a2p+0, 0x1.0fb66affed31bp+0,
        0x1.11301d0125b51p+0, 0x1.12abdc06c31ccp+0, 0x1.1429aaea92de0p+0, 0x1.15a98c8a58e51p+0,
        0x1.172b83c7d517bp+0, 0x1.18af9388c8deap+0, 0x1.1a35beb6fcb75p+0, 0x1.1bbe084045cd4p+0,
        0x1.1d4873168b9aap+0, 0x1.1ed5022fcd91dp+0, 0x1.2063b88628cd6p+0, 0x1.21f49917ddc96p+0,
        0x1.2387a6e756238p+0, 0x1.251ce4fb2a63fp+0, 0x1.26b4565e27cddp+0, 0x1.284dfe1f56381p+0,
        0x1.29e9df51fdee1p+0, 0x1.2b87fd0dad990p+0, 0x1.2d285a6e4030bp+0, 0x1.2ecafa93e2f56p+0,
        0x1.306fe0a31b715p+0, 0x1.32170fc4cd831p+0, 0x1.33c08b26416ffp+0, 0x1.356c55f929ff1p+0,
        0x1.371a7373aa9cbp+0, 0x1.38cae6d05d866p+0, 0x1.3a7db34e59ff7p+0, 0x1.3c32dc313a8e5p+0,
        0x1.3dea64c123422p+0, 0x1.3fa4504ac801cp+0, 0x1.4160a21f72e2ap+0, 0x1.431f5d950a897p+0,
        0x1.44e086061892dp+0, 0x1.46a41ed1d0057p+0, 0x1.486a2b5c13cd0p+0, 0x1.4a32af0d7d3dep+0,
        0x1.4bfdad5362a27p+0, 0x1.4dcb299fddd0dp+0, 0x1.4f9b2769d2ca7p+0, 0x1.516daa2cf6642p+0,
        0x1.5342b569d4f82p+0, 0x1.551a4ca5d920fp+0, 0x1.56f4736b527dap+0, 0x1.58d12d497c7fdp+0,
        0x1.5ab07dd485429p+0, 0x1.5c9268a5946b7p+0, 0x1.5e76f15ad2148p+0, 0x1.605e1b976dc09p+0,
        0x1.6247eb03a5585p+0, 0x1.6434634ccc320p+0, 0x1.6623882552225p+0, 0x1.68155d44ca973p+0,
        0x1.6a09e667f3bcdp+0, 0x1.6c012750bdabfp+0, 0x1.6dfb23c651a2fp+0, 0x1.6ff7df9519484p+0,
        0x1.71f75e8ec5f74p+0, 0x1.73f9a48a58174p+0, 0x1.75feb564267c9p+0, 0x1.780694fde5d3fp+0,
        0x1.7a11473eb0187p+0, 0x1.7c1ed0130c132p+0, 0x1.7e2f336cf4e62p+0, 0x1.80427543e1a12p+0,
        0x1.82589994cce13p+0, 0x1.8471a4623c7adp+0, 0x1.868d99b4492edp+0, 0x1.88ac7d98a6699p+0,
        0x1.8ace5422aa0dbp+0, 0x1.8cf3216b5448cp+0, 0x1.8f1ae99157736p+0, 0x1.9145b0b91ffc6p+0,
        0x1.93737b0cdc5e5p+0, 0x1.95a44cbc8520fp+0, 0x1.97d829fde4e50p+0, 0x1.9a0f170ca07bap+0,
        0x1.9c49182a3f090p+0, 0x1.9e86319e32323p+0, 0x1.a0c667b5de565p+0, 0x1.a309bec4a2d33p+0,
        0x1.a5503b23e255dp+0, 0x1.a799e1330b358p+0, 0x1.a9e6b5579fdbfp+0, 0x1.ac36bbfd3f37ap+0,
        0x1.ae89f995ad3adp+0, 0x1.b0e07298db666p+0, 0x1.b33a2b84f15fbp+0, 0x1.b59728de5593ap+0,
        0x1.b7f76f2fb5e47p+0, 0x1.ba5b030a1064ap+0, 0x1.bcc1e904bc1d2p+0, 0x1.bf2c25bd71e09p+0,
        0x1.c199bdd85529cp+0, 0x1.c40ab5fffd07ap+0, 0x1.c67f12e57d14bp+0, 0x1.c8f6d9406e7b5p+0,
        0x1.cb720dcef9069p+0, 0x1.cdf0b555dc3fap+0, 0x1.d072d4a07897cp+0, 0x1.d2f87080d89f2p+0,
        0x1.d5818dcfba487p+0, 0x1.d80e316c98398p+0, 0x1.da9e603db3285p+0, 0x1.dd321f301b460p+0,
        0x1.dfc97337b9b5fp+0, 0x1.e264614f5a129p+0, 0x1.e502ee78b3ff6p+0, 0x1.e7a51fbc74c83p+0,
        0x1.ea4afa2a490dap+0, 0x1.ecf482d8e67f1p+0, 0x1.efa1bee615a27p+0, 0x1.f252b376bba97p+0,
        0x1.f50765b6e4540p+0, 0x1.f7bfdad9cbe14p+0, 0x1.fa7c1819e90d8p+0, 0x1.fd3c22b8f71f1p+0
    ]

    /// 256-entry 16-byte table where each `invC` is chosen so `-log2(invC)` matches `log2Hi` to `>= 72` bits.
    private static let powerLogTable: [PowLog] = [
        PowLog(0x1.0000000000000p+0, 0x0.0p+0), PowLog(0x1.fe01fe0211d4fp-1, 0x1.709c46c94fae1p-8),
        PowLog(0x1.fc07f01fdaf95p-1, 0x1.6fe50b6550a9ep-7), PowLog(0x1.fa11caa03f8d9p-1, 0x1.13631174c4a01p-6),
        PowLog(0x1.f81f81f806c23p-1, 0x1.6e796860b5902p-6), PowLog(0x1.f6310aca25e44p-1, 0x1.c9363ba3dfd19p-6),
        PowLog(0x1.f44659e4b066ap-1, 0x1.11cd1d5011e6cp-5), PowLog(0x1.f25f64426c957p-1, 0x1.3ed30940f8cd9p-5),
        PowLog(0x1.f07c1f077d1dcp-1, 0x1.6bad375f56251p-5), PowLog(0x1.ee9c7f8414e27p-1, 0x1.985bfc3aedb7cp-5),
        PowLog(0x1.ecc07b308a09ap-1, 0x1.c4dfab869e90dp-5), PowLog(0x1.eae807abacc25p-1, 0x1.f1389831f4f04p-5),
        PowLog(0x1.e9131abf02f18p-1, 0x1.0eb389fa90e92p-4), PowLog(0x1.e741aa594dd7bp-1, 0x1.24b5b7e311345p-4),
        PowLog(0x1.e573ac8fb30e1p-1, 0x1.3aa2fdd799128p-4), PowLog(0x1.e3a9179d9d1bdp-1, 0x1.507b8361f239fp-4),
        PowLog(0x1.e1e1e1e22c698p-1, 0x1.663f6fa8ff3ddp-4), PowLog(0x1.e01e01e06ed74p-1, 0x1.7beee967a7423p-4),
        PowLog(0x1.de5d6e3fbae13p-1, 0x1.918a16e1f3bd3p-4), PowLog(0x1.dca01dca0381ap-1, 0x1.a7111df333e5ap-4),
        PowLog(0x1.dae6076ba892dp-1, 0x1.bc84240a0df2ap-4), PowLog(0x1.d92f22325f547p-1, 0x1.d1e34e2fe5966p-4),
        PowLog(0x1.d77b654c19548p-1, 0x1.e72ec1109b3b4p-4), PowLog(0x1.d5cac807f53d9p-1, 0x1.fc66a0e8ebbb5p-4),
        PowLog(0x1.d41d41d412575p-1, 0x1.08c588cdec84ap-3), PowLog(0x1.d272ca3f8b279p-1, 0x1.134e1b4a0331cp-3),
        PowLog(0x1.d0cb58f611b96p-1, 0x1.1dcd197abe735p-3), PowLog(0x1.cf26e5c415cc5p-1, 0x1.284294b1d413bp-3),
        PowLog(0x1.cd85688ffa1bbp-1, 0x1.32ae9e2921ee4p-3), PowLog(0x1.cbe6d9600a0e7p-1, 0x1.3d1146da20b50p-3),
        PowLog(0x1.ca4b305646e3bp-1, 0x1.476a9f9603038p-3), PowLog(0x1.c8b265afbb70ap-1, 0x1.51bab90793ad3p-3),
        PowLog(0x1.c71c71c70f96ep-1, 0x1.5c01a3a010dd7p-3), PowLog(0x1.c5894d115d9a3p-1, 0x1.663f6fa914a30p-3),
        PowLog(0x1.c3f8f01c8aeb3p-1, 0x1.70742d4d0382ep-3), PowLog(0x1.c26b53930408fp-1, 0x1.7a9fec7c5b212p-3),
        PowLog(0x1.c0e070384e062p-1, 0x1.84c2bd01a751dp-3), PowLog(0x1.bf583ee8d5631p-1, 0x1.8edcae8085d23p-3),
        PowLog(0x1.bdd2b899a4298p-1, 0x1.98edd0755220ap-3), PowLog(0x1.bc4fd6586677ap-1, 0x1.a2f63232cf490p-3),
        PowLog(0x1.bacf914c938f9p-1, 0x1.acf5e2d82edb6p-3), PowLog(0x1.b951e2b121f72p-1, 0x1.b6ecf178d9b11p-3),
        PowLog(0x1.b7d6c3dd02248p-1, 0x1.c0db6ce1ceed1p-3), PowLog(0x1.b65e2e3c5e8aap-1, 0x1.cac163c4803a4p-3),
        PowLog(0x1.b4e81b4eee825p-1, 0x1.d49ee4c045ccap-3), PowLog(0x1.b37484adb824ap-1, 0x1.de73fe399a72dp-3),
        PowLog(0x1.b2036406700b0p-1, 0x1.e840be773dca8p-3), PowLog(0x1.b094b31d97ecbp-1, 0x1.f2053391e19bap-3),
        PowLog(0x1.af286bcab473cp-1, 0x1.fbc16b8c0a909p-3), PowLog(0x1.adbe87f894155p-1, 0x1.02baba273e692p-2),
        PowLog(0x1.ac5701ac36cdbp-1, 0x1.0790adbb7211ap-2), PowLog(0x1.aaf1d2f80e4c5p-1, 0x1.0c629756c7c3cp-2),
        PowLog(0x1.a98ef6075875dp-1, 0x1.11307daac6018p-2), PowLog(0x1.a82e6512ec5bbp-1, 0x1.15fa676c26059p-2),
        PowLog(0x1.a6d01a6d8841ep-1, 0x1.1ac05b2748b62p-2), PowLog(0x1.a5741076dfa45p-1, 0x1.1f825f6c57ec5p-2),
        PowLog(0x1.a41a41a38a8c5p-1, 0x1.24407ab2d9cfdp-2), PowLog(0x1.a2c2a87cf285bp-1, 0x1.28fab358fb5ddp-2),
        PowLog(0x1.a16d3f98e0eb4p-1, 0x1.2db10fc07a7dbp-2), PowLog(0x1.a01a019f7b46ep-1, 0x1.32639638e6104p-2),
        PowLog(0x1.9ec8e95040b23p-1, 0x1.37124ced01c53p-2), PowLog(0x1.9d79f176af9a3p-1, 0x1.3bbd3a0a367eep-2),
        PowLog(0x1.9c2d14eda081cp-1, 0x1.406463b40ffd7p-2), PowLog(0x1.9ae24ea5ca5fbp-1, 0x1.4507cfec20c81p-2),
        PowLog(0x1.999999993f18bp-1, 0x1.49a784be1824ep-2), PowLog(0x1.9852f0d87afa6p-1, 0x1.4e43881028da7p-2),
        PowLog(0x1.970e4f81b87f4p-1, 0x1.52dbdfc16d644p-2), PowLog(0x1.95cbb0bd22f92p-1, 0x1.577091b7262fbp-2),
        PowLog(0x1.948b0fcd1ba26p-1, 0x1.5c01a3a0ec728p-2), PowLog(0x1.934c67f9fb4a9p-1, 0x1.608f1b418b05dp-2),
        PowLog(0x1.920fb49cee883p-1, 0x1.6518fe46ebd96p-2), PowLog(0x1.90d4f1200caa0p-1, 0x1.699f5248faf3dp-2),
        PowLog(0x1.8f9c18f984045p-1, 0x1.6e221cdab453cp-2), PowLog(0x1.8e6527af3cb61p-1, 0x1.72a1637c2319fp-2),
        PowLog(0x1.8d3018d33d3e4p-1, 0x1.771d2ba711aeap-2), PowLog(0x1.8bfce8061ec88p-1, 0x1.7b957ac55ab94p-2),
        PowLog(0x1.8acb90f767788p-1, 0x1.800a562eec362p-2), PowLog(0x1.899c0f5faa89fp-1, 0x1.847bc33f23301p-2),
        PowLog(0x1.886e5f0abc008p-1, 0x1.88e9c72e076e1p-2), PowLog(0x1.87427bcc92ca4p-1, 0x1.8d5467395496fp-2),
        PowLog(0x1.86186185c864dp-1, 0x1.91bba893205b6p-2), PowLog(0x1.84f00c27a4886p-1, 0x1.961f9051eab78p-2),
        PowLog(0x1.83c977ab4f26ep-1, 0x1.9a8023915c037p-2), PowLog(0x1.82a4a0188fa14p-1, 0x1.9edd67582f27cp-2),
        PowLog(0x1.8181818084f1fp-1, 0x1.a33760abbddf7p-2), PowLog(0x1.806018066eda1p-1, 0x1.a78e146dd7a78p-2),
        PowLog(0x1.7f405fcf875f7p-1, 0x1.abe1879a1f450p-2), PowLog(0x1.7e22551515d50p-1, 0x1.b031bf002f883p-2),
        PowLog(0x1.7d05f4170dc6ep-1, 0x1.b47ebf767aa84p-2), PowLog(0x1.7beb39224d528p-1, 0x1.b8c88dc1c31fbp-2),
        PowLog(0x1.7ad2208df7745p-1, 0x1.bd0f2e9ed40bcp-2), PowLog(0x1.79baa6ba727b6p-1, 0x1.c152a6c5fbb1ap-2),
        PowLog(0x1.78a4c81899624p-1, 0x1.c592face6e6ccp-2), PowLog(0x1.77908119b3f60p-1, 0x1.c9d02f6c86a77p-2),
        PowLog(0x1.767dce430f9edp-1, 0x1.ce0a49248e385p-2), PowLog(0x1.756cac20b4e3fp-1, 0x1.d2414c7e4fdc4p-2),
        PowLog(0x1.745d17469ccdep-1, 0x1.d6753e0007db6p-2), PowLog(0x1.734f0c53f86f6p-1, 0x1.daa622210209dp-2),
        PowLog(0x1.724287f3cfd55p-1, 0x1.ded3fd469a27fp-2), PowLog(0x1.713786da61cdap-1, 0x1.e2fed3ce2ec4ep-2),
        PowLog(0x1.702e05c0a9328p-1, 0x1.e726aa1eb10edp-2), PowLog(0x1.6f2601703cb52p-1, 0x1.eb4b8478b44e7p-2),
        PowLog(0x1.6e1f76b37c687p-1, 0x1.ef6d673570dc2p-2), PowLog(0x1.6d1a6267a15e3p-1, 0x1.f38c567dbea79p-2),
        PowLog(0x1.6c16c16c19bf9p-1, 0x1.f7a8568ca4484p-2), PowLog(0x1.6b1490ab2c593p-1, 0x1.fbc16b8c2a683p-2),
        PowLog(0x1.6a13cd14f4211p-1, 0x1.ffd799a951786p-2), PowLog(0x1.691473a872c24p-1, 0x1.01f572775c150p-1),
        PowLog(0x1.681681670945dp-1, 0x1.03fda8bba1e12p-1), PowLog(0x1.6719f3610c689p-1, 0x1.0604719d2afa3p-1),
        PowLog(0x1.661ec6a4ab0b7p-1, 0x1.0809cf28cbc11p-1), PowLog(0x1.6524f8542fdcap-1, 0x1.0a0dc34e8f52cp-1),
        PowLog(0x1.642c858fa7ae6p-1, 0x1.0c10500f8c286p-1), PowLog(0x1.63356b89950ffp-1, 0x1.0e117752f3363p-1),
        PowLog(0x1.623fa77043176p-1, 0x1.10113b14ded41p-1), PowLog(0x1.614b3683c8c6ap-1, 0x1.120f9d3875fd1p-1),
        PowLog(0x1.60581604e3580p-1, 0x1.140c9fab69a19p-1), PowLog(0x1.5f6643426af04p-1, 0x1.16084449b1f2bp-1),
        PowLog(0x1.5e75bb8c28631p-1, 0x1.18028cf8f2cb3p-1), PowLog(0x1.5d867c3df0d40p-1, 0x1.19fb7b910603ep-1),
        PowLog(0x1.5c9882b93331fp-1, 0x1.1bf311e95865bp-1), PowLog(0x1.5babcc63df126p-1, 0x1.1de951db20e9fp-1),
        PowLog(0x1.5ac056b17bcd0p-1, 0x1.1fde3d2ded2cep-1), PowLog(0x1.59d61f12140fcp-1, 0x1.21d1d5bbc4581p-1),
        PowLog(0x1.58ed230849818p-1, 0x1.23c41d42033d6p-1), PowLog(0x1.5805601554d6bp-1, 0x1.25b5158bd1355p-1),
        PowLog(0x1.571ed3c573858p-1, 0x1.27a4c057727bdp-1), PowLog(0x1.56397ba6e82dap-1, 0x1.29931f696e592p-1),
        PowLog(0x1.55555554a04ffp-1, 0x1.2b8034757f69dp-1), PowLog(0x1.54725e6b7289fp-1, 0x1.2d6c013598554p-1),
        PowLog(0x1.5390948eb7299p-1, 0x1.2f56875fdfc69p-1), PowLog(0x1.52aff56b5d48dp-1, 0x1.313fc89fd18bap-1),
        PowLog(0x1.51d07ead9729fp-1, 0x1.3327c6ac96e5ep-1), PowLog(0x1.50f22e10e0150p-1, 0x1.350e8325f47f6p-1),
        PowLog(0x1.50150150d7372p-1, 0x1.36f3ffb52e3d9p-1), PowLog(0x1.4f38f62e792f1p-1, 0x1.38d83e018b91cp-1),
        PowLog(0x1.4e5e0a72c17e6p-1, 0x1.3abb3faa698c2p-1), PowLog(0x1.4d843becf3ae6p-1, 0x1.3c9d064ad5875p-1),
        PowLog(0x1.4cab8872698d7p-1, 0x1.3e7d9379d69d4p-1), PowLog(0x1.4bd3eddaf9607p-1, 0x1.405ce8d24de44p-1),
        PowLog(0x1.4afd6a05e61dep-1, 0x1.423b07e7e739bp-1), PowLog(0x1.4a27fad6a987fp-1, 0x1.4417f24e1a819p-1),
        PowLog(0x1.49539e3b04decp-1, 0x1.45f3a98a7a844p-1), PowLog(0x1.488052212a8a3p-1, 0x1.47ce2f2a9138fp-1),
        PowLog(0x1.47ae147a7dd92p-1, 0x1.49a784bdb1dcap-1), PowLog(0x1.46dce343f38fep-1, 0x1.4b7fabc1fb22dp-1),
        PowLog(0x1.460cbc7e614e6p-1, 0x1.4d56a5b577131p-1), PowLog(0x1.453d9e2d56c9ep-1, 0x1.4f2c7418a3ea9p-1),
        PowLog(0x1.446f86557bf2dp-1, 0x1.510118721f156p-1), PowLog(0x1.43a2730ace8fdp-1, 0x1.52d4942e23cdfp-1),
        PowLog(0x1.42d6625de6648p-1, 0x1.54a6e8c900a0fp-1), PowLog(0x1.420b5265b4d46p-1, 0x1.567817b8dad54p-1),
        PowLog(0x1.414141416f9fap-1, 0x1.584822691f35cp-1), PowLog(0x1.40782d10e2a52p-1, 0x1.5a170a4c01588p-1),
        PowLog(0x1.3fb013fbdc531p-1, 0x1.5be4d0c95712fp-1), PowLog(0x1.3ee8f42a7a01dp-1, 0x1.5db177503c1e2p-1),
        PowLog(0x1.3e22cbce8fc71p-1, 0x1.5f7cff413fe68p-1), PowLog(0x1.3d5d991b07663p-1, 0x1.61476a023b89bp-1),
        PowLog(0x1.3c995a47fb478p-1, 0x1.6310b8f4bc732p-1), PowLog(0x1.3bd60d92e8e28p-1, 0x1.64d8ed756f63ap-1),
        PowLog(0x1.3b13b13a57795p-1, 0x1.66a008e631ce2p-1), PowLog(0x1.3a524388b5aadp-1, 0x1.68660c9487d7ep-1),
        PowLog(0x1.3991c2c28cd72p-1, 0x1.6a2af9e33a66bp-1), PowLog(0x1.38d22d37aee86p-1, 0x1.6beed221f74dfp-1),
        PowLog(0x1.38138137ee209p-1, 0x1.6db196a7ba0cep-1), PowLog(0x1.3755bd1c49727p-1, 0x1.6f7348bd0e242p-1),
        PowLog(0x1.3698df3da8da8p-1, 0x1.7133e9b1db02ep-1), PowLog(0x1.35dce5f908585p-1, 0x1.72f37ad37afbbp-1),
        PowLog(0x1.3521cfb33741ap-1, 0x1.74b1fd63af4d3p-1), PowLog(0x1.34679acd02564p-1, 0x1.766f72b4c64dep-1),
        PowLog(0x1.33ae45b5bbca3p-1, 0x1.782bdbfd40c21p-1), PowLog(0x1.32f5ced619c5cp-1, 0x1.79e73a8a47e47p-1),
        PowLog(0x1.323e34a350f38p-1, 0x1.7ba18f91ce7d8p-1), PowLog(0x1.3187758e905f9p-1, 0x1.7d5adc5a2a411p-1),
        PowLog(0x1.30d190120714ap-1, 0x1.7f13221aa7e20p-1), PowLog(0x1.301c82ac20c56p-1, 0x1.80ca6206e1162p-1),
        PowLog(0x1.2f684bd94106fp-1, 0x1.82809d5de6208p-1), PowLog(0x1.2eb4ea1f80341p-1, 0x1.8435d54dad259p-1),
        PowLog(0x1.2e025c04398b3p-1, 0x1.85ea0b0c5d138p-1), PowLog(0x1.2d50a01251e16p-1, 0x1.879d3fc8f53eap-1),
        PowLog(0x1.2c9fb4d74f2b5p-1, 0x1.894f74b24fa08p-1), PowLog(0x1.2bef98e58b510p-1, 0x1.8b00aaf1a8b48p-1),
        PowLog(0x1.2b404acfd69cap-1, 0x1.8cb0e3b5480fap-1), PowLog(0x1.2a91c92e7e209p-1, 0x1.8e602024134d1p-1),
        PowLog(0x1.29e4129d9c69cp-1, 0x1.900e616198b22p-1), PowLog(0x1.293725bbb3d8ep-1, 0x1.91bba891714e9p-1),
        PowLog(0x1.288b0128c8770p-1, 0x1.9367f6d9719b7p-1), PowLog(0x1.27dfa38a097f6p-1, 0x1.95134d587e9abp-1),
        PowLog(0x1.27350b873d29ap-1, 0x1.96bdad2ce10e5p-1), PowLog(0x1.268b37ccb80a4p-1, 0x1.9867176f48e74p-1),
        PowLog(0x1.25e22707e8ac4p-1, 0x1.9a0f8d3b5fbbfp-1), PowLog(0x1.2539d7e8a7a49p-1, 0x1.9bb70fac769f8p-1),
        PowLog(0x1.24924924ae375p-1, 0x1.9d5d9fd4ba871p-1), PowLog(0x1.23eb79722c74cp-1, 0x1.9f033ecac0f64p-1),
        PowLog(0x1.23456788ed5e5p-1, 0x1.a0a7eda6a4045p-1), PowLog(0x1.22a0122a81255p-1, 0x1.a24bad6d3a5cbp-1),
        PowLog(0x1.21fb7811710d4p-1, 0x1.a3ee7f3a9e6cbp-1), PowLog(0x1.21579804726aep-1, 0x1.a590641161b7ap-1),
        PowLog(0x1.20b470c5bae29p-1, 0x1.a7315d04e0464p-1), PowLog(0x1.20120120511f6p-1, 0x1.a8d16b17409bep-1),
        PowLog(0x1.1f7047db5a56bp-1, 0x1.aa708f59d92f4p-1), PowLog(0x1.1ecf43c877528p-1, 0x1.ac0ecac8525a8p-1),
        PowLog(0x1.1e2ef3b4b72bep-1, 0x1.adac1e6f38314p-1), PowLog(0x1.1d8f567229099p-1, 0x1.af488b535e87dp-1),
        PowLog(0x1.1cf06ada2d558p-1, 0x1.b0e4126bbee11p-1), PowLog(0x1.1c522fc1fa5a0p-1, 0x1.b27eb4bf1bddap-1),
        PowLog(0x1.1bb4a404471a0p-1, 0x1.b418734af773cp-1), PowLog(0x1.1b17c67e8e0d9p-1, 0x1.b5b14f0a94b06p-1),
        PowLog(0x1.1a7b9611553fdp-1, 0x1.b74948f62ad73p-1), PowLog(0x1.19e0119d1e351p-1, 0x1.b8e0620ad9c50p-1),
        PowLog(0x1.19453808067b8p-1, 0x1.ba769b3be6799p-1), PowLog(0x1.18ab08386970dp-1, 0x1.bc0bf580b6d4ap-1),
        PowLog(0x1.1811811860ab5p-1, 0x1.bda071cb971c3p-1), PowLog(0x1.1778a1926fb8dp-1, 0x1.bf3411126efe7p-1),
        PowLog(0x1.16e068940a134p-1, 0x1.c0c6d448130d5p-1), PowLog(0x1.1648d5101136ap-1, 0x1.c258bc55953cfp-1),
        PowLog(0x1.15b1e5f7757f8p-1, 0x1.c3e9ca2dbcc4fp-1), PowLog(0x1.151b9a3fe41e5p-1, 0x1.c579febb4962ap-1),
        PowLog(0x1.1485f0e083e84p-1, 0x1.c7095ae98b6afp-1), PowLog(0x1.13f0e8d2a8210p-1, 0x1.c897dfa27dca1p-1),
        PowLog(0x1.135c81133feeep-1, 0x1.ca258dcadfd5dp-1), PowLog(0x1.12c8b89f2a0cep-1, 0x1.cbb2664bfe1cbp-1),
        PowLog(0x1.12358e74ab0fcp-1, 0x1.cd3e6a0fc5cabp-1), PowLog(0x1.11a3019af0fdap-1, 0x1.cec999ec75194p-1),
        PowLog(0x1.11111111d8697p-1, 0x1.d053f6d0454c2p-1), PowLog(0x1.107fbbdf5f468p-1, 0x1.d1dd819d2e164p-1),
        PowLog(0x1.0fef010f90603p-1, 0x1.d3663b28f427fp-1), PowLog(0x1.0f5edfab76b08p-1, 0x1.d4ee2455a25fap-1),
        PowLog(0x1.0ecf56bf13095p-1, 0x1.d6753e0160fadp-1), PowLog(0x1.0e406557ab9d7p-1, 0x1.d7fb890b012b5p-1),
        PowLog(0x1.0db20a887efcfp-1, 0x1.d981064517fccp-1), PowLog(0x1.0d2445640b360p-1, 0x1.db05b688490d5p-1),
        PowLog(0x1.0c9714fc217b1p-1, 0x1.dc899ab318c38p-1), PowLog(0x1.0c0a78685f89bp-1, 0x1.de0cb3981c8bfp-1),
        PowLog(0x1.0b7e6ec2c3790p-1, 0x1.df8f0207474fep-1), PowLog(0x1.0af2f72326367p-1, 0x1.e11086da5df11p-1),
        PowLog(0x1.0a6810a76ca19p-1, 0x1.e29142de52dc8p-1), PowLog(0x1.09ddba6b62374p-1, 0x1.e41136e9bed00p-1),
        PowLog(0x1.0953f39087ab9p-1, 0x1.e59063c736a48p-1), PowLog(0x1.08cabb379316dp-1, 0x1.e70eca474623bp-1),
        PowLog(0x1.08421083af887p-1, 0x1.e88c6b3763e8ap-1), PowLog(0x1.07b9f29bccf3fp-1, 0x1.ea09475e3558dp-1),
        PowLog(0x1.073260a5225bcp-1, 0x1.eb855f8adf760p-1), PowLog(0x1.06ab59c6ded3cp-1, 0x1.ed00b48ab453ep-1),
        PowLog(0x1.0624dd2eb7cddp-1, 0x1.ee7b471c5108ap-1), PowLog(0x1.059eea07b1df3p-1, 0x1.eff518097620ap-1),
        PowLog(0x1.05197f7e1013ep-1, 0x1.f16e281bfbb80p-1), PowLog(0x1.04949cc13b45dp-1, 0x1.f2e67818657aep-1),
        PowLog(0x1.041041046d380p-1, 0x1.f45e08bbe858fp-1), PowLog(0x1.038c6b78a7875p-1, 0x1.f5d4dacd7e84ep-1),
        PowLog(0x1.03091b522b1ccp-1, 0x1.f74aef0e63302p-1), PowLog(0x1.02864fc73626ep-1, 0x1.f8c0463d958b4p-1),
        PowLog(0x1.0204080fc598ep-1, 0x1.fa34e1187fab2p-1), PowLog(0x1.018243659226dp-1, 0x1.fba8c05af4e0bp-1),
        PowLog(0x1.0101010168371p-1, 0x1.fd1be4c6ca0b7p-1), PowLog(0x1.0080402007170p-1, 0x1.fe8e4f15d6d9dp-1)
    ]
}

// MARK: - Erf Lookup Table

// MARK: - 769-Entry 64-Byte-Aligned Error Function Table (Adapted from ARM Optimized Routines, MIT OR Apache-2.0 WITH LLVM-exception)

/// 769-entry `1/128`-spaced table entry for `erf(r + d)`.
@usableFromInline
struct ErfTableEntry: Sendable {
    /// Precomputed `erf(i / 128)` at node `r = i / 128`.
    @usableFromInline
    let erf: Double
    /// First-derivative scale factor `(2 / sqrt(pi)) * exp(-(i / 128)^2)`.
    @usableFromInline
    let scale: Double

    @inline(__always)
    init(_ erf: Double, _ scale: Double) {
        self.erf = erf
        self.scale = scale
    }
}

extension SIMDMath {
    @usableFromInline
    static let erfTablePointer = AlignedTablePointer(Self.allocateAlignedTable(Self.erfTableEntries))

    /// 769-entry `erf(i/128)` and `(2/sqrt(pi))*exp(-(i/128)^2)` table for `i in 0...768`.
    private static let erfTableEntries: [ErfTableEntry] = [
        ErfTableEntry(0x0.0p+0, 0x1.20dd750429b6dp+0), ErfTableEntry(0x1.20dbf3deb1340p-7, 0x1.20d8f1975c85dp+0),
        ErfTableEntry(0x1.20d77083f17a0p-6, 0x1.20cb67bd452c7p+0),
        ErfTableEntry(0x1.b137e0cf584dcp-6, 0x1.20b4d8bac36c1p+0),
        ErfTableEntry(0x1.20c5645dd2538p-5, 0x1.209546ad13ccfp+0),
        ErfTableEntry(0x1.68e5d3bbc9526p-5, 0x1.206cb4897b148p+0),
        ErfTableEntry(0x1.b0fafef135745p-5, 0x1.203b261cd0053p+0),
        ErfTableEntry(0x1.f902a77bd3821p-5, 0x1.2000a00ae3804p+0),
        ErfTableEntry(0x1.207d480e90658p-4, 0x1.1fbd27cdc72d3p+0),
        ErfTableEntry(0x1.44703e87e8593p-4, 0x1.1f70c3b4f2cc8p+0),
        ErfTableEntry(0x1.68591a1e83b5dp-4, 0x1.1f1b7ae44867fp+0),
        ErfTableEntry(0x1.8c36beb8a8d23p-4, 0x1.1ebd5552f795bp+0),
        ErfTableEntry(0x1.b0081148a873ap-4, 0x1.1e565bca400d4p+0),
        ErfTableEntry(0x1.d3cbf7e70a4b3p-4, 0x1.1de697e413d29p+0),
        ErfTableEntry(0x1.f78159ec8bb50p-4, 0x1.1d6e14099944ap+0),
        ErfTableEntry(0x1.0d939005f65e5p-3, 0x1.1cecdb718d61cp+0),
        ErfTableEntry(0x1.1f5e1a35c3b89p-3, 0x1.1c62fa1e869b6p+0),
        ErfTableEntry(0x1.311fc15f56d14p-3, 0x1.1bd07cdd189acp+0),
        ErfTableEntry(0x1.42d7fc2f64959p-3, 0x1.1b357141d95d5p+0),
        ErfTableEntry(0x1.548642321d7c6p-3, 0x1.1a91e5a748165p+0),
        ErfTableEntry(0x1.662a0bdf7a89fp-3, 0x1.19e5e92b964abp+0),
        ErfTableEntry(0x1.77c2d2a765f9ep-3, 0x1.19318bae53a04p+0),
        ErfTableEntry(0x1.895010fdbdbfdp-3, 0x1.1874ddcdfce24p+0),
        ErfTableEntry(0x1.9ad142662e14dp-3, 0x1.17aff0e56ec10p+0),
        ErfTableEntry(0x1.ac45e37fe2526p-3, 0x1.16e2d7093cd8cp+0),
        ErfTableEntry(0x1.bdad72110a648p-3, 0x1.160da304ed92fp+0),
        ErfTableEntry(0x1.cf076d1233237p-3, 0x1.153068581b781p+0),
        ErfTableEntry(0x1.e05354b96ff36p-3, 0x1.144b3b337c90cp+0),
        ErfTableEntry(0x1.f190aa85540e2p-3, 0x1.135e3075d076bp+0),
        ErfTableEntry(0x1.015f78a3dcf3dp-2, 0x1.12695da8b5bdep+0),
        ErfTableEntry(0x1.09eed6982b948p-2, 0x1.116cd8fd67618p+0),
        ErfTableEntry(0x1.127631eb8de32p-2, 0x1.1068b94962e5ep+0),
        ErfTableEntry(0x1.1af54e232d609p-2, 0x1.0f5d1602f7e41p+0),
        ErfTableEntry(0x1.236bef825d9a2p-2, 0x1.0e4a073dc1b91p+0),
        ErfTableEntry(0x1.2bd9db0f7827fp-2, 0x1.0d2fa5a70c168p+0),
        ErfTableEntry(0x1.343ed6989b7d9p-2, 0x1.0c0e0a8223359p+0),
        ErfTableEntry(0x1.3c9aa8b84bedap-2, 0x1.0ae54fa490723p+0),
        ErfTableEntry(0x1.44ed18d9f6462p-2, 0x1.09b58f724416bp+0),
        ErfTableEntry(0x1.4d35ef3e5372ep-2, 0x1.087ee4d9ad247p+0),
        ErfTableEntry(0x1.5574f4ffac98ep-2, 0x1.07416b4fbfe7cp+0),
        ErfTableEntry(0x1.5da9f415ff23fp-2, 0x1.05fd3ecbec298p+0),
        ErfTableEntry(0x1.65d4b75b00471p-2, 0x1.04b27bc403d30p+0),
        ErfTableEntry(0x1.6df50a8dff772p-2, 0x1.03613f2812dafp+0),
        ErfTableEntry(0x1.760aba57a76bfp-2, 0x1.0209a65e29545p+0),
        ErfTableEntry(0x1.7e15944d9d3e4p-2, 0x1.00abcf3e187a9p+0),
        ErfTableEntry(0x1.861566f5fd3c0p-2, 0x1.fe8fb01a47307p-1),
        ErfTableEntry(0x1.8e0a01cab516bp-2, 0x1.fbbbbef34b4b2p-1),
        ErfTableEntry(0x1.95f3353cbb146p-2, 0x1.f8dc092d58ff8p-1),
        ErfTableEntry(0x1.9dd0d2b721f39p-2, 0x1.f5f0cdaf15313p-1),
        ErfTableEntry(0x1.a5a2aca209394p-2, 0x1.f2fa4c16c0019p-1),
        ErfTableEntry(0x1.ad68966569a87p-2, 0x1.eff8c4b1375dbp-1),
        ErfTableEntry(0x1.b522646bbda68p-2, 0x1.ecec7870ebca8p-1),
        ErfTableEntry(0x1.bccfec24855b8p-2, 0x1.e9d5a8e4c934ep-1),
        ErfTableEntry(0x1.c4710406a65fcp-2, 0x1.e6b4982f158b9p-1),
        ErfTableEntry(0x1.cc058392a6d2dp-2, 0x1.e38988fc46e72p-1),
        ErfTableEntry(0x1.d38d4354c3bd0p-2, 0x1.e054be79d3042p-1),
        ErfTableEntry(0x1.db081ce6e2a48p-2, 0x1.dd167c4cf9d2ap-1),
        ErfTableEntry(0x1.e275eaf25e458p-2, 0x1.d9cf06898cdafp-1),
        ErfTableEntry(0x1.e9d68931ae650p-2, 0x1.d67ea1a8b5368p-1),
        ErfTableEntry(0x1.f129d471eabb1p-2, 0x1.d325927fb9d89p-1),
        ErfTableEntry(0x1.f86faa9428f9dp-2, 0x1.cfc41e36c7df9p-1),
        ErfTableEntry(0x1.ffa7ea8eb5fd0p-2, 0x1.cc5a8a3fbea40p-1),
        ErfTableEntry(0x1.03693a371519cp-1, 0x1.c8e91c4d01368p-1),
        ErfTableEntry(0x1.06f794ab2cae7p-1, 0x1.c5701a484ef9dp-1),
        ErfTableEntry(0x1.0a7ef5c18edd2p-1, 0x1.c1efca49a5011p-1),
        ErfTableEntry(0x1.0dff4f247f6c6p-1, 0x1.be68728e29d5ep-1),
        ErfTableEntry(0x1.1178930ada115p-1, 0x1.bada596f25436p-1),
        ErfTableEntry(0x1.14eab43841b55p-1, 0x1.b745c55905bf8p-1),
        ErfTableEntry(0x1.1855a5fd3dd50p-1, 0x1.b3aafcc27502ep-1),
        ErfTableEntry(0x1.1bb95c3746199p-1, 0x1.b00a46237d5bep-1),
        ErfTableEntry(0x1.1f15cb50bc4dep-1, 0x1.ac63e7ecc1411p-1),
        ErfTableEntry(0x1.226ae840d4d70p-1, 0x1.a8b8287ec6a09p-1),
        ErfTableEntry(0x1.25b8a88b6dd7fp-1, 0x1.a5074e2157620p-1),
        ErfTableEntry(0x1.28ff0240d52cdp-1, 0x1.a1519efaf889ep-1),
        ErfTableEntry(0x1.2c3debfd7d6c1p-1, 0x1.9d97610879642p-1),
        ErfTableEntry(0x1.2f755ce9a21f4p-1, 0x1.99d8da149c13fp-1),
        ErfTableEntry(0x1.32a54cb8db67bp-1, 0x1.96164fafd8de3p-1),
        ErfTableEntry(0x1.35cdb3a9a144dp-1, 0x1.925007283d7aap-1),
        ErfTableEntry(0x1.38ee8a84beb71p-1, 0x1.8e86458169af8p-1),
        ErfTableEntry(0x1.3c07ca9cb4f9ep-1, 0x1.8ab94f6caa71dp-1),
        ErfTableEntry(0x1.3f196dcd0f135p-1, 0x1.86e9694134b9ep-1),
        ErfTableEntry(0x1.42236e79a5fa6p-1, 0x1.8316d6f48133dp-1),
        ErfTableEntry(0x1.4525c78dd5966p-1, 0x1.7f41dc12c9e89p-1),
        ErfTableEntry(0x1.4820747ba2dc2p-1, 0x1.7b6abbb7aaf19p-1),
        ErfTableEntry(0x1.4b13713ad3513p-1, 0x1.7791b886e7403p-1),
        ErfTableEntry(0x1.4dfeba47f63ccp-1, 0x1.73b714a552763p-1),
        ErfTableEntry(0x1.50e24ca35fd2cp-1, 0x1.6fdb11b1e0c34p-1),
        ErfTableEntry(0x1.53be25d016a4fp-1, 0x1.6bfdf0beddaf5p-1),
        ErfTableEntry(0x1.569243d2b3a9bp-1, 0x1.681ff24b4ab04p-1),
        ErfTableEntry(0x1.595ea53035283p-1, 0x1.6441563c665d4p-1),
        ErfTableEntry(0x1.5c2348ecc4dc3p-1, 0x1.60625bd75d07bp-1),
        ErfTableEntry(0x1.5ee02e8a71a53p-1, 0x1.5c8341bb23767p-1),
        ErfTableEntry(0x1.61955607dd15dp-1, 0x1.58a445da7c74cp-1),
        ErfTableEntry(0x1.6442bfdedd397p-1, 0x1.54c5a57629db0p-1),
        ErfTableEntry(0x1.66e86d0312e82p-1, 0x1.50e79d1749ac9p-1),
        ErfTableEntry(0x1.69865ee075011p-1, 0x1.4d0a6889dfd9fp-1),
        ErfTableEntry(0x1.6c1c9759d0e5fp-1, 0x1.492e42d78d2c5p-1),
        ErfTableEntry(0x1.6eab18c74091bp-1, 0x1.4553664273d24p-1),
        ErfTableEntry(0x1.7131e5f496a5ap-1, 0x1.417a0c4049fd0p-1),
        ErfTableEntry(0x1.73b1021fc0cb8p-1, 0x1.3da26d759aef5p-1),
        ErfTableEntry(0x1.762870f720c6fp-1, 0x1.39ccc1b136d5ap-1),
        ErfTableEntry(0x1.78983697dc96fp-1, 0x1.35f93fe7d1b3dp-1),
        ErfTableEntry(0x1.7b00578c26037p-1, 0x1.32281e2fd1a92p-1),
        ErfTableEntry(0x1.7d60d8c979f7bp-1, 0x1.2e5991bd4cbfcp-1),
        ErfTableEntry(0x1.7fb9bfaed8078p-1, 0x1.2a8dcede3673bp-1),
        ErfTableEntry(0x1.820b1202f27fbp-1, 0x1.26c508f6bd0ffp-1),
        ErfTableEntry(0x1.8454d5f25760dp-1, 0x1.22ff727dd6f7bp-1),
        ErfTableEntry(0x1.8697120d92a4ap-1, 0x1.1f3d3cf9ffe5ap-1),
        ErfTableEntry(0x1.88d1cd474a2e0p-1, 0x1.1b7e98fe26217p-1),
        ErfTableEntry(0x1.8b050ef253c37p-1, 0x1.17c3b626c7a12p-1),
        ErfTableEntry(0x1.8d30debfc572ep-1, 0x1.140cc3173f007p-1),
        ErfTableEntry(0x1.8f5544bd00c04p-1, 0x1.1059ed7740313p-1),
        ErfTableEntry(0x1.91724951b8fc6p-1, 0x1.0cab61f084b93p-1),
        ErfTableEntry(0x1.9387f53df5238p-1, 0x1.09014c2ca74dap-1),
        ErfTableEntry(0x1.959651980da31p-1, 0x1.055bd6d32e8d7p-1),
        ErfTableEntry(0x1.979d67caa6631p-1, 0x1.01bb2b87c6968p-1),
        ErfTableEntry(0x1.999d4192a5715p-1, 0x1.fc3ee5d1524b0p-2),
        ErfTableEntry(0x1.9b95e8fd26abap-1, 0x1.f511a91a67d2ap-2),
        ErfTableEntry(0x1.9d8768656cc42p-1, 0x1.edeeee0959518p-2),
        ErfTableEntry(0x1.9f71ca72cffb6p-1, 0x1.e6d6ffaa65a25p-2),
        ErfTableEntry(0x1.a1551a16aaeafp-1, 0x1.dfca26f5bbf88p-2),
        ErfTableEntry(0x1.a331628a45b92p-1, 0x1.d8c8aace11e63p-2),
        ErfTableEntry(0x1.a506af4cc00f4p-1, 0x1.d1d2cfff91594p-2),
        ErfTableEntry(0x1.a6d50c20fa293p-1, 0x1.cae8d93f1d7b7p-2),
        ErfTableEntry(0x1.a89c850b7d54dp-1, 0x1.c40b0729ed548p-2),
        ErfTableEntry(0x1.aa5d265064366p-1, 0x1.bd3998457afdbp-2),
        ErfTableEntry(0x1.ac16fc7143263p-1, 0x1.b674c8ffc6283p-2),
        ErfTableEntry(0x1.adca142b10f98p-1, 0x1.afbcd3afe8ab6p-2),
        ErfTableEntry(0x1.af767a741088bp-1, 0x1.a911f096fbc26p-2),
        ErfTableEntry(0x1.b11c3c79bb424p-1, 0x1.a27455e14c93cp-2),
        ErfTableEntry(0x1.b2bb679ead19cp-1, 0x1.9be437a7de946p-2),
        ErfTableEntry(0x1.b4540978921eep-1, 0x1.9561c7f23a47bp-2),
        ErfTableEntry(0x1.b5e62fce16095p-1, 0x1.8eed36b886d93p-2),
        ErfTableEntry(0x1.b771e894d602ep-1, 0x1.8886b1e5ecfd1p-2),
        ErfTableEntry(0x1.b8f741ef54f83p-1, 0x1.822e655b417e7p-2),
        ErfTableEntry(0x1.ba764a2af2b78p-1, 0x1.7be47af1f5d89p-2),
        ErfTableEntry(0x1.bbef0fbde6221p-1, 0x1.75a91a7f4d2edp-2),
        ErfTableEntry(0x1.bd61a1453ab44p-1, 0x1.6f7c69d7d3ef8p-2),
        ErfTableEntry(0x1.bece0d82d1a5cp-1, 0x1.695e8cd31867ep-2),
        ErfTableEntry(0x1.c034635b66e23p-1, 0x1.634fa54fa285fp-2),
        ErfTableEntry(0x1.c194b1d49a184p-1, 0x1.5d4fd33729015p-2),
        ErfTableEntry(0x1.c2ef0812fc1bdp-1, 0x1.575f3483021c3p-2),
        ErfTableEntry(0x1.c443755820d64p-1, 0x1.517de540ce2a3p-2),
        ErfTableEntry(0x1.c5920900b5fd1p-1, 0x1.4babff975a04cp-2),
        ErfTableEntry(0x1.c6dad2829ec62p-1, 0x1.45e99bcbb7915p-2),
        ErfTableEntry(0x1.c81de16b14cefp-1, 0x1.4036d0468a7a2p-2),
        ErfTableEntry(0x1.c95b455cce69dp-1, 0x1.3a93b1998736cp-2),
        ErfTableEntry(0x1.ca930e0e2a825p-1, 0x1.35005285227f1p-2),
        ErfTableEntry(0x1.cbc54b476248dp-1, 0x1.2f7cc3fe6f423p-2),
        ErfTableEntry(0x1.ccf20ce0c0d27p-1, 0x1.2a09153529381p-2),
        ErfTableEntry(0x1.ce1962c0e0d8bp-1, 0x1.24a55399ea239p-2),
        ErfTableEntry(0x1.cf3b5cdaf0c39p-1, 0x1.1f518ae487dc8p-2),
        ErfTableEntry(0x1.d0580b2cfd249p-1, 0x1.1a0dc51a9934dp-2),
        ErfTableEntry(0x1.d16f7dbe41ca0p-1, 0x1.14da0a961fd14p-2),
        ErfTableEntry(0x1.d281c49d818d0p-1, 0x1.0fb6620c550afp-2),
        ErfTableEntry(0x1.d38eefdf64fddp-1, 0x1.0aa2d09497f2bp-2),
        ErfTableEntry(0x1.d4970f9ce00d9p-1, 0x1.059f59af7a906p-2),
        ErfTableEntry(0x1.d59a33f19ed42p-1, 0x1.00abff4dec7a3p-2),
        ErfTableEntry(0x1.d6986cfa798e7p-1, 0x1.f79183b101c5bp-3),
        ErfTableEntry(0x1.d791cad3eff01p-1, 0x1.edeb406d9c825p-3),
        ErfTableEntry(0x1.d8865d98abe01p-1, 0x1.e4652fadcb6b2p-3),
        ErfTableEntry(0x1.d97635600bb89p-1, 0x1.daff4969c0b04p-3),
        ErfTableEntry(0x1.da61623cb41e0p-1, 0x1.d1b982c501370p-3),
        ErfTableEntry(0x1.db47f43b2980dp-1, 0x1.c893ce1dcbef7p-3),
        ErfTableEntry(0x1.dc29fb60715afp-1, 0x1.bf8e1b1ca2279p-3),
        ErfTableEntry(0x1.dd0787a8bb39dp-1, 0x1.b6a856c3ed54fp-3),
        ErfTableEntry(0x1.dde0a90611a0dp-1, 0x1.ade26b7fbed95p-3),
        ErfTableEntry(0x1.deb56f5f12d28p-1, 0x1.a53c4135a6526p-3),
        ErfTableEntry(0x1.df85ea8db188ep-1, 0x1.9cb5bd549b111p-3),
        ErfTableEntry(0x1.e0522a5dfda73p-1, 0x1.944ec2e4f5630p-3),
        ErfTableEntry(0x1.e11a3e8cf4eb8p-1, 0x1.8c07329874652p-3),
        ErfTableEntry(0x1.e1de36c75ba58p-1, 0x1.83deeada4d25ap-3),
        ErfTableEntry(0x1.e29e22a89d766p-1, 0x1.7bd5c7df3fe9cp-3),
        ErfTableEntry(0x1.e35a11b9b61cep-1, 0x1.73eba3b5b07b7p-3),
        ErfTableEntry(0x1.e4121370224ccp-1, 0x1.6c205655be720p-3),
        ErfTableEntry(0x1.e4c6372cd8927p-1, 0x1.6473b5b15a7a1p-3),
        ErfTableEntry(0x1.e5768c3b4a3fcp-1, 0x1.5ce595c455b0ap-3),
        ErfTableEntry(0x1.e62321d06c5e0p-1, 0x1.5575c8a468362p-3),
        ErfTableEntry(0x1.e6cc0709c8a0dp-1, 0x1.4e241e912c305p-3),
        ErfTableEntry(0x1.e7714aec96534p-1, 0x1.46f066040a832p-3),
        ErfTableEntry(0x1.e812fc64db369p-1, 0x1.3fda6bc016994p-3),
        ErfTableEntry(0x1.e8b12a44944a8p-1, 0x1.38e1fae1d6a9dp-3),
        ErfTableEntry(0x1.e94be342e6743p-1, 0x1.3206dceef5f87p-3),
        ErfTableEntry(0x1.e9e335fb56f87p-1, 0x1.2b48d9e5dea1cp-3),
        ErfTableEntry(0x1.ea7730ed0bbb9p-1, 0x1.24a7b84d38971p-3),
        ErfTableEntry(0x1.eb07e27a133aap-1, 0x1.1e233d434b813p-3),
        ErfTableEntry(0x1.eb9558e6b42cep-1, 0x1.17bb2c8d41535p-3),
        ErfTableEntry(0x1.ec1fa258c4beap-1, 0x1.116f48a6476ccp-3),
        ErfTableEntry(0x1.eca6ccd709544p-1, 0x1.0b3f52ce8c383p-3),
        ErfTableEntry(0x1.ed2ae6489ac1ep-1, 0x1.052b0b1a174eap-3),
        ErfTableEntry(0x1.edabfc7453e63p-1, 0x1.fe6460fef4680p-4),
        ErfTableEntry(0x1.ee2a1d004692cp-1, 0x1.f2a901ccafb37p-4),
        ErfTableEntry(0x1.eea5557137ae0p-1, 0x1.e723726b824a9p-4),
        ErfTableEntry(0x1.ef1db32a2277cp-1, 0x1.dbd32ac4c99b0p-4),
        ErfTableEntry(0x1.ef93436bc2daap-1, 0x1.d0b7a0f921e7cp-4),
        ErfTableEntry(0x1.f006135426b26p-1, 0x1.c5d0497c09e74p-4),
        ErfTableEntry(0x1.f0762fde45ee6p-1, 0x1.bb1c972f23e50p-4),
        ErfTableEntry(0x1.f0e3a5e1a1788p-1, 0x1.b09bfb7d11a84p-4),
        ErfTableEntry(0x1.f14e8211e8c55p-1, 0x1.a64de673e8837p-4),
        ErfTableEntry(0x1.f1b6d0fea5f4dp-1, 0x1.9c31c6df3b1b8p-4),
        ErfTableEntry(0x1.f21c9f12f0677p-1, 0x1.92470a61b6965p-4),
        ErfTableEntry(0x1.f27ff89525acfp-1, 0x1.888d1d8e510a3p-4),
        ErfTableEntry(0x1.f2e0e9a6a8b09p-1, 0x1.7f036c0107294p-4),
        ErfTableEntry(0x1.f33f7e43a706bp-1, 0x1.75a96077274bap-4),
        ErfTableEntry(0x1.f39bc242e43e6p-1, 0x1.6c7e64e7281cbp-4),
        ErfTableEntry(0x1.f3f5c1558b19ep-1, 0x1.6381e2980956bp-4),
        ErfTableEntry(0x1.f44d870704911p-1, 0x1.5ab342383d178p-4),
        ErfTableEntry(0x1.f4a31ebcd47dfp-1, 0x1.5211ebf41880bp-4),
        ErfTableEntry(0x1.f4f693b67bd77p-1, 0x1.499d478bca735p-4),
        ErfTableEntry(0x1.f547f10d60597p-1, 0x1.4154bc68d75c3p-4),
        ErfTableEntry(0x1.f59741b4b97cfp-1, 0x1.3937b1b31925ap-4),
        ErfTableEntry(0x1.f5e4907982a07p-1, 0x1.31458e6542847p-4),
        ErfTableEntry(0x1.f62fe80272419p-1, 0x1.297db960e4f63p-4),
        ErfTableEntry(0x1.f67952cff6282p-1, 0x1.21df9981f8e53p-4),
        ErfTableEntry(0x1.f6c0db3c34641p-1, 0x1.1a6a95b1e786fp-4),
        ErfTableEntry(0x1.f7068b7b10fd9p-1, 0x1.131e14fa1625dp-4),
        ErfTableEntry(0x1.f74a6d9a38383p-1, 0x1.0bf97e95f2a64p-4),
        ErfTableEntry(0x1.f78c8b812d498p-1, 0x1.04fc3a0481321p-4),
        ErfTableEntry(0x1.f7cceef15d631p-1, 0x1.fc4b5e32d6259p-5),
        ErfTableEntry(0x1.f80ba18636f07p-1, 0x1.eeea8c1b1db94p-5),
        ErfTableEntry(0x1.f848acb544e95p-1, 0x1.e1d4cf1e2450ap-5),
        ErfTableEntry(0x1.f88419ce4e184p-1, 0x1.d508f9a1ea64fp-5),
        ErfTableEntry(0x1.f8bdf1fb78370p-1, 0x1.c885df3451a07p-5),
        ErfTableEntry(0x1.f8f63e416ebffp-1, 0x1.bc4a54a84e834p-5),
        ErfTableEntry(0x1.f92d077f8d56dp-1, 0x1.b055303221015p-5),
        ErfTableEntry(0x1.f96256700da8ep-1, 0x1.a4a549829587ep-5),
        ErfTableEntry(0x1.f99633a838a57p-1, 0x1.993979e14fffep-5),
        ErfTableEntry(0x1.f9c8a7989af0dp-1, 0x1.8e109c4622913p-5),
        ErfTableEntry(0x1.f9f9ba8d3c733p-1, 0x1.83298d717210ep-5),
        ErfTableEntry(0x1.fa2974addae45p-1, 0x1.78832c03aa2b1p-5),
        ErfTableEntry(0x1.fa57ddfe27376p-1, 0x1.6e1c5893c380bp-5),
        ErfTableEntry(0x1.fa84fe5e05c8dp-1, 0x1.63f3f5c4de13bp-5),
        ErfTableEntry(0x1.fab0dd89d1309p-1, 0x1.5a08e85af27e0p-5),
        ErfTableEntry(0x1.fadb831a9f9c3p-1, 0x1.505a174e9c929p-5),
        ErfTableEntry(0x1.fb04f6868a944p-1, 0x1.46e66be002240p-5),
        ErfTableEntry(0x1.fb2d3f20f9101p-1, 0x1.3dacd1a8d8ccep-5),
        ErfTableEntry(0x1.fb54641aebbc9p-1, 0x1.34ac36ad8dafep-5),
        ErfTableEntry(0x1.fb7a6c834b5a2p-1, 0x1.2be38b6d92415p-5),
        ErfTableEntry(0x1.fb9f5f4739170p-1, 0x1.2351c2f2d1449p-5),
        ErfTableEntry(0x1.fbc3433260ca5p-1, 0x1.1af5d2e04f3f6p-5),
        ErfTableEntry(0x1.fbe61eef4cf6ap-1, 0x1.12ceb37ff9bc3p-5),
        ErfTableEntry(0x1.fc07f907bc794p-1, 0x1.0adb5fcfa8c75p-5),
        ErfTableEntry(0x1.fc28d7e4f9cd0p-1, 0x1.031ad58d56279p-5),
        ErfTableEntry(0x1.fc48c1d033c7ap-1, 0x1.f7182a851bca2p-6),
        ErfTableEntry(0x1.fc67bcf2d7b8fp-1, 0x1.e85c449e377f3p-6),
        ErfTableEntry(0x1.fc85cf56ecd38p-1, 0x1.da0005e5f28dfp-6),
        ErfTableEntry(0x1.fca2fee770c79p-1, 0x1.cc0180af00a8bp-6),
        ErfTableEntry(0x1.fcbf5170b578bp-1, 0x1.be5ecd2fcb5f9p-6),
        ErfTableEntry(0x1.fcdacca0bfb73p-1, 0x1.b1160991ff737p-6),
        ErfTableEntry(0x1.fcf57607a6e7cp-1, 0x1.a4255a00b9f03p-6),
        ErfTableEntry(0x1.fd0f5317f582fp-1, 0x1.978ae8b55ce1bp-6),
        ErfTableEntry(0x1.fd2869270a56fp-1, 0x1.8b44e6031383ep-6),
        ErfTableEntry(0x1.fd40bd6d7a785p-1, 0x1.7f5188610ddc8p-6),
        ErfTableEntry(0x1.fd58550773cb5p-1, 0x1.73af0c737bb45p-6),
        ErfTableEntry(0x1.fd6f34f52013ap-1, 0x1.685bb5134ef13p-6),
        ErfTableEntry(0x1.fd85621b0876dp-1, 0x1.5d55cb54cd53ap-6),
        ErfTableEntry(0x1.fd9ae142795e3p-1, 0x1.529b9e8cf9a1ep-6),
        ErfTableEntry(0x1.fdafb719e6a69p-1, 0x1.482b8455dc491p-6),
        ErfTableEntry(0x1.fdc3e835500b3p-1, 0x1.3e03d891b37dep-6),
        ErfTableEntry(0x1.fdd7790ea5bc0p-1, 0x1.3422fd6d12e2bp-6),
        ErfTableEntry(0x1.fdea6e062d0c9p-1, 0x1.2a875b5ffab56p-6),
        ErfTableEntry(0x1.fdfccb62e52d3p-1, 0x1.212f612dee7fbp-6),
        ErfTableEntry(0x1.fe0e9552ebdd6p-1, 0x1.181983e5133ddp-6),
        ErfTableEntry(0x1.fe1fcfebe2083p-1, 0x1.0f443edc5ce49p-6),
        ErfTableEntry(0x1.fe307f2b503d0p-1, 0x1.06ae13b0d3255p-6),
        ErfTableEntry(0x1.fe40a6f70af4bp-1, 0x1.fcab1483ea7fcp-7),
        ErfTableEntry(0x1.fe504b1d9696cp-1, 0x1.ec72615a894c4p-7),
        ErfTableEntry(0x1.fe5f6f568b301p-1, 0x1.dcaf3691fc448p-7),
        ErfTableEntry(0x1.fe6e1742f7cf6p-1, 0x1.cd5ec93c12432p-7),
        ErfTableEntry(0x1.fe7c466dc57a1p-1, 0x1.be7e5ac24963bp-7),
        ErfTableEntry(0x1.fe8a004c19ae6p-1, 0x1.b00b38d6b3575p-7),
        ErfTableEntry(0x1.fe97483db8670p-1, 0x1.a202bd6372dcep-7),
        ErfTableEntry(0x1.fea4218d6594ap-1, 0x1.94624e78e0fafp-7),
        ErfTableEntry(0x1.feb08f7146046p-1, 0x1.87275e3a6869ep-7),
        ErfTableEntry(0x1.febc950b3fa75p-1, 0x1.7a4f6aca256cbp-7),
        ErfTableEntry(0x1.fec835695932ep-1, 0x1.6dd7fe3358230p-7),
        ErfTableEntry(0x1.fed37386190fbp-1, 0x1.61beae53b72b7p-7),
        ErfTableEntry(0x1.fede5248e38f4p-1, 0x1.56011cc3b036dp-7),
        ErfTableEntry(0x1.fee8d486585eep-1, 0x1.4a9cf6bda3f4cp-7),
        ErfTableEntry(0x1.fef2fd00af31ap-1, 0x1.3f8ff5042a88ep-7),
        ErfTableEntry(0x1.fefcce6813974p-1, 0x1.34d7dbc76d7e5p-7),
        ErfTableEntry(0x1.ff064b5afffbep-1, 0x1.2a727a89a3f14p-7),
        ErfTableEntry(0x1.ff0f766697c76p-1, 0x1.205dac02bd6b9p-7),
        ErfTableEntry(0x1.ff18520700971p-1, 0x1.1697560347b26p-7),
        ErfTableEntry(0x1.ff20e0a7ba8c2p-1, 0x1.0d1d69569b82dp-7),
        ErfTableEntry(0x1.ff2924a3f7a83p-1, 0x1.03ede1a45bfeep-7),
        ErfTableEntry(0x1.ff312046f2339p-1, 0x1.f60d8aa2a88f2p-8),
        ErfTableEntry(0x1.ff38d5cc4227fp-1, 0x1.e4cc4abf7d065p-8),
        ErfTableEntry(0x1.ff404760319b4p-1, 0x1.d4143a9dfe965p-8),
        ErfTableEntry(0x1.ff47772010262p-1, 0x1.c3e1a5f5c077cp-8),
        ErfTableEntry(0x1.ff4e671a85425p-1, 0x1.b430ecf4a83a8p-8),
        ErfTableEntry(0x1.ff55194fe19dfp-1, 0x1.a4fe83fb9db25p-8),
        ErfTableEntry(0x1.ff5b8fb26f5f6p-1, 0x1.9646f35a76624p-8),
        ErfTableEntry(0x1.ff61cc26c1578p-1, 0x1.8806d70b2fc36p-8),
        ErfTableEntry(0x1.ff67d08401202p-1, 0x1.7a3ade6c8b3e5p-8),
        ErfTableEntry(0x1.ff6d9e943c231p-1, 0x1.6cdfcbfc1e263p-8),
        ErfTableEntry(0x1.ff733814af88cp-1, 0x1.5ff2750fe7820p-8),
        ErfTableEntry(0x1.ff789eb6130c9p-1, 0x1.536fc18f7ce5cp-8),
        ErfTableEntry(0x1.ff7dd41ce2b4dp-1, 0x1.4754abacdf1dcp-8),
        ErfTableEntry(0x1.ff82d9e1a76d8p-1, 0x1.3b9e3f9d06e3fp-8),
        ErfTableEntry(0x1.ff87b1913e853p-1, 0x1.30499b503957fp-8),
        ErfTableEntry(0x1.ff8c5cad200a5p-1, 0x1.2553ee2a336bfp-8),
        ErfTableEntry(0x1.ff90dcaba4096p-1, 0x1.1aba78ba3af89p-8),
        ErfTableEntry(0x1.ff9532f846ab0p-1, 0x1.107a8c7323a6ep-8),
        ErfTableEntry(0x1.ff9960f3eb327p-1, 0x1.06918b6355624p-8),
        ErfTableEntry(0x1.ff9d67f51ddbap-1, 0x1.f9f9cfd9c3035p-9),
        ErfTableEntry(0x1.ffa14948549a7p-1, 0x1.e77448fb66bb9p-9),
        ErfTableEntry(0x1.ffa506302ebaep-1, 0x1.d58da68fd1170p-9),
        ErfTableEntry(0x1.ffa89fe5b3625p-1, 0x1.c4412bf4b8f0bp-9),
        ErfTableEntry(0x1.ffac17988ef4bp-1, 0x1.b38a3af2e55b4p-9),
        ErfTableEntry(0x1.ffaf6e6f4f5c0p-1, 0x1.a3645330550ffp-9),
        ErfTableEntry(0x1.ffb2a5879f35ep-1, 0x1.93cb11a30d765p-9),
        ErfTableEntry(0x1.ffb5bdf67fe6fp-1, 0x1.84ba3004a50d0p-9),
        ErfTableEntry(0x1.ffb8b8c88295fp-1, 0x1.762d84469c18fp-9),
        ErfTableEntry(0x1.ffbb970200110p-1, 0x1.6821000795a03p-9),
        ErfTableEntry(0x1.ffbe599f4f9d9p-1, 0x1.5a90b00981d93p-9),
        ErfTableEntry(0x1.ffc10194fcb64p-1, 0x1.4d78bba8ca5fdp-9),
        ErfTableEntry(0x1.ffc38fcffbb7cp-1, 0x1.40d564548fad7p-9),
        ErfTableEntry(0x1.ffc60535dd7f5p-1, 0x1.34a305080681fp-9),
        ErfTableEntry(0x1.ffc862a501fd7p-1, 0x1.28de11c5031ebp-9),
        ErfTableEntry(0x1.ffcaa8f4c9beap-1, 0x1.1d83170fbf6fbp-9),
        ErfTableEntry(0x1.ffccd8f5c66d1p-1, 0x1.128eb96be8798p-9),
        ErfTableEntry(0x1.ffcef371ea4d7p-1, 0x1.07fdb4dafea5fp-9),
        ErfTableEntry(0x1.ffd0f92cb6ba7p-1, 0x1.fb99b8b8279e1p-10),
        ErfTableEntry(0x1.ffd2eae369a07p-1, 0x1.e7f232d9e2630p-10),
        ErfTableEntry(0x1.ffd4c94d29fdbp-1, 0x1.d4fed7195d7e8p-10),
        ErfTableEntry(0x1.ffd6951b33686p-1, 0x1.c2b9cf7f893bfp-10),
        ErfTableEntry(0x1.ffd84ef9009eep-1, 0x1.b11d702b3deb2p-10),
        ErfTableEntry(0x1.ffd9f78c7524ap-1, 0x1.a024365f771bdp-10),
        ErfTableEntry(0x1.ffdb8f7605ee7p-1, 0x1.8fc8c794b03b5p-10),
        ErfTableEntry(0x1.ffdd1750e1220p-1, 0x1.8005f08d6f1efp-10),
        ErfTableEntry(0x1.ffde8fb314ebfp-1, 0x1.70d6a46e07ddap-10),
        ErfTableEntry(0x1.ffdff92db56e5p-1, 0x1.6235fbd7a4345p-10),
        ErfTableEntry(0x1.ffe1544d01ccbp-1, 0x1.541f340697987p-10),
        ErfTableEntry(0x1.ffe2a1988857cp-1, 0x1.468dadf4080abp-10),
        ErfTableEntry(0x1.ffe3e19349dc7p-1, 0x1.397ced7af2b15p-10),
        ErfTableEntry(0x1.ffe514bbdc197p-1, 0x1.2ce898809244ep-10),
        ErfTableEntry(0x1.ffe63b8c8b5f7p-1, 0x1.20cc76202c5fbp-10),
        ErfTableEntry(0x1.ffe7567b7b5e1p-1, 0x1.15246dda49d47p-10),
        ErfTableEntry(0x1.ffe865fac722bp-1, 0x1.09ec86c75d497p-10),
        ErfTableEntry(0x1.ffe96a78a04a9p-1, 0x1.fe41cd9bb4eeep-11),
        ErfTableEntry(0x1.ffea645f6d6dap-1, 0x1.e97ba3b77f306p-11),
        ErfTableEntry(0x1.ffeb5415e7c44p-1, 0x1.d57f524723822p-11),
        ErfTableEntry(0x1.ffec39ff380b9p-1, 0x1.c245d4b99847ap-11),
        ErfTableEntry(0x1.ffed167b12ac2p-1, 0x1.afc85e0f82e12p-11),
        ErfTableEntry(0x1.ffede9e5d3262p-1, 0x1.9e005769dbc1dp-11),
        ErfTableEntry(0x1.ffeeb49896c6dp-1, 0x1.8ce75e9f6f8a0p-11),
        ErfTableEntry(0x1.ffef76e956a9fp-1, 0x1.7c7744d9378f7p-11),
        ErfTableEntry(0x1.fff0312b010b5p-1, 0x1.6caa0d3582fe9p-11),
        ErfTableEntry(0x1.fff0e3ad91ec2p-1, 0x1.5d79eb71e893bp-11),
        ErfTableEntry(0x1.fff18ebe2b0e1p-1, 0x1.4ee1429bf7cc0p-11),
        ErfTableEntry(0x1.fff232a72b48ep-1, 0x1.40daa3c89f5b6p-11),
        ErfTableEntry(0x1.fff2cfb0453d9p-1, 0x1.3360ccd23db3ap-11),
        ErfTableEntry(0x1.fff3661e9569dp-1, 0x1.266ea71d4f71ap-11),
        ErfTableEntry(0x1.fff3f634b79f9p-1, 0x1.19ff4663ae9dfp-11),
        ErfTableEntry(0x1.fff48032dbe40p-1, 0x1.0e0de78654d1ep-11),
        ErfTableEntry(0x1.fff50456dab8cp-1, 0x1.0295ef6591848p-11),
        ErfTableEntry(0x1.fff582dc48d30p-1, 0x1.ef25d37f49fe1p-12),
        ErfTableEntry(0x1.fff5fbfc8a439p-1, 0x1.da01102b5f851p-12),
        ErfTableEntry(0x1.fff66feee5129p-1, 0x1.c5b5412dcafadp-12),
        ErfTableEntry(0x1.fff6dee89352ep-1, 0x1.b23a5a23e4210p-12),
        ErfTableEntry(0x1.fff7491cd4af6p-1, 0x1.9f8893d8fd1c1p-12),
        ErfTableEntry(0x1.fff7aebcff755p-1, 0x1.8d986a4187285p-12),
        ErfTableEntry(0x1.fff80ff8911fdp-1, 0x1.7c629a822bc9ep-12),
        ErfTableEntry(0x1.fff86cfd3e657p-1, 0x1.6be02102b3520p-12),
        ErfTableEntry(0x1.fff8c5f702ccfp-1, 0x1.5c0a378c90bcap-12),
        ErfTableEntry(0x1.fff91b102fca8p-1, 0x1.4cda5374ea275p-12),
        ErfTableEntry(0x1.fff96c717b695p-1, 0x1.3e4a23d1f4703p-12),
        ErfTableEntry(0x1.fff9ba420e834p-1, 0x1.30538fbb77ecdp-12),
        ErfTableEntry(0x1.fffa04a7928b1p-1, 0x1.22f0b496539bep-12),
        ErfTableEntry(0x1.fffa4bc63ee9ap-1, 0x1.161be46ad3b50p-12),
        ErfTableEntry(0x1.fffa8fc0e5f33p-1, 0x1.09cfa445b00ffp-12),
        ErfTableEntry(0x1.fffad0b901755p-1, 0x1.fc0d55470cf51p-13),
        ErfTableEntry(0x1.fffb0ecebee1bp-1, 0x1.e577bbcd49935p-13),
        ErfTableEntry(0x1.fffb4a210b172p-1, 0x1.cfd4a5adec5c0p-13),
        ErfTableEntry(0x1.fffb82cd9dcbfp-1, 0x1.bb1a9657ce465p-13),
        ErfTableEntry(0x1.fffbb8f1049c6p-1, 0x1.a740684026555p-13),
        ErfTableEntry(0x1.fffbeca6adbe9p-1, 0x1.943d4a1d1ed39p-13),
        ErfTableEntry(0x1.fffc1e08f25f5p-1, 0x1.8208bc334a6a5p-13),
        ErfTableEntry(0x1.fffc4d3120aa1p-1, 0x1.709a8db59f25cp-13),
        ErfTableEntry(0x1.fffc7a37857d2p-1, 0x1.5feada379d8b7p-13),
        ErfTableEntry(0x1.fffca53375ce3p-1, 0x1.4ff207314a102p-13),
        ErfTableEntry(0x1.fffcce3b57bffp-1, 0x1.40a8c1949f75ep-13),
        ErfTableEntry(0x1.fffcf564ab6b7p-1, 0x1.3207fb7420eb9p-13),
        ErfTableEntry(0x1.fffd1ac4135f9p-1, 0x1.2408e9ba3327fp-13),
        ErfTableEntry(0x1.fffd3e6d5cd87p-1, 0x1.16a501f0e42cap-13),
        ErfTableEntry(0x1.fffd607387b07p-1, 0x1.09d5f819c9e29p-13),
        ErfTableEntry(0x1.fffd80e8ce0dap-1, 0x1.fb2b792b40a22p-14),
        ErfTableEntry(0x1.fffd9fdeabccep-1, 0x1.e3bcf436a1a95p-14),
        ErfTableEntry(0x1.fffdbd65e5ad0p-1, 0x1.cd55277c18d05p-14),
        ErfTableEntry(0x1.fffdd98e903b2p-1, 0x1.b7e94604479dcp-14),
        ErfTableEntry(0x1.fffdf46816833p-1, 0x1.a36eec00926ddp-14),
        ErfTableEntry(0x1.fffe0e0140857p-1, 0x1.8fdc1b2dcf7b9p-14),
        ErfTableEntry(0x1.fffe26683972ap-1, 0x1.7d2737527c3f9p-14),
        ErfTableEntry(0x1.fffe3daa95b18p-1, 0x1.6b4702d7d5849p-14),
        ErfTableEntry(0x1.fffe53d558ae9p-1, 0x1.5a329b7d30748p-14),
        ErfTableEntry(0x1.fffe68f4fa777p-1, 0x1.49e17724f4d41p-14),
        ErfTableEntry(0x1.fffe7d156d244p-1, 0x1.3a4b60ba9aa4ep-14),
        ErfTableEntry(0x1.fffe904222101p-1, 0x1.2b6875310f785p-14),
        ErfTableEntry(0x1.fffea2860ee1ep-1, 0x1.1d312098e9dbap-14),
        ErfTableEntry(0x1.fffeb3ebb267bp-1, 0x1.0f9e1b4dd36dfp-14),
        ErfTableEntry(0x1.fffec47d19457p-1, 0x1.02a8673a94692p-14),
        ErfTableEntry(0x1.fffed443e2787p-1, 0x1.ec929a665b449p-15),
        ErfTableEntry(0x1.fffee34943b15p-1, 0x1.d4f4b4c8e09edp-15),
        ErfTableEntry(0x1.fffef1960d85dp-1, 0x1.be6abbb10a5aap-15),
        ErfTableEntry(0x1.fffeff32af7afp-1, 0x1.a8e8cc1fadef6p-15),
        ErfTableEntry(0x1.ffff0c273bea2p-1, 0x1.94637d5bacfdbp-15),
        ErfTableEntry(0x1.ffff187b6bc0ep-1, 0x1.80cfdc72220cfp-15),
        ErfTableEntry(0x1.ffff2436a21dcp-1, 0x1.6e2367dc27f95p-15),
        ErfTableEntry(0x1.ffff2f5fefcaap-1, 0x1.5c540b4936fd2p-15),
        ErfTableEntry(0x1.ffff39fe16963p-1, 0x1.4b581b8d170fcp-15),
        ErfTableEntry(0x1.ffff44178c8d2p-1, 0x1.3b2652b06c2b2p-15),
        ErfTableEntry(0x1.ffff4db27f146p-1, 0x1.2bb5cc22e5db6p-15),
        ErfTableEntry(0x1.ffff56d4d5e5ep-1, 0x1.1cfe010e2052dp-15),
        ErfTableEntry(0x1.ffff5f8435efcp-1, 0x1.0ef6c4c84a0fep-15),
        ErfTableEntry(0x1.ffff67c604180p-1, 0x1.01984165a5f36p-15),
        ErfTableEntry(0x1.ffff6f9f67e55p-1, 0x1.e9b5e8d00ce77p-16),
        ErfTableEntry(0x1.ffff77154e0d6p-1, 0x1.d16f5716c6c1ap-16),
        ErfTableEntry(0x1.ffff7e2c6aea2p-1, 0x1.ba4f035d60e03p-16),
        ErfTableEntry(0x1.ffff84e93cd75p-1, 0x1.a447b7b03f045p-16),
        ErfTableEntry(0x1.ffff8b500e77cp-1, 0x1.8f4ccca7fc90dp-16),
        ErfTableEntry(0x1.ffff9164f8e46p-1, 0x1.7b5223dac7336p-16),
        ErfTableEntry(0x1.ffff972be5c59p-1, 0x1.684c227fcacefp-16),
        ErfTableEntry(0x1.ffff9ca891572p-1, 0x1.562fac4329b48p-16),
        ErfTableEntry(0x1.ffffa1de8c582p-1, 0x1.44f21e49054f2p-16),
        ErfTableEntry(0x1.ffffa6d13de73p-1, 0x1.34894a5e24657p-16),
        ErfTableEntry(0x1.ffffab83e54b8p-1, 0x1.24eb7254ccf83p-16),
        ErfTableEntry(0x1.ffffaff99bac4p-1, 0x1.160f438c70913p-16),
        ErfTableEntry(0x1.ffffb43555b5fp-1, 0x1.07ebd2a2d2844p-16),
        ErfTableEntry(0x1.ffffb839e52f3p-1, 0x1.f4f12e9ab070ap-17),
        ErfTableEntry(0x1.ffffbc09fa7cdp-1, 0x1.db5ad0b27805cp-17),
        ErfTableEntry(0x1.ffffbfa82616bp-1, 0x1.c304efa2c6f4ep-17),
        ErfTableEntry(0x1.ffffc316d9ed0p-1, 0x1.abe09e9144b5ep-17),
        ErfTableEntry(0x1.ffffc6586abf6p-1, 0x1.95df988e76644p-17),
        ErfTableEntry(0x1.ffffc96f1165ep-1, 0x1.80f439b4ee04bp-17),
        ErfTableEntry(0x1.ffffcc5cec0c1p-1, 0x1.6d11788a69c64p-17),
        ErfTableEntry(0x1.ffffcf23ff5fcp-1, 0x1.5a2adfa0b4bc4p-17),
        ErfTableEntry(0x1.ffffd1c637b2bp-1, 0x1.4834877429b8fp-17),
        ErfTableEntry(0x1.ffffd4456a10dp-1, 0x1.37231085c7d9ap-17),
        ErfTableEntry(0x1.ffffd6a3554a1p-1, 0x1.26eb9daed6f7ep-17),
        ErfTableEntry(0x1.ffffd8e1a2f22p-1, 0x1.1783ceac28910p-17),
        ErfTableEntry(0x1.ffffdb01e8546p-1, 0x1.08e1badf0fcedp-17),
        ErfTableEntry(0x1.ffffdd05a75eap-1, 0x1.f5f7d88472604p-18),
        ErfTableEntry(0x1.ffffdeee4f810p-1, 0x1.db92b5212fb8dp-18),
        ErfTableEntry(0x1.ffffe0bd3e852p-1, 0x1.c282cd3957edap-18),
        ErfTableEntry(0x1.ffffe273c15b7p-1, 0x1.aab7abace48dcp-18),
        ErfTableEntry(0x1.ffffe41314e06p-1, 0x1.94219bfcb4928p-18),
        ErfTableEntry(0x1.ffffe59c6698bp-1, 0x1.7eb1a2075864ep-18),
        ErfTableEntry(0x1.ffffe710d565ep-1, 0x1.6a597219a93dap-18),
        ErfTableEntry(0x1.ffffe8717232dp-1, 0x1.570b69502f313p-18),
        ErfTableEntry(0x1.ffffe9bf4098cp-1, 0x1.44ba864670882p-18),
        ErfTableEntry(0x1.ffffeafb377d5p-1, 0x1.335a62115bce2p-18),
        ErfTableEntry(0x1.ffffec2641a9ep-1, 0x1.22df298214423p-18),
        ErfTableEntry(0x1.ffffed413e5b7p-1, 0x1.133d96ae7e0ddp-18),
        ErfTableEntry(0x1.ffffee4d01cd6p-1, 0x1.046aeabcfcdecp-18),
        ErfTableEntry(0x1.ffffef4a55bd4p-1, 0x1.ecb9cfe1d8642p-19),
        ErfTableEntry(0x1.fffff039f9e8fp-1, 0x1.d21397ead99cbp-19),
        ErfTableEntry(0x1.fffff11ca4876p-1, 0x1.b8d094c86d374p-19),
        ErfTableEntry(0x1.fffff1f302bc1p-1, 0x1.a0df0f0c626dcp-19),
        ErfTableEntry(0x1.fffff2bdb904dp-1, 0x1.8a2e269750a39p-19),
        ErfTableEntry(0x1.fffff37d63a36p-1, 0x1.74adc8f4064d3p-19),
        ErfTableEntry(0x1.fffff43297019p-1, 0x1.604ea819f007cp-19),
        ErfTableEntry(0x1.fffff4dde0118p-1, 0x1.4d0231928c6f9p-19),
        ErfTableEntry(0x1.fffff57fc4a95p-1, 0x1.3aba85fe22e20p-19),
        ErfTableEntry(0x1.fffff618c3da6p-1, 0x1.296a70f414053p-19),
        ErfTableEntry(0x1.fffff6a956450p-1, 0x1.1905613b3abf2p-19),
        ErfTableEntry(0x1.fffff731ee681p-1, 0x1.097f6156f32c5p-19),
        ErfTableEntry(0x1.fffff7b2f8ed6p-1, 0x1.f59a20caf6695p-20),
        ErfTableEntry(0x1.fffff82cdcf1bp-1, 0x1.d9c73698fb1dcp-20),
        ErfTableEntry(0x1.fffff89ffc4aap-1, 0x1.bf716c6168baep-20),
        ErfTableEntry(0x1.fffff90cb3c81p-1, 0x1.a6852c6b58392p-20),
        ErfTableEntry(0x1.fffff9735b73bp-1, 0x1.8eefd70594a89p-20),
        ErfTableEntry(0x1.fffff9d446cccp-1, 0x1.789fb715aae95p-20),
        ErfTableEntry(0x1.fffffa2fc5015p-1, 0x1.6383f726a8e04p-20),
        ErfTableEntry(0x1.fffffa8621251p-1, 0x1.4f8c96f26a26ap-20),
        ErfTableEntry(0x1.fffffad7a2652p-1, 0x1.3caa61607f920p-20),
        ErfTableEntry(0x1.fffffb248c39dp-1, 0x1.2acee2f5ecdb8p-20),
        ErfTableEntry(0x1.fffffb6d1e95dp-1, 0x1.19ec60b1242edp-20),
        ErfTableEntry(0x1.fffffbb196132p-1, 0x1.09f5cf4dd2877p-20),
        ErfTableEntry(0x1.fffffbf22c1e2p-1, 0x1.f5bd95d8730d8p-21),
        ErfTableEntry(0x1.fffffc2f171e3p-1, 0x1.d9371e2ff7c35p-21),
        ErfTableEntry(0x1.fffffc688a9cfp-1, 0x1.be41de54d155ap-21),
        ErfTableEntry(0x1.fffffc9eb76acp-1, 0x1.a4c89e08ef4f3p-21),
        ErfTableEntry(0x1.fffffcd1cbc28p-1, 0x1.8cb738399b12cp-21),
        ErfTableEntry(0x1.fffffd01f36afp-1, 0x1.75fa8dbc84becp-21),
        ErfTableEntry(0x1.fffffd2f57d68p-1, 0x1.608078a70dcbcp-21),
        ErfTableEntry(0x1.fffffd5a2041fp-1, 0x1.4c37c0394d094p-21),
        ErfTableEntry(0x1.fffffd8271d12p-1, 0x1.39100d5687bfep-21),
        ErfTableEntry(0x1.fffffda86faa9p-1, 0x1.26f9df8519bd7p-21),
        ErfTableEntry(0x1.fffffdcc3b117p-1, 0x1.15e6827001f18p-21),
        ErfTableEntry(0x1.fffffdedf37edp-1, 0x1.05c803e4831c1p-21),
        ErfTableEntry(0x1.fffffe0db6b91p-1, 0x1.ed22548cffd35p-22),
        ErfTableEntry(0x1.fffffe2ba0ea5p-1, 0x1.d06ad6ecdf971p-22),
        ErfTableEntry(0x1.fffffe47ccb60p-1, 0x1.b551c847fbc96p-22),
        ErfTableEntry(0x1.fffffe62534d4p-1, 0x1.9bc09f112b494p-22),
        ErfTableEntry(0x1.fffffe7b4c81ep-1, 0x1.83a1ff0aa239dp-22),
        ErfTableEntry(0x1.fffffe92ced93p-1, 0x1.6ce1aa3fd7bddp-22),
        ErfTableEntry(0x1.fffffea8ef9cfp-1, 0x1.576c72b514859p-22),
        ErfTableEntry(0x1.fffffebdc2ec6p-1, 0x1.43302cc4a0da8p-22),
        ErfTableEntry(0x1.fffffed15bcbap-1, 0x1.301ba221dc9bbp-22),
        ErfTableEntry(0x1.fffffee3cc32cp-1, 0x1.1e1e857adc568p-22),
        ErfTableEntry(0x1.fffffef5251c2p-1, 0x1.0d2966b1746f7p-22),
        ErfTableEntry(0x1.ffffff0576917p-1, 0x1.fa5b4f49cc6b2p-23),
        ErfTableEntry(0x1.ffffff14cfb92p-1, 0x1.dc3ae30b55c16p-23),
        ErfTableEntry(0x1.ffffff233ee1dp-1, 0x1.bfd7555a3bd68p-23),
        ErfTableEntry(0x1.ffffff30d18e8p-1, 0x1.a517d9e61628ap-23),
        ErfTableEntry(0x1.ffffff3d9480fp-1, 0x1.8be4f8f6c951fp-23),
        ErfTableEntry(0x1.ffffff4993c46p-1, 0x1.74287ded49339p-23),
        ErfTableEntry(0x1.ffffff54dab72p-1, 0x1.5dcd669f2cd34p-23),
        ErfTableEntry(0x1.ffffff5f74141p-1, 0x1.48bfd38302871p-23),
        ErfTableEntry(0x1.ffffff6969fb8p-1, 0x1.34ecf8a3c124ap-23),
        ErfTableEntry(0x1.ffffff72c5fb6p-1, 0x1.22430f521cbcfp-23),
        ErfTableEntry(0x1.ffffff7b91176p-1, 0x1.10b1488aeb235p-23),
        ErfTableEntry(0x1.ffffff83d3d07p-1, 0x1.0027c00a263a6p-23),
        ErfTableEntry(0x1.ffffff8b962bep-1, 0x1.e12ee004efc37p-24),
        ErfTableEntry(0x1.ffffff92dfba2p-1, 0x1.c3e44ae32b16bp-24),
        ErfTableEntry(0x1.ffffff99b79d2p-1, 0x1.a854ea14102a8p-24),
        ErfTableEntry(0x1.ffffffa0248e8p-1, 0x1.8e6761569f45dp-24),
        ErfTableEntry(0x1.ffffffa62ce54p-1, 0x1.7603bac345f65p-24),
        ErfTableEntry(0x1.ffffffabd69b4p-1, 0x1.5f1353cdad001p-24),
        ErfTableEntry(0x1.ffffffb127525p-1, 0x1.4980cb3c80949p-24),
        ErfTableEntry(0x1.ffffffb624592p-1, 0x1.3537f00b6ad4dp-24),
        ErfTableEntry(0x1.ffffffbad2affp-1, 0x1.2225b12bffc68p-24),
        ErfTableEntry(0x1.ffffffbf370cdp-1, 0x1.10380e1adb7e9p-24),
        ErfTableEntry(0x1.ffffffc355dfdp-1, 0x1.febc107d5efaap-25),
        ErfTableEntry(0x1.ffffffc733572p-1, 0x1.df0f2a0ee6947p-25),
        ErfTableEntry(0x1.ffffffcad3626p-1, 0x1.c14b2188bcee4p-25),
        ErfTableEntry(0x1.ffffffce39b67p-1, 0x1.a553644f7f07dp-25),
        ErfTableEntry(0x1.ffffffd169d0cp-1, 0x1.8b0cfce0579e0p-25),
        ErfTableEntry(0x1.ffffffd466fa5p-1, 0x1.725e7c5dd20f7p-25),
        ErfTableEntry(0x1.ffffffd7344aap-1, 0x1.5b2fe547a1340p-25),
        ErfTableEntry(0x1.ffffffd9d4aabp-1, 0x1.456a974e92e93p-25),
        ErfTableEntry(0x1.ffffffdc4ad7ap-1, 0x1.30f93c3699078p-25),
        ErfTableEntry(0x1.ffffffde9964ep-1, 0x1.1dc7b5b978cf8p-25),
        ErfTableEntry(0x1.ffffffe0c2bf0p-1, 0x1.0bc30c5d52f15p-25),
        ErfTableEntry(0x1.ffffffe2c92dbp-1, 0x1.f5b2be65a0c7fp-26),
        ErfTableEntry(0x1.ffffffe4aed5ep-1, 0x1.d5f3a8dea7357p-26),
        ErfTableEntry(0x1.ffffffe675bbdp-1, 0x1.b82915b03515bp-26),
        ErfTableEntry(0x1.ffffffe81fc4ep-1, 0x1.9c3517e789488p-26),
        ErfTableEntry(0x1.ffffffe9aeb97p-1, 0x1.81fb7df06136ep-26),
        ErfTableEntry(0x1.ffffffeb24467p-1, 0x1.6961b8d641d06p-26),
        ErfTableEntry(0x1.ffffffec81ff2p-1, 0x1.524ec4d916caep-26),
        ErfTableEntry(0x1.ffffffedc95e7p-1, 0x1.3cab1343d18d1p-26),
        ErfTableEntry(0x1.ffffffeefbc85p-1, 0x1.2860757487a01p-26),
        ErfTableEntry(0x1.fffffff01a8b6p-1, 0x1.155a09065d4f7p-26),
        ErfTableEntry(0x1.fffffff126e1ep-1, 0x1.0384250e4c9fcp-26),
        ErfTableEntry(0x1.fffffff221f30p-1, 0x1.e59890b926c78p-27),
        ErfTableEntry(0x1.fffffff30cd3fp-1, 0x1.c642116a8a9e3p-27),
        ErfTableEntry(0x1.fffffff3e8892p-1, 0x1.a8e405e651ab6p-27),
        ErfTableEntry(0x1.fffffff4b606fp-1, 0x1.8d5f98114f872p-27),
        ErfTableEntry(0x1.fffffff57632dp-1, 0x1.7397c5a66e307p-27),
        ErfTableEntry(0x1.fffffff629e44p-1, 0x1.5b71456c5a4c4p-27),
        ErfTableEntry(0x1.fffffff6d1e56p-1, 0x1.44d26de513197p-27),
        ErfTableEntry(0x1.fffffff76ef3fp-1, 0x1.2fa31d6371537p-27),
        ErfTableEntry(0x1.fffffff801c1fp-1, 0x1.1bcca373b7b43p-27),
        ErfTableEntry(0x1.fffffff88af67p-1, 0x1.0939ab853339fp-27),
        ErfTableEntry(0x1.fffffff90b2e3p-1, 0x1.efac5187b2863p-28),
        ErfTableEntry(0x1.fffffff982fc1p-1, 0x1.cf1e86235d0e7p-28),
        ErfTableEntry(0x1.fffffff9f2e9fp-1, 0x1.b0a68a2128babp-28),
        ErfTableEntry(0x1.fffffffa5b790p-1, 0x1.9423165bc4444p-28),
        ErfTableEntry(0x1.fffffffabd229p-1, 0x1.7974e743dea3dp-28),
        ErfTableEntry(0x1.fffffffb18582p-1, 0x1.607e9eacd1050p-28),
        ErfTableEntry(0x1.fffffffb6d844p-1, 0x1.4924a74dec729p-28),
        ErfTableEntry(0x1.fffffffbbd0aap-1, 0x1.334d19e0c2160p-28),
        ErfTableEntry(0x1.fffffffc0748fp-1, 0x1.1edfa3c5f5ccap-28),
        ErfTableEntry(0x1.fffffffc4c96cp-1, 0x1.0bc56f1b54701p-28),
        ErfTableEntry(0x1.fffffffc8d462p-1, 0x1.f3d2185e047d9p-29),
        ErfTableEntry(0x1.fffffffcc9a41p-1, 0x1.d26cb87945e87p-29),
        ErfTableEntry(0x1.fffffffd01f89p-1, 0x1.b334fac4b9f99p-29),
        ErfTableEntry(0x1.fffffffd36871p-1, 0x1.96076f7918d1cp-29),
        ErfTableEntry(0x1.fffffffd678edp-1, 0x1.7ac2d72fc2c63p-29),
        ErfTableEntry(0x1.fffffffd954aep-1, 0x1.614801550319ep-29),
        ErfTableEntry(0x1.fffffffdbff2ap-1, 0x1.4979ac8b28927p-29),
        ErfTableEntry(0x1.fffffffde7ba0p-1, 0x1.333c68e2d0548p-29),
        ErfTableEntry(0x1.fffffffe0cd16p-1, 0x1.1e767bce37dd7p-29),
        ErfTableEntry(0x1.fffffffe2f664p-1, 0x1.0b0fc5b6d05a0p-29),
        ErfTableEntry(0x1.fffffffe4fa30p-1, 0x1.f1e3523b41d7dp-30),
        ErfTableEntry(0x1.fffffffe6daf7p-1, 0x1.d00de6608effep-30),
        ErfTableEntry(0x1.fffffffe89b0cp-1, 0x1.b0778b7b3301bp-30),
        ErfTableEntry(0x1.fffffffea3c9ap-1, 0x1.92fb04ec0f6cfp-30),
        ErfTableEntry(0x1.fffffffebc1a9p-1, 0x1.77756ec9f78fap-30),
        ErfTableEntry(0x1.fffffffed2c21p-1, 0x1.5dc61922d5a06p-30),
        ErfTableEntry(0x1.fffffffee7dc8p-1, 0x1.45ce65699ff6dp-30),
        ErfTableEntry(0x1.fffffffefb847p-1, 0x1.2f71a5f159970p-30),
        ErfTableEntry(0x1.ffffffff0dd2bp-1, 0x1.1a94ff571654fp-30),
        ErfTableEntry(0x1.ffffffff1ede9p-1, 0x1.071f4bbea09ecp-30),
        ErfTableEntry(0x1.ffffffff2ebdap-1, 0x1.e9f1ff8ddd774p-31),
        ErfTableEntry(0x1.ffffffff3d843p-1, 0x1.c818223a202c7p-31),
        ErfTableEntry(0x1.ffffffff4b453p-1, 0x1.a887bd2b4404dp-31),
        ErfTableEntry(0x1.ffffffff58126p-1, 0x1.8b1a336c5eb6bp-31),
        ErfTableEntry(0x1.ffffffff63fc3p-1, 0x1.6fab63324088ap-31),
        ErfTableEntry(0x1.ffffffff6f121p-1, 0x1.56197e30205bap-31),
        ErfTableEntry(0x1.ffffffff79626p-1, 0x1.3e44e45301b92p-31),
        ErfTableEntry(0x1.ffffffff82fabp-1, 0x1.281000bfe4c3fp-31),
        ErfTableEntry(0x1.ffffffff8be77p-1, 0x1.135f28f2d50b4p-31),
        ErfTableEntry(0x1.ffffffff94346p-1, 0x1.00187dded5975p-31),
        ErfTableEntry(0x1.ffffffff9bec8p-1, 0x1.dc479de0ef001p-32),
        ErfTableEntry(0x1.ffffffffa319fp-1, 0x1.bad4fdad3caa1p-32),
        ErfTableEntry(0x1.ffffffffa9c63p-1, 0x1.9baed3ed27ab8p-32),
        ErfTableEntry(0x1.ffffffffaffa4p-1, 0x1.7ead9ce4285bbp-32),
        ErfTableEntry(0x1.ffffffffb5be5p-1, 0x1.63ac6b4edc88ep-32),
        ErfTableEntry(0x1.ffffffffbb1a2p-1, 0x1.4a88be2a6390cp-32),
        ErfTableEntry(0x1.ffffffffc014ep-1, 0x1.332259185f1a0p-32),
        ErfTableEntry(0x1.ffffffffc4b56p-1, 0x1.1d5b1f3793044p-32),
        ErfTableEntry(0x1.ffffffffc901cp-1, 0x1.0916f04b6e18bp-32),
        ErfTableEntry(0x1.ffffffffccfffp-1, 0x1.ec77101de6926p-33),
        ErfTableEntry(0x1.ffffffffd0b56p-1, 0x1.c960bf23153e0p-33),
        ErfTableEntry(0x1.ffffffffd4271p-1, 0x1.a8bd20fc65ef7p-33),
        ErfTableEntry(0x1.ffffffffd759dp-1, 0x1.8a61745ec7d1dp-33),
        ErfTableEntry(0x1.ffffffffda520p-1, 0x1.6e25d0e756261p-33),
        ErfTableEntry(0x1.ffffffffdd13cp-1, 0x1.53e4f7d1666cbp-33),
        ErfTableEntry(0x1.ffffffffdfa2dp-1, 0x1.3b7c27a7ddb0ep-33),
        ErfTableEntry(0x1.ffffffffe202dp-1, 0x1.24caf2c32af14p-33),
        ErfTableEntry(0x1.ffffffffe4371p-1, 0x1.0fb3186804d0fp-33),
        ErfTableEntry(0x1.ffffffffe642ap-1, 0x1.f830c0bb41fd7p-34),
        ErfTableEntry(0x1.ffffffffe8286p-1, 0x1.d3c0f1a91c846p-34),
        ErfTableEntry(0x1.ffffffffe9eb0p-1, 0x1.b1e5acf351d87p-34),
        ErfTableEntry(0x1.ffffffffeb8d0p-1, 0x1.92712d259ce66p-34),
        ErfTableEntry(0x1.ffffffffed10ap-1, 0x1.7538c60a04476p-34),
        ErfTableEntry(0x1.ffffffffee782p-1, 0x1.5a14b04b47879p-34),
        ErfTableEntry(0x1.ffffffffefc57p-1, 0x1.40dfd87456f4cp-34),
        ErfTableEntry(0x1.fffffffff0fa7p-1, 0x1.2977b1172b9d5p-34),
        ErfTableEntry(0x1.fffffffff218fp-1, 0x1.13bc07e891491p-34),
        ErfTableEntry(0x1.fffffffff3227p-1, 0x1.ff1dbb4300811p-35),
        ErfTableEntry(0x1.fffffffff4188p-1, 0x1.d9a880f306bd8p-35),
        ErfTableEntry(0x1.fffffffff4fc9p-1, 0x1.b6e45220b55e0p-35),
        ErfTableEntry(0x1.fffffffff5cfdp-1, 0x1.96a0b33f2c4dap-35),
        ErfTableEntry(0x1.fffffffff6939p-1, 0x1.78b07e9e924acp-35),
        ErfTableEntry(0x1.fffffffff748ep-1, 0x1.5ce9ab1670dd2p-35),
        ErfTableEntry(0x1.fffffffff7f0dp-1, 0x1.4325167006bb0p-35),
        ErfTableEntry(0x1.fffffffff88c5p-1, 0x1.2b3e53538ff3fp-35),
        ErfTableEntry(0x1.fffffffff91c6p-1, 0x1.15137a7f44864p-35),
        ErfTableEntry(0x1.fffffffff9a1bp-1, 0x1.0084ff125639dp-35),
        ErfTableEntry(0x1.fffffffffa1d2p-1, 0x1.daeb0b7311ec7p-36),
        ErfTableEntry(0x1.fffffffffa8f6p-1, 0x1.b7937d1c40c53p-36),
        ErfTableEntry(0x1.fffffffffaf92p-1, 0x1.96d082f59ab06p-36),
        ErfTableEntry(0x1.fffffffffb5b0p-1, 0x1.7872d9fa10aadp-36),
        ErfTableEntry(0x1.fffffffffbb58p-1, 0x1.5c4e8e37bc7d0p-36),
        ErfTableEntry(0x1.fffffffffc095p-1, 0x1.423ac0df49a40p-36),
        ErfTableEntry(0x1.fffffffffc56dp-1, 0x1.2a117230ad284p-36),
        ErfTableEntry(0x1.fffffffffc9e8p-1, 0x1.13af4f04f9998p-36),
        ErfTableEntry(0x1.fffffffffce0dp-1, 0x1.fde703724e560p-37),
        ErfTableEntry(0x1.fffffffffd1e1p-1, 0x1.d77f0c82e7641p-37),
        ErfTableEntry(0x1.fffffffffd56cp-1, 0x1.b3ee02611d7ddp-37),
        ErfTableEntry(0x1.fffffffffd8b3p-1, 0x1.92ff33023d5bdp-37),
        ErfTableEntry(0x1.fffffffffdbbap-1, 0x1.7481a9e69f53fp-37),
        ErfTableEntry(0x1.fffffffffde86p-1, 0x1.5847eda620959p-37),
        ErfTableEntry(0x1.fffffffffe11dp-1, 0x1.3e27c1fcc74bdp-37),
        ErfTableEntry(0x1.fffffffffe380p-1, 0x1.25f9ee0b923dcp-37),
        ErfTableEntry(0x1.fffffffffe5b6p-1, 0x1.0f9a068653200p-37),
        ErfTableEntry(0x1.fffffffffe7c0p-1, 0x1.f5cc7718082b0p-38),
        ErfTableEntry(0x1.fffffffffe9a2p-1, 0x1.cf7e53d6a2ca5p-38),
        ErfTableEntry(0x1.fffffffffeb60p-1, 0x1.ac0f5f3229372p-38),
        ErfTableEntry(0x1.fffffffffecfbp-1, 0x1.8b498644847eap-38),
        ErfTableEntry(0x1.fffffffffee77p-1, 0x1.6cfa9bcca59dcp-38),
        ErfTableEntry(0x1.fffffffffefd6p-1, 0x1.50f411d4fd2cdp-38),
        ErfTableEntry(0x1.ffffffffff11ap-1, 0x1.370ab8327af5ep-38),
        ErfTableEntry(0x1.ffffffffff245p-1, 0x1.1f167f88c6b6ep-38),
        ErfTableEntry(0x1.ffffffffff359p-1, 0x1.08f24085d4597p-38),
        ErfTableEntry(0x1.ffffffffff457p-1, 0x1.e8f70e181d61ap-39),
        ErfTableEntry(0x1.ffffffffff542p-1, 0x1.c324c20e337dcp-39),
        ErfTableEntry(0x1.ffffffffff61bp-1, 0x1.a03261574b54ep-39),
        ErfTableEntry(0x1.ffffffffff6e3p-1, 0x1.7fe903cdf5855p-39),
        ErfTableEntry(0x1.ffffffffff79bp-1, 0x1.6215c58da3450p-39),
        ErfTableEntry(0x1.ffffffffff845p-1, 0x1.46897d4b69fc6p-39),
        ErfTableEntry(0x1.ffffffffff8e2p-1, 0x1.2d1877d731b7bp-39),
        ErfTableEntry(0x1.ffffffffff973p-1, 0x1.159a386b11517p-39),
        ErfTableEntry(0x1.ffffffffff9f8p-1, 0x1.ffd27ae9393cep-40),
        ErfTableEntry(0x1.ffffffffffa73p-1, 0x1.d7c593130dd0bp-40),
        ErfTableEntry(0x1.ffffffffffae4p-1, 0x1.b2cd607c79bcfp-40),
        ErfTableEntry(0x1.ffffffffffb4cp-1, 0x1.90ae4d3405651p-40),
        ErfTableEntry(0x1.ffffffffffbadp-1, 0x1.71312dd1759e2p-40),
        ErfTableEntry(0x1.ffffffffffc05p-1, 0x1.5422ef5d8949dp-40),
        ErfTableEntry(0x1.ffffffffffc57p-1, 0x1.39544b0ecc957p-40),
        ErfTableEntry(0x1.ffffffffffca2p-1, 0x1.20997f73e73ddp-40),
        ErfTableEntry(0x1.ffffffffffce7p-1, 0x1.09ca0eaacd277p-40),
        ErfTableEntry(0x1.ffffffffffd27p-1, 0x1.e9810295890ecp-41),
        ErfTableEntry(0x1.ffffffffffd62p-1, 0x1.c2b45b5aa4a1dp-41),
        ErfTableEntry(0x1.ffffffffffd98p-1, 0x1.9eee068fa7596p-41),
        ErfTableEntry(0x1.ffffffffffdcap-1, 0x1.7df2b399c10a8p-41),
        ErfTableEntry(0x1.ffffffffffdf8p-1, 0x1.5f8b87a31bd85p-41),
        ErfTableEntry(0x1.ffffffffffe22p-1, 0x1.4385c96e9a2d9p-41),
        ErfTableEntry(0x1.ffffffffffe49p-1, 0x1.29b2933ef4cbcp-41),
        ErfTableEntry(0x1.ffffffffffe6cp-1, 0x1.11e68a6378f8ap-41),
        ErfTableEntry(0x1.ffffffffffe8dp-1, 0x1.f7f338086a86bp-42),
        ErfTableEntry(0x1.ffffffffffeabp-1, 0x1.cf8d7d9ce040ap-42),
        ErfTableEntry(0x1.ffffffffffec7p-1, 0x1.aa577251ae485p-42),
        ErfTableEntry(0x1.ffffffffffee1p-1, 0x1.8811d739efb5fp-42),
        ErfTableEntry(0x1.ffffffffffef8p-1, 0x1.68823e52970bep-42),
        ErfTableEntry(0x1.fffffffffff0ep-1, 0x1.4b72ae68e8b4cp-42),
        ErfTableEntry(0x1.fffffffffff22p-1, 0x1.30b14dbe876bcp-42),
        ErfTableEntry(0x1.fffffffffff34p-1, 0x1.181012ef86610p-42),
        ErfTableEntry(0x1.fffffffffff45p-1, 0x1.01647ba798745p-42),
        ErfTableEntry(0x1.fffffffffff54p-1, 0x1.d90e917701675p-43),
        ErfTableEntry(0x1.fffffffffff62p-1, 0x1.b2a87e86d0c8ap-43),
        ErfTableEntry(0x1.fffffffffff6fp-1, 0x1.8f53dcb377293p-43),
        ErfTableEntry(0x1.fffffffffff7bp-1, 0x1.6ed2f2515e933p-43),
        ErfTableEntry(0x1.fffffffffff86p-1, 0x1.50ecc9ed47f19p-43),
        ErfTableEntry(0x1.fffffffffff90p-1, 0x1.356cd5ce7799ep-43),
        ErfTableEntry(0x1.fffffffffff9ap-1, 0x1.1c229a587ab78p-43),
        ErfTableEntry(0x1.fffffffffffa2p-1, 0x1.04e15ecc7f3f6p-43),
        ErfTableEntry(0x1.fffffffffffaap-1, 0x1.deffc7e6a6017p-44),
        ErfTableEntry(0x1.fffffffffffb1p-1, 0x1.b7b040832f310p-44),
        ErfTableEntry(0x1.fffffffffffb8p-1, 0x1.938e021f36d76p-44),
        ErfTableEntry(0x1.fffffffffffbep-1, 0x1.7258610b3b233p-44),
        ErfTableEntry(0x1.fffffffffffc3p-1, 0x1.53d3bfc82a909p-44),
        ErfTableEntry(0x1.fffffffffffc8p-1, 0x1.37c92babdc2fdp-44),
        ErfTableEntry(0x1.fffffffffffcdp-1, 0x1.1e06010120f6ap-44),
        ErfTableEntry(0x1.fffffffffffd1p-1, 0x1.065b9616170d4p-44),
        ErfTableEntry(0x1.fffffffffffd5p-1, 0x1.e13dd96b3753bp-45),
        ErfTableEntry(0x1.fffffffffffd9p-1, 0x1.b950d32467392p-45),
        ErfTableEntry(0x1.fffffffffffdcp-1, 0x1.94a72263259a5p-45),
        ErfTableEntry(0x1.fffffffffffdfp-1, 0x1.72fd93e036cdcp-45),
        ErfTableEntry(0x1.fffffffffffe2p-1, 0x1.54164576929abp-45),
        ErfTableEntry(0x1.fffffffffffe4p-1, 0x1.37b83c521fe96p-45),
        ErfTableEntry(0x1.fffffffffffe7p-1, 0x1.1daf033182e96p-45),
        ErfTableEntry(0x1.fffffffffffe9p-1, 0x1.05ca50205d26ap-45),
        ErfTableEntry(0x1.fffffffffffebp-1, 0x1.dfbb6235639fap-46),
        ErfTableEntry(0x1.fffffffffffedp-1, 0x1.b7807e294781fp-46),
        ErfTableEntry(0x1.fffffffffffeep-1, 0x1.9298add70a734p-46),
        ErfTableEntry(0x1.ffffffffffff0p-1, 0x1.70beaf9c7ffb6p-46),
        ErfTableEntry(0x1.ffffffffffff1p-1, 0x1.51b2cd6709222p-46),
        ErfTableEntry(0x1.ffffffffffff3p-1, 0x1.353a6cf7f7fffp-46),
        ErfTableEntry(0x1.ffffffffffff4p-1, 0x1.1b1fa8cbe84a7p-46),
        ErfTableEntry(0x1.ffffffffffff5p-1, 0x1.0330f0fd69921p-46),
        ErfTableEntry(0x1.ffffffffffff6p-1, 0x1.da81670f96f9bp-47),
        ErfTableEntry(0x1.ffffffffffff7p-1, 0x1.b24a16b4d09aap-47),
        ErfTableEntry(0x1.ffffffffffff7p-1, 0x1.8d6eeb6efdbd6p-47),
        ErfTableEntry(0x1.ffffffffffff8p-1, 0x1.6ba91ac734786p-47),
        ErfTableEntry(0x1.ffffffffffff9p-1, 0x1.4cb7966770ab5p-47),
        ErfTableEntry(0x1.ffffffffffff9p-1, 0x1.305e9721d0981p-47),
        ErfTableEntry(0x1.ffffffffffffap-1, 0x1.1667311fff70ap-47),
        ErfTableEntry(0x1.ffffffffffffbp-1, 0x1.fd3de10d62855p-48),
        ErfTableEntry(0x1.ffffffffffffbp-1, 0x1.d1aefbcd48d0cp-48),
        ErfTableEntry(0x1.ffffffffffffbp-1, 0x1.a9cc93c25aca9p-48),
        ErfTableEntry(0x1.ffffffffffffcp-1, 0x1.85487ee3ea735p-48),
        ErfTableEntry(0x1.ffffffffffffcp-1, 0x1.63daf8b4b1e0cp-48),
        ErfTableEntry(0x1.ffffffffffffdp-1, 0x1.45421e69a6ca1p-48),
        ErfTableEntry(0x1.ffffffffffffdp-1, 0x1.294175802d99ap-48),
        ErfTableEntry(0x1.ffffffffffffdp-1, 0x1.0fa17bf41068fp-48),
        ErfTableEntry(0x1.ffffffffffffdp-1, 0x1.f05e82aae2bb9p-49),
        ErfTableEntry(0x1.ffffffffffffep-1, 0x1.c578101b29058p-49),
        ErfTableEntry(0x1.ffffffffffffep-1, 0x1.9e39dc5dd2f7cp-49),
        ErfTableEntry(0x1.ffffffffffffep-1, 0x1.7a553a728bbf2p-49),
        ErfTableEntry(0x1.ffffffffffffep-1, 0x1.5982008db1304p-49),
        ErfTableEntry(0x1.ffffffffffffep-1, 0x1.3b7e00422e51bp-49),
        ErfTableEntry(0x1.ffffffffffffep-1, 0x1.200c898d9ee3ep-49),
        ErfTableEntry(0x1.fffffffffffffp-1, 0x1.06f5f7eb65a56p-49),
        ErfTableEntry(0x1.fffffffffffffp-1, 0x1.e00e9148a1d25p-50),
        ErfTableEntry(0x1.fffffffffffffp-1, 0x1.b623734024e92p-50),
        ErfTableEntry(0x1.fffffffffffffp-1, 0x1.8fd4e01891bf8p-50),
        ErfTableEntry(0x1.fffffffffffffp-1, 0x1.6cd44c7470d89p-50),
        ErfTableEntry(0x1.fffffffffffffp-1, 0x1.4cd9c04158cd7p-50),
        ErfTableEntry(0x1.fffffffffffffp-1, 0x1.2fa34bf5c8344p-50),
        ErfTableEntry(0x1.fffffffffffffp-1, 0x1.14f4890ff2461p-50),
        ErfTableEntry(0x1.fffffffffffffp-1, 0x1.f92c49dfa4df5p-51),
        ErfTableEntry(0x1.fffffffffffffp-1, 0x1.ccaaea71ab0dfp-51),
        ErfTableEntry(0x1.fffffffffffffp-1, 0x1.a40829f001197p-51),
        ErfTableEntry(0x1.0000000000000p+0, 0x1.7eef13b59e96cp-51),
        ErfTableEntry(0x1.0000000000000p+0, 0x1.5d11e1a252bf5p-51),
        ErfTableEntry(0x1.0000000000000p+0, 0x1.3e296303b2297p-51),
        ErfTableEntry(0x1.0000000000000p+0, 0x1.21f47009f43cep-51),
        ErfTableEntry(0x1.0000000000000p+0, 0x1.083768c5e4542p-51),
        ErfTableEntry(0x1.0000000000000p+0, 0x1.e1777d831265fp-52),
        ErfTableEntry(0x1.0000000000000p+0, 0x1.b69f10b0191b5p-52),
        ErfTableEntry(0x1.0000000000000p+0, 0x1.8f8a3a05b5b53p-52),
        ErfTableEntry(0x1.0000000000000p+0, 0x1.6be573c40c8e7p-52),
        ErfTableEntry(0x1.0000000000000p+0, 0x1.4b645ba991fdbp-52),
        ErfTableEntry(0x1.0000000000000p+0, 0x0.0p+0)
    ]
}

// MARK: - Erfc Lookup Table

// MARK: - 3488-Entry 64-Byte-Aligned erfc Table (Adapted from ARM Optimized Routines, MIT OR Apache-2.0 WITH LLVM-exception)

#if !_endian(little)
    #error("SwiftSIMDMath Base64 binary lookup tables require a little-endian target.")
#endif

/// 3,488-entry `1/128`-spaced table entry for `erfc(r + d)`, prescaled by `2^128` to avoid subnormals.
@usableFromInline
struct ErfcTableEntry: Sendable {
    /// Precomputed `erfc(i / 128) * 2^128` at node `r = i / 128`.
    @usableFromInline
    let erfc: Double
    /// First-derivative scale factor `(2 / sqrt(pi)) * exp(-(i / 128)^2) * 2^128`.
    @usableFromInline
    let scale: Double
}

extension SIMDMath {
    @usableFromInline
    static let erfcTablePointer = AlignedTablePointer<ErfcTableEntry>(
        Self.decodeAlignedBase64Table(Self.erfcTableBase64, count: 3488)
    )

    /// 3,488-entry `(erfc(i/128) * 2^128, (2/sqrt(pi))*exp(-(i/128)^2) * 2^128)` table for `i in 0...3487`.
    private static let erfcTableBase64 = """
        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
        """
}

// MARK: - Lgamma Lookup Table

// MARK: - 209-Entry 64-Byte-Aligned lgamma Q(u) = lgamma(u) / (u - 2) Table (u in [1.5, 8.0])

#if !_endian(little)
    #error("SwiftSIMDMath Base64 binary lookup tables require a little-endian target.")
#endif

/// 209-entry `1/32`-spaced degree-6 Chebyshev polynomial entry for `Q(u) = lgamma(u) / (u - 2)`.
@usableFromInline
struct LgammaTableEntry: Sendable {
    /// Compensated constant term high 53 bits in local offset `t = u - (base + k / 32)`.
    @usableFromInline
    let c0Hi: Double
    /// Compensated constant term low 53 bits paired with `c0Hi`.
    @usableFromInline
    let c0Lo: Double
    /// Linear Chebyshev coefficient (`t^1`).
    @usableFromInline
    let c1: Double
    /// Quadratic Chebyshev coefficient (`t^2`).
    @usableFromInline
    let c2: Double
    /// Cubic Chebyshev coefficient (`t^3`).
    @usableFromInline
    let c3: Double
    /// Quartic Chebyshev coefficient (`t^4`).
    @usableFromInline
    let c4: Double
    /// Quintic Chebyshev coefficient (`t^5`).
    @usableFromInline
    let c5: Double
    /// Sextic Chebyshev coefficient (`t^6`).
    @usableFromInline
    let c6: Double
}

extension SIMDMath {
    @usableFromInline
    static let lgammaTablePointer = AlignedTablePointer<LgammaTableEntry>(
        Self.decodeAlignedBase64Table(Self.lgammaTableBase64, count: 209)
    )

    /// 209-entry degree-6 Chebyshev table of `lgamma(u) / (u - 2)` on `u in [1.5, 8.0]` (`step = 1/32`).
    private static let lgammaTableBase64 = """
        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
        zMw+s8EvWEcHl74=
        """
}

extension SIMDMath {
    @usableFromInline
    static let payneHanekTwoOverPiPointer = AlignedTablePointer(
        Self.allocateAlignedTable(Self.payneHanekTwoOverPiWords)
    )

    /// First 1,280 fractional bits of `2 / pi` in big-endian `UInt64` limbs for Payne-Hanek reduction (`|x| >= 2^27`).
    private static let payneHanekTwoOverPiWords: [UInt64] = [
        0xA2F9_836E_4E44_1529, 0xFC27_57D1_F534_DDC0, 0xDB62_9599_3C43_9041, 0xFE51_63AB_DEBB_C561,
        0xB724_6E3A_424D_D2E0, 0x0649_2EEA_09D1_921C, 0xFE1D_EB1C_B129_A73E, 0xE882_35F5_2EBB_4484,
        0xE99C_7026_B45F_7E41, 0x3991_D639_8353_39F4, 0x9C84_5F8B_BDF9_283B, 0x1FF8_97FF_DE05_980F,
        0xEF2F_118B_5A0A_6D1F, 0x6D36_7ECF_27CB_09B7, 0x4F46_3F66_9E5F_EA2D, 0x7527_BAC7_EBE5_F17B,
        0x3D07_39F7_8A52_92EA, 0x6BFB_5FB1_1F8D_5D08, 0x5603_3046_FC7B_6BAB, 0xF0CF_BC20_9AF4_361D
    ]
}

// MARK: - Inverse Complementary Error Function Tail Lookup Table

extension SIMDMath {
    @usableFromInline
    static let erfcInvTailTablePointer = AlignedTablePointer<Double>(
        Self.decodeAlignedBase64Table(Self.erfcInvTailTableBase64, count: 163 * 8)
    )

    /// 163-bin degree-7 Chebyshev table for `u - erfcinv(exp(-u^2))` on `u in [0.8125, 27.5)` (`shift = 47`).
    private static let erfcInvTailTableBase64 = """
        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
        """
}
