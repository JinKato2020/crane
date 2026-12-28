import SwiftUI

private typealias RadarSeries = [(name: String, pct: Int?)]

private func homeSubjectName(_ s: String) -> String {
    switch s {
    case "クレーンに関する知識": return "クレーン"
    case "原動機・電気":       return "電気"
    case "関係法令":           return "法令"
    default:                   return s
    }
}

struct HomeView: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject var store: ExamStore
    @EnvironmentObject var purchases: PurchaseStore
    @EnvironmentObject var router: Router
    @State private var resumeQuiz: SavedQuiz?
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var showAccuracyDetails = false
    @State private var showGuide = false
    @State private var showAnnouncements = false
    @State private var openPracticeAfterAnnouncements = false
    @State private var showGlossary = false
    @State private var showAtlas = false
    @State private var showBookmarks = false
    @State private var showFavTerms = false
    @AppStorage("cr_exam_date") private var examEpoch: Double = 0   // 試験日(0=未設定, timeIntervalSince1970)
    @State private var showDateSheet = false
    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    hero(topInset: proxy.safeAreaInsets.top)
                    VStack(spacing: 13) {
                        homeSummary
                        cardsGrid
                        guideCard
                        streakCard
                        motivationFooter
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 16)
                }
            }
            // Extend the photograph itself behind the status bar. Keep the bottom safe area for the tabs.
            .ignoresSafeArea(.container, edges: .top)
        }
        .background(Theme.bg.ignoresSafeArea())
        .fullScreenCover(item: $resumeQuiz) { saved in
            if saved.draft.chapter {
                PracticeSessionView(selection: PracticeSession(exam: saved.exam, resume: saved.draft))
            } else {
                NavigationStack {
                    QuizView(exam: saved.exam, timeLimitEnabled: saved.draft.limited, resume: saved.draft)
                }.interactiveDismissDisabled()
            }
        }
        .sheet(isPresented: $showGuide) { ExamGuideView() }
        .sheet(isPresented: $showAnnouncements, onDismiss: {
            guard openPracticeAfterAnnouncements else { return }
            openPracticeAfterAnnouncements = false
            router.tab = Router.practiceTab
        }) {
            AnnouncementsView {
                openPracticeAfterAnnouncements = true
                showAnnouncements = false
            }
            .environmentObject(store)
        }
        .sheet(isPresented: $showGlossary) { GlossaryView() }
        .sheet(isPresented: $showAtlas) { CraneAtlasView() }
        .sheet(isPresented: $showBookmarks) { BookmarkView().environmentObject(store) }
        .sheet(isPresented: $showFavTerms) { FavoriteTermsScreen().environmentObject(store).trackStudyCompletion(kind: .glossary) }
        .sheet(isPresented: $showDateSheet) { ExamDateSheet(examEpoch: $examEpoch) }
    }

    private var homeSummary: some View {
        Card(padding: 0) {
            VStack(spacing: 0) {
                if let saved = store.savedQuizzes.first(where: {
                    purchases.isPro || ($0.draft.chapter ? !$0.exam.requiresPracticePro : $0.exam.round == 1)
                }) {
                    if store.announcements.isEmpty {
                        resumeRow(saved)
                    } else if typeSize >= .xxLarge {
                        resumeRow(saved)
                        summaryDivider
                        newsButton
                    } else {
                        HStack(spacing: 0) {
                            resumeRow(saved)
                            Rectangle().fill(Theme.line).frame(width: 1, height: 26)
                            newsButton.fixedSize(horizontal: true, vertical: false)
                        }
                    }
                    summaryDivider
                } else if let latest = store.announcements.first {
                    announcementLink(headline: latest.title)
                    summaryDivider
                }
                accuracySummary
            }
            .buttonStyle(.plain)
            .multilineTextAlignment(.leading)
        }
    }

    private var summaryDivider: some View {
        Rectangle().fill(Theme.line).frame(height: 1).padding(.horizontal, 14)
    }

    private func resumeRow(_ saved: SavedQuiz) -> some View {
        let now = Date()
        let expired = saved.draft.limited && saved.draft.clock(at: now).hasExpired(at: now)
        return Button { resumeQuiz = saved } label: {
            HStack(spacing: 7) {
                Image(systemName: expired ? "clock" : "play.circle.fill")
                    .font(.title3).foregroundColor(Theme.studyKey)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    if expired {
                        Text("時間切れの結果を確認")
                            .font(.footnote.bold()).foregroundColor(Theme.studyKey)
                    } else {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text("前回の続き").font(.subheadline.weight(.semibold)).foregroundColor(Theme.fg)
                            Text("問\(saved.draft.index + 1)")
                                .font(.footnote.bold()).monospacedDigit().foregroundColor(Theme.studyKey)
                                .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
                        }
                    }
                    Text(saved.title.replacingOccurrences(of: "　", with: " "))
                        .font(.caption).foregroundColor(Theme.muted)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 9)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(Text("\(saved.title)、\(saved.draft.resumeLabel)"))
    }

    private var newsButton: some View { announcementLink(headline: nil) }

    private func announcementLink(headline: String?) -> some View {
        let unread = store.announcements.filter { !store.readAnnouncementIDs.contains($0.id) }.count
        return Button { showAnnouncements = true } label: {
            HStack(spacing: 5) {
                Image(systemName: "bell").foregroundColor(Theme.muted).accessibilityHidden(true)
                Text("お知らせ").layoutPriority(1)
                if unread > 0 {
                    Text("\(unread)")
                        .font(.caption2.bold()).monospacedDigit()
                        .padding(.horizontal, 5)
                        .frame(minWidth: 19, minHeight: 19)
                        .background(Theme.selectedAnswer, in: Capsule())
                        .accessibilityLabel("未読\(unread)件")
                }
                if let headline, !typeSize.isAccessibilitySize {
                    Text(headline).font(.caption).foregroundColor(Theme.muted)
                        .padding(.leading, 4).lineLimit(1)
                }
            }
            .font(.footnote.weight(.medium)).foregroundColor(Theme.fg)
            .padding(.horizontal, 10).padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
    }

    // 外観別の写真とオーバーレイで、ホームの背景と文字の読みやすさをそろえる。
    private var guideCard: some View {
        Button { showGuide = true } label: {
            ZStack(alignment: .bottomLeading) {
                Image("ExamGuideBg")
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(maxWidth: .infinity)
                    .frame(height: 112)
                    .clipped()
                LinearGradient(colors: colorScheme == .dark
                               ? [Color.black.opacity(0.12), Color.black.opacity(0.74)]
                               : [Color.white.opacity(0.08), Color.white.opacity(0.92)],
                               startPoint: .top, endPoint: .bottom)
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("クレーン試験 総合解説")
                            .font(.system(size: 15.5, weight: .heavy)).foregroundColor(guideTextColor)
                        Text("配点・合格基準・学び方がひと目でわかる")
                            .font(.system(size: 11.5, weight: .semibold)).foregroundColor(guideTextColor.opacity(0.9))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 6)
                    Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold)).foregroundColor(guideTextColor.opacity(0.9))
                }
                .padding(14)
                .shadow(color: colorScheme == .dark ? .black.opacity(0.6) : .clear, radius: 4, y: 1)
            }
            .frame(height: 112)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.line, lineWidth: 1))
        }
    }

    private var guideTextColor: Color {
        colorScheme == .dark ? .white : Color(hex: 0x1F3349)
    }

    // 描き足した空をスマホ上端まで表示。fitでクレーンの先端を含めた画像全体を保つ。
    private func hero(topInset: CGFloat) -> some View {
        ZStack(alignment: .bottomLeading) {
            Image("Hero")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(maxWidth: .infinity)
            LinearGradient(
                colors: [Color.black.opacity(0.18), Color.clear,
                         colorScheme == .dark ? Theme.bg : Color.black.opacity(0.84)],
                startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 4) {
                Text("KNOWLEDGE BUILDS TOMORROW")
                    .font(.system(size: 10, weight: .semibold)).tracking(2)
                    .foregroundColor(Color(hex: 0xFFCB5B))
                Text("クレーン・デリック運転士 試験対策")
                    .font(.system(size: 20, weight: .heavy))
                    .foregroundColor(.white)
                    .lineLimit(1).minimumScaleFactor(0.8)
                Text("確かな知識で、安全な現場をつくる。")
                    .font(.system(size: 12)).foregroundColor(.white.opacity(0.85))
            }
            .shadow(color: .black.opacity(0.7), radius: 8)
            .padding(16)
        }
        .frame(maxWidth: .infinity)
        .overlay(alignment: .topLeading) {
            // The boom tip and wire sit at 46% of the photo width. Keep
            // the whole date control in the clear sky to their left.
            GeometryReader { photo in
                dateButton
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
                    .frame(width: min(94, photo.size.width * 0.28))
                    .padding(.leading, 16)
                    .padding(.top, max(topInset + 6, photo.size.height * 0.30))
            }
        }
    }

    // 暦日で比較し、時刻による残り日数のずれを防ぐ。
    private var examDate: Date? { examEpoch > 0 ? Date(timeIntervalSince1970: examEpoch) : nil }
    private var daysLeft: Int? {
        guard let d = examDate else { return nil }
        let cal = Calendar.current
        return cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: d)).day
    }
    private func examDateText(_ d: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "ja_JP")
        f.dateFormat = "yyyy年M月d日(E)"
        return f.string(from: d)
    }
    private var dateButton: some View {
        let days = daysLeft
        return Button { showDateSheet = true } label: {
            VStack(spacing: 2) {
                HStack(spacing: 4) {
                    Image(systemName: "calendar").accessibilityHidden(true)
                    Text((days ?? 0) <= 0 ? "試験日" : "試験まで")
                }
                .font(.caption2.weight(.semibold)).foregroundColor(.white)
                Group {
                    if let n = days, n > 0 {
                        HStack(alignment: .firstTextBaseline, spacing: 2) {
                            Text(String(n)).font(.title3.bold()).monospacedDigit()
                            Text("日")
                        }
                    } else {
                        Text(days == 0 ? "今日" : (days == nil ? "設定する" : "次を設定"))
                    }
                }
                .font(.footnote.bold()).foregroundColor(Color(hex: 0xFFCB5B))
                .frame(minHeight: 24)
            }
            .lineLimit(1).minimumScaleFactor(0.65)
            .padding(.horizontal, 5).padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(Color(hex: 0x081524).opacity(0.78), in: RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(.white.opacity(0.24), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(Text(examDate.map(examDateText) ?? "未設定"))
        .accessibilityHint("試験日を設定します")
    }

    // 集計は従来と同じ。過去の時点の集計は、詳細を開いたときだけ行う。
    @ViewBuilder private var accuracySummary: some View {
        if let now = store.learningAccuracy() {
            VStack(alignment: .leading, spacing: 0) {
                Button {
                    showAccuracyDetails.toggle()
                } label: {
                    HStack(spacing: 5) {
                        Text("分野別の正答率")
                            .font(.subheadline.weight(.semibold)).foregroundColor(Theme.fg)
                        Spacer(minLength: 0)
                        Text(showAccuracyDetails ? "閉じる" : "詳細")
                            .font(.footnote.weight(.medium))
                        Image(systemName: showAccuracyDetails ? "chevron.up" : "chevron.down")
                            .font(.caption2.bold()).accessibilityHidden(true)
                    }
                    .foregroundColor(Theme.studyKey)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityValue(showAccuracyDetails ? "展開中" : "折りたたみ中")
                if showAccuracyDetails {
                    accuracyDetails(now)
                } else {
                    let columns = Array(repeating: GridItem(.flexible(), spacing: 20),
                                        count: typeSize >= .xxLarge ? 1 : 2)
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(now, id: \.name) { item in
                            accuracyMeter(item.name, percent: item.pct)
                        }
                    }
                }
            }
            .padding(.horizontal, 14).padding(.bottom, 14)
        } else {
            VStack(alignment: .leading, spacing: 4) {
                Text("分野別の正答率")
                    .font(.subheadline.weight(.semibold)).foregroundColor(Theme.fg)
                Text("練習問題や過去問を解くと表示されます。")
                    .font(.footnote).foregroundColor(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14).padding(.vertical, 10)
        }
    }

    private func accuracyMeter(_ name: String, percent: Int?) -> some View {
        let value = percent.map { "\($0)%" } ?? "未回答"
        let tint = percent.map { $0 < 40 ? Theme.warn : Theme.studyKey } ?? Theme.muted
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(homeSubjectName(name)).font(.footnote.weight(.medium)).foregroundColor(Theme.fg)
                Spacer(minLength: 0)
                Text(value).font(.footnote.bold()).monospacedDigit()
                    .foregroundColor(percent == nil ? Theme.muted : Theme.fg)
            }
            ProgressView(value: Double(percent ?? 0), total: 100)
                .progressViewStyle(.linear).tint(tint)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(name))
        .accessibilityValue(Text(value))
    }

    private func accuracyDetails(_ now: RadarSeries) -> some View {
        let cal = Calendar.current
        let today = Date()
        let twoW = cal.date(byAdding: .day, value: -14, to: today).flatMap { store.learningAccuracy(through: $0) }
        let oneM = cal.date(byAdding: .month, value: -1, to: today).flatMap { store.learningAccuracy(through: $0) }
        return VStack(alignment: .leading, spacing: 10) {
            if typeSize.isAccessibilitySize {
                ForEach(now, id: \.name) { item in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.name).font(.headline)
                        Text(item.pct.map { "現在 \($0)%" } ?? "未回答")
                        if let pct = twoW?.first(where: { $0.name == item.name })?.pct {
                            Text("2週前 \(pct)%")
                        }
                        if let pct = oneM?.first(where: { $0.name == item.name })?.pct {
                            Text("1ヶ月前 \(pct)%")
                        }
                    }
                    .font(.footnote).foregroundColor(Theme.fg)
                }
            } else {
                GrowthRadar(now: now, twoW: twoW, oneM: oneM, nowColor: Theme.studyKey)
                    .frame(maxWidth: .infinity)
                growthLegend(twoW: twoW, oneM: oneM, nowColor: Theme.studyKey)
            }
            Text("練習問題は章・節別と公表年月別の解答をまとめて集計します。過去問タブで受験した回は、採点時に未回答も不正解に含めます。")
                .font(.footnote).foregroundColor(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private enum LegendStyle { case solid, dashed, dotted }

    private func growthLegend(twoW: RadarSeries?, oneM: RadarSeries?, nowColor: Color) -> some View {
        HStack(spacing: 16) {
            legendItem(.solid, nowColor, "現在")
            if twoW != nil { legendItem(.dashed, Theme.accent2, "2週前") }
            if oneM != nil { legendItem(.dotted, Theme.faint, "1ヶ月前") }
            Spacer()
        }
    }

    private func legendItem(_ style: LegendStyle, _ color: Color, _ text: String) -> some View {
        HStack(spacing: 6) {
            legendSwatch(style, color)
            Text(text).font(.system(size: 11, weight: .semibold)).foregroundColor(Theme.muted)
        }
    }

    @ViewBuilder private func legendSwatch(_ style: LegendStyle, _ color: Color) -> some View {
        switch style {
        case .solid:
            RoundedRectangle(cornerRadius: 1).fill(color).frame(width: 18, height: 3)
        case .dashed:
            HStack(spacing: 3) {
                ForEach(0..<3, id: \.self) { _ in RoundedRectangle(cornerRadius: 1).fill(color).frame(width: 4, height: 3) }
            }
        case .dotted:
            HStack(spacing: 3) {
                ForEach(0..<4, id: \.self) { _ in Circle().fill(color).frame(width: 3, height: 3) }
            }
        }
    }

    // ホーム最下部の“決めゼリフ”。ゴールドのグラデ文字＋英語キッカーでモチベを上げる。
    private var motivationFooter: some View {
        VStack(spacing: 9) {
            HStack(spacing: 8) {
                Rectangle().fill(Theme.gold).frame(width: 22, height: 2).opacity(0.9)
                Image(systemName: "flame.fill").font(.system(size: 11)).foregroundStyle(Theme.gold)
                Rectangle().fill(Theme.gold).frame(width: 22, height: 2).opacity(0.9)
            }
            Text("挑戦が、現場を動かす。")
                .font(.system(size: 16, weight: .heavy))
                .foregroundStyle(Theme.gold)
                .shadow(color: Theme.accent.opacity(0.25), radius: 6, y: 1)
            Text("CHALLENGE MOVES THE FIELD")
                .font(.system(size: 9, weight: .bold)).tracking(2.5)
                .foregroundColor(Theme.faint)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 16).padding(.bottom, 4)
    }

    // 学習の継続カード：直近14日の「解いた問題数」を棒で示し、連続学習日数を添える。
    private var streakCard: some View {
        let data = store.recentDaily(14)
        let maxC = max(data.map { $0.count }.max() ?? 0, 1)
        let streak = store.studyStreak
        return Card {
            VStack(alignment: .leading, spacing: 11) {
                HStack {
                    Label("学習の継続", systemImage: "flame.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(Theme.fg)
                    Spacer()
                    Text(streak > 0 ? "\(streak)日連続" : "今日から始めよう")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundColor(streak > 0 ? Theme.accent2 : Theme.muted)
                }
                HStack(alignment: .bottom, spacing: 5) {
                    ForEach(Array(data.enumerated()), id: \.offset) { _, item in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(item.count > 0 ? AnyShapeStyle(Theme.gold) : AnyShapeStyle(Theme.line))
                            .frame(maxWidth: .infinity)
                            .frame(height: barHeight(item.count, maxC))
                    }
                }
                .frame(height: 56, alignment: .bottom)
                HStack {
                    Text("14日前").font(.system(size: 10)).foregroundColor(Theme.faint)
                    Spacer()
                    Text("今日").font(.system(size: 10)).foregroundColor(Theme.faint)
                }
                Text("解いた問題数の推移。毎日つづけて、連続日数をのばそう。")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
    private func barHeight(_ c: Int, _ maxC: Int) -> CGFloat {
        let minH: CGFloat = 4, maxH: CGFloat = 52
        guard c > 0 else { return minH }
        return minH + (maxH - minH) * CGFloat(c) / CGFloat(maxC)
    }

    // 2x2 カード
    private var cardsGrid: some View {
        let cols = Array(repeating: GridItem(.flexible(), spacing: 11), count: typeSize >= .xxLarge ? 1 : 2)
        return LazyVGrid(columns: cols, spacing: 11) {
            homeCard("book.fill", "教材で学ぶ", "全4章の解説・図表") { router.tab = 1 }
            homeCard("character.book.closed.fill", "用語集", "全4章の重要用語") { showGlossary = true }
            homeCard("pencil", "練習問題", "苦手分野の集中トレーニング", badge: "新機能") {
                router.tab = Router.practiceTab
            }
            homeCard("viewfinder", "クレーン図鑑", "外観とメカの細部を拡大", badge: "新機能") { showAtlas = true }
            homeCard("heart.fill", "お気に入りの用語", "ハートを付けた用語を見直す") { showFavTerms = true }
            homeCard("bookmark.fill", "ブックマーク", "あとで見返す問題") { showBookmarks = true }
        }
    }

    private func homeCard(
        _ icon: String, _ title: String, _ sub: String, badge: String? = nil,
        _ action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Image(systemName: icon)
                        .foregroundColor(Theme.accent)
                        .frame(width: 36, height: 36)
                        .background(Theme.raise).clipShape(RoundedRectangle(cornerRadius: 10))
                    if let badge {
                        Spacer(minLength: 0)
                        Text(badge)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(Color(hex: 0x241703))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 4)
                            .background(Theme.gold, in: Capsule())
                            .fixedSize()
                    }
                }
                .padding(.bottom, 6)
                Text(title).font(.subheadline.bold()).foregroundColor(Theme.fg)
                Text(sub).font(.caption).foregroundColor(Theme.faint)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line, lineWidth: 1))
        }
    }

}

/// 分野別正答率のレーダー。現在（実線）／2週前（破線）／1ヶ月前（点線）を重ねて表示する。
private struct GrowthRadar: View {
    let now: RadarSeries
    let twoW: RadarSeries?
    let oneM: RadarSeries?
    let nowColor: Color
    var size: CGFloat = 200

    var body: some View {
        Canvas { ctx, sz in drawChart(&ctx, size: sz) }
            .frame(width: size, height: size)
            .accessibilityLabel(Text(now.map { axis in
                homeSubjectName(axis.name) + " " + (axis.pct.map { "\($0)パーセント" } ?? "データなし")
            }.joined(separator: "、")))
    }

    private func axisPoint(cx: Double, cy: Double, radius: Double, i: Int, n: Int, frac: Double) -> CGPoint {
        let ang: Double = -Double.pi / 2 + 2 * Double.pi * Double(i) / Double(n)
        return CGPoint(x: cx + cos(ang) * radius * frac, y: cy + sin(ang) * radius * frac)
    }
    private func ringPath(cx: Double, cy: Double, radius: Double, n: Int, frac: Double) -> Path {
        var p = Path()
        for i in 0..<n {
            let q = axisPoint(cx: cx, cy: cy, radius: radius, i: i, n: n, frac: frac)
            if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        p.closeSubpath(); return p
    }
    private func drawSeries(_ series: RadarSeries, in ctx: GraphicsContext, cx: Double, cy: Double,
                            radius: Double, color: Color, stroke: StrokeStyle, current: Bool = false) {
        let points = series.enumerated().map { index, axis in
            axis.pct.map { value in
                axisPoint(cx: cx, cy: cy, radius: radius, i: index, n: series.count, frac: max(0.02, Double(value) / 100))
            }
        }
        var path = Path()
        if points.allSatisfy({ $0 != nil }), let first = points.compactMap({ $0 }).first {
            path.move(to: first)
            for point in points.dropFirst().compactMap({ $0 }) { path.addLine(to: point) }
            path.closeSubpath()
            if current { ctx.fill(path, with: .color(color.opacity(0.18))) }
        } else {
            for index in points.indices {
                guard let start = points[index], let end = points[(index + 1) % points.count] else { continue }
                path.move(to: start)
                path.addLine(to: end)
            }
        }
        ctx.stroke(path, with: .color(color), style: stroke)
        for (index, point) in points.enumerated() {
            guard let point, let pct = series[index].pct else { continue }
            let size = current ? 6.0 : 3.5
            let dot = CGRect(x: point.x - size / 2, y: point.y - size / 2, width: size, height: size)
            ctx.fill(Path(ellipseIn: dot), with: .color(current && pct < 40 ? Theme.warn : color))
        }
    }

    // 描画本体は some View の型推論の外（Void関数）へ。Canvas内の長い式をbody直書きにすると型チェックが破綻する（既知の失敗要因）。
    private func drawChart(_ ctx: inout GraphicsContext, size sz: CGSize) {
        let n = now.count
        let cx = Double(sz.width) / 2
        let cy = Double(sz.height) / 2
        let radius = Double(min(sz.width, sz.height)) / 2 - 50
        let center = CGPoint(x: cx, y: cy)

        // 目盛り（25/50/75/100%）
        for k in 1...4 {
            let frac = Double(k) / 4.0
            let ring = ringPath(cx: cx, cy: cy, radius: radius, n: n, frac: frac)
            let op: Double = (k == 4) ? 0.8 : 0.3
            let lw: Double = (k == 4) ? 1.2 : 0.7
            ctx.stroke(ring, with: .color(Theme.line.opacity(op)), lineWidth: lw)
        }
        // スポーク
        for i in 0..<n {
            var p = Path()
            p.move(to: center)
            p.addLine(to: axisPoint(cx: cx, cy: cy, radius: radius, i: i, n: n, frac: 1.0))
            ctx.stroke(p, with: .color(Theme.line.opacity(0.4)), lineWidth: 0.7)
        }
        // 1ヶ月前（点線）
        if let m = oneM {
            drawSeries(m, in: ctx, cx: cx, cy: cy, radius: radius, color: Theme.faint,
                       stroke: StrokeStyle(lineWidth: 1.6, dash: [2, 4]))
        }
        // 2週前（破線）
        if let w = twoW {
            drawSeries(w, in: ctx, cx: cx, cy: cy, radius: radius, color: Theme.accent2,
                       stroke: StrokeStyle(lineWidth: 1.8, dash: [6, 4]))
        }
        drawSeries(now, in: ctx, cx: cx, cy: cy, radius: radius, color: nowColor,
                   stroke: StrokeStyle(lineWidth: 2.4), current: true)
        // ラベル（分野名＋現在の正答率）
        for i in 0..<n {
            let ang: Double = -Double.pi / 2 + 2 * Double.pi * Double(i) / Double(n)
            let lx = cx + cos(ang) * (radius + 22)
            let ly = cy + sin(ang) * (radius + 16)
            let percent = now[i].pct
            let scoreColor = percent.map { $0 < 40 ? Theme.warn : nowColor } ?? Theme.muted
            let nameText = Text(homeSubjectName(now[i].name)).font(.system(size: 12, weight: .bold)).foregroundColor(Theme.fg)
            let pctText = Text(percent.map { "\($0)%" } ?? "—")
                .font(.system(size: 12.5, weight: .heavy)).foregroundColor(scoreColor)
            ctx.draw(nameText, at: CGPoint(x: lx, y: ly - 7))
            ctx.draw(pctText, at: CGPoint(x: lx, y: ly + 8))
        }
    }
}

/// 試験日を設定するシート（日付ピッカー）。保存値は timeIntervalSince1970。
private struct ExamDateSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var examEpoch: Double
    @State private var date: Date

    init(examEpoch: Binding<Double>) {
        _examEpoch = examEpoch
        let stored = examEpoch.wrappedValue
        let d0 = stored > 0 ? Date(timeIntervalSince1970: stored) : Date()
        _date = State(initialValue: max(d0, Date()))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                DatePicker("試験日", selection: $date, in: Date()..., displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .tint(Theme.accent)
                    .padding(.horizontal, 4)

                Button {
                    examEpoch = Calendar.current.startOfDay(for: date).timeIntervalSince1970
                    dismiss()
                } label: {
                    Text("この日に設定").font(.system(size: 15, weight: .heavy))
                        .frame(maxWidth: .infinity).padding(.vertical, 13)
                        .foregroundColor(Color(hex: 0x241703)).background(Theme.gold)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                if examEpoch > 0 {
                    Button(role: .destructive) {
                        examEpoch = 0; dismiss()
                    } label: {
                        Text("試験日の設定を消す").font(.system(size: 13.5, weight: .bold))
                    }
                }
                Spacer()
            }
            .padding(16)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("試験日の設定")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("閉じる") { dismiss() } } }
        }
    }
}
