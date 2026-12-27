import SwiftUI

struct MockExamView: View {
    @EnvironmentObject private var store: ExamStore
    @AppStorage("mockExamTimeLimitEnabled") private var timeLimitEnabled = true

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    timeLimitCard
                    if store.paperGroups.recent.isEmpty {
                        emptyState
                    } else {
                        PastPaperList(exams: store.paperGroups.recent, timeLimitEnabled: timeLimitEnabled, isPractice: false)
                        fieldSection
                    }
                    if !store.paperGroups.earlier.isEmpty {
                        Text("それ以前の過去問は「練習問題」タブから解けます。")
                            .font(.subheadline).foregroundColor(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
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
                Toggle(isOn: $timeLimitEnabled) {
                    Text("時間制限（\(CraneExamFormat.durationMinutes)分）")
                        .font(.system(size: 15, weight: .bold)).foregroundColor(Theme.fg)
                }
                .tint(Theme.accent)
                Text(timeLimitEnabled
                     ? "150分で自動終了・採点。正解・解説は終了後に表示し、未回答は不正解になります。"
                     : "1問ごとに解答を確定すると、正解と解説が表示されます。")
                    .font(.system(size: 12)).foregroundColor(Theme.muted)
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
                .font(.system(size: 24, weight: .heavy)).foregroundColor(Theme.fg)
            HStack(spacing: 18) {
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
            Text(v).font(.system(size: 20, weight: .bold, design: .rounded)).foregroundColor(Theme.accent2)
            Text(unit).font(.system(size: 11)).foregroundColor(Theme.muted)
        }
    }

    private var fieldSection: some View {
        let acc = store.subjectAccuracy(rounds: store.recentPaperRounds)
        return VStack(alignment: .leading, spacing: 12) {
            SectionHead(title: "分野別の正答率", trailing: "直近\(store.paperGroups.recent.count)回分")
            Card {
                VStack(spacing: 4) {
                    ForEach(acc, id: \.name) { item in
                        BarRow(name: subjectShort(item.name), pct: item.pct)
                    }
                }
            }
            if store.recentPapersTaken == 0 {
                Text("過去問を解き終えると、分野別の正答率がここに反映されます。")
                    .font(.system(size: 12)).foregroundColor(Theme.faint).padding(.horizontal, 2)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "doc.text.magnifyingglass").font(.system(size: 42)).foregroundColor(Theme.faint)
            Text("問題データを読み込めませんでした。")
                .font(.system(size: 13)).foregroundColor(Theme.muted)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 60)
    }
}

/// 直近の回も練習用の回も同じ番号・選択肢順・購入条件で開く。
struct PastPaperList: View {
    let exams: [Exam]
    let timeLimitEnabled: Bool
    let isPractice: Bool
    @EnvironmentObject private var store: ExamStore
    @EnvironmentObject private var purchases: PurchaseStore
    @State private var showPaywall = false

    var body: some View {
        LazyVStack(spacing: 14) {
            ForEach(exams) { exam in examRow(exam) }
        }
        .sheet(isPresented: $showPaywall) { PaywallView() }
    }

    @ViewBuilder
    private func examRow(_ exam: Exam) -> some View {
        let locked = exam.round > 1 && !purchases.isPro
        let r = store.latestResult(round: exam.round)
        VStack(spacing: 13) {
            infoHeader(exam: exam, locked: locked, result: r)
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
                Text(exam.paperTitle).font(.system(size: 15.5, weight: .bold)).foregroundColor(Theme.fg)
                HStack(spacing: 12) {
                    metaLabel("doc.text", "全\(exam.questions.count)問")
                    metaLabel("clock", timeLimitEnabled ? CraneExamFormat.durationLabel : "時間制限なし")
                }
                statusPill(locked: locked, result: result)
            }
            Spacer(minLength: 4)
        }
    }

    @ViewBuilder
    private func statusPill(locked: Bool, result: ExamResult?) -> some View {
        if locked {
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
            Image(systemName: icon).font(.system(size: 11)).foregroundColor(Theme.faint)
            Text(text).font(.system(size: 12)).foregroundColor(Theme.muted)
        }
    }

    // 試験を始める（ロック中は購入画面へ）
    @ViewBuilder
    private func startButton(exam: Exam, locked: Bool) -> some View {
        if locked {
            Button { showPaywall = true } label: { primaryLabel(isPractice ? "練習を始める" : "過去問を解く", icon: "lock.fill") }
                .buttonStyle(.plain)
        } else {
            NavigationLink { QuizView(exam: exam, mode: .full, timeLimitEnabled: timeLimitEnabled) } label: { primaryLabel(isPractice ? "練習を始める" : "過去問を解く", icon: "play.fill") }
                .buttonStyle(.plain)
        }
    }

    private func primaryLabel(_ title: String, icon: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon).font(.system(size: 12, weight: .bold))
            Text(title).font(.system(size: 13.5, weight: .heavy))
        }
        .frame(maxWidth: .infinity, minHeight: 42)
        .foregroundColor(Color(hex: 0x241703))
        .background(Theme.gold)
        .clipShape(RoundedRectangle(cornerRadius: 11))
    }

}
