import SwiftUI

struct AnnouncementsView: View {
    @EnvironmentObject private var store: ExamStore
    @Environment(\.dismiss) private var dismiss
    let openChapterPractice: () -> Void

    var body: some View {
        NavigationStack {
            List {
                if store.announcements.isEmpty {
                    Text("現在のお知らせはありません")
                        .foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                }
                ForEach(store.announcements) { announcement in
                    NavigationLink {
                        detail(announcement)
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 8) {
                                dateLabel(announcement.publishedAt)
                                if !store.readAnnouncementIDs.contains(announcement.id) {
                                    Text("未読")
                                        .font(.caption.weight(.semibold))
                                        .foregroundColor(Theme.fg)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 3)
                                        .background(Theme.selectedAnswer, in: Capsule())
                                }
                            }
                            Text(announcement.title)
                                .font(.body.weight(.semibold))
                                .foregroundColor(Theme.fg)
                        }
                        .padding(.vertical, 5)
                    }
                    .listRowBackground(Theme.card)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle("お知らせ")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
        }
    }

    private func detail(_ announcement: Announcement) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                dateLabel(announcement.publishedAt)
                Text(announcement.title)
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Text(announcement.body)
                    .font(.body)
                    .lineSpacing(5)
                if announcement.destination == "chapterPractice" {
                    Button(action: openChapterPractice) {
                        Text("章ごとの問題を開く")
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .foregroundColor(Color(hex: 0x241703))
                            .background(Theme.gold, in: RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                }
            }
            .foregroundColor(Theme.fg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
        .background(Theme.bg)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { store.markAnnouncementRead(announcement.id) }
    }

    private func dateLabel(_ date: Date) -> some View {
        Text(date, format: .dateTime.year().month().day().locale(Locale(identifier: "ja_JP")))
            .font(.caption)
            .foregroundColor(Theme.muted)
    }
}
