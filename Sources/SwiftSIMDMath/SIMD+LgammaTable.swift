// MARK: - 209-Entry 64-Byte-Aligned lgamma Q(u) = lgamma(u) / (u - 2) Table (u in [1.5, 8.0])

#if !_endian(little)
    #error("SwiftSIMDMath Base64 binary lookup tables require a little-endian target.")
#endif

@usableFromInline
struct LgammaTableEntry: Sendable {
    @usableFromInline
    let c0Hi: Double
    @usableFromInline
    let c0Lo: Double
    @usableFromInline
    let c1: Double
    @usableFromInline
    let c2: Double
    @usableFromInline
    let c3: Double
    @usableFromInline
    let c4: Double
    @usableFromInline
    let c5: Double
    @usableFromInline
    let c6: Double
}

@usableFromInline
struct LgammaTablePointerBox: @unchecked Sendable {
    @usableFromInline
    let pointer: UnsafePointer<LgammaTableEntry>

    @inline(__always)
    init(_ pointer: UnsafePointer<LgammaTableEntry>) {
        self.pointer = pointer
    }
}

extension SIMDMath {
    @usableFromInline
    static let lgammaTablePointer = LgammaTablePointerBox(Self.decodeLgammaTable())

    private static func decodeLgammaTable() -> UnsafePointer<LgammaTableEntry> {
        let count = 209
        let byteCount = count * MemoryLayout<LgammaTableEntry>.stride
        let raw = UnsafeMutableRawPointer.allocate(byteCount: byteCount, alignment: 64)
        var written = 0
        var acc: UInt32 = 0
        var bits = 0
        for byte in Self.lgammaTableBase64.utf8 {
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
        return UnsafePointer(raw.bindMemory(to: LgammaTableEntry.self, capacity: count))
    }

    /// 209-entry degree-6 Chebyshev table of `lgamma(u) / (u - 2)` on `u in [1.5, 8.0]` (`step = 1/32`).
    private static let lgammaTableBase64 = """
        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
        zMw+s8EvWEcHl74=
        """
}
