import SwiftUI

/// ブックマーク一覧（ホームから独立した画面として開く）。
/// 模試の保存済み問題を見返し、章別の保存済み問題を解き直す。
struct BookmarkView: View {
    @EnvironmentObject var store: ExamStore
    @Environment(\.dismiss) private var dismiss
    @State private var detail: QDetail?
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
                        SectionHead(title: "章ごとの問題", trailing: "\(practice.count)問")
                        ForEach(practice) { practiceRow($0) }
                    }
                    if !mock.isEmpty {
                        SectionHead(title: "模試", trailing: "\(mock.count)問")
                        ForEach(mock) { item in
                            QCard(round: item.round, q: item.q,
                                  tagColor: Theme.accent2, tagText: "保存済",
                                  showBookmarkToggle: true) {
                                detail = item
                            }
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
            .sheet(item: $detail) { d in
                QuestionDetailView(round: d.round, q: d.q).environmentObject(store)
            }
        }
        .fullScreenCover(item: $practiceSession) { selection in
            PracticeSessionView(selection: selection, returnTitle: "ブックマーク")
        }
    }

    private func practiceRow(_ item: BookmarkedPracticeQuestion) -> some View {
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
                        Text(item.question.text)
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
            Text(title).font(.system(size: 15, weight: .bold)).foregroundColor(Theme.fg)
            Text(sub).font(.system(size: 12)).foregroundColor(Theme.muted).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 60)
    }
}
