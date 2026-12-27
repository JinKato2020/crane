import SwiftUI
import UIKit

struct StudyListRow<Detail: View>: View {
    let number: Int?
    let title: String
    let tint: Color
    var isChapter = false
    var accessory: String? = "chevron.right"
    @ViewBuilder var detail: () -> Detail

    var body: some View {
        HStack(spacing: 12) {
            VStack(spacing: 1) {
                if let number {
                    Text("\(number)").font(.title3.weight(.bold).monospacedDigit())
                    Text(isChapter ? "章" : "節").font(.caption2.weight(.semibold))
                } else {
                    Image(systemName: "list.bullet").font(.callout)
                }
            }
            .foregroundStyle(tint)
            .frame(minWidth: 42, minHeight: 44)
            .padding(.horizontal, 3)
            .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
            .accessibilityLabel(number.map { "第\($0)\(isChapter ? "章" : "節")" } ?? "")
            .accessibilityHidden(number == nil)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(isChapter ? .headline : .subheadline.weight(.semibold))
                    .foregroundStyle(Theme.fg)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                detail()
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let accessory {
                Image(systemName: accessory)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(accessory == "lock.fill" ? Theme.accent2 : Theme.muted)
                    .accessibilityHidden(true)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.line).allowsHitTesting(false))
        .contentShape(Rectangle())
    }
}

struct StudyListPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.75 : 1)
    }
}

struct StudyChapterHeading: View {
    let number: Int
    let title: String
    let tint: Color
    var summary: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("第\(number)章").font(.caption.weight(.bold)).foregroundStyle(tint)
            Text(title).font(.title2.bold()).foregroundStyle(Theme.fg)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let summary {
                Text(summary).font(.subheadline).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 4)
    }
}

/// 教材の章一覧
struct TextbookListView: View {
    @EnvironmentObject var store: ExamStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let chapters = store.textbook?.chapters, !chapters.isEmpty {
                ForEach(chapters) { ch in
                    NavigationLink {
                        ChapterSectionsView(chapter: ch)
                    } label: {
                        chapterRow(ch)
                    }
                    .buttonStyle(StudyListPressStyle())
                }
            } else {
                Text("教材データを読み込めませんでした。")
                    .foregroundColor(Theme.muted).font(.system(size: 13)).padding()
            }
        }
    }

    private func chapterRow(_ ch: TBChapter) -> some View {
        StudyListRow(number: ch.id, title: ch.title, tint: Theme.subjectColor(ch.subject), isChapter: true) {
            Text(ch.summary).font(.caption).foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            Text("全\(ch.sections.count)節").font(.caption.weight(.medium)).foregroundStyle(Theme.muted)
        }
    }
}

/// 章を選んだ後の「節の選択画面」
struct ChapterSectionsView: View {
    @EnvironmentObject private var store: ExamStore
    @EnvironmentObject private var purchases: PurchaseStore
    @State private var showPaywall = false
    private let initialChapter: TBChapter

    init(chapter: TBChapter) { initialChapter = chapter }

    private var chapter: TBChapter {
        store.textbook?.chapters.first(where: { $0.id == initialChapter.id }) ?? initialChapter
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                StudyChapterHeading(number: chapter.id, title: chapter.title,
                                    tint: Theme.subjectColor(chapter.subject), summary: chapter.summary)

                HStack {
                    Text("節を選ぶ").font(.system(size: 13, weight: .heavy)).foregroundColor(Theme.fg)
                    Spacer()
                    Text("全\(chapter.sections.count)節").font(.system(size: 11)).foregroundColor(Theme.muted)
                }
                .padding(.bottom, 1)

                ForEach(Array(chapter.sections.enumerated()), id: \.element.id) { idx, sec in
                    let locked = !purchases.isPro && !StudyPreview.sectionIDs.contains(sec.id)
                    if locked {
                        Button { showPaywall = true } label: {
                            sectionRow(number: idx + 1, title: sec.title, locked: true)
                        }
                        .buttonStyle(StudyListPressStyle())
                    } else {
                        NavigationLink {
                            SectionPagerView(chapter: chapter, start: sec.id)
                        } label: {
                            sectionRow(number: idx + 1, title: sec.title, locked: false)
                        }
                        .buttonStyle(StudyListPressStyle())
                    }
                }

                if !purchases.isPro {
                    Text("鍵のない節では、図解と暗記クイズを利用できます。Proですべての節が開きます。")
                        .font(.system(size: 11.5)).foregroundColor(Theme.accent2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 2).padding(.top, 2)
                }
                Text("節を開くと、左右スワイプで前後の節へ移動できます。")
                    .font(.system(size: 11.5)).foregroundColor(Theme.faint)
                    .padding(.horizontal, 2).padding(.top, 2)
            }
            .padding(16)
        }
        .background(Theme.bg.ignoresSafeArea())
        .sheet(isPresented: $showPaywall) { PaywallView() }
        .navigationTitle("第\(chapter.id)章")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func sectionRow(number: Int, title: String, locked: Bool = false) -> some View {
        StudyListRow(number: number, title: title, tint: Theme.subjectColor(chapter.subject),
                     accessory: locked ? "lock.fill" : "chevron.right") {
            if locked {
                Text("Proで解放").font(.caption.weight(.semibold)).foregroundStyle(Theme.accent2)
            }
        }
    }
}

/// 1節を表示し、左右スワイプで前後の節へ移動できるビュー
struct SectionPagerView: View {
    @EnvironmentObject private var store: ExamStore
    @EnvironmentObject private var purchases: PurchaseStore
    private let initialChapter: TBChapter
    @State private var selectedID: String

    private var chapter: TBChapter {
        store.textbook?.chapters.first(where: { $0.id == initialChapter.id }) ?? initialChapter
    }

    /// 連続していない節も、目次と同じIDで開く。
    private var secs: [TBSection] {
        chapter.sections.filter { purchases.isPro || StudyPreview.sectionIDs.contains($0.id) }
    }

    init(chapter: TBChapter, start: String) {
        initialChapter = chapter
        _selectedID = State(initialValue: start)
    }

    var body: some View {
        let pages = secs
        let index = pages.firstIndex { $0.id == selectedID } ?? 0
        VStack(spacing: 0) {
            // 進捗ヘッダー
            HStack(spacing: 10) {
                Button {
                    if index > 0 { withAnimation { selectedID = pages[index - 1].id } }
                } label: {
                    Image(systemName: "chevron.left").font(.system(size: 14, weight: .bold))
                }
                .disabled(index == 0).foregroundColor(index == 0 ? Theme.faint : Theme.accent2)

                Spacer()
                Text("第\((chapter.sections.firstIndex { $0.id == selectedID } ?? index) + 1)節 / 全\(chapter.sections.count)節")
                    .font(.system(size: 12, weight: .bold)).foregroundColor(Theme.muted)
                Spacer()

                Button {
                    if index + 1 < pages.count { withAnimation { selectedID = pages[index + 1].id } }
                } label: {
                    Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold))
                }
                .disabled(index + 1 >= pages.count)
                .foregroundColor(index + 1 >= pages.count ? Theme.faint : Theme.accent2)
            }
            .padding(.horizontal, 16).padding(.vertical, 9)
            .background(Theme.raise)
            .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }

            // 節本文(ページ=スワイプ移動)
            TabView(selection: $selectedID) {
                ForEach(Array(pages.enumerated()), id: \.element.id) { i, sec in
                    SectionContentView(section: sec,
                                       position: i + 1,
                                       total: pages.count)
                        .id("\(sec.id)-\(store.contentRevision)")
                        .tag(sec.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(.easeInOut, value: selectedID)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("第\(chapter.id)章")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: pages.map(\.id)) { ids in
            if !ids.contains(selectedID), let first = ids.first { selectedID = first }
        }
        .onAppear { rememberSection() }
        .onChange(of: selectedID) { _ in rememberSection() }
        .trackStudyCompletion(kind: .textbook)
    }

    private func rememberSection() {
        guard let section = secs.first(where: { $0.id == selectedID }) else { return }
        store.rememberStudy(StudyPlace(kind: .textbook, title: section.title,
                                       chapterID: chapter.id, sectionID: section.id))
    }
}

/// 1節ぶんの本文(スクロール)
struct SectionContentView: View {
    @EnvironmentObject private var purchases: PurchaseStore
    let section: TBSection
    let position: Int
    let total: Int

    @StateObject private var quiz: StudyQuizSession
    @State private var contentsExpanded = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(section: TBSection, position: Int, total: Int) {
        self.section = section
        self.position = position
        self.total = total
        _quiz = StateObject(wrappedValue: StudyQuizSession(section: section))
    }

    private var sectionHeadings: [(index: Int, title: String)] {
        section.blocks.enumerated().compactMap { index, block in
            guard block.type == "sub", let title = block.text else { return nil }
            return (index, title)
        }
    }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(section.title)
                    .font(.system(size: 21, weight: .heavy)).foregroundColor(Theme.fg)
                    .lineSpacing(5)
                    .padding(.leading, 14)
                    .overlay(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 2).fill(Theme.gold).frame(width: 4, height: 26)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10).padding(.bottom, 2)

                if !quiz.candidates.isEmpty { quizBar }

                if (section.id.hasPrefix("1-") || section.id.hasPrefix("2-") || section.id.hasPrefix("3-") || section.id.hasPrefix("4-")), sectionHeadings.count > 4 {
                    DisclosureGroup(isExpanded: $contentsExpanded) {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(sectionHeadings, id: \.index) { heading in
                                Button {
                                    withAnimation { proxy.scrollTo(heading.index, anchor: .top) }
                                } label: {
                                    HStack(alignment: .top, spacing: 10) {
                                        Text(heading.title)
                                            .font(.system(size: 15, weight: .medium))
                                            .fixedSize(horizontal: false, vertical: true)
                                        Spacer(minLength: 4)
                                        Image(systemName: "arrow.down").font(.system(size: 12))
                                    }
                                    .foregroundColor(Theme.accent2)
                                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                    .padding(.vertical, 5)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.top, 8)
                    } label: {
                        Label("この節の目次", systemImage: "list.bullet")
                            .font(.system(size: 15, weight: .bold)).foregroundColor(Theme.fg)
                            .frame(minHeight: 32)
                    }
                    .tint(Theme.accent2)
                    .padding(16)
                    .background(Theme.card2)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                ForEach(Array(section.blocks.enumerated()), id: \.offset) { i, b in
                    BlockView(block: b, quizBlockID: StudyQuiz.blockID(section: section.id, index: i))
                        .id(i)
                }

                if position == total && !purchases.isPro {
                    ProAccessButton(title: "Proですべての節を読む")
                } else {
                    HStack(spacing: 6) {
                        Image(systemName: "hand.draw").font(.system(size: 11)).foregroundColor(Theme.faint)
                        Text(position < total ? "スワイプで次の節へ" : "この章の最後の節です")
                            .font(.system(size: 11)).foregroundColor(Theme.faint)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 20)
                }
            }
            .padding(.horizontal, 20).padding(.vertical, 22)
        }
        .background(Theme.bg.ignoresSafeArea())
        .environment(\.quizMode, quiz.isOn)
        .environment(\.studyQuizSession, quiz)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if quiz.isOn && !quiz.selected.isEmpty { quizToolbar }
        }
        }
    }

    private func categoryTitle(_ category: String) -> String {
        switch category {
        case "key": return "用語・式"
        case "num": return "数値"
        default: return "すべて"
        }
    }

    private var quizBar: some View {
        VStack(alignment: .leading, spacing: 14) {
            Toggle(isOn: $quiz.isOn) {
                VStack(alignment: .leading, spacing: 5) {
                    Label("暗記クイズ", systemImage: "brain.head.profile")
                        .font(.headline).foregroundColor(Theme.fg)
                    Text("本文の空欄を、頭の中で答える")
                        .font(.subheadline).foregroundColor(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(Theme.studyKey)
            .frame(minHeight: 44)
            .accessibilityHint("この節の重要な語句や数値を空欄にします")
            if quiz.isOn {
                if quiz.categories.count > 2 {
                    HStack {
                        Text("出題する内容").font(.subheadline).foregroundColor(Theme.muted)
                        Spacer(minLength: 4)
                        Picker("出題する内容", selection: $quiz.category) {
                            ForEach(quiz.categories, id: \.self) { category in
                                Text(categoryTitle(category)).tag(category)
                            }
                        }
                        .pickerStyle(.menu).tint(Theme.studyKey)
                        .frame(minHeight: 44)
                    }
                }
                Text("空欄をタップすると答えを確認できます。もう一度タップで隠せます。")
                    .font(.subheadline).foregroundColor(Theme.fg).lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                Text("1回に最大10か所。見出しや図はヒントに使えます。")
                    .font(.footnote).foregroundColor(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.studyKey.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.studyKey.opacity(0.22), lineWidth: 1))
    }

    private var quizToolbar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center) {
                Label("答えを確認 \(quiz.revealed.count) / \(quiz.selected.count)",
                      systemImage: quiz.allRevealed ? "checkmark.circle.fill" : "square.dashed")
                    .font(.subheadline.weight(.semibold)).foregroundColor(Theme.studyKey)
                    .monospacedDigit()
                    .accessibilityLabel("\(quiz.selected.count)か所のうち\(quiz.revealed.count)か所の答えを表示中")
                Spacer(minLength: 8)
                Button("終了") { quiz.isOn = false }
                    .font(.subheadline).foregroundColor(Theme.muted)
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityLabel("暗記クイズを終了して本文を読む")
            }
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 8) { answerButton; if quiz.canChange { nextQuizButton } }
            } else {
                HStack(spacing: 10) { answerButton; if quiz.canChange { nextQuizButton } }
            }
        }
        .padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 10)
        .background(Theme.card)
        .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
    }

    private var answerButton: some View {
        Button { quiz.toggleAll() } label: {
            Label(quiz.answerLabel, systemImage: quiz.allRevealed ? "eye.slash" : "eye")
                .font(.body.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 48)
                .padding(.horizontal, 10)
                .foregroundColor(Theme.bg)
                .background(Theme.studyKey)
                .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }

    private var nextQuizButton: some View {
        Button { quiz.nextRound() } label: {
            Text("別の出題").font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: 48).padding(.horizontal, 12)
                .foregroundColor(Theme.studyKey)
                .background(Theme.studyKey.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityHint("この節の別の重要語句に切り替えて、答えを隠します")
    }
}

/// 1ブロックを描画
struct BlockView: View {
    let block: TBBlock
    var quizBlockID: String? = nil
    @State private var answerExpanded = false
    @State private var textbookReference: TextRef?

    var body: some View {
        switch block.type {
        case "sub":
            MaskableText(raw: block.text ?? "", size: 19, weight: .bold, color: Theme.fg, lineSpacingV: 6)
                .padding(.leading, 12)
                .overlay(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2).fill(Theme.studyKey).frame(width: 4)
                }
                .padding(.top, 20).padding(.bottom, 6)

        case "p":
            paragraph

        case "ul":
            VStack(alignment: .leading, spacing: 13) {
                ForEach(Array((block.items ?? []).enumerated()), id: \.offset) { i, s in
                    HStack(alignment: .top, spacing: 12) {
                        Circle().fill(Theme.accent).frame(width: 5, height: 5).padding(.top, 9)
                        MaskableText(raw: s, terms: block.quizTerms ?? [], quizField: StudyQuiz.fieldID(quizBlockID, "items:\(i)"), size: 15, color: Theme.fg, lineSpacingV: 7)
                    }
                }
            }
            .padding(.vertical, 2)

        case "fig":
            ScrollView(.horizontal, showsIndicators: false) {
                Text(block.text ?? "")
                    .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                    .foregroundColor(Theme.fg)
                    .padding(12)
            }
            .background(Theme.card2)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.line, lineWidth: 1))

        case "img":
            VStack(alignment: .leading, spacing: 10) {
                if let name = block.asset {
                    FigureImageView(assetName: name,
                                    labels: block.labels ?? [],
                                    legend: block.legend ?? [],
                                    caption: block.caption,
                                    thumbMaxHeight: block.style == "figure" ? 620 : 300,
                                    showLegend: false)
                }
                if let cap = block.caption, !cap.isEmpty {
                    Text("図：" + cap).font(.system(size: 13)).foregroundColor(Theme.muted)
                        .lineSpacing(4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let leg = block.legend, !leg.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(Array(leg.enumerated()), id: \.offset) { i, s in
                            Text("・" + s).font(.system(size: 12)).foregroundColor(Theme.muted)
                                .lineSpacing(4)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(.top, 3)
                }
            }
            .padding(.vertical, 4)

        case "svg":
            VStack(alignment: .leading, spacing: 10) {
                if let f = block.file {
                    SVGFigureView(file: f, caption: block.caption, thumbMaxHeight: block.style == "figure" ? 620 : 320)
                }
                if let cap = block.caption, !cap.isEmpty {
                    Text("図：" + cap).font(.system(size: 13)).foregroundColor(Theme.muted)
                        .lineSpacing(4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let leg = block.legend, !leg.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(Array(leg.enumerated()), id: \.offset) { i, s in
                            Text("・" + s).font(.system(size: 12)).foregroundColor(Theme.muted)
                                .lineSpacing(4)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(.top, 3)
                }
            }
            .padding(.vertical, 4)

        case "table":
            TableBlock(headers: block.headers ?? [], rows: block.rows ?? [],
                       terms: block.quizTerms ?? [], numberStyle: block.style == "numbers",
                       matrixStyle: block.style == "matrix", quizBlockID: quizBlockID)

        case "point":
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 7) {
                    Image(systemName: "lightbulb.fill").font(.system(size: 13)).foregroundColor(Theme.accent)
                    Text("ここを覚える").font(.system(size: 16, weight: .heavy)).foregroundColor(Theme.accent2)
                }
                ForEach(Array((block.items ?? []).enumerated()), id: \.offset) { i, s in
                    HStack(alignment: .top, spacing: 11) {
                        Text("▶").font(.system(size: 9)).foregroundColor(Theme.accent).padding(.top, 6)
                        MaskableText(raw: s, terms: block.quizTerms ?? [], quizField: StudyQuiz.fieldID(quizBlockID, "items:\(i)"), size: 16, weight: .medium, color: Theme.fg, lineSpacingV: 7)
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.accent.opacity(0.10))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.accent.opacity(0.35), lineWidth: 1))

        default:
            EmptyView()
        }
    }

    private var studyColor: Color {
        block.style == "caution" ? Theme.warn : Theme.studyKey
    }

    @ViewBuilder private var paragraph: some View {
        if block.style == "reference", let sectionID = block.file {
            Button {
                textbookReference = TextRef(section: sectionID, blockID: nil, anchor: nil, label: block.text)
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "book")
                    Text(block.text ?? "関連する教材")
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.up.forward").font(.system(size: 12))
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(Theme.accent2)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .padding(12)
                .background(Theme.card2)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
            .sheet(item: $textbookReference) { ref in
                TextbookRefSheet(ref: ref, closeLabel: "教材に戻る")
            }
        } else if block.style == "answer" {
            DisclosureGroup(isExpanded: $answerExpanded) {
                VStack(alignment: .leading, spacing: 14) {
                    if answerExpanded, let asset = block.asset {
                        FigureImageView(assetName: asset, caption: block.caption, thumbMaxHeight: 620)
                    }
                    MaskableText(raw: block.text ?? "", size: 16, color: Theme.fg, lineSpacingV: 7)
                        .environment(\.quizMode, false)
                }
                .padding(.top, 12)
            } label: {
                Label(answerExpanded ? "答えと理由を閉じる" : "答えと理由を見る", systemImage: "checkmark.circle")
                    .font(.body.weight(.semibold))
                    .foregroundColor(Theme.studyKey)
                    .frame(minHeight: 44)
            }
            .tint(Theme.studyKey)
            .padding(16)
            .background(Theme.studyKey.opacity(0.06))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        } else if block.style == "question" {
            MaskableText(raw: block.text ?? "", size: 17, weight: .medium, color: Theme.fg, lineSpacingV: 8)
                .environment(\.quizMode, false)
                .padding(.vertical, 6)
        } else if let style = block.style, ["lead", "tip", "caution"].contains(style) {
            VStack(alignment: .leading, spacing: 10) {
                Label(style == "lead" ? "まず、これだけ" : (style == "tip" ? "なるほど" : "取り違え注意"),
                      systemImage: style == "lead" ? "bookmark.fill" : (style == "tip" ? "lightbulb" : "exclamationmark.circle"))
                    .font(.system(size: 13, weight: .bold)).foregroundColor(studyColor)
                MaskableText(raw: block.text ?? "", terms: block.quizTerms ?? [],
                             quizField: block.style == "lead" ? nil : StudyQuiz.fieldID(quizBlockID, "text"),
                             size: style == "lead" ? 18 : 16,
                             weight: style == "lead" ? .semibold : .regular,
                             color: Theme.fg, lineSpacingV: 7)
            }
            .padding(18).frame(maxWidth: .infinity, alignment: .leading)
            .background(studyColor.opacity(0.07))
            .clipShape(RoundedRectangle(cornerRadius: 14))
        } else {
            MaskableText(raw: block.text ?? "", terms: block.quizTerms ?? [], quizField: StudyQuiz.fieldID(quizBlockID, "text"), size: 16, color: Theme.fg, lineSpacingV: 8)
                .padding(.vertical, 2)
        }
    }
}

/// Compact tables preserve each source cell and its study-quiz field ID.
struct TableBlock: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .subheadline) private var comparisonColumnWidth: CGFloat = 136
    @ScaledMetric(relativeTo: .subheadline) private var numericColumnWidth: CGFloat = 94
    let headers: [String]
    let rows: [[String]]
    var terms: [String] = []
    var numberStyle = false
    var matrixStyle = false
    var quizBlockID: String? = nil

    private var columnCount: Int {
        numberStyle ? 2 : max(headers.count, rows.map(\.count).max() ?? 0)
    }

    var body: some View {
        if !rows.isEmpty && columnCount > 0 {
            if dynamicTypeSize.isAccessibilitySize {
                stackedRows
            } else if columnCount > 2 {
                VStack(alignment: .leading, spacing: 5) {
                    Label("横にスクロールして比較", systemImage: "arrow.left.and.right")
                        .font(.caption).foregroundStyle(Theme.muted)
                    ScrollView(.horizontal) {
                        table(fixedColumns: true)
                    }
                }
            } else {
                table(fixedColumns: false)
            }
        }
    }

    private func table(fixedColumns: Bool) -> some View {
        VStack(spacing: 0) {
            if !headers.isEmpty {
                row(headers, rowIndex: nil, fixedColumns: fixedColumns)
                    .background(Theme.raise)
            }
            ForEach(Array(rows.enumerated()), id: \.offset) { index, source in
                row(values(source), rowIndex: index, fixedColumns: fixedColumns)
                    .background(index.isMultiple(of: 2) ? Theme.card : Theme.card2)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.line))
    }

    private func values(_ source: [String]) -> [String] {
        guard numberStyle else { return source }
        return [source.first ?? "", source.dropFirst().joined(separator: " ／ ")]
    }

    private func row(_ values: [String], rowIndex: Int?, fixedColumns: Bool) -> some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(0..<columnCount, id: \.self) { column in
                let value = values.indices.contains(column) ? values[column] : ""
                Group {
                    if let rowIndex {
                        cell(value, rowIndex: rowIndex, column: column)
                    } else {
                        Text(value).font(.caption.weight(.semibold)).foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                    }
                }
                .padding(.horizontal, 9)
                .frame(width: fixedColumns ? (matrixStyle && column > 0 ? numericColumnWidth : comparisonColumnWidth) : nil,
                       alignment: .leading)
                .frame(maxWidth: fixedColumns ? nil : .infinity, alignment: .leading)
            }
        }
        .padding(.vertical, rowIndex == nil ? 8 : 9)
    }

    private var stackedRows: some View {
        VStack(spacing: 8) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, source in
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(values(source).enumerated()), id: \.offset) { column, value in
                        VStack(alignment: .leading, spacing: 3) {
                            if headers.indices.contains(column) {
                                Text(headers[column]).font(.caption.weight(.semibold))
                                    .foregroundStyle(Theme.muted)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            cell(value, rowIndex: index, column: column)
                        }
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    private func cell(_ value: String, rowIndex: Int, column: Int) -> some View {
        let field = numberStyle ? (column == 0 ? nil : "rows:\(rowIndex):value") : "rows:\(rowIndex):\(column)"
        return MaskableText(raw: value, terms: field == nil ? [] : terms,
                            quizField: field.flatMap { StudyQuiz.fieldID(quizBlockID, $0) },
                            size: 15, weight: column == 0 || numberStyle ? .semibold : .regular,
                            color: Theme.fg, lineSpacingV: 4)
            .fixedSize(horizontal: false, vertical: true)
    }
}
