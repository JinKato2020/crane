import Foundation

struct PracticeAttempt: Codable, Equatable {
    let correct: Bool
    let answeredAt: Date?
}

struct PracticeAnswerCount: Codable, Equatable {
    var correct = 0
    var total = 0

    mutating func add(_ answer: Bool) {
        total += 1
        if answer { correct += 1 }
    }
}

/// 問題番号は章内で固定する。章別の解答は模試の受験結果とは別に保存する。
struct ChapterPracticeProgress: Codable {
    private var attempts: [Int: [Int: [PracticeAttempt]]] = [:]
    private var dailyCounts: [String: [Int: PracticeAnswerCount]] = [:]
    private var undatedCounts: [Int: PracticeAnswerCount] = [:]

    private enum CodingKeys: String, CodingKey { case attempts, latest, dailyCounts, undatedCounts }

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
        if let savedCounts = try container.decodeIfPresent([String: [Int: PracticeAnswerCount]].self, forKey: .dailyCounts) {
            dailyCounts = savedCounts
            undatedCounts = try container.decodeIfPresent([Int: PracticeAnswerCount].self, forKey: .undatedCounts) ?? [:]
        } else {
            for (chapter, questions) in attempts {
                for history in questions.values {
                    for answer in history {
                        if let date = answer.answeredAt {
                            addToDay(chapter: chapter, correct: answer.correct, at: date)
                        } else {
                            undatedCounts[chapter, default: PracticeAnswerCount()].add(answer.correct)
                        }
                    }
                }
            }
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(attempts, forKey: .attempts)
        try container.encode(dailyCounts, forKey: .dailyCounts)
        try container.encode(undatedCounts, forKey: .undatedCounts)
    }

    func history(chapter: Int, question: Int) -> [PracticeAttempt] {
        attempts[chapter]?[question] ?? []
    }

    mutating func record(chapter: Int, question: Int, correct: Bool, at date: Date = Date()) {
        let attempt = PracticeAttempt(correct: correct, answeredAt: date)
        let current = history(chapter: chapter, question: question)
        attempts[chapter, default: [:]][question] = [attempt] + Array(current.prefix(1))
        addToDay(chapter: chapter, correct: correct, at: date)
    }

    private mutating func addToDay(chapter: Int, correct: Bool, at date: Date) {
        dailyCounts[Self.dayKey(date), default: [:]][chapter, default: PracticeAnswerCount()].add(correct)
    }

    private static func dayKey(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        formatter.timeZone = .current
        return formatter.string(from: date)
    }

    func answerCounts(through date: Date? = nil) -> [Int: PracticeAnswerCount] {
        let cutoff = date.map(Self.dayKey)
        var totals = date == nil ? undatedCounts : [:]
        for (day, counts) in dailyCounts {
            if let cutoff, day > cutoff { continue }
            for (chapter, count) in counts {
                var total = totals[chapter] ?? PracticeAnswerCount()
                total.correct += count.correct
                total.total += count.total
                totals[chapter] = total
            }
        }
        return totals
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

struct BookmarkedPracticeQuestion: Identifiable {
    let chapter: Exam
    let sectionOrdinal: Int?
    let number: Int
    let question: Question
    var id: String { QuestionBookmarkID.practice(chapter: chapter.round, question: question) }
}

enum LearningAccuracy {
    static func series(mocks: [ExamResult], practiceByChapter: [Int: PracticeAnswerCount])
        -> [(name: String, pct: Int?)]? {
        let chapterSubjects = ["クレーンに関する知識", "関係法令", "原動機・電気", "力学"]
        var totals: [String: PracticeAnswerCount] = [:]
        for (index, subject) in chapterSubjects.enumerated() {
            totals[subject] = practiceByChapter[index + 1]
        }
        for mock in mocks {
            for (subject, counts) in mock.perSubject where counts.count >= 2 {
                var count = totals[subject] ?? PracticeAnswerCount()
                count.correct += counts[0]
                count.total += counts[1]
                totals[subject] = count
            }
        }
        let axes: [(name: String, pct: Int?)] = SUBJECTS.map { subject in
            guard let count = totals[subject], count.total > 0 else { return (subject, nil) }
            let percent = Double(count.correct) / Double(count.total) * 100
            return (subject, Int(percent.rounded()))
        }
        return axes.contains { $0.pct != nil } ? axes : nil
    }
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
        var sectionForBlock: [String: String] = [:]
        for section in sections {
            for block in section.blocks {
                if let id = block.id { sectionForBlock[id] = section.id }
            }
        }
        let unassigned = "_unassigned"
        // The first usable link is the main topic. Secondary links stay available in the explanation.
        let grouped = Dictionary(grouping: chapter.questions.sorted { $0.no < $1.no }) { question in
            for ref in question.textbookReferences {
                if let id = ref.blockID, let current = sectionForBlock[id] { return current }
                if sectionIDs.contains(ref.section) { return ref.section }
            }
            return unassigned
        }
        var result = sections.enumerated().map { index, section in
            PracticeSection(id: section.id, ordinal: index + 1, title: section.title, questions: grouped[section.id] ?? [])
        }
        if let questions = grouped[unassigned] {
            result.append(PracticeSection(id: unassigned, ordinal: nil, title: "その他の問題", questions: questions))
        }
        return result
    }

    static func bookmarkedQuestions(in chapters: [Exam], textbook: Textbook?, keys: Set<String>) -> [BookmarkedPracticeQuestion] {
        guard !keys.isEmpty else { return [] }
        return chapters.flatMap { chapter in
            sections(in: chapter, textbook: textbook).flatMap { section in
                section.questions.enumerated().compactMap { index, question in
                    let item = BookmarkedPracticeQuestion(chapter: chapter, sectionOrdinal: section.ordinal,
                                                          number: index + 1, question: question)
                    return keys.contains(item.id) ? item : nil
                }
            }
        }
    }

    static func session(from chapter: Exam, questions: [Question]) -> Exam {
        let shuffled = questions.map { question -> Question in
            // Former mock questions can refer to their numbered choices in the explanation.
            guard question.sourceMock == nil else { return question }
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
