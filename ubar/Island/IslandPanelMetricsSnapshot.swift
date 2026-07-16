import Foundation
import MachO

struct IslandPanelMetricsSnapshot: Equatable {
    let storageTotalBytes: Int64
    let storageAvailableBytes: Int64
    let downloadBytesPerSecond: Int64
    let uploadBytesPerSecond: Int64
    let networkHistory: [Double]
    let appFootprintBytes: Int64
    let appFootprintLimitBytes: Int64
    let capturedAt: Date

    init(
        storageTotalBytes: Int64,
        storageAvailableBytes: Int64,
        downloadBytesPerSecond: Int64 = 0,
        uploadBytesPerSecond: Int64 = 0,
        networkHistory: [Double] = [],
        appFootprintBytes: Int64 = 0,
        appFootprintLimitBytes: Int64 = 0,
        capturedAt: Date = .now
    ) {
        let clampedTotal = max(0, storageTotalBytes)
        self.storageTotalBytes = clampedTotal
        self.storageAvailableBytes = max(0, min(storageAvailableBytes, clampedTotal))
        self.downloadBytesPerSecond = max(0, downloadBytesPerSecond)
        self.uploadBytesPerSecond = max(0, uploadBytesPerSecond)
        self.networkHistory = networkHistory.map { min(1, max(0, $0)) }
        self.appFootprintBytes = max(0, appFootprintBytes)
        self.appFootprintLimitBytes = max(0, appFootprintLimitBytes)
        self.capturedAt = capturedAt
    }

    static func empty(capturedAt: Date = .now) -> IslandPanelMetricsSnapshot {
        IslandPanelMetricsSnapshot(
            storageTotalBytes: 0,
            storageAvailableBytes: 0,
            capturedAt: capturedAt
        )
    }
}

protocol IslandPanelMetricsReading {
    func capture() -> IslandPanelMetricsSnapshot
}

struct LocalIslandPanelMetricsReader: IslandPanelMetricsReading {
    func capture() -> IslandPanelMetricsSnapshot {
        let attributes = try? FileManager.default.attributesOfFileSystem(forPath: NSHomeDirectory())
        let total = (attributes?[.systemSize] as? NSNumber)?.int64Value ?? 0
        let available = (attributes?[.systemFreeSize] as? NSNumber)?.int64Value ?? 0
        let appFootprint = Self.currentResidentMemoryBytes()

        return IslandPanelMetricsSnapshot(
            storageTotalBytes: total,
            storageAvailableBytes: available,
            downloadBytesPerSecond: 0,
            uploadBytesPerSecond: 0,
            networkHistory: Array(repeating: 0, count: 12),
            appFootprintBytes: appFootprint,
            appFootprintLimitBytes: max(appFootprint, 256 * 1_000_000)
        )
    }

    private static func currentResidentMemoryBytes() -> Int64 {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size) / 4
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { reboundPointer in
                task_info(
                    mach_task_self_,
                    task_flavor_t(MACH_TASK_BASIC_INFO),
                    reboundPointer,
                    &count
                )
            }
        }

        guard result == KERN_SUCCESS else {
            return 0
        }

        return Int64(info.resident_size)
    }
}

struct IslandSystemSnapshot: Equatable {
    static let networkHistorySampleCount = 12

    let usageRows: [UsageRow]
    let network: Network
    let storage: Storage

    var memoryUsedPercent: Int { storage.usedPercent }
    var memoryText: String { storage.totalText }
    var diskAvailableText: String { storage.availableText }
    var appMemoryText: String { storage.appFootprintText }

    init(
        metrics: IslandPanelMetricsSnapshot,
        events: [IslandEvent],
        now: Date = .now
    ) {
        usageRows = Self.makeUsageRows(events: events, now: now)
        network = Network(
            downloadText: Self.speedText(metrics.downloadBytesPerSecond),
            uploadText: Self.speedText(metrics.uploadBytesPerSecond),
            history: Self.normalizedNetworkHistory(metrics.networkHistory)
        )
        storage = Storage(metrics: metrics)
    }

    static func current(events: [IslandEvent] = []) -> IslandSystemSnapshot {
        IslandSystemSnapshot(
            metrics: LocalIslandPanelMetricsReader().capture(),
            events: events
        )
    }

    struct UsageRow: Identifiable, Equatable {
        let id: IslandEvent.Source
        let title: String
        let systemImage: String
        let detailText: String
        let ageText: String
    }

    struct Network: Equatable {
        let downloadText: String
        let uploadText: String
        let history: [Double]
    }

    struct Storage: Equatable {
        let usedPercent: Int
        let usedPercentText: String
        let usedText: String
        let availableText: String
        let totalText: String
        let appFootprintText: String

        init(metrics: IslandPanelMetricsSnapshot) {
            let used = max(0, metrics.storageTotalBytes - metrics.storageAvailableBytes)
            if metrics.storageTotalBytes == 0 {
                usedPercent = 0
            } else {
                usedPercent = Int((Double(used) / Double(metrics.storageTotalBytes) * 100).rounded())
            }
            usedPercentText = "\(usedPercent)% used"
            usedText = IslandSystemSnapshot.byteText(used)
            availableText = IslandSystemSnapshot.byteText(metrics.storageAvailableBytes)
            totalText = IslandSystemSnapshot.byteText(metrics.storageTotalBytes)
            appFootprintText = "\(IslandSystemSnapshot.byteText(metrics.appFootprintBytes)) / \(IslandSystemSnapshot.byteText(metrics.appFootprintLimitBytes))"
        }
    }

    private static func makeUsageRows(events: [IslandEvent], now: Date) -> [UsageRow] {
        if events.isEmpty {
            return [IslandEvent.Source.codex, .downloadProgress, .webMonitor].map { source in
                UsageRow(
                    id: source,
                    title: source.systemPanelName,
                    systemImage: source.systemPanelIconName,
                    detailText: "0 events",
                    ageText: "0s"
                )
            }
        }

        let grouped = Dictionary(grouping: events, by: \.source)
        return grouped.map { source, sourceEvents in
            let newest = sourceEvents.map(\.createdAt).max() ?? now
            return UsageRow(
                id: source,
                title: source.systemPanelName,
                systemImage: source.systemPanelIconName,
                detailText: "\(sourceEvents.count) \(sourceEvents.count == 1 ? "event" : "events")",
                ageText: IslandDashboardSnapshot.relativeAgeText(from: newest, to: now)
            )
        }
        .sorted { lhs, rhs in
            let lhsCount = grouped[lhs.id]?.count ?? 0
            let rhsCount = grouped[rhs.id]?.count ?? 0
            if lhsCount == rhsCount {
                let lhsNewest = grouped[lhs.id]?.map(\.createdAt).max() ?? .distantPast
                let rhsNewest = grouped[rhs.id]?.map(\.createdAt).max() ?? .distantPast
                if lhsNewest == rhsNewest {
                    return lhs.id.systemPanelSortOrder < rhs.id.systemPanelSortOrder
                }
                return lhsNewest > rhsNewest
            }
            return lhsCount > rhsCount
        }
        .prefix(3)
        .map(\.self)
    }

    private static func speedText(_ bytesPerSecond: Int64) -> String {
        if bytesPerSecond >= 1_000_000 {
            return String(format: "%.1f MB/s", Double(bytesPerSecond) / 1_000_000)
        }
        return "\(bytesPerSecond / 1_000) KB/s"
    }

    private static func normalizedNetworkHistory(_ history: [Double]) -> [Double] {
        let bounded = history.map { min(1, max(0, $0)) }
        if bounded.count >= networkHistorySampleCount {
            return Array(bounded.suffix(networkHistorySampleCount))
        }
        return bounded + Array(repeating: 0, count: networkHistorySampleCount - bounded.count)
    }

    private static func byteText(_ bytes: Int64) -> String {
        if bytes >= 1_000_000_000 {
            return "\(bytes / 1_000_000_000) GB"
        }
        return "\(bytes / 1_000_000) MB"
    }
}

private extension IslandEvent.Source {
    var systemPanelName: String {
        switch self {
        case .fileWatcher:
            "Files"
        case .downloadProgress:
            "Downloads"
        case .clipboard:
            "Clipboard"
        case .codex:
            "Codex"
        case .github:
            "GitHub"
        case .mail:
            "Mail"
        case .webMonitor:
            "Web"
        case .system:
            "System"
        }
    }

    var systemPanelIconName: String {
        switch self {
        case .fileWatcher:
            "folder"
        case .downloadProgress:
            "arrow.down.circle"
        case .clipboard:
            "doc.on.clipboard"
        case .codex:
            "terminal.fill"
        case .github:
            "chevron.left.forwardslash.chevron.right"
        case .mail:
            "envelope"
        case .webMonitor:
            "globe"
        case .system:
            "gearshape"
        }
    }

    var systemPanelSortOrder: Int {
        switch self {
        case .codex:
            0
        case .downloadProgress:
            1
        case .webMonitor:
            2
        case .github:
            3
        case .mail:
            4
        case .fileWatcher:
            5
        case .clipboard:
            6
        case .system:
            7
        }
    }
}
