import SwiftUI

/// The prompt is safe to browse. Only the explanation action reveals the key.
struct PastQuestionRow: View {
    let round: Int
    let question: Question
    let returnTitle: String
    @EnvironmentObject private var store: ExamStore
    @EnvironmentObject private var purchases: PurchaseStore
    @State private var showAnswer = false
    @State private var retry = false
    @State private var showPaywall = false
    @Environment(\.dynamicTypeSize) private var typeSize

    private var title: String { store.paperLabel(round: round, question: question) }
    private var locked: Bool { !purchases.isPro && !store.studyPreview.paperRounds.contains(round) }

    var body: some View {
        Card(padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("\(title)　問\(question.numberForDisplay) · \(subjectShort(question.subject))")
                        .font(.subheadline.bold()).foregroundColor(Theme.fg)
                    Spacer()
                    QuestionBookmarkButton(id: QuestionBookmarkID.mock(round: round, question: question.no))
                }
                Text(locked ? "Proで解放" : question.text).font(.subheadline).foregroundColor(Theme.muted).lineLimit(3)
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout())
                layout {
                    Button {
                        if locked { showPaywall = true } else { retry = true }
                    } label: {
                        Text("解き直す").frame(maxWidth: .infinity, minHeight: 44)
                            .background(Theme.gold, in: RoundedRectangle(cornerRadius: 10))
                            .foregroundColor(Color(hex: 0x241703))
                    }
                    Button {
                        if locked { showPaywall = true } else { showAnswer = true }
                    } label: {
                        Text("解説を見る").frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundColor(Theme.studyKey)
                    }
                }.font(.subheadline.bold()).buttonStyle(.plain)
            }
        }
        .sheet(isPresented: $showPaywall) { PaywallView() }
        .sheet(isPresented: $showAnswer) { QuestionDetailView(round: round, q: question) }
        .fullScreenCover(isPresented: $retry) {
            NavigationStack {
                QuizView(exam: Exam(round: round, title: title, questions: [question]),
                         mode: .review, timeLimitEnabled: false,
                         individualQuestionNumber: question.numberForDisplay, individualReturnTitle: returnTitle)
            }
        }
    }
}

struct PastMistakesView: View {
    @EnvironmentObject private var store: ExamStore

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                Text("過去の受験で一度でも間違えた問題と未回答の問題です。解き直しは受験成績に加算されません。")
                    .font(.footnote).foregroundColor(Theme.muted)
                ForEach(store.wrongs.reversed(), id: \.id) { ref in
                    if let question = store.question(ref) {
                        PastQuestionRow(round: ref.round, question: question, returnTitle: "復習")
                    }
                }
            }.padding(16)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("過去の誤答・未回答").navigationBarTitleDisplayMode(.inline)
    }
}
