import Foundation

/// 科目免除のない学科試験。案内と模試で同じ時間を表示する。
enum CraneExamFormat {
    static let originalRounds = 1...8  // 既存の成績やブックマークが参照するID
    static let recentPaperCount = 4
    static let durationMinutes = 150
    static let durationLabel = "2時間30分"
    static let durationSeconds = durationMinutes * 60
}

/// バックグラウンド中も開始時刻との差で測る。タイマーの通知回数には依存しない。
struct MockExamClock {
    let limited: Bool
    let startedAt: Date

    func elapsedSeconds(at date: Date) -> Int {
        let seconds = max(0, Int(date.timeIntervalSince(startedAt)))
        return limited ? min(seconds, CraneExamFormat.durationSeconds) : seconds
    }

    func remainingSeconds(at date: Date) -> Int {
        max(0, CraneExamFormat.durationSeconds - elapsedSeconds(at: date))
    }

    func hasExpired(at date: Date) -> Bool {
        limited && date.timeIntervalSince(startedAt) >= Double(CraneExamFormat.durationSeconds)
    }
}

/// 未回答も科目ごとの分母に含める。解答は問題番号ごとに一度だけ採点する。
struct MockExamScore {
    let result: ExamResult
    let wrongRefs: [WrongRef]

    init(exam: Exam, answers: [Int: Int], elapsed: Int, date: Date = Date()) {
        var correct = 0
        var subjects: [String: [Int]] = [:]
        var wrong: [WrongRef] = []
        for question in exam.questions {
            var counts = subjects[question.subject] ?? [0, 0]
            counts[1] += 1
            if answers[question.no] == question.answer - 1 {
                correct += 1
                counts[0] += 1
            } else {
                wrong.append(WrongRef(round: exam.round, no: question.no, subject: question.subject))
            }
            subjects[question.subject] = counts
        }
        result = ExamResult(round: exam.round, date: date, correct: correct,
                            total: exam.questions.count, perSubject: subjects, elapsed: elapsed)
        wrongRefs = wrong
    }
}

/// 1回分の問題セット
struct Exam: Codable, Identifiable {
    let round: Int
    let title: String
    let questions: [Question]
    // 追加分は公表年月（YYYYMM）を保存用IDにも使い、旧版の9〜12回と区別する。
    var publishedYM: Int? = nil
    var id: Int { round }

    var publicationLabel: String? {
        if let ym = publishedYM { return "\(ym / 100)年\(ym % 100)月公表" }
        guard let end = title.range(of: "公表") else { return nil }
        return String(title[..<end.upperBound])
    }

    var paperTitle: String {
        publicationLabel.map { "過去問　" + $0 } ?? "演習問題 第\(round)回"
    }
}

/// 保存用の番号は並び順から独立させる。旧形式は従来の回順で表示する。
struct PastPaperGroups {
    let recent: [Exam]
    let earlier: [Exam]

    init(_ exams: [Exam]) {
        let ordered = exams.sorted {
            let left = $0.publishedYM ?? 0
            let right = $1.publishedYM ?? 0
            return left == right ? $0.round < $1.round : left > right
        }
        recent = Array(ordered.prefix(CraneExamFormat.recentPaperCount))
        earlier = Array(ordered.dropFirst(CraneExamFormat.recentPaperCount))
    }

    static func decode(_ data: Data) -> PastPaperGroups? {
        guard let exams = try? JSONDecoder().decode([Exam].self, from: data) else { return nil }
        let ids = Set(exams.map(\.round))
        let original = CraneExamFormat.originalRounds
        guard ids.count == exams.count, ids.isSuperset(of: original) else { return nil }
        // 旧形式の内蔵教材・旧OTAでは移動済みの第9〜12回を再掲載しない。
        if exams.allSatisfy({ $0.publishedYM == nil }) {
            guard ids.allSatisfy({ (1...12).contains($0) }) else { return nil }
            return PastPaperGroups(exams.filter { original.contains($0.round) })
        }
        var dates = Set<Int>()
        for exam in exams {
            guard let ym = exam.publishedYM, (190001...999912).contains(ym),
                  (1...12).contains(ym % 100), dates.insert(ym).inserted,
                  (original.contains(exam.round) || exam.round == ym),
                  exam.questions.count == 40, Set(exam.questions.map(\.no)).count == 40,
                  exam.questions.map(\.numberForDisplay) == Array(1...40) else { return nil }
            for subject in SUBJECTS {
                guard exam.questions.filter({ $0.subject == subject }).count == 10 else { return nil }
            }
            for q in exam.questions {
                guard q.no > 0, !q.text.isEmpty, !q.explanation.isEmpty,
                      q.choices.count == 5, Set(q.choices).count == 5,
                      !q.choices.contains(""), (1...5).contains(q.answer) else { return nil }
                if q.choiceRows != nil || q.choiceHeaders != nil {
                    guard let headers = q.choiceHeaders, !headers.isEmpty, let rows = q.choiceRows,
                          rows.count == 5, rows.allSatisfy({ $0.count == headers.count }) else { return nil }
                }
            }
        }
        return PastPaperGroups(exams)
    }
}

/// Identification for a published question when it is included in a chapter session.
struct PracticePaper: Codable {
    let round: Int
    let month: Int
    let chapter: Int

    var label: String { "\(month / 100)年\(month % 100)月" }
    var requiresPro: Bool { round > 1 }
}

/// Keys are the actual choice or statement text. Numbers change when a practice
/// session is shuffled, restored or retried.
struct PracticeGuide: Codable {
    struct Item: Codable {
        let valid: Bool
        let reason: String?
        let fragment: String?
        let focus: String?
    }

    let summary: String
    let choices: [String: Item]?
    let statements: [String: Item]?
    let legend: String?

    func item(for text: String) -> Item? { choices?[text] ?? statements?[text] }
}

/// 1問
struct Question: Codable, Identifiable {
    let no: Int
    let sourceMock: MockQuestionOrigin?
    var practicePaper: PracticePaper? = nil
    /// 表示番号と保存用IDを分離し、科目順の変更で既存のしおり・誤答履歴をずらさない。
    let displayNo: Int?
    let subject: String
    let text: String
    var choices: [String]
    let choiceHeaders: [String]?
    var choiceRows: [[String]]?
    var answer: Int          // 1始まりの正解番号
    let explanation: String
    var studyGuide: PracticeGuide? = nil
    let figure: String?      // 旧ASCII図（現在は未使用）
    let figImg: String?      // 回答前の図アセット名（条件図）
    let figImgExp: String?   // 回答後の図アセット名（解説図）
    let ref: TextRef?        // 関連する教材へのピンポイント直リンク（任意）
    let refs: [TextRef]?     // 複数の根拠を参照。refは旧データ・旧アプリ用に維持
    var textbookReferences: [TextRef] {
        let candidates: [TextRef]
        if let refs, !refs.isEmpty { candidates = refs }
        else if let ref { candidates = [ref] }
        else { candidates = [] }
        var seen = Set<String>()
        return candidates.filter { seen.insert($0.id).inserted }
    }
    var id: Int { no }
    var numberForDisplay: Int { displayNo ?? no }
}

extension Question {
    static let explanationDivider = "\n\n覚えよう！\n"
    private static let marks = Array("①②③④⑤")

    func incorrectCells(at index: Int) -> String? {
        guard let headers = choiceHeaders, let rows = choiceRows,
              rows.indices.contains(index), rows.indices.contains(answer - 1) else { return nil }
        let selected = rows[index], correct = rows[answer - 1]
        guard selected.count == headers.count, correct.count == headers.count else { return nil }
        let differences = headers.indices.filter { selected[$0] != correct[$0] }
        guard !differences.isEmpty else { return nil }
        return differences.map { "\(headers[$0])は「\(selected[$0])」" }.joined(separator: "、")
    }

    /// Dated papers already contain formatted notes. Keep the original prose
    /// available to older OTA clients and compute displayed numbers at read time.
    var studyExplanation: String {
        if explanation.hasPrefix("答え　"), explanation.contains(Self.explanationDivider) {
            return explanation
        }
        guard choices.indices.contains(answer - 1), choices.count == Self.marks.count else {
            return explanation
        }
        let prefix = "答え　\(Self.marks[answer - 1])　"
        if let guide = studyGuide {
            let rows: [(Character, String)]
            if guide.statements != nil {
                rows = text.split(whereSeparator: \.isNewline).compactMap { line in
                    guard let key = line.first, "ABCDE".contains(key), line.hasPrefix("\(key)　") else { return nil }
                    return (key, String(line.dropFirst(2)))
                }
            } else {
                rows = Array(zip(Self.marks, choices))
            }
            let lines = rows.compactMap { marker, statement -> String? in
                guard let item = guide.item(for: statement) else { return nil }
                let verdict = item.valid ? "○" : "×"
                return "\(marker) \(verdict)　\(item.reason ?? statement)"
            }
            if !lines.isEmpty, lines.count == rows.count {
                return prefix + guide.summary + Self.explanationDivider + lines.joined(separator: "\n")
            }
        }
        // Calculation and identification questions need a worked solution.
        // Do not label a numerical distractor as an incorrect factual assertion.
        let solution = explanation.split(whereSeparator: \.isNewline).flatMap { paragraph -> [String] in
            let parts = String(paragraph).components(separatedBy: "。")
            return parts.enumerated().compactMap { i, text -> String? in
                guard !text.isEmpty else { return nil }
                return text + (i < parts.count - 1 ? "。" : "")
            }
        }
        let steps = solution.enumerated().map { index, step in
            solution.count > 1 ? "\(index + 1). \(step)" : step
        }
        return prefix + choices[answer - 1] + Self.explanationDivider + steps.joined(separator: "\n")
    }
}

struct MockQuestionOrigin: Codable {
    let round: Int
    let question: Int
}

enum QuestionBookmarkID {
    static func mock(round: Int, question: Int) -> String {
        "\(round)-\(question)"
    }

    static func practice(chapter: Int, question: Question) -> String {
        if let paper = question.practicePaper {
            return mock(round: paper.round, question: question.no)
        }
        // Use the existing bookmark for a question moved from a mock exam.
        if let origin = question.sourceMock {
            return mock(round: origin.round, question: origin.question)
        }
        return "practice-\(chapter)-\(question.no)"
    }
}

/// 問題の解説から教材へ直リンクするための参照。
/// section = 節ID（例 "4-1"）、anchor = その節内の小見出し等のキーワード（例 "モーメント"）。
/// anchor があれば、その位置まで自動スクロールして示す。
struct TextRef: Codable, Identifiable {
    let section: String
    let blockID: String?     // 文言・並び順の変更でずれない教材ブロックID
    let anchor: String?
    let label: String?       // ボタンに出す補足（例 "力のモーメント"）
    var id: String { [section, blockID ?? "", anchor ?? ""].joined(separator: "|") }
}

/// 受験結果（端末内に保存）
struct ExamResult: Codable, Identifiable {
    let round: Int
    let date: Date
    let correct: Int
    let total: Int
    let perSubject: [String: [Int]]   // 分野 -> [正答, 出題]
    let elapsed: Int                  // 秒
    // Older results only contain totals. Never infer their answers from cumulative mistakes.
    var attemptID: UUID? = nil
    var responses: [Int: Int]? = nil
    var paperSignature: Data? = nil
    // Untimed archive attempts already contributed once, at each confirmation.
    var recordedInPractice: Bool? = nil
    var id: String { "\(round)-\(Int(date.timeIntervalSince1970))" }
    var percent: Int { total == 0 ? 0 : Int((Double(correct) / Double(total) * 100).rounded()) }
    var examScore: Int {
        let weights = ["クレーンに関する知識": 3, "原動機・電気": 3, "力学": 2, "関係法令": 2]
        return weights.reduce(0) { points, entry in
            points + (perSubject[entry.key]?.first ?? 0) * entry.value
        }
    }
    var meetsSubjectMinimums: Bool {
        SUBJECTS.allSatisfy { subject in
            guard let counts = perSubject[subject], counts.count == 2, counts[1] > 0 else { return false }
            return counts[0] * 100 >= counts[1] * 40
        }
    }
    var isPassing: Bool { examScore >= 60 && meetsSubjectMinimums }
}

/// 間違えた問題の記録
struct WrongRef: Codable, Identifiable, Hashable {
    let round: Int
    let no: Int
    let subject: String
    var id: String { "\(round)-\(no)" }
}

let SUBJECTS = ["クレーンに関する知識", "原動機・電気", "力学", "関係法令"]

func subjectShort(_ s: String) -> String {
    switch s {
    case "クレーンに関する知識": return "構造"
    case "原動機・電気": return "原動機"
    case "力学": return "力学"
    case "関係法令": return "法令"
    default: return s
    }
}
