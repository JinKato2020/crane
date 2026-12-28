import SwiftUI
import UIKit

struct CraneAtlasView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: ExamStore
    @State private var catalog: CraneAtlasCatalog?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 18) {
                    if let catalog {
                        Text("実在のクレーン　全\(catalog.entries.count)件")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.muted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityAddTraits(.isHeader)
                        entryLinks(catalog.entries)
                        if let references = catalog.referenceEntries, !references.isEmpty {
                            DisclosureGroup("資料編　種類と構造をCGで見る") {
                                LazyVStack(spacing: 18) {
                                    Text("機体の仕組みを示すイメージCGです。仕様欄では実在する機種や港の例を紹介します。")
                                        .font(.footnote)
                                        .foregroundStyle(Theme.muted)
                                        .fixedSize(horizontal: false, vertical: true)
                                    entryLinks(references)
                                }.padding(.top, 12)
                            }
                            .padding(.vertical, 10)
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
        .id(store.contentRevision)
        .task(id: store.contentRevision) { catalog = CraneAtlasCatalog.load() }
    }

    private func entryLinks(_ entries: [CraneAtlasEntry]) -> some View {
        ForEach(entries) { entry in
            NavigationLink {
                CraneAtlasEntryView(entry: entry)
            } label: {
                cover(entry)
            }
            .buttonStyle(.plain)
        }
    }

    private func cover(_ entry: CraneAtlasEntry) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            CraneAtlasPhoto(asset: entry.exterior.asset) { photo in
                CraneAtlasFittedImage(photo: photo)
            }
            .accessibilityHidden(true)

            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    if let specifications = entry.specifications {
                        Text(entry.exterior.credit == nil ? "構造イメージCG　\(specifications.type)" : "実写　\(specifications.type)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color(white: 0.82))
                    }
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
                if let specifications = entry.specifications {
                    specificationsSection(specifications)
                }
                if let fieldCase = entry.fieldCase {
                    fieldCaseSection(fieldCase)
                }
                if let trivia = entry.trivia, !trivia.isEmpty {
                    triviaSection(trivia)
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

    private func specificationsSection(_ specifications: CraneAtlasSpecifications) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("機体情報とスペック")
                .font(.title3.bold())
                .foregroundStyle(Theme.fg)
                .accessibilityAddTraits(.isHeader)
            Text(specifications.scope)
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 10) {
                specificationRow("種類", specifications.type)
                ForEach(specifications.items) { item in
                    Divider()
                    specificationRow(item.label, item.value)
                }
            }
            if let note = specifications.note {
                Text(note)
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Link(destination: specifications.sourceURL) {
                Label(specifications.sourceName, systemImage: "arrow.up.right")
                    .font(.footnote.weight(.semibold))
                    .frame(minHeight: 44)
            }
            ForEach(specifications.additionalSources ?? []) { source in
                Link(destination: source.url) {
                    Label(source.title, systemImage: "arrow.up.right")
                        .font(.footnote.weight(.semibold))
                        .frame(minHeight: 44)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.fg.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
    }

    private func specificationRow(_ label: String, _ value: String) -> some View {
        let labelText = Text(label).font(.subheadline).foregroundStyle(Theme.muted)
        let valueText = Text(value).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.fg)
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                labelText.fixedSize()
                Spacer(minLength: 0)
                valueText.fixedSize()
            }
            VStack(alignment: .leading, spacing: 4) {
                labelText
                valueText.fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(Text(value))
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
                Label("出典・関連資料", systemImage: "arrow.up.right")
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func triviaSection(_ trivia: [CraneAtlasTrivia]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("なるほど！")
                .font(.title3.bold())
                .foregroundStyle(Theme.fg)
                .accessibilityAddTraits(.isHeader)
            ForEach(trivia) { item in
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.title)
                        .font(.headline)
                        .foregroundStyle(Theme.fg)
                        .accessibilityAddTraits(.isHeader)
                    Text(item.story)
                        .font(.body)
                        .foregroundStyle(Theme.fg)
                        .fixedSize(horizontal: false, vertical: true)
                    Link(destination: item.sourceURL) {
                        Label(item.sourceName, systemImage: "arrow.up.right")
                            .font(.footnote.weight(.semibold))
                            .frame(minHeight: 44)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.top, 14)
                .padding(.bottom, 4)
                .background(Theme.fg.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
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
                    CraneAtlasFittedImage(photo: photo)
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

            Text(figure.descriptionText)
                .font(.body)
                .foregroundStyle(Theme.fg)
                .fixedSize(horizontal: false, vertical: true)
            if let credit = figure.credit {
                Text(credit)
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 18) { creditLinks(figure) }.fixedSize()
                    VStack(alignment: .leading, spacing: 0) { creditLinks(figure) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func creditLinks(_ figure: CraneAtlasFigure) -> some View {
        ForEach(figure.creditLinks, id: \.self) { url in
            let license = url.host == "creativecommons.org" || url.path.hasSuffix("copyright.html")
            Link(destination: url) {
                Label(license ? "利用条件" : "写真の出典", systemImage: "arrow.up.right")
                    .font(.footnote.weight(.semibold))
                    .frame(minHeight: 44)
            }
        }
    }
}

private struct CraneAtlasFittedImage: View {
    let photo: UIImage

    var body: some View {
        // Use the delivered photograph's displayed dimensions, including its orientation.
        Image(uiImage: photo)
            .resizable()
            .aspectRatio(photo.size, contentMode: .fit)
            .frame(maxWidth: .infinity)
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
            guard let path = ContentOTA.imagePath(name: asset), let image = UIImage(contentsOfFile: path) else {
                photo = nil
                return
            }
            // The original Sky Tree JPEGs have upright pixels but a stale 90° EXIF
            // thumbnail. Ignore that rotation only for these two legacy cached photos.
            if (asset == "atlas_skytree_cranes_20101103" || asset == "atlas_skytree_site_20101103"),
               let pixels = image.cgImage, pixels.height > pixels.width, image.imageOrientation != .up {
                photo = UIImage(cgImage: pixels, scale: image.scale, orientation: .up)
            } else {
                photo = image
            }
        }
    }
}
