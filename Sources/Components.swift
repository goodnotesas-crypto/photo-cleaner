import SwiftUI
import Photos
import UIKit
import AVFoundation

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


final class PlayerUIView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
}

struct VideoSurface: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> PlayerUIView {
        let view = PlayerUIView()
        view.playerLayer.player = player
        view.playerLayer.videoGravity = .resizeAspect
        view.backgroundColor = .black
        return view
    }

    func updateUIView(_ uiView: PlayerUIView, context: Context) {
        if uiView.playerLayer.player !== player {
            uiView.playerLayer.player = player
        }
    }
}

struct VideoPageView: View {
    let id: String

    @State private var player: AVPlayer?
    @State private var isPlaying = false
    @State private var failed = false

    var body: some View {
        ZStack {
            Color.black

            if let player = player {
                VideoSurface(player: player)
                if !isPlaying {
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 64))
                        .foregroundStyle(.white.opacity(0.85))
                        .shadow(radius: 6)
                }
            } else if failed {
                VStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle")
                    Text("此影片無法載入（可能在 iCloud 或格式不支援）")
                        .font(.caption)
                }
                .foregroundStyle(Theme.sub)
            } else {
                ProgressView().tint(.white)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            guard let player = player else { return }
            if isPlaying {
                player.pause()
                isPlaying = false
            } else {
                player.play()
                isPlaying = true
            }
        }
        .onAppear(perform: load)
        .onChange(of: id) { _ in
            player?.pause()
            player = nil
            isPlaying = false
            failed = false
            load()
        }
        .onDisappear {
            player?.pause()
        }
    }

    private func load() {
        guard player == nil, let asset = Library.shared.asset(for: id) else { return }
        let options = PHVideoRequestOptions()
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .automatic

        PHImageManager.default().requestAVAsset(forVideo: asset, options: options) { avAsset, _, _ in
            DispatchQueue.main.async {
                if let urlAsset = avAsset as? AVURLAsset {
                    let newPlayer = AVPlayer(url: urlAsset.url)
                    self.player = newPlayer
                    newPlayer.play()
                    self.isPlaying = true
                } else {
                    self.failed = true
                }
            }
        }
    }
}

final class SelectionBox: ObservableObject {
    @Published var ids: Set<String> = []
    var limit: Int
    var direct: Bool

    init(limit: Int = 200, direct: Bool = false) {
        self.limit = limit
        self.direct = direct
    }

    var count: Int { ids.count }

    func isOn(_ id: String, model: AppModel) -> Bool {
        if direct {
            return model.items[id]?.mark == .marked
        }
        return ids.contains(id)
    }

    @discardableResult
    func toggle(_ id: String, model: AppModel) -> String? {
        if direct {
            if let item = model.items[id], item.mark == MarkState.marked {
                model.mark(id, MarkState.none)
            } else {
                model.mark(id, MarkState.marked)
            }
            objectWillChange.send()
            return nil
        }
        if ids.contains(id) {
            ids.remove(id)
            return nil
        }
        if ids.count >= limit {
            return "一次最多 \(limit) 張，請先取消一些或分組處理"
        }
        ids.insert(id)
        return nil
    }

    func selectAll(_ source: [String]) -> String? {
        let first = Array(source.prefix(limit))
        ids = Set(first)
        if source.count > limit {
            return "一次最多 \(limit) 張，已勾選前 \(limit) 張"
        }
        return nil
    }

    func invert(_ source: [String]) -> String? {
        let complement = source.filter { !ids.contains($0) }
        if complement.count > limit {
            ids = Set(complement.prefix(limit))
            return "反轉後超過 \(limit) 張，已改為勾選前 \(limit) 張未選的"
        }
        ids = Set(complement)
        return nil
    }

    func clear() {
        ids.removeAll()
    }
}

struct DirectMarkBar: View {
    @ObservedObject var model: AppModel
    let count: Int
    let scope: [String]
    var onReview: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("已勾選 \(count) 張")
                    .font(.callout.bold())
                    .foregroundStyle(.white)
                Text("預覽頁按勾選即加入待刪")
                    .font(.caption2)
                    .foregroundStyle(Theme.sub)
            }

            Spacer()

            Button {
                model.clearMarks(in: scope)
            } label: {
                Text("清除")
                    .font(.caption.bold())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Theme.card)
                    .foregroundStyle(Theme.sub)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            Button {
                model.persistMarks()
                onReview()
            } label: {
                Text("加入待刪（\(count) 張）")
                    .font(.callout.bold())
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(count == 0 ? Theme.card : Theme.accent)
                    .foregroundStyle(count == 0 ? Theme.sub : Color.white)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(count == 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Theme.panel.opacity(0.98))
    }
}

struct PhotoPagerView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var box: SelectionBox

    let ids: [String]
    let startID: String

    @Environment(\.dismiss) var dismiss

    @State private var index: Int

    init(model: AppModel, ids: [String], startID: String, box: SelectionBox) {
        self.model = model
        self.box = box
        var list = ids
        var start = 0
        if let found = list.firstIndex(of: startID) {
            start = found
        } else {
            list.insert(startID, at: 0)
        }
        self.ids = list
        self.startID = startID
        _index = State(initialValue: start)
    }
    @State private var scale: CGFloat = 1
    @State private var baseScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var baseOffset: CGSize = .zero
    @State private var dragX: CGFloat = 0
    @State private var hint: String?

    private var currentID: String? { ids[safe: index] }

    private var isVideo: Bool {
        guard let id = currentID else { return false }
        return model.items[id]?.isVideo == true
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let id = currentID {
                if isVideo {
                    VideoPageView(id: id)
                        .offset(x: dragX)
                } else {
                    AsyncPhoto(id: id, size: 1600, fill: false, quality: .preview)
                        .scaleEffect(scale)
                        .offset(x: offset.width + dragX, y: offset.height)
                        .simultaneousGesture(
                            MagnificationGesture()
                                .onChanged { value in
                                    scale = min(max(baseScale * value, 1), 6)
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
                }
            }

            overlay
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 15)
                .onChanged { value in
                    if scale > 1.01 {
                        offset = CGSize(
                            width: baseOffset.width + value.translation.width,
                            height: baseOffset.height + value.translation.height
                        )
                    } else {
                        dragX = value.translation.width
                    }
                }
                .onEnded { value in
                    if scale > 1.01 {
                        baseOffset = offset
                        return
                    }
                    let dx = value.translation.width
                    let dy = value.translation.height
                    withAnimation(.easeOut(duration: 0.2)) { dragX = 0 }

                    if dy > 90 && dy > abs(dx) * 1.5 {
                        markAndAdvance()
                        return
                    }
                    if dx > 60 {
                        goNext()
                    } else if dx < -60 {
                        goPrev()
                    }
                }
        )
        .onDisappear {
            if box.direct { model.persistMarks() }
        }
    }

    private var overlay: some View {
        VStack {
            HStack(spacing: 10) {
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

                Spacer()

                Text("\(min(index + 1, max(ids.count, 1))) / \(ids.count)")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.black.opacity(0.5))
                    .clipShape(Capsule())

                Spacer()

                Button {
                    toggleSelection()
                } label: {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isSelected ? Theme.danger : .white)
                        .padding(8)
                        .background(Color.black.opacity(0.55))
                        .clipShape(Circle())
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)

            Spacer()

            VStack(spacing: 8) {
                if let hint = hint {
                    Text(hint)
                        .font(.caption2)
                        .foregroundStyle(Theme.suggest)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.black.opacity(0.5))
                        .clipShape(Capsule())
                }

                if let id = currentID, let item = model.items[id] {
                    Text(dateText(item.creation) + " · " + byteText(item.fileSize))
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.85))
                }

                Text(isVideo ? "點畫面播放／暫停 · 右滑下一張 · 左滑上一張 · 下滑加入待刪" : "下滑加入待刪並看下一張 · 右滑下一張 · 左滑上一張")
                    .font(.caption2)
                    .foregroundStyle(Theme.sub)

                Button {
                    toggleSelection()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        Text(isSelected ? "已勾選，點一下取消" : "勾選加入待刪")
                        if !box.direct {
                            Text("· 已選 \(box.count)")
                                .font(.caption2)
                        }
                    }
                    .font(.callout.bold())
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(isSelected ? Theme.danger : Theme.accent)
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
                }
            }
            .padding(.bottom, 24)
        }
    }

    private var isSelected: Bool {
        guard let id = currentID else { return false }
        return box.isOn(id, model: model)
    }

    private func toggleSelection() {
        guard let id = currentID else { return }
        let message = box.toggle(id, model: model)
        hint = message
        if message == nil {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                hint = nil
            }
        }
    }

    /// 向下滑：把目前這張加入待刪，然後自動滑到下一張
    private func markAndAdvance() {
        guard let id = currentID else { return }
        if !box.isOn(id, model: model) {
            _ = box.toggle(id, model: model)
        }
        if box.direct {
            model.persistMarks()
        }
        if index < ids.count - 1 {
            goNext()
        } else {
            hint = "已到最後一張"
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { self.hint = nil }
        }
    }

    private func goNext() {
        guard index < ids.count - 1 else { return }
        resetZoom()
        index += 1
    }

    private func goPrev() {
        guard index > 0 else { return }
        resetZoom()
        index -= 1
    }

    private func resetZoom() {
        scale = 1
        baseScale = 1
        offset = .zero
        baseOffset = .zero
    }
}
