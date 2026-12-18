import SwiftUI
import UIKit

struct CraneAtlasView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var catalog: CraneAtlasCatalog?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 18) {
                    if let catalog {
                        ForEach(catalog.entries) { entry in
                            NavigationLink {
                                CraneAtlasEntryView(entry: entry)
                            } label: {
                                cover(entry)
                            }
                            .buttonStyle(.plain)
                        }
                    } else {
                        Text("図鑑のデータを読み込めませんでした。")
                            .foregroundStyle(Theme.muted)
                    }
                }
                .padding(16)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("クレーン図鑑")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("閉じる") { dismiss() } }
            }
        }
        .task { catalog = CraneAtlasCatalog.load() }
    }

    private func cover(_ entry: CraneAtlasEntry) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            GeometryReader { geometry in
                CraneAtlasPhoto(asset: entry.exterior.asset) { photo in
                    Image(uiImage: photo).resizable().scaledToFit()
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .clipped()
                }
            }
            .aspectRatio(1.65, contentMode: .fit)
            .accessibilityHidden(true)

            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(entry.title).font(.headline).foregroundStyle(.white)
                    Text(entry.subtitle).font(.subheadline).foregroundStyle(Color(white: 0.82))
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.footnote.bold())
                    .foregroundStyle(Color(white: 0.82))
                    .accessibilityHidden(true)
            }
            .padding(16)
            .background(Color(hex: 0x18202B))
        }
        .background(Color(hex: 0x18202B))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }
}

private struct CraneAtlasEntryView: View {
    let entry: CraneAtlasEntry
    @State private var zoom: ZoomItem?

    private struct ZoomItem: Identifiable {
        let figure: CraneAtlasFigure
        let image: UIImage
        var id: String { figure.id }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 26) {
                figureSection(entry.exterior)
                if let fieldCase = entry.fieldCase {
                    fieldCaseSection(fieldCase)
                }
                ForEach(entry.details) { figure in
                    figureSection(figure)
                }
            }
            .padding(16)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle(entry.title)
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $zoom) { item in
            ZoomableFigureView(image: item.image, caption: item.figure.title) { zoom = nil }
        }
    }

    private func fieldCaseSection(_ fieldCase: CraneAtlasFieldCase) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("この現場での使われ方")
                .font(.headline)
                .foregroundStyle(Theme.fg)
                .accessibilityAddTraits(.isHeader)
            Text(fieldCase.location)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.fg)
            Text(fieldCase.story)
                .font(.body)
                .foregroundStyle(Theme.fg)
                .fixedSize(horizontal: false, vertical: true)
            Link(destination: fieldCase.sourceURL) {
                Label("メーカー資料・実機写真", systemImage: "arrow.up.right")
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func figureSection(_ figure: CraneAtlasFigure) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(figure.title)
                .font(.headline)
                .foregroundStyle(Theme.fg)
                .accessibilityAddTraits(.isHeader)

            CraneAtlasPhoto(asset: figure.asset) { photo in
                Button { zoom = ZoomItem(figure: figure, image: photo) } label: {
                    Image(uiImage: photo).resizable()
                        .scaledToFit()
                        .overlay(alignment: .bottomTrailing) {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 44, height: 44)
                                .background(.black.opacity(0.65), in: Circle())
                                .padding(10)
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(figure.title)を拡大")
            }
            .clipShape(RoundedRectangle(cornerRadius: 12))

            Text(figure.caption)
                .font(.body)
                .foregroundStyle(Theme.fg)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct CraneAtlasPhoto<Content: View>: View {
    let asset: String
    @ViewBuilder let content: (UIImage) -> Content
    @State private var photo: UIImage?

    var body: some View {
        Group {
            if let photo {
                content(photo)
            } else {
                Color(hex: 0x18202B)
                    .aspectRatio(1.65, contentMode: .fit)
                    .accessibilityLabel("画像を読み込めませんでした")
            }
        }
        .task(id: asset) {
            photo = ContentOTA.imagePath(name: asset).flatMap { UIImage(contentsOfFile: $0) }
        }
    }
}
