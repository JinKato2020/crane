import Foundation

@main
struct VerifyQuizDrafts {
    static func main() throws {
        let root = URL(fileURLWithPath: CommandLine.arguments[1])
        let decoder = JSONDecoder()
        let encoder = JSONEncoder()
        let papers = try decoder.decode([Exam].self, from: Data(contentsOf: root.appendingPathComponent("exams.json")))
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let later = start.addingTimeInterval(Double(CraneExamFormat.durationSeconds))
        for exam in papers {
            var draft = QuizDraft(exam: exam, chapterSource: nil, limited: true, now: start)
            let a = exam.questions[0]
            let b = exam.questions[1]
            draft.index = 17
            draft.answers = Dictionary(uniqueKeysWithValues: exam.questions.map { ($0.no, $0.answer - 1) })
            draft.answers[a.no] = a.answer % a.choices.count
            draft.answers[b.no] = nil
            let saved = try decoder.decode(QuizDraft.self, from: encoder.encode(draft))
            precondition(saved.restore(from: exam) != nil && saved.index == 17 && saved.answers == draft.answers)
            precondition(saved.clock(at: later).hasExpired(at: later))
            let (first, mistakes) = saved.result(for: exam, at: later, seconds: CraneExamFormat.durationSeconds)
            let record = try decoder.decode(ExamResult.self, from: encoder.encode(first))
            precondition(record.attemptID == saved.id && record.correct == exam.questions.count - 2)
            let review = AttemptReview(result: record, exam: exam)!
            precondition(review.wrong.map(\.no) == [a.no] && review.skipped.map(\.no) == [b.no])
            precondition(mistakes.map(\.no) == [a.no, b.no])
            var second = QuizDraft(exam: exam, chapterSource: nil, limited: false, now: later)
            second.answers = Dictionary(uniqueKeysWithValues: exam.questions.map { ($0.no, $0.answer - 1) })
            let (perfect, _) = second.result(for: exam, at: later, seconds: 120)
            let retake = AttemptReview(result: perfect, exam: exam)!
            precondition(perfect.attemptID != first.attemptID && perfect.examScore == 100)
            precondition(retake.wrong.isEmpty && retake.skipped.isEmpty)
            var changed = exam.questions
            changed[0].choices.swapAt(0, 1)
            let replacement = Exam(round: exam.round, title: exam.title, questions: changed)
            precondition(saved.restore(from: replacement) == nil)
            precondition(AttemptReview(result: record, exam: replacement) == nil)
            let legacy = MockExamScore(exam: exam, answers: [:], elapsed: 1).result
            let oldRecord = try decoder.decode(ExamResult.self, from: encoder.encode(legacy))
            precondition(AttemptReview(result: oldRecord, exam: exam) == nil)
        }

        for chapter in 1...4 {
            let url = root.appendingPathComponent("chapter_practice_\(chapter).json")
            let bank = try decoder.decode(Exam.self, from: Data(contentsOf: url))
            let run = ChapterPracticeBank.session(from: bank, questions: Array(bank.questions.reversed()))
            var draft = QuizDraft(exam: run, chapterSource: bank, limited: false, now: start)
            draft.answers[run.questions[0].no] = 0
            draft.pending[run.questions[1].no] = 3
            draft.index = 1
            draft.elapsed = 71
            let saved = try decoder.decode(QuizDraft.self, from: encoder.encode(draft))
            let restored = saved.restore(from: bank)!
            precondition(saved.clock(at: later).elapsedSeconds(at: later) == 71)
            precondition(saved.pending == draft.pending && saved.answers == draft.answers)
            precondition(restored.questions.map(\.choices) == run.questions.map(\.choices))
            precondition(restored.questions.map(\.choiceRows) == run.questions.map(\.choiceRows))
            precondition(restored.questions.map(\.answer) == run.questions.map(\.answer))
            precondition(restored.questions.map(\.studyExplanation) == run.questions.map(\.studyExplanation))
            let marks = Array("①②③④⑤")
            for q in restored.questions {
                let parts = q.studyExplanation.components(separatedBy: Question.explanationDivider)
                precondition(parts.count == 2 && parts[0].hasPrefix("答え　\(marks[q.answer - 1])　"))
                if let choices = q.studyGuide?.choices {
                    let lines = parts[1].components(separatedBy: "\n")
                    precondition(lines.count == q.choices.count)
                    for (i, choice) in q.choices.enumerated() {
                        let item = choices[choice]!
                        if q.choiceRows != nil {
                            precondition((q.incorrectCells(at: i) == nil) == item.valid)
                        }
                        let verdict = item.valid ? "○" : "×"
                        precondition(lines[i] == "\(marks[i]) \(verdict)　\(item.reason ?? choice)")
                    }
                }
            }
            draft.index = -1
            precondition(draft.restore(from: bank) == nil)
        }
        try verifyLibrary(root: root, papers: papers)
        print("PASS: quiz drafts, timer, question changes, legacy results and isolated retakes")
    }

    static func verifyLibrary(root: URL, papers: [Exam]) throws {
        let groups = PastPaperGroups(papers)
        guard groups.earlier.allSatisfy({ $0.publishedYM != nil }) else { return }
        let originals = try (1...4).map { n in
            try JSONDecoder().decode(Exam.self, from: Data(contentsOf: root.appendingPathComponent("chapter_practice_\(n).json")))
        }
        let book = try JSONDecoder().decode(Textbook.self, from: Data(contentsOf: root.appendingPathComponent("textbook.json")))
        let library = PracticeLibrary(originals: originals, earlier: groups.earlier)
        let preview = StudyPreview(groups: groups, originals: originals)
        let expectedRounds = Set([groups.recent.first?.round, groups.earlier.first?.round].compactMap { $0 })
        precondition(preview.paperRounds == expectedRounds && expectedRounds.count == 2)
        let selected = book.chapters.flatMap(\.sections).filter { StudyPreview.sectionIDs.contains($0.id) }
        precondition(selected.count == 8)
        for chapter in book.chapters {
            precondition(chapter.sections.filter { StudyPreview.sectionIDs.contains($0.id) }.count == 2)
        }
        let recent = Set(groups.recent.flatMap { $0.questions.map(\.no) })
        let expected = groups.earlier.flatMap { $0.questions.map(\.no) }.sorted()
        let all = library.chapters.flatMap(\.questions)
        precondition(all.filter(PracticeFilter.original.includes).count == originals.flatMap(\.questions).count)
        precondition(all.filter(PracticeFilter.paper.includes).map(\.no).sorted() == expected)
        precondition(library.papers.flatMap { $0.questions.map(\.no) }.sorted() == expected)
        precondition(library.papers.map(\.round) == groups.earlier.compactMap(\.publishedYM))
        precondition(PracticeFilter.allCases == [.paper, .original])
        for chapter in library.chapters {
            let paper = PracticeFilter.paper.subset(of: chapter)
            let original = PracticeFilter.original.subset(of: chapter)
            let samples = original.questions.filter { preview.includes($0, chapter: chapter.round) }
            precondition(samples.count == 20)
            precondition(!preview.includes(session: original))
            let trial = ChapterPracticeBank.session(from: chapter, questions: samples)
            precondition(preview.includes(session: trial))
            let saved = QuizDraft(exam: trial, chapterSource: chapter, limited: false, now: Date())
            guard let restored = saved.restore(from: chapter) else { preconditionFailure("preview restore") }
            precondition(preview.includes(session: restored))
            precondition(paper.questions.filter { preview.includes($0, chapter: chapter.round) }.count == 10)
            precondition(paper.questions.count + original.questions.count == chapter.questions.count)
            precondition(paper.practiceFilter == .paper && original.practiceFilter == .original)
            precondition(chapter.practiceFilter == nil)
            for q in paper.questions { precondition(q.studyExplanation == q.explanation) }
            let sections = ChapterPracticeBank.sections(in: chapter, textbook: book)
            precondition(sections.flatMap { $0.questions.map(\.no) }.sorted() == chapter.questions.map(\.no).sorted())
            for section in sections {
                let dated = section.questions.filter(PracticeFilter.paper.includes)
                let months = dated.compactMap { $0.practicePaper?.month }
                precondition(months == months.sorted(by: >))
                for q in dated {
                    precondition(!recent.contains(q.no) && q.textbookReferences.first?.section == section.id)
                    precondition(q.practicePaper?.chapter == chapter.round)
                }
            }
        }
        for (source, paper) in zip(groups.earlier, library.papers) {
            let session = ChapterPracticeBank.session(from: paper, questions: paper.questions)
            precondition(preview.includes(session: session) == (source.round == groups.earlier.first?.round))
            precondition(session.questions.map(\.choices) == source.questions.map(\.choices))
            let draft = QuizDraft(exam: session, chapterSource: paper, limited: false, now: Date())
            precondition(draft.restore(from: paper)?.questions.count == source.questions.count)
            var progress = ChapterPracticeProgress()
            for q in paper.questions {
                let chapter = q.practicePaper!.chapter
                let bookmark = QuestionBookmarkID.practice(chapter: chapter, question: q)
                precondition(bookmark == QuestionBookmarkID.mock(round: source.round, question: q.no))
                progress.record(chapter: chapter, question: q.no, correct: false)
                precondition(progress.mistakes(in: library.chapters[chapter - 1]).contains { $0.no == q.no })
                precondition(progress.mistakes(in: paper).contains { $0.no == q.no })
                progress.record(chapter: chapter, question: q.no, correct: true)
            }
            precondition(progress.unanswered(in: paper).isEmpty && progress.mistakes(in: paper).isEmpty)
            var full = QuizDraft(exam: source, chapterSource: nil, limited: false, now: Date())
            full.recordAsPractice = true
            full.answers = Dictionary(uniqueKeysWithValues: source.questions.map { ($0.no, $0.answer - 1) })
            let (result, _) = full.result(for: source, at: Date(), seconds: 60)
            let stats = LearningAccuracy.series(mocks: [result], practiceByChapter: progress.answerCounts())
            precondition(stats?.compactMap { $0.pct } == [50, 50, 50, 50])
            full.recordAsPractice = nil
            let (old, _) = full.result(for: source, at: Date(), seconds: 60)
            var legacy = ChapterPracticeProgress()
            legacy.includeHistory(from: old, paper: paper)
            legacy.includeHistory(from: old, paper: paper)
            precondition(legacy.answerCounts().isEmpty && legacy.unanswered(in: paper).isEmpty)
            precondition(legacy.history(chapter: 1, question: paper.questions[0].no).count == 1)
        }
    }
}
