import SwiftUI

struct PaperArchive: View {
    let exams: [Exam]
    @EnvironmentObject private var store: ExamStore

    var body: some View {
        let groups = Dictionary(grouping: exams) { ($0.publishedYM ?? 0) / 100 }
        VStack(alignment: .leading, spacing: 12) {
            SectionHead(title: "以前の過去問", trailing: "\(exams.count)回分")
            Text("公表年を選んでください。時間制限なしで、1問ごとに解説を確認できます。")
                .font(.subheadline).foregroundColor(Theme.muted)
            ForEach(groups.keys.sorted(by: >), id: \.self) { year in
                let papers = groups[year] ?? []
                let title = year == 0 ? "旧版" : "\(String(year))年公表"
                let completed = papers.filter { store.latestResult(round: $0.round) != nil }.count
                let paused = papers.contains { store.savedQuiz(round: $0.round, chapter: false) != nil }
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
                                Text("受験済み \(completed) / \(papers.count)回").font(.footnote).foregroundColor(Theme.muted)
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
