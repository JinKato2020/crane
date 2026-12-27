import SwiftUI

struct PracticeSession: Identifiable {
    let id = UUID()
    let exam: Exam
    var individualNumber: Int? = nil
    var resume: QuizDraft? = nil
}

struct ChapterPracticeView: View {
    @EnvironmentObject private var store: ExamStore
    @State private var byMonth = false
    @State private var filter: PracticeFilter = .paper
    @State private var session: PracticeSession?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    let earlier = store.paperGroups.earlier
                    Picker("問題の並び方", selection: $byMonth) {
                        Text("章・節別").tag(false)
                        Text("公表年月別").tag(true)
                    }.pickerStyle(.segmented)
                    if byMonth {
                        PaperArchive(exams: earlier)
                    } else {
                        // 旧版の「すべて」で中断した混合セットは、どちらの絞り込みにも属さない。
                        ForEach(store.savedQuizzes.filter { $0.draft.chapter && $0.exam.practiceFilter == nil }) { saved in
                            Button {
                                session = PracticeSession(exam: saved.exam, resume: saved.draft)
                            } label: {
                                Label("第\(saved.draft.round)章（過去問・オリジナル）　\(saved.draft.resumeLabel)",
                                      systemImage: "arrow.clockwise")
                                    .font(.subheadline.bold()).foregroundColor(Theme.studyKey)
                                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            }
                        }
                        PracticeFilterPicker(filter: $filter, questions: store.practiceChapters.flatMap(\.questions))
                        let chapters = store.practiceChapters.map { filter.subset(of: $0) }
                        ForEach(chapters) { chapter in
                            NavigationLink {
                                PracticeSectionsView(chapterID: chapter.round, session: $session, filter: $filter)
                            } label: {
                                chapterCard(chapter)
                            }
                            .buttonStyle(StudyListPressStyle())
                        }
                        if store.practiceChapters.isEmpty {
                            Text("練習問題を読み込めませんでした。設定から教材の更新をお試しください。")
                                .foregroundColor(Theme.muted)
                        }
                    }
                    if !store.wrongs.isEmpty {
                        NavigationLink { PastMistakesView() } label: {
                            Label("過去の誤答・未回答を復習", systemImage: "arrow.counterclockwise")
                                .font(.subheadline.bold()).foregroundColor(Theme.studyKey)
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                    }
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
            Text("\(filter.rawValue) \(total)問")
                .font(.caption).foregroundStyle(Theme.muted)
            if let saved = store.savedQuiz(round: chapter.round, chapter: true, filter: filter) {
                Text("中断中　\(saved.draft.resumeLabel)").font(.footnote.bold()).foregroundColor(Theme.studyKey)
            }
            ProgressView(value: Double(correct), total: Double(max(1, total)))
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
    @Binding var filter: PracticeFilter
    @EnvironmentObject private var store: ExamStore

    var body: some View {
        ScrollView {
            if let chapter = store.practiceChapters.first(where: { $0.round == chapterID }) {
                LazyVStack(alignment: .leading, spacing: 10) {
                    StudyChapterHeading(number: chapterID, title: chapter.title,
                                        tint: Theme.subjectColor(chapter.questions.first?.subject ?? ""))
                    PracticeFilterPicker(filter: $filter, questions: chapter.questions)
                    let subset = filter.subset(of: chapter)
                    if let saved = store.savedQuiz(round: chapter.round, chapter: true, filter: filter) {
                        Button {
                            session = PracticeSession(exam: saved.exam, resume: saved.draft)
                        } label: {
                            Label(saved.draft.resumeLabel, systemImage: "arrow.clockwise")
                                .font(.headline).frame(maxWidth: .infinity, minHeight: 48)
                                .foregroundColor(Theme.studyKey).background(Theme.card2, in: RoundedRectangle(cornerRadius: 12))
                        }
                    }
                    ForEach(ChapterPracticeBank.sections(in: subset, textbook: store.textbook)) { section in
                        NavigationLink {
                            PracticeQuestionsView(chapterID: chapterID, sectionID: section.id, session: $session, filter: $filter)
                        } label: {
                            sectionRow(section)
                        }
                        .buttonStyle(StudyListPressStyle())
                        .disabled(section.questions.isEmpty)
                    }
                    if subset.questions.isEmpty {
                        Text("この章には「\(filter.rawValue)」の問題がありません。")
                            .font(.subheadline).foregroundColor(Theme.muted)
                    } else if store.savedQuiz(round: chapter.round, chapter: true, filter: filter) == nil {
                        PracticeActions(source: chapter, questions: subset.questions, session: $session)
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
                            tint: Theme.subjectColor(subject ?? "")) {
            Text(section.questions.isEmpty ? "\(filter.rawValue)なし" : "回答済み \(answered) / \(section.questions.count)問")
                .font(.caption).foregroundStyle(Theme.muted)
        }
    }

}

private struct PracticeQuestionsView: View {
    let chapterID: Int
    let sectionID: String
    @Binding var session: PracticeSession?
    @Binding var filter: PracticeFilter
    @EnvironmentObject private var store: ExamStore

    var body: some View {
        Group {
            if let chapter = store.practiceChapters.first(where: { $0.round == chapterID }),
               let section = ChapterPracticeBank.sections(in: chapter, textbook: store.textbook).first(where: { $0.id == sectionID }) {
                PracticeQuestionList(source: chapter, section: section, session: $session, filter: $filter)
            } else {
                Text("この節の問題は現在ありません。")
                    .font(.subheadline).foregroundColor(Theme.muted).padding(16)
            }
        }
        .navigationTitle("問題一覧").navigationBarTitleDisplayMode(.inline)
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
    @EnvironmentObject private var purchases: PurchaseStore

    init(selection: PracticeSession, returnTitle: String = "問題一覧") {
        _run = State(initialValue: selection)
        self.returnTitle = returnTitle
    }

    var body: some View {
        if run.exam.requiresPracticePro && !purchases.isPro {
            PaywallView()
        } else {
            NavigationStack {
                QuizView(exam: run.exam, mode: .chapter, timeLimitEnabled: false,
                         individualQuestionNumber: run.individualNumber, individualReturnTitle: returnTitle, resume: run.resume) { mistakes in
                    let retry = ChapterPracticeBank.session(from: run.exam, questions: mistakes)
                    run = PracticeSession(exam: retry)
                }.id(run.id)
            }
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
                Text(exam.practiceTitle).font(.headline).foregroundColor(Theme.fg)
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
