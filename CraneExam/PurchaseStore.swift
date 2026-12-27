import Foundation
import RevenueCat
import StoreKit

/// RevenueCat の設定値。
/// apiKey は RevenueCat ダッシュボード → API keys → Apple 用の「公開(public)キー」(appl_ で始まる)に差し替える。
/// ※公開キーなのでアプリに埋め込んで問題ない。
enum RCConfig {
    static let apiKey = "appl_mmDJhppPKIjFmWNeIcQHhPNOWcK"
    /// RevenueCat の Entitlement 識別子(購入で解放する権利)。
    static let entitlementID = "pro"
}

/// 課金状態(Pro 解放)を管理する軽量ストア。EnvironmentObject で全画面に配る。
@MainActor
final class PurchaseStore: ObservableObject {
    /// Pro(買い切り)を所持しているか
    @Published private(set) var hasPaidPro = false
    @Published private(set) var hasLifetimeFreeAccess: Bool
    var isPro: Bool { hasPaidPro || hasLifetimeFreeAccess }
    private static let lifetimeKey = "cr_lifetime_free_access_v1"
    /// 販売中の Offering(RevenueCat の "current" offering)
    @Published var currentOffering: Offering?
    /// 購入/復元の処理中
    @Published var isWorking = true
    /// 画面に出すお知らせ(エラー・復元結果など)
    @Published var message: String?

    init() {
        // TestFlight では旧テスト版が記録したフラグを使わず、本番用の記録も消さない。
        let sandbox = Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
        hasLifetimeFreeAccess = !sandbox && UserDefaults.standard.bool(forKey: Self.lifetimeKey)
        Task {
            defer { isWorking = false }
            await refresh()
            if !isPro { await loadOfferings() }
        }
    }

    /// 購入状態を最新化
    func refresh() async {
        await restoreFreeAccess()
        if let info = try? await Purchases.shared.customerInfo() {
            hasPaidPro = info.entitlements[RCConfig.entitlementID]?.isActive == true
        }
    }

    /// 署名検証済みの初回取得情報で旧版ユーザーの権利を復元する。
    private func restoreFreeAccess() async {
        guard let result = try? await AppTransaction.shared,
              case .verified(let transaction) = result,
              PromotionPolicy.preservesAccess(originalBuild: transaction.originalAppVersion,
                                              originalPurchaseDate: transaction.originalPurchaseDate,
                                              production: transaction.environment == .production) else { return }
        hasLifetimeFreeAccess = true
        UserDefaults.standard.set(true, forKey: Self.lifetimeKey)
    }

    /// 販売商品(default offering)を読み込む
    func loadOfferings() async {
        currentOffering = try? await Purchases.shared.offerings().current
    }

    /// Pro の買い切りパッケージ(Lifetime)
    var proPackage: Package? {
        currentOffering?.lifetime ?? currentOffering?.availablePackages.first
    }

    /// 表示用の価格文字列(例: ¥480)
    var priceText: String? {
        proPackage?.storeProduct.localizedPriceString
    }

    /// 購入する
    func buyPro() async {
        guard !isPro, !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        guard let pkg = proPackage else {
            // 初回読込に失敗した場合は価格の再表示だけを行い、購入には進まない。
            await loadOfferings()
            if proPackage == nil {
                message = "商品を読み込めませんでした。通信環境を確認し、少し待って再度お試しください。"
            }
            return
        }
        do {
            let result = try await Purchases.shared.purchase(package: pkg)
            if result.userCancelled { return }
            hasPaidPro = result.customerInfo.entitlements[RCConfig.entitlementID]?.isActive == true
        } catch {
            message = "購入に失敗しました：\(error.localizedDescription)"
        }
    }

    /// 購入を復元する(機種変更・再インストール時)
    func restore() async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        await restoreFreeAccess()
        if hasLifetimeFreeAccess {
            message = "クレーン Pro の利用権が有効です。教材・過去問・用語集・相関図をすべて利用できます。"
            return
        }
        if let info = try? await Purchases.shared.restorePurchases() {
            hasPaidPro = info.entitlements[RCConfig.entitlementID]?.isActive == true
            message = isPro ? "Pro を復元しました。" : "復元できる購入が見つかりませんでした。"
        } else {
            message = "復元に失敗しました。通信環境をご確認ください。"
        }
    }
}
