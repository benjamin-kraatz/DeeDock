import Darwin

/// Busy share of all CPU cores between two reads, from the public Mach host statistics.
///
/// Each read returns the cores' cumulative tick counters; the load is the busy share of the
/// ticks that passed since the previous read. Cheap enough to call every few seconds on the
/// main actor.
nonisolated struct DockWinterCPULoad {
    private var previous: (busy: UInt64, total: UInt64)?

    /// The host port, taken once: every `mach_host_self()` call adds a send right to release.
    private static let host = mach_host_self()

    /// Load from 0 to 100 since the last call, or nil on the first call or when the counters
    /// cannot be read.
    mutating func sample() -> Double? {
        guard let ticks = Self.ticks() else { return nil }
        defer { previous = ticks }
        guard let previous, ticks.total > previous.total else { return nil }
        let busy = Double(ticks.busy &- previous.busy), total = Double(ticks.total - previous.total)
        return min(100, max(0, busy / total * 100))
    }

    private static func ticks() -> (busy: UInt64, total: UInt64)? {
        var cpuCount: natural_t = 0
        var info: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0
        guard host_processor_info(host, PROCESSOR_CPU_LOAD_INFO, &cpuCount, &info, &infoCount) == KERN_SUCCESS,
              let info else { return nil }
        // The kernel hands over the array as new memory in this task.
        defer {
            vm_deallocate(mach_task_self_, vm_address_t(UInt(bitPattern: info)),
                          vm_size_t(Int(infoCount) * MemoryLayout<integer_t>.stride))
        }
        var busy: UInt64 = 0, total: UInt64 = 0
        for cpu in 0..<Int(cpuCount) {
            let base = cpu * Int(CPU_STATE_MAX)
            func ticks(_ state: Int32) -> UInt64 { UInt64(UInt32(bitPattern: info[base + Int(state)])) }
            let used = ticks(CPU_STATE_USER) + ticks(CPU_STATE_SYSTEM) + ticks(CPU_STATE_NICE)
            busy += used
            total += used + ticks(CPU_STATE_IDLE)
        }
        return (busy, total)
    }
}
