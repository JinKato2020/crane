import Foundation

/// 切替前に取得したApple Accountは再インストール・機種変更後も対象。
enum PromotionPolicy {
    static let enrollmentOpen = false
    static let enrollmentEndsAt = ISO8601DateFormatter().date(from: "2026-12-27T14:00:00Z")
    // 切替決定からストア公開までに旧版を初めて取得した場合も保護する。
    // iOS の originalAppVersion は初回の CFBundleVersion。1.2.1以降の
    // 1001等を旧版とみなさないよう、旧版の日付形式の範囲に限定する。
    static let legacyBuilds = 202610090722..<202612272300

    static func preservesAccess(originalBuild: String, originalPurchaseDate: Date, production: Bool) -> Bool {
        guard production else { return false }
        if qualifies(originalPurchaseDate: originalPurchaseDate) { return true }
        guard let build = Int(originalBuild) else { return false }
        return legacyBuilds.contains(build)
    }

    static func qualifies(originalPurchaseDate: Date,
                          enrollmentOpen: Bool = PromotionPolicy.enrollmentOpen,
                          enrollmentEndsAt: Date? = PromotionPolicy.enrollmentEndsAt) -> Bool {
        enrollmentOpen || enrollmentEndsAt.map { originalPurchaseDate < $0 } == true
    }
}

enum FeedbackSchedule {
    static let firstRequestDay = 3
    static let repeatIntervalDays = 7
    static let minimumStudySeconds: TimeInterval = 30

    static func isDue(firstUse: Date, lastRequest: Date?, hasStudied: Bool, now: Date,
                      calendar: Calendar = .current) -> Bool {
        guard hasStudied, now >= firstUse else { return false }
        let anchor = lastRequest ?? firstUse
        guard now >= anchor else { return false }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: anchor),
                                           to: calendar.startOfDay(for: now)).day ?? 0
        return days >= (lastRequest == nil ? firstRequestDay - 1 : repeatIntervalDays)
    }

}

/// 画面が表示され、アプリがアクティブだった時間だけを合計する。
struct StudyExposure {
    private var startedAt: Date?
    private var visibleSeconds: TimeInterval = 0

    mutating func resume(at date: Date) {
        if startedAt == nil { startedAt = date }
    }

    mutating func pause(at date: Date) {
        if let start = startedAt {
            visibleSeconds += max(0, date.timeIntervalSince(start))
            startedAt = nil
        }
    }

    mutating func finish(at date: Date) -> Bool {
        pause(at: date)
        let qualifies = visibleSeconds >= FeedbackSchedule.minimumStudySeconds
        self = StudyExposure()
        return qualifies
    }
}

enum SupportConfig {
    static let email: String? = "contact@safa-lang.com"
}
