import SwiftUI

/// 全4章の教材と用語・図鑑への入り口。
struct StudyView: View {
    @State private var glossary = false
    @State private var atlas = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    let layout = typeSize >= .xxLarge ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout())
                    layout {
                        Button { glossary = true } label: {
                            Label("用語集", systemImage: "character.book.closed")
                                .frame(maxWidth: .infinity, minHeight: 48)
                                .background(Theme.card2, in: RoundedRectangle(cornerRadius: 12))
                        }
                        Button { atlas = true } label: {
                            Label("クレーン図鑑", systemImage: "viewfinder")
                                .frame(maxWidth: .infinity, minHeight: 48)
                                .background(Theme.card2, in: RoundedRectangle(cornerRadius: 12))
                        }
                    }.font(.subheadline.bold()).foregroundColor(Theme.studyKey)
                    TextbookListView()
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 28)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("教材")
            .navigationBarTitleDisplayMode(.inline)
        }
        .sheet(isPresented: $glossary) { GlossaryView() }
        .sheet(isPresented: $atlas) { CraneAtlasView() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("STUDY")
                .font(.system(size: 11, weight: .semibold)).tracking(2)
                .foregroundColor(Theme.accent2)
            Text("教材で理解する")
                .font(.title2.bold()).foregroundColor(Theme.fg)
            Text("全4章を、図表とやさしい解説でひとつずつ。")
                .font(.subheadline).foregroundColor(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 2)
    }
}
