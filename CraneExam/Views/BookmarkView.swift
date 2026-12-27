import SwiftUI

/// ブックマーク一覧（ホームから独立した画面として開く）。
/// 過去問も章別の問題も、正解を隠した状態で解き直せる。
struct BookmarkView: View {
    @EnvironmentObject var store: ExamStore
    @EnvironmentObject private var purchases: PurchaseStore
    @Environment(\.dismiss) private var dismiss
    @State private var practiceSession: PracticeSession?

    struct QDetail: Identifiable {
        let round: Int; let q: Question
        var id: String { QuestionBookmarkID.mock(round: round, question: q.no) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                let practice = ChapterPracticeBank.bookmarkedQuestions(in: store.practiceChapters,
                                                                       textbook: store.textbook, keys: store.bookmarks)
                let mock = store.bookmarkedQuestions(excluding: Set(practice.map(\.id)))
                    .map { QDetail(round: $0.0.round, q: $0.1) }
                LazyVStack(alignment: .leading, spacing: 12) {
                    if practice.isEmpty && mock.isEmpty {
                        empty("bookmark", "ブックマークはありません",
                              "問題画面のしおりアイコンを押すと、ここに保存されます。")
                    }
                    if !practice.isEmpty {
                        SectionHead(title: "練習問題", trailing: "\(practice.count)問")
                        ForEach(practice) { practiceRow($0) }
                    }
                    if !mock.isEmpty {
                        SectionHead(title: "過去問", trailing: "\(mock.count)問")
                        ForEach(mock) { item in
                            PastQuestionRow(round: item.round, question: item.q, returnTitle: "ブックマーク")
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 28)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("ブックマーク")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
        }
        .fullScreenCover(item: $practiceSession) { selection in
            PracticeSessionView(selection: selection, returnTitle: "ブックマーク")
        }
    }

    private func practiceRow(_ item: BookmarkedPracticeQuestion) -> some View {
        let locked = !purchases.isPro && !store.studyPreview.includes(item.question, chapter: item.chapter.round)
        let chapter = "第\(item.chapter.round)章"
        let section = item.sectionOrdinal.map { " · 第\($0)節" } ?? ""
        return Card(padding: 12) {
            HStack(spacing: 4) {
                Button {
                    let exam = ChapterPracticeBank.session(from: item.chapter, questions: [item.question])
                    practiceSession = PracticeSession(exam: exam, individualNumber: item.number)
                } label: {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("\(chapter)\(section) · 問題\(item.number)")
                            .font(.subheadline.bold()).foregroundColor(Theme.fg)
                        Text(locked ? "Proで解放" : item.question.text)
                            .font(.subheadline).foregroundColor(Theme.muted)
                            .lineLimit(2)
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                QuestionBookmarkButton(id: item.id)
            }
        }
    }

    private func empty(_ icon: String, _ title: String, _ sub: String) -> some View {
        VStack(spacing: 11) {
            Image(systemName: icon).font(.system(size: 40)).foregroundColor(Theme.faint)
            Text(title).font(.headline).foregroundColor(Theme.fg)
            Text(sub).font(.footnote).foregroundColor(Theme.muted).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 60)
    }
}
