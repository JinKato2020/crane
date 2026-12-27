import SwiftUI

/// 間違えた問題・ブックマークのカードをタップで開く「問題の詳細」。
/// 問題文・条件図・選択肢（正解をハイライト）・解説・解説図をまとめて表示する。
struct QuestionDetailView: View {
    @EnvironmentObject var store: ExamStore
    @Environment(\.dismiss) private var dismiss
    let round: Int
    let q: Question
    @State private var selectedRef: TextRef?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("\(store.paperLabel(round: round, question: q)) 問\(q.numberForDisplay) · \(subjectShort(q.subject))")
                            .font(.subheadline.bold()).foregroundColor(Theme.muted)
                        Spacer()
                        QuestionBookmarkButton(id: QuestionBookmarkID.mock(round: round, question: q.no))
                    }

                    Text(q.text)
                        .font(.body.bold()).foregroundColor(Theme.fg)
                        .fixedSize(horizontal: false, vertical: true).lineSpacing(5)

                    if let fig = q.figImg, !fig.isEmpty {
                        FigureImageView(assetName: fig, thumbMaxHeight: 230)
                    }

                    ForEach(q.choices.indices, id: \.self) { i in
                        choiceRow(i)
                    }

                    explanationBox
                }
                .padding(16)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("問題の詳細")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
            .sheet(item: $selectedRef) { ref in
                TextbookRefSheet(ref: ref).environmentObject(store)
            }
        }
    }

    // 復習表示：正解の肢を緑でハイライト
    private func choiceRow(_ i: Int) -> some View {
        let correct = (i == q.answer - 1)
        return HStack(alignment: .top, spacing: 12) {
            Text("\(i + 1)")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .frame(width: 26, height: 26)
                .background(correct ? Theme.good : Theme.raise)
                .foregroundColor(correct ? Color(hex: 0x06230F) : Theme.muted)
                .clipShape(Circle())
            ChoiceContent(question: q, index: i)
        }
        .padding(13)
        .background(correct ? Theme.good.opacity(0.14) : Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 13))
        .overlay(RoundedRectangle(cornerRadius: 13).stroke(correct ? Theme.good : Theme.line, lineWidth: 1.5))
    }

    private var explanationBox: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !q.explanation.hasPrefix("答え　") {
                Text("正解 (\(q.answer))")
                    .font(.subheadline.bold()).foregroundColor(Theme.good)
            }
            AnswerExplanation(question: q)
            if let fe = q.figImgExp, !fe.isEmpty {
                FigureImageView(assetName: fe, thumbMaxHeight: 230)
            }
            ForEach(q.textbookReferences) { ref in
                TextRefButton(ref: ref) { selectedRef = ref }.padding(.top, 2)
            }
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card2)
        .overlay(RoundedRectangle(cornerRadius: 11).stroke(Theme.line, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 11))
        .overlay(alignment: .leading) { Rectangle().fill(Theme.accent).frame(width: 3) }
    }
}
