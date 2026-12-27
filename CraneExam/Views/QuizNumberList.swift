import SwiftUI

struct QuizNumberList: View {
    let exam: Exam
    let index: Int
    let answers: [Int: Int]
    let select: (Int) -> Void
    @Environment(\.dismiss) private var dismiss
    @ScaledMetric private var width: CGFloat = 56

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    let missing = exam.questions.indices.filter { answers[exam.questions[$0].no] == nil }
                    if let first = missing.first {
                        Button { select(first) } label: {
                            Label("最初の未回答へ（問\(first + 1)）", systemImage: "arrow.turn.down.right")
                                .font(.headline).frame(maxWidth: .infinity, minHeight: 44)
                        }.foregroundColor(Theme.studyKey)
                    }
                    Text("数字を選ぶとその問題に移動します。チェックは回答済みです。")
                        .font(.footnote).foregroundColor(Theme.muted)
                    ForEach(Array(stride(from: 0, to: exam.questions.count, by: 10)), id: \.self) { start in
                        let end = min(start + 10, exam.questions.count)
                        Text(exam.questions[start].subject).font(.headline)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: width), spacing: 8)], spacing: 8) {
                            ForEach(start..<end, id: \.self) { i in
                                let done = answers[exam.questions[i].no] != nil
                                Button { select(i) } label: {
                                    VStack(spacing: 3) {
                                        Text("\(i + 1)").font(.body.bold().monospacedDigit())
                                        if done { Image(systemName: "checkmark") }
                                        else { Text("未回答").font(.caption2) }
                                    }
                                    .frame(maxWidth: .infinity, minHeight: 56)
                                    .foregroundColor(done ? Theme.studyKey : Theme.fg)
                                    .background(done ? Theme.card2 : Theme.card, in: RoundedRectangle(cornerRadius: 9))
                                    .overlay(RoundedRectangle(cornerRadius: 9)
                                        .stroke(i == index ? Theme.studyKey : Theme.line, lineWidth: i == index ? 2 : 1))
                                }
                                .accessibilityLabel("問\(i + 1)、\(done ? "回答済み" : "未回答")")
                                .accessibilityAddTraits(i == index ? .isSelected : [])
                            }
                        }
                    }
                }.padding(16)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("問題一覧").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("閉じる") { dismiss() } }
        }
    }
}
