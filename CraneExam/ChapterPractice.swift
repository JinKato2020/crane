import Foundation

/// 問題番号は章内で固定する。章別の解答は模試の受験結果とは別に保存する。
struct ChapterPracticeProgress: Codable {
    private var latest: [Int: [Int: Bool]] = [:]

    mutating func record(chapter: Int, question: Int, correct: Bool) {
        latest[chapter, default: [:]][question] = correct
    }

    func unanswered(in chapter: Exam) -> [Question] {
        chapter.questions.filter { latest[chapter.round]?[$0.no] == nil }
    }

    func mistakes(in chapter: Exam) -> [Question] {
        chapter.questions.filter { latest[chapter.round]?[$0.no] == false }
    }
}

enum ChapterPracticeBank {
    static let chapterNumbers = 1...4

    static func resource(_ chapter: Int) -> String { "chapter_practice_\(chapter)" }

    static func chapter(forKey key: String) -> Int? {
        chapterNumbers.first { key == "content/\(resource($0)).json" }
    }

    static func session(from chapter: Exam, questions: [Question]) -> Exam {
        let shuffled = questions.map { question -> Question in
            let order = question.choices.indices.shuffled()
            var copy = question
            copy.choices = order.map { question.choices[$0] }
            copy.choiceRows = question.choiceRows.map { rows in order.map { rows[$0] } }
            copy.answer = order.firstIndex(of: question.answer - 1)! + 1
            return copy
        }
        return Exam(round: chapter.round, title: chapter.title, questions: shuffled)
    }

    static func decode(_ data: Data, chapter number: Int) -> Exam? {
        guard let chapter = try? JSONDecoder().decode(Exam.self, from: data),
              chapter.round == number, !chapter.title.isEmpty, !chapter.questions.isEmpty,
              Set(chapter.questions.map(\.no)).count == chapter.questions.count else { return nil }
        for q in chapter.questions {
            guard q.no > 0, !q.text.isEmpty, !q.explanation.isEmpty,
                  q.choices.count == 5, Set(q.choices).count == 5, !q.choices.contains(""),
                  (1...5).contains(q.answer) else { return nil }
            if q.choiceHeaders != nil || q.choiceRows != nil {
                guard let headers = q.choiceHeaders, !headers.isEmpty, let rows = q.choiceRows,
                      rows.count == 5, rows.allSatisfy({ $0.count == headers.count }) else { return nil }
            }
        }
        return chapter
    }
}
