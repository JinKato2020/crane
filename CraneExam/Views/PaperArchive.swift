import SwiftUI

struct PaperArchive: View {
    let exams: [Exam]
    @EnvironmentObject private var store: ExamStore
    @EnvironmentObject private var purchases: PurchaseStore

    var body: some View {
        let groups = Dictionary(grouping: exams) { ($0.publishedYM ?? 0) / 100 }
        VStack(alignment: .leading, spacing: 12) {
            SectionHead(title: "以前の過去問", trailing: "\(exams.count)回分")
            if exams.isEmpty {
                Text("現在、練習できる公表回はありません。").font(.subheadline).foregroundColor(Theme.muted)
            }
            Text("公表年を選んでください。時間制限なしで、1問ごとに解説を確認できます。")
                .font(.subheadline).foregroundColor(Theme.muted)
            ForEach(groups.keys.sorted(by: >), id: \.self) { year in
                let papers = groups[year] ?? []
                let title = year == 0 ? "旧版" : "\(String(year))年公表"
                let questions = store.practiceLibrary.papers.filter { $0.round / 100 == year }.flatMap(\.questions)
                let answered = questions.filter { q in
                    !store.practiceProgress.history(chapter: q.practicePaper?.chapter ?? 0, question: q.no).isEmpty
                }.count
                let paused = papers.contains { paper in
                    store.savedQuiz(round: paper.round, chapter: false) != nil ||
                    store.savedQuiz(round: paper.publishedYM ?? 0, chapter: true) != nil
                }
                NavigationLink {
                    ScrollView {
                        PastPaperList(exams: papers, timeLimitEnabled: false, isPractice: true).padding(16)
                    }
                    .background(Theme.bg.ignoresSafeArea())
                    .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
                } label: {
                    Card(padding: 14) {
                        HStack {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(title).font(.headline).foregroundColor(Theme.fg)
                                Text(papers.compactMap { $0.publishedYM.map { "\($0 % 100)月" } }.joined(separator: "・"))
                                    .font(.subheadline).foregroundColor(Theme.studyKey)
                                if !purchases.isPro {
                                    if let month = papers.first(where: { store.studyPreview.paperRounds.contains($0.round) })?.publishedYM {
                                        Text("\(month % 100)月分は全40問に挑戦できます")
                                            .font(.footnote).foregroundColor(Theme.studyKey)
                                    } else {
                                        Label("Proで解放", systemImage: "lock.fill").font(.footnote).foregroundColor(Theme.muted)
                                    }
                                }
                                if !questions.isEmpty {
                                    Text("回答済み \(answered) / \(questions.count)問").font(.footnote).foregroundColor(Theme.muted)
                                }
                            }
                            Spacer()
                            if paused { Text("中断中").font(.footnote.bold()).foregroundColor(Theme.studyKey) }
                            Image(systemName: "chevron.right").foregroundColor(Theme.muted)
                        }
                    }
                }.buttonStyle(StudyListPressStyle())
            }
        }
    }
}

struct MonthlyPracticeView: View {
    let month: Int
    @EnvironmentObject private var store: ExamStore
    @State private var session: PracticeSession?

    var body: some View {
        Group {
            if let source = store.practiceLibrary.papers.first(where: { $0.round == month }) {
                PracticeQuestionList(source: source, section: nil, session: $session, filter: .constant(.paper))
            } else {
                Text("教材が更新されました。公表年を選び直してください。")
            }
        }
        .navigationTitle("\(String(month / 100))年\(month % 100)月公表")
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $session) { selection in
            PracticeSessionView(selection: selection)
        }
    }
}
