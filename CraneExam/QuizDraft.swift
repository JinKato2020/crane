import Foundation
import CryptoKit

/// The question IDs and permutations keep chapter retries small without re-shuffling on resume.
struct QuizDraft: Codable, Identifiable {
    let id: UUID
    let round: Int
    let chapter: Bool
    let limited: Bool
    var recordAsPractice: Bool? = nil
    let startedAt: Date
    let signature: Data
    let numbers: [Int]
    let orders: [[Int]]
    var index = 0
    var answers: [Int: Int] = [:]
    var pending: [Int: Int] = [:]
    var elapsed = 0

    // Edits to an explanation or textbook link do not invalidate an in-progress answer.
    private struct ScoringFields: Encodable {
        let no: Int
        let subject: String
        let prompt: String
        let choices: [String]
        let headers: [String]?
        let rows: [[String]]?
        let answer: Int
        let figure: String?
        let image: String?
    }

    static func signature(of exam: Exam) -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let fields = exam.questions.map { q in
            ScoringFields(no: q.no, subject: q.subject, prompt: q.text, choices: q.choices,
                          headers: q.choiceHeaders, rows: q.choiceRows, answer: q.answer,
                          figure: q.figure, image: q.figImg)
        }
        guard let data = try? encoder.encode(fields) else { return Data() }
        return Data(SHA256.hash(data: data))
    }

    init(exam: Exam, chapterSource: Exam?, limited: Bool, now: Date) {
        id = UUID()
        round = exam.round
        chapter = chapterSource != nil
        self.limited = limited
        startedAt = now
        numbers = exam.questions.map(\.no)
        signature = Self.signature(of: exam)
        if let source = chapterSource {
            let bank = Dictionary(uniqueKeysWithValues: source.questions.map { ($0.no, $0) })
            orders = exam.questions.map { q in
                q.choices.map { bank[q.no]?.choices.firstIndex(of: $0) ?? -1 }
            }
        } else {
            orders = []
        }
    }

    func restore(from source: Exam) -> Exam? {
        guard round == source.round, numbers.indices.contains(index), !signature.isEmpty,
              Set(numbers).count == numbers.count, elapsed >= 0 else { return nil }
        let exam: Exam
        if chapter {
            guard !limited, orders.count == numbers.count else { return nil }
            let bank = Dictionary(uniqueKeysWithValues: source.questions.map { ($0.no, $0) })
            var questions: [Question] = []
            for (number, order) in zip(numbers, orders) {
                guard var q = bank[number], order.sorted() == Array(q.choices.indices),
                      let correct = order.firstIndex(of: q.answer - 1) else { return nil }
                let choices = q.choices
                q.choices = order.map { choices[$0] }
                q.choiceRows = q.choiceRows.map { rows in order.map { rows[$0] } }
                q.answer = correct + 1
                questions.append(q)
            }
            exam = Exam(round: round, title: source.title, questions: questions)
        } else {
            guard source.questions.map(\.no) == numbers else { return nil }
            exam = source
        }
        guard Self.signature(of: exam) == signature else { return nil }
        let counts = Dictionary(uniqueKeysWithValues: exam.questions.map { ($0.no, $0.choices.count) })
        for values in [answers, pending] {
            guard values.allSatisfy({ key, value in value >= 0 && value < (counts[key] ?? 0) }) else { return nil }
        }
        return exam
    }

    func clock(at now: Date) -> MockExamClock {
        MockExamClock(limited: limited, startedAt: limited ? startedAt : now.addingTimeInterval(-Double(elapsed)))
    }

    func result(for exam: Exam, at date: Date, seconds: Int) -> (ExamResult, [WrongRef]) {
        let score = MockExamScore(exam: exam, answers: answers, elapsed: seconds, date: date)
        var result = score.result
        result.attemptID = id
        result.responses = answers
        result.paperSignature = signature
        result.recordedInPractice = recordAsPractice
        return (result, score.wrongRefs)
    }

    var resumeLabel: String {
        if limited && clock(at: Date()).hasExpired(at: Date()) { return "時間切れの結果を確認" }
        return "問\(index + 1)から再開"
    }
}

struct SavedQuiz: Identifiable {
    let draft: QuizDraft
    let exam: Exam
    var id: UUID { draft.id }
    var title: String { draft.chapter ? exam.practiceTitle : exam.paperTitle }
}

struct AttemptReview {
    let answers: [Int: Int]
    let wrong: [Question]
    let skipped: [Question]

    init?(result: ExamResult, exam: Exam) {
        guard let saved = result.responses, result.round == exam.round,
              result.paperSignature == QuizDraft.signature(of: exam) else { return nil }
        answers = saved
        wrong = exam.questions.filter { q in saved[q.no].map { $0 != q.answer - 1 } ?? false }
        skipped = exam.questions.filter { saved[$0.no] == nil }
    }
}
