import SwiftUI

private struct PracticeSession: Identifiable {
    let id = UUID()
    let exam: Exam
}

struct ChapterPracticeView: View {
    @EnvironmentObject private var store: ExamStore
    @Environment(\.dismiss) private var dismiss
    @State private var session: PracticeSession?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("練習したい章を選んでください。1問ごとに解説と教材を確認できます。")
                        .font(.subheadline).foregroundColor(Theme.muted)
                    ForEach(store.practiceChapters) { chapter in
                        chapterCard(chapter)
                    }
                    if store.practiceChapters.isEmpty {
                        Text("章ごとの問題を読み込めませんでした。設定から教材の更新をお試しください。")
                            .foregroundColor(Theme.muted)
                    }
                }
                .padding(16)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("章ごとの問題")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("閉じる") { dismiss() } } }
        }
        .fullScreenCover(item: $session) { selection in
            PracticeSessionView(selection: selection)
        }
    }

    private func chapterCard(_ chapter: Exam) -> some View {
        let unanswered = store.practiceProgress.unanswered(in: chapter)
        let mistakes = store.practiceProgress.mistakes(in: chapter)
        let total = chapter.questions.count
        let answered = total - unanswered.count
        let correct = answered - mistakes.count
        let subject = chapter.questions.first?.subject
        let mockAccuracy: Int? = subject.flatMap { name in
            store.results.contains { ($0.perSubject[name]?.last ?? 0) > 0 }
                ? store.subjectAccuracy().first { $0.name == name }?.pct : nil
        }
        return Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text("第\(chapter.round)章").font(.subheadline.bold()).foregroundColor(Theme.accent2)
                    Text(chapter.title).font(.headline).foregroundColor(Theme.fg)
                    Spacer(minLength: 0)
                }
                if let mockAccuracy {
                    Text("模試での正答率 \(mockAccuracy)％").font(.caption).foregroundColor(Theme.muted)
                }
                ProgressView(value: Double(correct), total: Double(total))
                    .tint(Theme.good).accessibilityLabel("直近の解答で正解した問題")
                Text("正解 \(correct)問　要復習 \(mistakes.count)問　未回答 \(unanswered.count)問")
                    .font(.subheadline).foregroundColor(Theme.muted)
                Button {
                    start(chapter, questions: unanswered.isEmpty ? chapter.questions : unanswered)
                } label: {
                    Text(answered == 0 ? "\(total)問を解く" : unanswered.isEmpty ? "もう一度全\(total)問を解く" : "未回答の\(unanswered.count)問を解く")
                        .font(.subheadline.bold()).frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundColor(Color(hex: 0x241703)).background(Theme.gold)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
                if !mistakes.isEmpty {
                    Button { start(chapter, questions: mistakes) } label: {
                        Label("間違えた\(mistakes.count)問を解き直す", systemImage: "arrow.counterclockwise")
                            .font(.subheadline.bold()).frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundColor(Theme.accent2)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func start(_ chapter: Exam, questions: [Question]) {
        let exam = ChapterPracticeBank.session(from: chapter, questions: questions)
        session = PracticeSession(exam: exam)
    }
}

private struct PracticeSessionView: View {
    @State private var run: PracticeSession

    init(selection: PracticeSession) {
        _run = State(initialValue: selection)
    }

    var body: some View {
        NavigationStack {
            QuizView(exam: run.exam, mode: .chapter, timeLimitEnabled: false) { mistakes in
                let retry = ChapterPracticeBank.session(from: run.exam, questions: mistakes)
                run = PracticeSession(exam: retry)
            }
            .id(run.id)
        }
    }
}

struct ChapterPracticeResultView: View {
    let exam: Exam
    let correct: Int
    let mistakes: [Question]
    let retry: ([Question]) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Text("第\(exam.round)章　\(exam.title)").font(.headline).foregroundColor(Theme.fg)
                Ring(progress: Double(correct) / Double(exam.questions.count), size: 132,
                     label: "\(correct)", sub: "/ \(exam.questions.count)問 正解")
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(exam.questions.count)問中\(correct)問正解")
                Text(mistakes.isEmpty ? "全問正解です。" : "今回間違えた問題を、解説を思い出しながらもう一度解いてみましょう。")
                    .font(.body).foregroundColor(Theme.fg)
                if !mistakes.isEmpty {
                    Button { retry(mistakes) } label: {
                        Text("間違えた\(mistakes.count)問を解き直す").bold()
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .foregroundColor(Color(hex: 0x241703)).background(Theme.gold)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
                Button("章を選ぶ画面に戻る") { dismiss() }
                    .frame(minHeight: 44).foregroundColor(Theme.accent2)
            }
            .frame(maxWidth: .infinity).padding(20)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("今回の結果").navigationBarTitleDisplayMode(.inline)
    }
}
