import SwiftUI
import StoreKit

struct SettingsView: View {
    @EnvironmentObject var purchases: PurchaseStore
    @EnvironmentObject private var store: ExamStore
    @AppStorage("cr_text_size") private var textSize = 0
    @AppStorage("cr_notify") private var notify: Bool = true
    @AppStorage("cr_appearance") private var appearance: Int = 0   // 0:システム 1:ライト 2:ダーク
    @State private var showPaywall = false
    @State private var showFeedback = false
    @Environment(\.requestReview) private var requestReview
    @State private var developerToolsUnlocked = false
    @State private var reviewTriggered = false

    private var showDeveloperTools: Bool {
        #if DEBUG
        return true
        #else
        return developerToolsUnlocked || Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
        #endif
    }

    // Info.plist(＝project.yml の MARKETING_VERSION / CURRENT_PROJECT_VERSION)から実行時に読む。
    // これでビルドのたびに手で書き換える必要がなく、実バージョンと必ず一致する。
    static var appVersionText: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "-"
        let build = info?["CFBundleVersion"] as? String ?? "-"
        return "\(version) (\(build))"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 9) {
                    group("プラン")
                    planSection

                    group("学習")
                    toggleRow("bell.fill", "学習リマインダー通知", "毎日 20:00", $notify)

                    group("表示")
                    appearanceRow
                    VStack(alignment: .leading, spacing: 8) {
                        Label("文字サイズ", systemImage: "textformat.size")
                            .font(.headline).foregroundColor(Theme.fg)
                        Picker("文字サイズ", selection: $textSize) {
                            Text("端末の設定").tag(0)
                            Text("大きめ").tag(1)
                            Text("特大").tag(2)
                        }
                        .labelsHidden().pickerStyle(.menu).frame(minHeight: 44)
                        Text("問題文や教材はこの大きさで表示されます。端末の文字がさらに大きい場合は、そちらを優先します。")
                            .font(.body).foregroundColor(Theme.fg)
                    }.rowStyle()

                    group("データ")
                    #if TESTFLIGHT_OTA
                    testFlightContentSection
                    #endif
                    contentUpdateSection
                    infoRow("externaldrive.fill", "学習データ", "この端末に保存")

                    group("アプリについて")
                    infoRow("info.circle.fill", "バージョン", Self.appVersionText)
                        .onTapGesture(count: 7) { developerToolsUnlocked = true }

                    if showDeveloperTools {
                        group("開発用・表示確認")
                        developerPreviewSection
                    }

                    Text("BUILD A SAFER TOMORROW")
                        .font(.system(size: 10, weight: .bold)).tracking(1)
                        .foregroundColor(Theme.faint)
                        .frame(maxWidth: .infinity).padding(.top, 18)
                }
                .padding(16)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("設定")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showPaywall) { PaywallView() }
            .sheet(isPresented: $showFeedback) { FeedbackView() }
            .alert("お知らせ", isPresented: Binding(
                get: { purchases.message != nil },
                set: { if !$0 { purchases.message = nil } }
            )) {
                Button("OK") { purchases.message = nil }
            } message: {
                Text(purchases.message ?? "")
            }
        }
    }

    private var developerPreviewSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                reviewTriggered = true
                requestReview()
            } label: {
                Label("評価画面を呼び出す", systemImage: "star.bubble")
                    .font(.subheadline.bold()).foregroundColor(Theme.accent2)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 4)
            }.buttonStyle(.plain)
            if reviewTriggered {
                Text("評価APIを呼び出しました。")
                    .font(.footnote).foregroundColor(Theme.muted)
            }
            Button { showFeedback = true } label: {
                Label("リクエスト画面を開く", systemImage: "envelope")
                    .font(.subheadline.bold()).foregroundColor(Theme.accent2)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 4)
            }.buttonStyle(.plain)
            Text("日数の待機なしで確認できます。通常の依頼間隔は変更しません。評価画面の実表示はAppleが制御し、TestFlightでは表示されません。")
                .font(.footnote).foregroundColor(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }.rowStyle()
    }

    #if TESTFLIGHT_OTA
    private var testFlightContentSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("TestFlight・教材の切り替え", systemImage: "airplane")
                .font(.subheadline.bold()).foregroundColor(Theme.fg)
            Picker("表示する教材", selection: Binding(
                get: { store.internalSource.channel == .preview },
                set: { value in
                    Task { await store.syncContent(manual: true, preview: value) }
                }
            )) {
                Text("開発中の教材").tag(true)
                Text("本番教材").tag(false)
            }
            .pickerStyle(.segmented)
            .disabled(store.isSyncingContent)
            let source = store.internalSource
            let count = store.textbook?.chapters.first(where: { $0.id == 1 })?.sections.count ?? 0
            Text("表示中　\(source.release == nil ? "アプリ内蔵の教材" : source.channel.title)　•　第1章 \(count)節")
                .font(.footnote.bold()).foregroundColor(Theme.accent2)
            if let date = source.release.flatMap({ ISO8601DateFormatter().date(from: $0) }) {
                Text("配信日時　\(date.formatted(date: .numeric, time: .shortened))")
                    .font(.footnote).foregroundColor(Theme.muted)
            }
            Text("取得が完了すると切り替わります。解答履歴とブックマークは共通です。")
                .font(.footnote).foregroundColor(Theme.muted).fixedSize(horizontal: false, vertical: true)
        }.rowStyle()
    }
    #endif

    // 教材・画像の更新状況と手動更新
    private var contentUpdateSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                Task { await store.syncContent(manual: true) }
            } label: {
                HStack(spacing: 12) {
                    iconBox("arrow.triangle.2.circlepath")
                    VStack(alignment: .leading, spacing: 3) {
                        Text("教材・画像を更新")
                            .font(.subheadline.bold()).foregroundColor(Theme.fg)
                        Text(store.contentSyncMessage)
                            .font(.caption).foregroundColor(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    if store.isSyncingContent { ProgressView() }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(store.isSyncingContent)
            if store.isSyncingContent, store.contentSyncTotal > 0 {
                ProgressView(value: Double(store.contentSyncCompleted), total: Double(store.contentSyncTotal))
                    .tint(Theme.accent2)
            }
        }
        .rowStyle()
    }

    // プラン(Pro購入/復元)セクション
    private var planSection: some View {
        VStack(spacing: 9) {
            if purchases.isPro {
                HStack(spacing: 12) {
                    iconBox("crown.fill")
                    VStack(alignment: .leading, spacing: 2) {
                        Text(purchases.hasLifetimeFreeAccess ? "無期限無料で利用できます" : "クレーン Pro 有効")
                            .font(.subheadline.bold()).foregroundColor(Theme.fg)
                        Text("教材・過去問・用語・相関図をすべて解放")
                            .font(.caption).foregroundColor(Theme.faint)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    Image(systemName: "checkmark.seal.fill").foregroundColor(Theme.good).font(.system(size: 16))
                }
                .rowStyle()
            } else {
                Button { showPaywall = true } label: {
                    HStack(spacing: 12) {
                        iconBox("crown.fill")
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Proにアップグレード").font(.subheadline.bold()).foregroundColor(Theme.fg)
                            Text("過去問 全\(store.exams.count)回分を解放（練習問題内の回を含む）").font(.caption).foregroundColor(Theme.faint)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.subheadline.bold()).foregroundColor(Theme.faint)
                    }
                    .rowStyle()
                }
                .buttonStyle(.plain)
            }

            Button {
                Task { await purchases.restore() }
            } label: {
                HStack(spacing: 12) {
                    iconBox("arrow.clockwise")
                    Text("利用権を復元").font(.subheadline.bold()).foregroundColor(Theme.fg)
                    Spacer()
                    if purchases.isWorking { ProgressView() }
                }
                .rowStyle()
            }
            .buttonStyle(.plain)

            ReviewSupportCard()
        }
    }

    private func group(_ t: String) -> some View {
        Text(t).font(.system(size: 11, weight: .bold)).tracking(1)
            .foregroundColor(Theme.faint)
            .padding(.top, 10).padding(.leading, 2)
    }

    private func toggleRow(_ icon: String, _ title: String, _ sub: String, _ bind: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            iconBox(icon)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.bold()).foregroundColor(Theme.fg)
                Text(sub).font(.caption).foregroundColor(Theme.faint)
            }
            Spacer()
            Toggle("", isOn: bind).labelsHidden().tint(Theme.accent)
        }
        .rowStyle()
    }

    private var appearanceRow: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 12) {
                iconBox("circle.lefthalf.filled")
                VStack(alignment: .leading, spacing: 2) {
                    Text("外観").font(.subheadline.bold()).foregroundColor(Theme.fg)
                    Text("ライト／ダークを選べます").font(.caption).foregroundColor(Theme.faint)
                }
                Spacer()
            }
            Picker("", selection: $appearance) {
                Text("システム").tag(0)
                Text("ライト").tag(1)
                Text("ダーク").tag(2)
            }.pickerStyle(.segmented)
        }
        .rowStyle()
    }

    private func infoRow(_ icon: String, _ title: String, _ sub: String) -> some View {
        HStack(spacing: 12) {
            iconBox(icon)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.bold()).foregroundColor(Theme.fg)
                Text(sub).font(.caption).foregroundColor(Theme.faint)
            }
            Spacer()
        }
        .rowStyle()
    }

    private func iconBox(_ icon: String) -> some View {
        Image(systemName: icon).font(.system(size: 14))
            .foregroundColor(Theme.accent2)
            .frame(width: 34, height: 34)
            .background(Theme.raise).clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

private struct Stepperish: View {
    let title: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    let step: Int
    let unit: String
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "target").font(.system(size: 14)).foregroundColor(Theme.accent2)
                .frame(width: 34, height: 34).background(Theme.raise).clipShape(RoundedRectangle(cornerRadius: 10))
            Text(title).font(.subheadline.bold()).foregroundColor(Theme.fg)
            Spacer()
            Stepper("\(value)\(unit)", value: $value, in: range, step: step)
                .labelsHidden()
            Text("\(value)\(unit)").font(.system(size: 13, weight: .semibold, design: .rounded)).foregroundColor(Theme.accent2)
                .frame(width: 48, alignment: .trailing)
        }
        .rowStyle()
    }
}

private extension View {
    func rowStyle() -> some View {
        self.padding(13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card).clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line, lineWidth: 1))
    }
}
