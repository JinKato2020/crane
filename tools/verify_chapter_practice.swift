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
                for ref in q.textbookReferences {
                    precondition(sections.contains { section in
                        section.id == ref.section && section.blocks.contains { $0.id == ref.blockID }
                    })
                }
            }
            for _ in 0..<10 {
                let session = ChapterPracticeBank.session(from: chapter, questions: chapter.questions)
                for (q, original) in zip(session.questions, chapter.questions) {
                    precondition(q.no == original.no && Set(q.choices) == Set(original.choices))
                    precondition(q.choices[q.answer - 1] == original.choices[original.answer - 1])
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
