import SwiftUI

struct PracticeSession: Identifiable {
    let id = UUID()
    let exam: Exam
    var individualNumber: Int? = nil
    var resume: QuizDraft? = nil
}

struct ChapterPracticeView: View {
    @EnvironmentObject private var store: ExamStore
    @Environment(\.dismiss) private var dismiss
    @State private var session: PracticeSession?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("章ごとに練習できます。1問ごとに解説と教材を確認しましょう。")
                        .font(.subheadline).foregroundColor(Theme.muted)
                    ForEach(store.practiceChapters) { chapter in
                        NavigationLink {
                            PracticeSectionsView(chapterID: chapter.round, session: $session)
                        } label: {
                            chapterCard(chapter)
                        }
                        .buttonStyle(StudyListPressStyle())
                    }
                    if store.practiceChapters.isEmpty {
                        Text("練習問題を読み込めませんでした。設定から教材の更新をお試しください。")
                            .foregroundColor(Theme.muted)
                    }
                    let earlier = store.paperGroups.earlier
                    if !earlier.isEmpty || !store.wrongs.isEmpty {
                        SectionHead(title: "過去問の練習").padding(.top, 10)
                    }
                    if !store.wrongs.isEmpty {
                        NavigationLink { PastMistakesView() } label: {
                            Label("過去の誤答・未回答を復習", systemImage: "arrow.counterclockwise")
                                .font(.subheadline.bold()).foregroundColor(Theme.studyKey)
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                    }
                    if !earlier.isEmpty { PaperArchive(exams: earlier) }
                    if !store.retiredExamsWithResults.isEmpty {
                        DisclosureGroup("旧版の受験記録") {
                            ForEach(store.retiredExamsWithResults) { exam in
                                if let result = store.latestResult(round: exam.round) {
                                    NavigationLink("第\(exam.round)回 · \(result.examScore)点") {
                                        ResultView(exam: exam, result: result)
                                    }
                                    .frame(minHeight: 44)
                                }
                            }
                        }
                        .padding(.top, 8)
                    }
                }
                .padding(16)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("練習問題")
            .navigationBarTitleDisplayMode(.inline)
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
        return StudyListRow(number: chapter.round, title: chapter.title,
                            tint: Theme.subjectColor(subject ?? ""), isChapter: true) {
            if let saved = store.savedQuiz(round: chapter.round, chapter: true) {
                Text("中断中　\(saved.draft.resumeLabel)").font(.footnote.bold()).foregroundColor(Theme.studyKey)
            }
            ProgressView(value: Double(correct), total: Double(total))
                .tint(Theme.good).accessibilityLabel("直近の解答で正解した問題")
            Text("正解 \(correct)問　要復習 \(mistakes.count)問　未回答 \(unanswered.count)問")
                .font(.caption).foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct PracticeSectionsView: View {
    let chapterID: Int
    @Binding var session: PracticeSession?
    @EnvironmentObject private var store: ExamStore

    var body: some View {
        ScrollView {
            if let chapter = store.practiceChapters.first(where: { $0.round == chapterID }) {
                LazyVStack(alignment: .leading, spacing: 10) {
                    StudyChapterHeading(number: chapterID, title: chapter.title,
                                        tint: Theme.subjectColor(chapter.questions.first?.subject ?? ""))
                    if let saved = store.savedQuiz(round: chapter.round, chapter: true) {
                        Button {
                            session = PracticeSession(exam: saved.exam, resume: saved.draft)
                        } label: {
                            Label(saved.draft.resumeLabel, systemImage: "arrow.clockwise")
                                .font(.headline).frame(maxWidth: .infinity, minHeight: 48)
                                .foregroundColor(Theme.studyKey).background(Theme.card2, in: RoundedRectangle(cornerRadius: 12))
                        }
                    }
                    ForEach(ChapterPracticeBank.sections(in: chapter, textbook: store.textbook)) { section in
                        if section.questions.isEmpty {
                            sectionRow(section)
                        } else {
                            NavigationLink {
                                PracticeQuestionsView(chapterID: chapterID, sectionID: section.id, session: $session)
                            } label: {
                                sectionRow(section)
                            }
                            .buttonStyle(StudyListPressStyle())
                        }
                    }
                    if store.savedQuiz(round: chapter.round, chapter: true) == nil {
                        batchActions(chapter)
                    }
                }
                .padding(16)
            }
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("第\(chapterID)章")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func sectionRow(_ section: PracticeSection) -> some View {
        let answered = section.questions.filter {
            !store.practiceProgress.history(chapter: chapterID, question: $0.no).isEmpty
        }.count
        let subject = store.practiceChapters.first { $0.round == chapterID }?.questions.first?.subject
        return StudyListRow(number: section.ordinal, title: section.title,
                            tint: Theme.subjectColor(subject ?? ""),
                            accessory: section.questions.isEmpty ? nil : "chevron.right") {
            Text(section.questions.isEmpty ? "問題なし" : "全\(section.questions.count)問 · 回答済み \(answered)問")
                .font(.caption).foregroundStyle(Theme.muted)
        }
    }

    private func batchActions(_ chapter: Exam) -> some View {
        let unanswered = store.practiceProgress.unanswered(in: chapter)
        let mistakes = store.practiceProgress.mistakes(in: chapter)
        let pendingLabel = unanswered.isEmpty ? "もう一度全\(chapter.questions.count)問を解く" : "未回答の\(unanswered.count)問を解く"
        return Card {
            VStack(spacing: 8) {
                Button {
                    start(chapter, questions: unanswered.isEmpty ? chapter.questions : unanswered)
                } label: {
                    Text(unanswered.count == chapter.questions.count ? "章の全\(chapter.questions.count)問を解く" : pendingLabel)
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
        session = PracticeSession(exam: ChapterPracticeBank.session(from: chapter, questions: questions))
    }
}

private struct PracticeQuestionsView: View {
    let chapterID: Int
    let sectionID: String
    @Binding var session: PracticeSession?
    @EnvironmentObject private var store: ExamStore

    var body: some View {
        ScrollView {
            if let chapter = store.practiceChapters.first(where: { $0.round == chapterID }),
               let section = ChapterPracticeBank.sections(in: chapter, textbook: store.textbook).first(where: { $0.id == sectionID }) {
                VStack(alignment: .leading, spacing: 12) {
                    if let ordinal = section.ordinal {
                        Text("第\(chapterID)章 · 第\(ordinal)節")
                            .font(.caption.bold()).foregroundColor(Theme.accent2)
                    }
                    Text(section.title)
                        .font(.title2.bold()).foregroundColor(Theme.fg)
                        .accessibilityAddTraits(.isHeader)
                    Text("全\(section.questions.count)問")
                        .font(.caption).foregroundColor(Theme.muted)
                    LazyVStack(spacing: 0) {
                        ForEach(Array(section.questions.enumerated()), id: \.element.no) { index, question in
                            if index > 0 { Divider() }
                            ZStack(alignment: .bottomTrailing) {
                                Button {
                                    let exam = ChapterPracticeBank.session(from: chapter, questions: [question])
                                    session = PracticeSession(exam: exam, individualNumber: index + 1)
                                } label: {
                                    questionRow(question, number: index + 1)
                                }
                                .buttonStyle(.plain)
                                QuestionBookmarkButton(id: QuestionBookmarkID.practice(chapter: chapterID, question: question))
                            }
                        }
                    }
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.line))
                }
                .padding(12)
            } else {
                Text("この節の問題は現在ありません。")
                    .font(.subheadline).foregroundColor(Theme.muted).padding(16)
            }
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("問題一覧")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func questionRow(_ question: Question, number: Int) -> some View {
        let history = store.practiceProgress.history(chapter: chapterID, question: question.no)
        let label = Text("問題\(number)").font(.subheadline.bold()).foregroundColor(Theme.fg)
        return VStack(alignment: .leading, spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 5) {
                    label
                    historyLabels(history)
                }
                .fixedSize(horizontal: true, vertical: false)
                VStack(alignment: .leading, spacing: 4) {
                    label
                    historyLabels(history)
                }
            }
            Text(question.text.split(whereSeparator: \.isWhitespace).joined(separator: " "))
                .font(.subheadline).foregroundColor(Theme.muted)
                .lineLimit(1)
                .frame(minHeight: 44, alignment: .leading)
                .padding(.trailing, 44)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 9)
        .padding(.top, 11)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private func historyLabels(_ history: [PracticeAttempt]) -> some View {
        if history.isEmpty {
            Text("未回答").font(.caption).foregroundColor(Theme.muted)
        } else {
            HStack(spacing: 4) {
                ForEach(Array(history.enumerated()), id: \.offset) { _, attempt in
                    PracticeOutcomeBadge(correct: attempt.correct, date: attempt.answeredAt)
                }
            }
        }
    }
}

struct PracticeOutcomeBadge: View {
    let correct: Bool
    var date: Date? = nil

    var body: some View {
        HStack(spacing: 2) {
            Text(correct ? "◯正解" : "×不正解")
            if let date {
                Text(date, format: .dateTime.year().month(.twoDigits).day(.twoDigits).locale(Locale(identifier: "ja_JP")))
                    .monospacedDigit()
            }
        }
        .font(.caption2.weight(.semibold))
        .foregroundColor(correct ? Theme.practiceCorrectText : Theme.practiceIncorrectText)
        .padding(.horizontal, 4)
        .padding(.vertical, 3)
        .background(correct ? Theme.practiceCorrectFill : Theme.practiceIncorrectFill, in: RoundedRectangle(cornerRadius: 5))
        .accessibilityElement(children: .combine)
    }
}

struct PracticeSessionView: View {
    @State private var run: PracticeSession
    let returnTitle: String

    init(selection: PracticeSession, returnTitle: String = "問題一覧") {
        _run = State(initialValue: selection)
        self.returnTitle = returnTitle
    }

    var body: some View {
        NavigationStack {
            QuizView(exam: run.exam, mode: .chapter, timeLimitEnabled: false,
                     individualQuestionNumber: run.individualNumber, individualReturnTitle: returnTitle, resume: run.resume) { mistakes in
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
                Button("完了") { dismiss() }
                    .frame(minHeight: 44).foregroundColor(Theme.accent2)
            }
            .frame(maxWidth: .infinity).padding(20)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("今回の結果").navigationBarTitleDisplayMode(.inline)
    }
}
