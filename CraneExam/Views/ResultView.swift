import SwiftUI

/// This screen belongs to one completed attempt. Historical mistakes live in Practice.
struct ResultView: View {
    let exam: Exam
    let result: ExamResult
    @EnvironmentObject private var store: ExamStore
    @EnvironmentObject private var purchases: PurchaseStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var detail: Question?
    @State private var filter: ReviewFilter?

    private enum ReviewFilter: String, CaseIterable {
        case wrong = "誤答"
        case skipped = "未回答"
        case all = "全問"
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                summary
                if !purchases.isPro && !store.studyPreview.paperRounds.contains(exam.round) {
                    ProAccessButton(title: "Proでこの回の解答と解説を見る")
                } else if let attempt = AttemptReview(result: result, exam: exam) {
                    if !purchases.isPro {
                        ProAccessButton(title: "Proでほかの公表回にも挑戦する")
                    }
                    review(attempt)
                } else {
                    Text("この記録には現在の問題に対応する解答の内訳がありません。")
                        .font(.footnote).foregroundColor(Theme.muted)
                }
            }.padding(16)
        }
        .safeAreaInset(edge: .bottom) {
            Button { dismiss() } label: {
                Text("完了").font(.headline).foregroundColor(Color(hex: 0x241703))
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(Theme.gold, in: RoundedRectangle(cornerRadius: 13))
            }
            .padding(.horizontal, 16).padding(.vertical, 8).background(Theme.bg)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("今回の結果").navigationBarTitleDisplayMode(.inline)
        .sheet(item: $detail) { q in QuestionDetailView(round: exam.round, q: q) }
    }

    private var summary: some View {
        let below = SUBJECTS.filter { name in
            guard let counts = result.perSubject[name], counts.count == 2 else { return false }
            return counts[0] * 100 < counts[1] * 40
        }
        return Card {
            VStack(alignment: .leading, spacing: 9) {
                Text(exam.paperTitle).font(.subheadline.bold()).foregroundColor(Theme.muted)
                Text(result.date, format: .dateTime.year().month().day().hour().minute().locale(Locale(identifier: "ja_JP")))
                    .font(.footnote).foregroundColor(Theme.muted)
                Text("\(result.examScore) / 100点").font(.largeTitle.bold().monospacedDigit())
                Text("\(result.total)問中 \(result.correct)問正解　\(result.elapsed / 60)分\(result.elapsed % 60)秒")
                    .font(.subheadline)
                Divider()
                if result.isPassing {
                    Text("合格基準を達成しました").foregroundColor(Theme.practiceCorrectText).bold()
                } else {
                    if result.examScore < 60 {
                        Text("総合60点まであと\(60 - result.examScore)点").bold()
                    }
                    if !below.isEmpty {
                        Text("40％未満の科目　" + below.map(subjectShort).joined(separator: "・"))
                            .foregroundColor(Theme.practiceIncorrectText).bold()
                    }
                }
                Text("合格の目安は総合60点以上、各科目40％以上です。")
                    .font(.footnote).foregroundColor(Theme.muted)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private func review(_ attempt: AttemptReview) -> some View {
        let wrong = attempt.wrong
        let skipped = attempt.skipped
        let current = filter ?? (!wrong.isEmpty ? .wrong : !skipped.isEmpty ? .skipped : .all)
        let list = current == .wrong ? wrong : current == .skipped ? skipped : exam.questions
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout())
        layout {
            ForEach(ReviewFilter.allCases, id: \.self) { option in
                let count = option == .wrong ? wrong.count : option == .skipped ? skipped.count : exam.questions.count
                Button { filter = option } label: {
                    Text("\(option.rawValue) \(count)").font(.subheadline.bold())
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundColor(current == option ? Theme.studyKey : Theme.muted)
                        .background(current == option ? Theme.card2 : Theme.card, in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(current == option ? Theme.studyKey : Theme.line))
                }.accessibilityAddTraits(current == option ? .isSelected : [])
            }
        }
        if list.isEmpty {
            Text("今回の\(current.rawValue)はありません。").foregroundColor(Theme.muted)
        }
        ForEach(list) { q in
            let pick = attempt.answers[q.no]
            Button { detail = q } label: {
                Card(padding: 14) {
                    VStack(alignment: .leading, spacing: 7) {
                        HStack {
                            Text("問\(q.numberForDisplay)　\(subjectShort(q.subject))").font(.headline)
                            Spacer()
                            Image(systemName: "chevron.right").foregroundColor(Theme.muted)
                        }
                        Text(q.text).lineLimit(2).font(.subheadline)
                        Text(pick.map { "あなたの解答 \($0 + 1)　正解 \(q.answer)" } ?? "未回答　正解 \(q.answer)")
                            .font(.subheadline.bold())
                            .foregroundColor(pick == q.answer - 1 ? Theme.practiceCorrectText : Theme.practiceIncorrectText)
                    }
                }
            }.buttonStyle(.plain).accessibilityHint("解説を開く")
        }
    }
}
