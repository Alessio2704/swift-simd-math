#if canImport(Darwin)
    import Darwin
#elseif canImport(Glibc)
    import Glibc
#elseif canImport(Musl)
    import Musl
#else
    #error("SIMDBenchClock requires Darwin, Glibc, or Musl for CLOCK_THREAD_CPUTIME_ID.")
#endif

enum SIMDBenchClock {
    @inline(__always)
    static func measureSeconds<Result>(_ operation: () -> Result) -> (result: Result, seconds: Double) {
        let start = Self.threadCPUTimeNanoseconds()
        let result = operation()
        let end = Self.threadCPUTimeNanoseconds()
        return (result, end > start ? Double(end - start) / 1.0e9 : 1.0e-9)
    }

    static func sleepMilliseconds(_ milliseconds: Int) {
        var request = timespec(
            tv_sec: milliseconds / 1000,
            tv_nsec: (milliseconds % 1000) * 1_000_000
        )
        _ = nanosleep(&request, nil)
    }

    @inline(__always)
    private static func threadCPUTimeNanoseconds() -> UInt64 {
        #if canImport(Darwin)
            return clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
        #elseif canImport(Glibc) || canImport(Musl)
            var ts = timespec()
            _ = clock_gettime(clockid_t(CLOCK_THREAD_CPUTIME_ID), &ts)
            return UInt64(ts.tv_sec) &* 1_000_000_000 &+ UInt64(ts.tv_nsec)
        #else
            #error("SIMDBenchClock requires Darwin, Glibc, or Musl for CLOCK_THREAD_CPUTIME_ID.")
        #endif
    }
}
