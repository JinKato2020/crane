import SwiftUI

/// Match the statement, never its answer number. An OTA can reorder the choices.
private struct ExplanationGuide: Decodable {
    struct Correction: Decodable {
        let fragment: String
        let focus: String
    }

    let corrections: [String: Correction]
    let keywordPattern: String

    static let bundled: ExplanationGuide? = {
        guard let url = Bundle.main.url(forResource: "explanation_highlights", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(ExplanationGuide.self, from: data)
    }()

    static let keywords: NSRegularExpression? = {
        guard let pattern = bundled?.keywordPattern else { return nil }
        return try? NSRegularExpression(pattern: pattern)
    }()

    struct Match {
        let statement: String
        let pair: Correction
    }

    static func correction(_ marker: Character, in question: Question, reason: String) -> Match? {
        let statement: String
        if let index = Array("①②③④⑤").firstIndex(of: marker), question.choices.indices.contains(index) {
            statement = question.choices[index]
        } else if let line = question.text.split(separator: "\n").first(where: { $0.hasPrefix("\(marker)　") }) {
            statement = String(line.dropFirst(2))
        } else {
            return nil
        }
        if let item = question.studyGuide?.item(for: statement),
           let focus = item.focus, reason.contains(focus) {
            // A value may be correct in one column and wrong in the next.
            if let index = question.choices.firstIndex(of: statement),
               let wrong = question.incorrectCells(at: index) {
                return Match(statement: wrong, pair: Correction(fragment: wrong, focus: focus))
            }
            if let fragment = item.fragment, statement.contains(fragment) {
                return Match(statement: statement, pair: Correction(fragment: fragment, focus: focus))
            }
        }
        guard let pair = bundled?.corrections[statement],
              statement.contains(pair.fragment), reason.contains(pair.focus) else { return nil }
        return Match(statement: statement, pair: pair)
    }
}

/// Only used after submission or in the read-only review sheet.
struct AnswerExplanation: View {
    let question: Question

    private struct Note {
        let text: String
        var marker: Character?
        var isTrue: Bool?
        var correction: ExplanationGuide.Match?

        init(_ line: String, question: Question) {
            // A multiplication sign, a numbered calculation step and a legal category
            // are not verdicts. A–E refer to statements in the stem, not choices.
            if let first = line.first, "①②③④⑤ABCDE".contains(first),
               line.hasPrefix("\(first) ×　") || line.hasPrefix("\(first) ○　") {
                let reason = String(line.dropFirst(4))
                text = reason
                marker = first
                let truth = line.hasPrefix("\(first) ○　")
                isTrue = truth
                if !truth {
                    correction = ExplanationGuide.correction(first, in: question, reason: reason)
                }
            } else {
                text = line
            }
        }
    }

    var body: some View {
        let parts = question.studyExplanation.components(separatedBy: Question.explanationDivider)
        if parts.count == 2, parts[0].hasPrefix("答え　") {
            let notes = parts[1].split(separator: "\n").map { Note(String($0), question: question) }
            VStack(alignment: .leading, spacing: 10) {
                highlighted(parts[0], correction: summaryCorrection(parts[0], notes))
                    .font(.headline)
                Divider()
                Text("覚えよう！").font(.headline)
                if notes.contains(where: { $0.isTrue != nil }) {
                    Text(question.studyGuide?.legend ?? "○ は正しい記述、× は誤った記述です。")
                        .font(.footnote).foregroundColor(Theme.muted)
                }
                ForEach(notes.indices, id: \.self) { index in
                    noteView(notes[index])
                }
            }
            .font(.subheadline)
            .lineSpacing(4)
            .foregroundColor(Theme.fg)
            .fixedSize(horizontal: false, vertical: true)
        } else {
            Text("【解説】\(question.explanation)")
                .font(.subheadline).foregroundColor(Theme.fg).lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func summaryCorrection(_ summary: String, _ notes: [Note]) -> ExplanationGuide.Correction? {
        notes.compactMap { $0.correction?.pair }.first { summary.contains("「\($0.fragment)」を「\($0.focus)」に直します") }
    }

    @ViewBuilder
    private func noteView(_ note: Note) -> some View {
        if let marker = note.marker, let truth = note.isTrue {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text(verbatim: "\(marker) \(truth ? "○" : "×")")
                    .font(.subheadline.bold())
                    .foregroundColor(truth ? Theme.practiceCorrectText : Theme.practiceIncorrectText)
                    .fixedSize()
                    .accessibilityLabel(Text("\(String(marker))、\(truth ? "まる" : "ばつ")"))
                VStack(alignment: .leading, spacing: 4) {
                    if let match = note.correction {
                        originalStatement(match)
                            .foregroundColor(Theme.muted)
                            .accessibilityLabel(Text("\(match.statement)　誤りの箇所、\(match.pair.fragment)"))
                    }
                    highlighted(note.text, correction: note.correction?.pair)
                }
            }
            .accessibilityElement(children: .combine)
        } else {
            highlighted(note.text)
        }
    }

    private func originalStatement(_ match: ExplanationGuide.Match) -> Text {
        var value = AttributedString(match.statement)
        if let error = value.range(of: match.pair.fragment) {
            value[error].foregroundColor = Theme.practiceIncorrectText
            value[error].inlinePresentationIntent = .stronglyEmphasized
            value[error].underlineStyle = .single
        }
        return Text(value)
    }

    private func highlighted(_ text: String, correction: ExplanationGuide.Correction? = nil) -> Text {
        var value = AttributedString(text)
        if let pair = correction, let focus = value.range(of: pair.focus) {
            value[focus].foregroundColor = Theme.practiceCorrectText
            value[focus].inlinePresentationIntent = .stronglyEmphasized
            // A term can be used correctly later in the reason. Only mark it red
            // in the explicit replacement sentence, never in the explanation.
            if text.hasPrefix("答え　"), let error = value.range(of: pair.fragment) {
                value[error].foregroundColor = Theme.practiceIncorrectText
                value[error].inlinePresentationIntent = .stronglyEmphasized
                value[error].underlineStyle = .single
            }
        } else if let regex = ExplanationGuide.keywords {
            let matches = regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
            if matches.isEmpty, text.hasPrefix("答え　"),
               question.choices.indices.contains(question.answer - 1),
               let answer = value.range(of: question.choices[question.answer - 1]) {
                value[answer].foregroundColor = Theme.studyKey
                value[answer].inlinePresentationIntent = .stronglyEmphasized
            }
            for match in matches.prefix(3) {
                guard let range = Range(match.range, in: text),
                      let start = AttributedString.Index(range.lowerBound, within: value),
                      let end = AttributedString.Index(range.upperBound, within: value) else { continue }
                value[start..<end].foregroundColor = Theme.studyKey
                value[start..<end].inlinePresentationIntent = .stronglyEmphasized
            }
        }
        return Text(value)
    }
}
