import SwiftUI
import Photos
import UIKit

enum PhotoQuality {
    case thumb
    case preview
}

struct AsyncPhoto: View {
    let id: String
    let size: CGFloat
    var fill: Bool = true
    var quality: PhotoQuality = .thumb
    @Environment(\.displayScale) private var displayScale

    @State private var image: UIImage?
    @State private var loadedID: String = ""

    var body: some View {
        ZStack {
            Theme.card
            if let image = image {
                if fill {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                }
            } else {
                ProgressView()
                    .tint(Theme.sub)
            }
        }
        .clipped()
        .onAppear(perform: load)
        .onChange(of: id) { _ in
            image = nil
            loadedID = ""
            load()
        }
    }

    private func load() {
        guard loadedID != id, let asset = Library.shared.asset(for: id) else { return }
        let target = id
        loadedID = target

        if quality == .preview {
            Library.shared.previewImage(for: asset) { img in
                DispatchQueue.main.async {
                    guard loadedID == target else { return }
                    if let img = img {
                        self.image = img
                    }
                }
            }
        } else {
            let pixelSize = size * max(displayScale, 2)
            Library.shared.thumbnail(for: asset, size: pixelSize) { img in
                DispatchQueue.main.async {
                    guard loadedID == target else { return }
                    self.image = img
                }
            }
        }
    }
}

struct StatChip: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(color)
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(Theme.sub)
        }
        .frame(minWidth: 66)
        .padding(.vertical, 9)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

struct EmptyHint: View {
    let text: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "tray")
                .font(.largeTitle)
                .foregroundStyle(Theme.sub)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Theme.sub)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}

struct PhotoPreviewView: View {
    @ObservedObject var model: AppModel
    let id: String
    @Binding var selected: Set<String>

    @Environment(\.dismiss) var dismiss

    @State private var scale: CGFloat = 1
    @State private var baseScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var baseOffset: CGSize = .zero

    private var marked: Bool {
        selected.contains(id)
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            AsyncPhoto(id: id, size: 1600, fill: false, quality: .preview)
                .scaleEffect(scale)
                .offset(offset)
                .gesture(
                    MagnificationGesture()
                        .onChanged { value in
                            let candidate = baseScale * value
                            scale = min(max(candidate, 1), 6)
                        }
                        .onEnded { _ in
                            baseScale = scale
                            if scale <= 1.02 {
                                withAnimation(.easeOut(duration: 0.15)) {
                                    scale = 1
                                    baseScale = 1
                                    offset = .zero
                                    baseOffset = .zero
                                }
                            }
                        }
                )
                .simultaneousGesture(
                    DragGesture()
                        .onChanged { value in
                            guard scale > 1.02 else { return }
                            offset = CGSize(
                                width: baseOffset.width + value.translation.width,
                                height: baseOffset.height + value.translation.height
                            )
                        }
                        .onEnded { _ in
                            baseOffset = offset
                        }
                )
                .onTapGesture(count: 2) {
                    withAnimation(.easeOut(duration: 0.18)) {
                        if scale > 1 {
                            scale = 1
                            baseScale = 1
                            offset = .zero
                            baseOffset = .zero
                        } else {
                            scale = 2.6
                            baseScale = 2.6
                        }
                    }
                }

            VStack {
                HStack {
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.callout.bold())
                            .foregroundStyle(.white)
                            .padding(10)
                            .background(Color.black.opacity(0.55))
                            .clipShape(Circle())
                    }
                }
                .padding(14)

                Spacer()

                VStack(spacing: 10) {
                    if let item = model.items[id] {
                        Text(dateText(item.creation))
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.85))
                    }
                    Button {
                        if selected.contains(id) {
                            selected.remove(id)
                        } else {
                            selected.insert(id)
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: marked ? "checkmark.circle.fill" : "circle")
                            Text(marked ? "已勾選，點一下取消" : "勾選加入待刪")
                        }
                        .font(.callout.bold())
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .background(marked ? Theme.danger : Theme.accent)
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                    }
                }
                .padding(.bottom, 26)
            }
        }
    }
}
