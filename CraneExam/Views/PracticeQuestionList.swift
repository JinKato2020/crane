import SwiftUI

/// Reuse chapter practice sessions for any subset, including a month spanning all four subjects.
struct PracticeActions: View {
    let source: Exam
    let questions: [Question]
    @Binding var session: PracticeSession?
    @EnvironmentObject private var store: ExamStore
    @EnvironmentObject private var purchases: PurchaseStore
    @State private var paywall = false

    var body: some View {
        let available = questions.filter { purchases.isPro || store.studyPreview.includes($0, chapter: source.round) }
        let subset = Exam(round: source.round, title: source.title, questions: available)
        let missing = store.practiceProgress.unanswered(in: subset)
        let wrong = store.practiceProgress.mistakes(in: subset)
        let limited = available.count < questions.count
        Card(padding: 12) {
            VStack(spacing: 8) {
                if available.isEmpty {
                    Button { paywall = true } label: {
                        Label("この問題をProで解放", systemImage: "lock.fill")
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                } else {
                    if limited {
                        Text("全\(questions.count)問のうち、現在解ける\(available.count)問が対象です。")
                            .font(.footnote).foregroundColor(Theme.muted)
                    }
                    let target = missing.isEmpty ? available : missing
                    Button { start(target) } label: {
                        Text(missing.isEmpty ? "対象の\(target.count)問をもう一度解く" : "未回答の\(target.count)問を解く")
                            .frame(maxWidth: .infinity, minHeight: 46)
                            .foregroundColor(Color(hex: 0x241703)).background(Theme.gold)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    if !wrong.isEmpty {
                        Button { start(wrong) } label: {
                            Label("間違えた\(wrong.count)問を解き直す", systemImage: "arrow.counterclockwise")
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .foregroundColor(Theme.studyKey)
                        }
                    }
                }
            }.buttonStyle(.plain).font(.subheadline.bold())
        }.sheet(isPresented: $paywall) { PaywallView() }
    }

    private func start(_ questions: [Question]) {
        session = PracticeSession(exam: ChapterPracticeBank.session(from: source, questions: questions))
    }
}

struct PracticeFilterPicker: View {
    @Binding var filter: PracticeFilter
    let questions: [Question]

    var body: some View {
        Picker("問題の種類", selection: $filter) {
            ForEach(PracticeFilter.allCases, id: \.self) { kind in
                Text("\(kind.rawValue) \(questions.filter(kind.includes).count)問").tag(kind)
            }
        }.pickerStyle(.segmented)
    }
}

struct PracticeQuestionList: View {
    let source: Exam
    let section: PracticeSection?
    @Binding var session: PracticeSession?
    @EnvironmentObject private var store: ExamStore
    @EnvironmentObject private var purchases: PurchaseStore
    @Environment(\.dynamicTypeSize) private var typeSize
    @Binding var filter: PracticeFilter
    @State private var paywall = false

    var body: some View {
        let questions = section?.questions ?? source.questions
        let visible = questions.filter { filter.includes($0) }
        let available = visible.filter { purchases.isPro || store.studyPreview.includes($0, chapter: source.round) }
        let done = available.filter { !history($0).isEmpty }.count
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let section {
                    if let ordinal = section.ordinal {
                        Text("第\(source.round)章 · 第\(ordinal)節").font(.caption.bold()).foregroundColor(Theme.accent2)
                    }
                    Text(section.title).font(.title2.bold()).foregroundColor(Theme.fg)
                    PracticeFilterPicker(filter: $filter, questions: questions)
                }
                if section == nil {
                    Text("章・節別と解答履歴を共有しています。")
                        .font(.footnote).foregroundColor(Theme.muted)
                }
                if !available.isEmpty {
                    Text("回答済み \(done) / \(available.count)問")
                        .font(.subheadline).foregroundColor(Theme.muted)
                }
                if visible.isEmpty {
                    Text("この節には「\(filter.rawValue)」の問題がありません。")
                        .font(.subheadline).foregroundColor(Theme.muted)
                } else {
                    if let saved = store.savedQuiz(round: source.round, chapter: true, filter: filter),
                       purchases.isPro || store.studyPreview.includes(session: saved.exam) {
                        Button {
                            session = PracticeSession(exam: saved.exam, resume: saved.draft)
                        } label: {
                            Label("中断した練習を再開（\(saved.draft.index + 1) / \(saved.exam.questions.count)問）",
                                  systemImage: "arrow.clockwise")
                                .font(.subheadline.bold()).foregroundColor(Theme.studyKey)
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                    } else {
                        PracticeActions(source: source, questions: visible, session: $session)
                    }
                    LazyVStack(spacing: 0) {
                        ForEach(Array(visible.enumerated()), id: \.element.no) { index, q in
                            if index > 0 { Divider() }
                            row(q, number: index + 1)
                        }
                    }
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.line))
                }
            }.padding(14)
        }
        .background(Theme.bg.ignoresSafeArea())
    }

    private func history(_ q: Question) -> [PracticeAttempt] {
        store.practiceProgress.history(chapter: q.practicePaper?.chapter ?? source.round, question: q.no)
    }

    private func row(_ q: Question, number: Int) -> some View {
        let attempts = history(q)
        let locked = !purchases.isPro && !store.studyPreview.includes(q, chapter: source.round)
        let title = q.practicePaper.map { "過去問　\($0.label)　問\(q.numberForDisplay)" } ?? "問題\(number)"
        let parts = q.text.split(separator: "\n", maxSplits: 1)
        let stem = q.practicePaper != nil && parts.count == 2 && parts[0].contains("公表") ? String(parts[1]) : q.text
        return HStack(spacing: 4) {
            Button {
                if locked { paywall = true; return }
                let exam = ChapterPracticeBank.session(from: source, questions: [q])
                session = PracticeSession(exam: exam, individualNumber: q.practicePaper == nil ? number : q.numberForDisplay)
            } label: {
                VStack(alignment: .leading, spacing: 6) {
                    Text(title).font(.subheadline.bold())
                        .foregroundColor(q.practicePaper == nil ? Theme.fg : Theme.studyKey)
                    if locked {
                        Label("Proで解放", systemImage: "lock.fill").font(.footnote).foregroundColor(Theme.muted)
                    } else {
                        Text(stem.split(whereSeparator: \.isWhitespace).joined(separator: " "))
                            .font(.subheadline).foregroundColor(Theme.fg).lineLimit(2)
                        if attempts.isEmpty {
                            Text("未回答").font(.caption).foregroundColor(Theme.muted)
                        } else {
                            let layout = typeSize > .large ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: 4))
                            layout {
                                ForEach(Array(attempts.enumerated()), id: \.offset) { _, attempt in
                                    PracticeOutcomeBadge(correct: attempt.correct, date: attempt.answeredAt)
                                }
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .multilineTextAlignment(.leading).contentShape(Rectangle())
            }.buttonStyle(.plain)
            if !locked {
                QuestionBookmarkButton(id: QuestionBookmarkID.practice(chapter: source.round, question: q))
            }
        }.padding(.horizontal, 10).padding(.vertical, 12)
    }
}
