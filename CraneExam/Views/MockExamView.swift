import SwiftUI

struct MockExamView: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var store: ExamStore
    @AppStorage("mockExamTimeLimitEnabled") private var timeLimitEnabled = true

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    timeLimitCard
                    if !store.paperGroups.earlier.isEmpty {
                        NavigationLink {
                            ScrollView { PaperArchive(exams: store.paperGroups.earlier).padding(16) }
                                .background(Theme.bg.ignoresSafeArea()).navigationTitle("以前の過去問")
                        } label: {
                            Label("以前の過去問を年別に練習する", systemImage: "calendar")
                                .font(.subheadline.bold()).foregroundColor(Theme.studyKey)
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                    }
                    if store.paperGroups.recent.isEmpty {
                        emptyState
                    } else {
                        PastPaperList(exams: store.paperGroups.recent, timeLimitEnabled: timeLimitEnabled, isPractice: false)
                        fieldSection
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 28)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("過去問")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var timeLimitCard: some View {
        Card(padding: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Label("時間配分を身につけよう", systemImage: "stopwatch")
                    .font(.headline).foregroundColor(Theme.studyKey)
                    .fixedSize(horizontal: false, vertical: true)
                Text("本番で時間切れにならないよう、時間を測って全40問を解いてみましょう。")
                    .font(.subheadline).foregroundColor(Theme.fg)
                    .fixedSize(horizontal: false, vertical: true)
                Text("10問を35分のペースで解くと、見直しに10分残せます。")
                    .font(.subheadline.weight(.semibold)).foregroundColor(Theme.studyKey)
                    .fixedSize(horizontal: false, vertical: true)
                Divider().overlay(Theme.line)
                Toggle(isOn: $timeLimitEnabled) {
                    Text("時間制限（\(CraneExamFormat.durationMinutes)分）")
                        .font(.headline).foregroundColor(Theme.fg)
                }
                .tint(Theme.accent)
                if store.savedQuizzes.contains(where: { !$0.draft.chapter }) {
                    Text("中断中の回は開始時の時間設定で再開します。")
                        .font(.footnote).foregroundColor(Theme.studyKey)
                }
                Text(timeLimitEnabled
                     ? "150分で自動終了・採点。正解・解説は終了後に表示し、未回答は不正解になります。"
                     : "1問ごとに解答を確定すると、正解と解説が表示されます。")
                    .font(.footnote).foregroundColor(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("PAST PAPERS")
                .font(.system(size: 11, weight: .semibold)).tracking(2)
                .foregroundColor(Theme.accent2)
            Text(store.paperGroups.recent.isEmpty ? "過去問" : "直近\(store.paperGroups.recent.count)回の過去問")
                .font(.title2.bold()).foregroundColor(Theme.fg)
            let layout = typeSize >= .xxLarge ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: 18))
            layout {
                metric("\(store.paperGroups.recent.reduce(0) { $0 + $1.questions.count })", "問")
                metric("40", "問 / 回")
                metric("\(store.recentPapersTaken)", "受験済")
            }
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 4)
    }

    private func metric(_ v: String, _ unit: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(v).font(.title3.bold().monospacedDigit()).foregroundColor(Theme.accent2)
            Text(unit).font(.caption).foregroundColor(Theme.muted)
        }
    }

    private var fieldSection: some View {
        let acc = store.learningAccuracy()
        return VStack(alignment: .leading, spacing: 10) {
            Text("分野別の正答率").font(.headline)
            Text("ホームと共通です。練習問題は章・節別と公表年月別の解答をまとめて集計します。過去問タブで受験した回は、採点時に未回答も不正解に含めます。")
                .font(.footnote).foregroundColor(Theme.muted)
            if let acc {
                Card {
                    VStack(spacing: 8) {
                        ForEach(acc, id: \.name) { item in
                            if let pct = item.pct {
                                BarRow(name: subjectShort(item.name), pct: pct)
                            } else {
                                HStack { Text(subjectShort(item.name)); Spacer(); Text("未回答") }
                                    .font(.footnote).foregroundColor(Theme.muted)
                            }
                        }
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "doc.text.magnifyingglass").font(.system(size: 42)).foregroundColor(Theme.faint)
            Text("問題データを読み込めませんでした。")
                .font(.subheadline).foregroundColor(Theme.muted)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 60)
    }
}

/// 直近の回も練習用の回も同じ番号・選択肢順・購入条件で開く。
struct PastPaperList: View {
    let exams: [Exam]
    let timeLimitEnabled: Bool
    let isPractice: Bool
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var store: ExamStore
    @EnvironmentObject private var purchases: PurchaseStore
    @State private var showPaywall = false
    @State private var run: PaperRun?
    private struct PaperRun: Identifiable {
        let id = UUID()
        let exam: Exam
        let draft: QuizDraft?
        let limited: Bool
    }

    var body: some View {
        LazyVStack(spacing: 14) {
            ForEach(exams) { exam in examRow(exam) }
        }
        .fullScreenCover(item: $run) { session in
            NavigationStack {
                QuizView(exam: session.exam, mode: .full, timeLimitEnabled: session.limited, resume: session.draft)
            }.interactiveDismissDisabled()
        }
        .sheet(isPresented: $showPaywall) { PaywallView() }
    }

    private func examRow(_ exam: Exam) -> some View {
        let locked = !purchases.isPro && !store.studyPreview.paperRounds.contains(exam.round)
        let r = store.latestResult(round: exam.round)
        return VStack(spacing: 13) {
            infoHeader(exam: exam, locked: locked, result: r)
            if isPractice, !locked, let month = exam.publishedYM,
               let source = store.practiceLibrary.papers.first(where: { $0.round == month }) {
                let done = source.questions.count - store.practiceProgress.unanswered(in: source).count
                NavigationLink {
                    MonthlyPracticeView(month: month)
                } label: {
                    HStack {
                        Label("問題別に練習", systemImage: "list.bullet")
                        Spacer()
                        Text("\(done) / \(source.questions.count)問")
                        Image(systemName: "chevron.right")
                    }
                    .font(.subheadline.bold()).foregroundColor(Theme.studyKey)
                    .frame(minHeight: 44)
                }
                if let saved = store.savedQuiz(round: month, chapter: true) {
                    Text("問題別の練習を中断中　\(saved.draft.resumeLabel)")
                        .font(.footnote).foregroundColor(Theme.muted)
                }
            }
            startButton(exam: exam, locked: locked)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card).clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.line, lineWidth: 1))
    }

    private func infoHeader(exam: Exam, locked: Bool, result: ExamResult?) -> some View {
        HStack(spacing: 16) {
            Image(systemName: isPractice ? "pencil" : "doc.text")
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(Theme.accent2)
                .frame(width: 40, height: 40)
                .background(Theme.accent2.opacity(0.12), in: Circle())
            VStack(alignment: .leading, spacing: 5) {
                Text(exam.paperTitle).font(.headline).foregroundColor(Theme.fg)
                let layout = typeSize >= .xxLarge ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: 12))
                layout {
                    metaLabel("doc.text", "全\(exam.questions.count)問")
                    metaLabel("clock", (store.savedQuiz(round: exam.round, chapter: false)?.draft.limited ?? timeLimitEnabled) ? CraneExamFormat.durationLabel : "時間制限なし")
                }
                statusPill(exam: exam, locked: locked, result: result)
            }
            Spacer(minLength: 4)
        }
    }

    @ViewBuilder
    private func statusPill(exam: Exam, locked: Bool, result: ExamResult?) -> some View {
        if !locked, let saved = store.savedQuiz(round: exam.round, chapter: false) {
            Text("中断中　回答済み \(saved.draft.answers.count) / \(exam.questions.count)問")
                .font(.footnote.bold()).foregroundColor(Theme.studyKey)
        } else if locked {
            Pill(text: "PRO で解放", fg: Theme.accent2, bg: Theme.accent2.opacity(0.16))
        } else if let r = result {
            Pill(text: "受験済 \(r.examScore)点",
                 fg: r.isPassing ? Theme.good : Theme.accent2,
                 bg: (r.isPassing ? Theme.good : Theme.accent2).opacity(0.16))
        } else {
            Pill(text: "未受験", fg: Color(hex: 0x5AA9FF), bg: Color(hex: 0x5AA9FF).opacity(0.16))
        }
    }

    private func metaLabel(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon).font(.caption).foregroundColor(Theme.faint)
            Text(text).font(.footnote).foregroundColor(Theme.muted)
        }
    }

    // 試験を始める（ロック中は購入画面へ）
    @ViewBuilder
    private func startButton(exam: Exam, locked: Bool) -> some View {
        if locked {
            Button { showPaywall = true } label: { primaryLabel(isPractice ? "全\(exam.questions.count)問を解く" : "過去問を解く", icon: "lock.fill") }
                .buttonStyle(.plain)
        } else {
            let saved = store.savedQuiz(round: exam.round, chapter: false)
            Button {
                run = PaperRun(exam: saved?.exam ?? exam, draft: saved?.draft,
                               limited: saved?.draft.limited ?? timeLimitEnabled)
            } label: {
                primaryLabel(saved?.draft.resumeLabel ?? (isPractice ? "全\(exam.questions.count)問を解く" : "過去問を解く"),
                             icon: saved == nil ? "play.fill" : "arrow.clockwise")
            }.buttonStyle(.plain)
        }
    }

    private func primaryLabel(_ title: String, icon: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon).font(.footnote.bold())
            Text(title).font(.headline)
        }
        .frame(maxWidth: .infinity, minHeight: 42)
        .foregroundColor(Color(hex: 0x241703))
        .background(Theme.gold)
        .clipShape(RoundedRectangle(cornerRadius: 11))
    }

}
