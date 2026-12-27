import Foundation

@main
struct VerifyChapterPractice {
    static func main() throws {
        let root = URL(fileURLWithPath: CommandLine.arguments[1])
        let chapters = try ChapterPracticeBank.chapterNumbers.map { number -> Exam in
            let name = ChapterPracticeBank.resource(number)
            let data = try Data(contentsOf: root.appendingPathComponent(name + ".json"))
            precondition(ChapterPracticeBank.chapter(forKey: "content/\(name).json") == number)
            guard let bank = ChapterPracticeBank.decode(data, chapter: number) else { fatalError("Invalid chapter \(number)") }
            precondition(ChapterPracticeBank.decode(data, chapter: number + 1) == nil)
            return bank
        }
        let book = try JSONDecoder().decode(Textbook.self, from: Data(contentsOf: root.appendingPathComponent("textbook.json")))
        let mock = try JSONDecoder().decode([Exam].self, from: Data(contentsOf: root.appendingPathComponent("exams.json")))
        let retired = try JSONDecoder().decode([Exam].self, from: Data(contentsOf: root.appendingPathComponent("retired_exams.json")))
        let allPracticeIDs = chapters.flatMap { chapter in
            chapter.questions.map { QuestionBookmarkID.practice(chapter: chapter.round, question: $0) }
        }
        let activeMockIDs = mock.flatMap { exam in
            exam.questions.map { QuestionBookmarkID.mock(round: exam.round, question: $0.no) }
        }
        let retiredMockIDs = retired.flatMap { exam in
            exam.questions.map { QuestionBookmarkID.mock(round: exam.round, question: $0.no) }
        }
        let practiceIDSet = Set(allPracticeIDs)
        precondition(practiceIDSet.count == allPracticeIDs.count)
        precondition(practiceIDSet.isDisjoint(with: activeMockIDs))
        let transferred = chapters.flatMap { chapter in
            chapter.questions.filter { $0.sourceMock != nil }.map { QuestionBookmarkID.practice(chapter: chapter.round, question: $0) }
        }
        precondition(Set(transferred).isSubset(of: Set(retiredMockIDs)))
        let preserved = chapters[0].questions.first { $0.sourceMock != nil }!
        let oldKey = QuestionBookmarkID.practice(chapter: 1, question: preserved)
        let practiceKey = QuestionBookmarkID.practice(chapter: 1, question: chapters[0].questions[0])
        let marked = ChapterPracticeBank.bookmarkedQuestions(in: chapters, textbook: book, keys: [oldKey, practiceKey])
        precondition(Set(marked.map(\.id)) == [oldKey, practiceKey])
        precondition(marked.first { $0.id == oldKey }?.chapter.round == 1)
        for item in marked {
            let sections = ChapterPracticeBank.sections(in: item.chapter, textbook: book)
            let section = sections.first { $0.ordinal == item.sectionOrdinal }
            precondition(section?.questions[item.number - 1].no == item.question.no)
        }
        let legacy = Data(#"{"latest":{"1":{"1":false,"2":true}}}"#.utf8)
        var migrated = try JSONDecoder().decode(ChapterPracticeProgress.self, from: legacy)
        precondition(migrated.history(chapter: 1, question: 1) == [PracticeAttempt(correct: false, answeredAt: nil)])
        precondition(migrated.history(chapter: 1, question: 2) == [PracticeAttempt(correct: true, answeredAt: nil)])
        precondition(migrated.history(chapter: 2, question: 1).isEmpty)
        let firstDate = Date(timeIntervalSince1970: 1_790_000_000)
        let secondDate = firstDate.addingTimeInterval(60)
        migrated.record(chapter: 1, question: 1, correct: true, at: firstDate)
        precondition(migrated.history(chapter: 1, question: 1).map(\.answeredAt) == [firstDate, nil])
        migrated.record(chapter: 1, question: 1, correct: false, at: secondDate)
        let restored = try JSONDecoder().decode(ChapterPracticeProgress.self, from: JSONEncoder().encode(migrated))
        precondition(restored.history(chapter: 1, question: 1) == [
            PracticeAttempt(correct: false, answeredAt: secondDate),
            PracticeAttempt(correct: true, answeredAt: firstDate)
        ])
        precondition(restored.answerCounts()[1] == PracticeAnswerCount(correct: 2, total: 4))
        precondition(restored.answerCounts(through: firstDate)[1] == PracticeAnswerCount(correct: 1, total: 2))

        var radarProgress = ChapterPracticeProgress()
        let earlyDay = Date(timeIntervalSince1970: 1_790_000_000)
        let laterDay = earlyDay.addingTimeInterval(172_800)
        radarProgress.record(chapter: 2, question: 1, correct: false, at: earlyDay)
        radarProgress.record(chapter: 2, question: 1, correct: true, at: laterDay)
        radarProgress.record(chapter: 2, question: 1, correct: true, at: laterDay)
        precondition(radarProgress.history(chapter: 2, question: 1).count == 2)
        precondition(radarProgress.answerCounts()[2] == PracticeAnswerCount(correct: 2, total: 3))
        let practiceOnly = LearningAccuracy.series(mocks: [], practiceByChapter: radarProgress.answerCounts())
        precondition(practiceOnly?.count == 4 && practiceOnly?.compactMap { $0.pct } == [67])
        let earlier = LearningAccuracy.series(mocks: [], practiceByChapter: radarProgress.answerCounts(through: earlyDay))
        precondition(earlier?.compactMap { $0.pct } == [0])
        let mockResult = ExamResult(round: 1, date: laterDay, correct: 3, total: 7,
                                    perSubject: ["関係法令": [3, 7]], elapsed: 60)
        let combined = LearningAccuracy.series(mocks: [mockResult], practiceByChapter: radarProgress.answerCounts())
        precondition(combined?.compactMap { $0.pct } == [50])
        precondition(LearningAccuracy.series(mocks: [], practiceByChapter: [:]) == nil)
        var stems = Set(mock.flatMap { $0.questions.map(\.text) })
        var progress = ChapterPracticeProgress()
        for chapter in chapters {
            let sections = book.chapters.first { $0.id == chapter.round }!.sections
            let practiceSections = ChapterPracticeBank.sections(in: chapter, textbook: book)
            precondition(practiceSections.map(\.id) == sections.map(\.id))
            precondition(practiceSections.compactMap(\.ordinal) == Array(1...sections.count))
            precondition(practiceSections.flatMap(\.questions).map(\.no).sorted() == chapter.questions.map(\.no).sorted())
            for section in practiceSections {
                precondition(section.questions.allSatisfy { $0.textbookReferences.first?.section == section.id })
                precondition(section.questions.map(\.no) == section.questions.map(\.no).sorted())
            }
            let fallback = ChapterPracticeBank.sections(in: chapter, textbook: nil)
            precondition(fallback.count == 1 && fallback[0].ordinal == nil)
            precondition(fallback[0].questions.count == chapter.questions.count)
            precondition(chapter.questions.count >= 10 && progress.unanswered(in: chapter).count == chapter.questions.count)
            for q in chapter.questions {
                precondition(stems.insert(q.text).inserted && Set(q.choices).count == 5)
                precondition(!q.explanation.isEmpty && !q.textbookReferences.isEmpty)
                precondition(sections.contains { $0.id == q.textbookReferences.first?.section })
                for ref in q.textbookReferences {
                    precondition(book.chapters.flatMap(\.sections).contains { section in
                        section.id == ref.section && section.blocks.contains { $0.id == ref.blockID }
                    })
                }
            }
            for _ in 0..<10 {
                let session = ChapterPracticeBank.session(from: chapter, questions: chapter.questions)
                for (q, original) in zip(session.questions, chapter.questions) {
                    precondition(q.no == original.no && Set(q.choices) == Set(original.choices))
                    precondition(q.choices[q.answer - 1] == original.choices[original.answer - 1])
                    if original.sourceMock != nil {
                        precondition(q.choices == original.choices && q.answer == original.answer)
                    }
                    if let rows = q.choiceRows {
                        for (cell, text) in zip(rows, q.choices) {
                            precondition(cell == original.choiceRows![original.choices.firstIndex(of: text)!])
                        }
                    }
                }
            }
            let first = chapter.questions[0]
            progress.record(chapter: chapter.round, question: first.no, correct: false)
            precondition(progress.unanswered(in: chapter).count == chapter.questions.count - 1)
            precondition(progress.mistakes(in: chapter).map(\.no) == [first.no])
            let serialized = try JSONEncoder().encode(progress)
            progress = try JSONDecoder().decode(ChapterPracticeProgress.self, from: serialized)
            precondition(progress.mistakes(in: chapter).count == 1)
            progress.record(chapter: chapter.round, question: first.no, correct: true)
            precondition(progress.mistakes(in: chapter).isEmpty)
            // An OTA may reorder existing IDs and add a nonconsecutive question.
            var raw = try JSONSerialization.jsonObject(with: JSONEncoder().encode(chapter)) as! [String: Any]
            var rows = Array((raw["questions"] as! [[String: Any]]).reversed())
            var new = rows[0]
            let newID = chapter.questions.map(\.no).max()! + 7
            new["no"] = newID
            rows.insert(new, at: 0)
            raw["questions"] = rows
            let expandedData = try JSONSerialization.data(withJSONObject: raw)
            guard let expanded = ChapterPracticeBank.decode(expandedData, chapter: chapter.round) else { fatalError("OTA expansion") }
            let pending = progress.unanswered(in: expanded).map(\.no)
            precondition(pending.contains(newID) && !pending.contains(first.no) && pending.count == chapter.questions.count)
            raw["questions"] = rows + [new]
            let invalidData = try JSONSerialization.data(withJSONObject: raw)
            precondition(ChapterPracticeBank.decode(invalidData, chapter: chapter.round) == nil)
        }
        print("PASS: chapter practice questions, references, shuffled answers and saved progress")
    }
}
