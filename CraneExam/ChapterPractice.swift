import Foundation

struct PracticeAttempt: Codable, Equatable {
    let correct: Bool
    let answeredAt: Date?
}

/// 問題番号は章内で固定する。章別の解答は模試の受験結果とは別に保存する。
struct ChapterPracticeProgress: Codable {
    private var attempts: [Int: [Int: [PracticeAttempt]]] = [:]

    private enum CodingKeys: String, CodingKey { case attempts, latest }

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let saved = try container.decodeIfPresent([Int: [Int: [PracticeAttempt]]].self, forKey: .attempts) {
            attempts = saved
        } else if let legacy = try container.decodeIfPresent([Int: [Int: Bool]].self, forKey: .latest) {
            attempts = legacy.mapValues { chapter in
                chapter.mapValues { [PracticeAttempt(correct: $0, answeredAt: nil)] }
            }
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(attempts, forKey: .attempts)
    }

    func history(chapter: Int, question: Int) -> [PracticeAttempt] {
        attempts[chapter]?[question] ?? []
    }

    mutating func record(chapter: Int, question: Int, correct: Bool, at date: Date = Date()) {
        let attempt = PracticeAttempt(correct: correct, answeredAt: date)
        let current = history(chapter: chapter, question: question)
        attempts[chapter, default: [:]][question] = [attempt] + Array(current.prefix(1))
    }

    func unanswered(in chapter: Exam) -> [Question] {
        chapter.questions.filter { history(chapter: chapter.round, question: $0.no).isEmpty }
    }

    func mistakes(in chapter: Exam) -> [Question] {
        chapter.questions.filter { history(chapter: chapter.round, question: $0.no).first?.correct == false }
    }
}

struct PracticeSection: Identifiable {
    let id: String
    let ordinal: Int?
    let title: String
    let questions: [Question]
}

enum ChapterPracticeBank {
    static let chapterNumbers = 1...4

    static func resource(_ chapter: Int) -> String { "chapter_practice_\(chapter)" }

    static func chapter(forKey key: String) -> Int? {
        chapterNumbers.first { key == "content/\(resource($0)).json" }
    }

    static func sections(in chapter: Exam, textbook: Textbook?) -> [PracticeSection] {
        let sections = textbook?.chapters.first { $0.id == chapter.round }?.sections ?? []
        let sectionIDs = Set(sections.map(\.id))
        let unassigned = "_unassigned"
        // The first usable link is the main topic. Secondary links stay available in the explanation.
        let grouped = Dictionary(grouping: chapter.questions.sorted { $0.no < $1.no }) { question in
            question.textbookReferences.first { sectionIDs.contains($0.section) }?.section ?? unassigned
        }
        var result = sections.enumerated().map { index, section in
            PracticeSection(id: section.id, ordinal: index + 1, title: section.title, questions: grouped[section.id] ?? [])
        }
        if let questions = grouped[unassigned] {
            result.append(PracticeSection(id: unassigned, ordinal: nil, title: "その他の問題", questions: questions))
        }
        return result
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
