import SwiftUI
import Photos
import UIKit

enum BrowserRoute: Identifiable {
    case archive(String)
    case review

    var id: String {
        switch self {
        case .archive(let id): return "archive-\(id)"
        case .review: return "review"
        }
    }
}

struct BrowserView: View {
    @ObservedObject var model: AppModel
    let ids: [String]
    let title: String

    @State private var index = 0
    @State private var zoom: CGFloat = 1
    @State private var toast: String?
    @State private var route: BrowserRoute?
    @State private var showMenu = false

    private var currentID: String? {
        ids[safe: index]
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Theme.bg.ignoresSafeArea()

                if ids.isEmpty {
                    EmptyHint(text: "沒有可瀏覽的照片")
                } else {
                    photoLayer(height: geo.size.height)
                }

                VStack {
                    topBar
                    Spacer()
                    bottomHints
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 20)
                    .onEnded { value in
                        handle(value.translation, height: geo.size.height)
                    }
            )
        }
        .onTapGesture(count: 2) {
            withAnimation(.easeInOut(duration: 0.15)) {
                zoom = zoom > 1 ? 1 : 2.4
            }
        }
        .onLongPressGesture {
            showMenu = true
        }
        .confirmationDialog("操作", isPresented: $showMenu, titleVisibility: .visible) {
            Button("上一張") { goPrev() }
            Button("下一張") { goNext() }
            Button("加入待刪") { markCurrent() }
            Button("歸檔") { route = .archive(currentID ?? "") }
            Button("查看全部待刪") { route = .review }
            Button("取消", role: .cancel) {}
        }
        .sheet(item: $route) { route in
            switch route {
            case .archive(let id):
                ArchiveSheet(model: model, assetID: id)
            case .review:
                ReviewView(model: model)
            }
        }
    }

    private func photoLayer(height: CGFloat) -> some View {
        Group {
            if let id = currentID {
                ZStack {
                    AsyncPhoto(id: id, size: 1600, fill: false, quality: .preview)
                        .scaleEffect(zoom)
                        .animation(.easeInOut(duration: 0.15), value: zoom)

                    VStack {
                        Spacer()
                        HStack(spacing: 8) {
                            if let item = model.items[id] {
                                Text(dateText(item.creation))
                                    .font(.caption2)
                                    .foregroundStyle(.white.opacity(0.85))
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(Color.black.opacity(0.55))
                                    .clipShape(Capsule())
                            }
                            Spacer()
                            if model.items[id]?.archived == true {
                                Image(systemName: "bookmark.fill")
                                    .font(.caption)
                                    .foregroundStyle(Theme.accent)
                                    .padding(7)
                                    .background(Color.black.opacity(0.55))
                                    .clipShape(Circle())
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.bottom, 74)
                    }
                }
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            Text("\(min(index + 1, max(ids.count, 1))) / \(ids.count)")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.85))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color.black.opacity(0.45))
                .clipShape(Capsule())

            if !title.isEmpty {
                Text(title)
                    .font(.caption2)
                    .foregroundStyle(Theme.sub)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(Color.black.opacity(0.35))
                    .clipShape(Capsule())
            }

            Spacer()

            if model.pendingCount > 0 {
                Button {
                    route = .review
                } label: {
                    Text("待刪 \(model.pendingCount)")
                        .font(.caption)
                        .foregroundStyle(Theme.danger)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.black.opacity(0.45))
                        .clipShape(Capsule())
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
    }

    private var bottomHints: some View {
        VStack(spacing: 8) {
            if let toast = toast {
                HStack(spacing: 10) {
                    Text(toast)
                        .font(.caption)
                        .foregroundStyle(.white)
                    Button("撤銷") {
                        if let id = currentID {
                            model.mark(id, .none)
                        }
                        self.toast = nil
                    }
                    .font(.caption.bold())
                    .foregroundStyle(.white)
                    Button {
                        self.toast = nil
                    } label: {
                        Image(systemName: "xmark")
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.7))
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(Theme.danger.opacity(0.92))
                .clipShape(Capsule())
            }

            if !model.onboardingDone && ids.count > 1 {
                Text("右滑下一張 · 左滑上一張 · 下滑待刪 · 上滑歸檔 · 長按更多")
                    .font(.caption2)
                    .foregroundStyle(Theme.sub)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.black.opacity(0.4))
                    .clipShape(Capsule())
            }
        }
        .padding(.bottom, 18)
    }

    private func handle(_ translation: CGSize, height: CGFloat) {
        guard zoom <= 1.01 else { return }
        let dx = translation.width
        let dy = translation.height

        if abs(dx) > abs(dy) * 1.4 {
            if dx < -70 {
                goNext()
            } else if dx > 70 {
                goPrev()
            }
        } else if abs(dy) > abs(dx) * 1.4 {
            if dy > height * 0.25 {
                markCurrent()
            } else if dy < -height * 0.25 {
                if let id = currentID { route = .archive(id) }
            }
        }
    }

    private func goNext() {
        guard index < ids.count - 1 else { return }
        withAnimation(.easeOut(duration: 0.18)) {
            index += 1
        }
        zoom = 1
        model.onboardingDone = true
    }

    private func goPrev() {
        guard index > 0 else { return }
        withAnimation(.easeOut(duration: 0.18)) {
            index -= 1
        }
        zoom = 1
        model.onboardingDone = true
    }

    private func markCurrent() {
        guard let id = currentID else { return }
        model.mark(id, .marked)
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
        toast = "已加入待刪 \(model.pendingCount)"
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
            if self.toast != nil {
                self.toast = nil
            }
        }
    }
}

struct GroupPickView: View {
    @ObservedObject var model: AppModel
    let group: PhotoGroup
    @Environment(\.dismiss) var dismiss

    @State private var selected: Set<String> = []
    @State private var previewID: String?
    @State private var hint: String?

    private let limit = 200

    private var keepID: String? { group.keepID }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        header

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 6)], spacing: 6) {
                            ForEach(Array(group.ids.prefix(400)), id: \.self) { id in
                                cell(id)
                            }
                        }
                        .padding(.horizontal, 14)

                        if group.ids.count > 400 {
                            Text("此組數量較大，只預覽前 400 張")
                                .font(.caption2)
                                .foregroundStyle(Theme.suggest)
                                .padding(.horizontal, 14)
                        }
                    }
                    .padding(.bottom, 110)
                }
            }
            .navigationTitle(group.kind.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("關閉") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                bottomBar
            }
        }
        .fullScreenCover(isPresented: Binding(
            get: { previewID != nil },
            set: { if !$0 { previewID = nil } }
        )) {
            if let id = previewID {
                PhotoPagerView(model: model, ids: group.ids, startID: id, selected: $selected)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let first = group.ids.first, let item = model.items[first] {
                Text(dateText(item.creation))
                    .font(.headline)
                    .foregroundStyle(.white)
            }
            Text("\(group.ids.count) 張 · \(byteText(model.bytes(of: group))) · 已選 \(selected.count) 張（上限 \(limit)）")
                .font(.caption)
                .foregroundStyle(Theme.sub)
            if let hint = hint {
                Text(hint)
                    .font(.caption2)
                    .foregroundStyle(Theme.suggest)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
    }

    private var bottomBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Button("清空") {
                    selected.removeAll()
                    hint = nil
                }
                .buttonStyle(MinorButtonStyle())

                Button("全選") {
                    selectAll()
                }
                .buttonStyle(MinorButtonStyle())

                Button("反轉") {
                    invert()
                }
                .buttonStyle(MinorButtonStyle())

                Spacer()

                Button {
                    model.markMany(Array(selected))
                    dismiss()
                } label: {
                    Text("加入待刪（\(selected.count) 張）")
                        .font(.callout.bold())
                        .padding(.horizontal, 16)
                        .padding(.vertical, 11)
                        .background(selected.isEmpty ? Theme.card : Theme.accent)
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                }
                .disabled(selected.isEmpty)
            }

            Text("預設全部不勾；點照片可放大查看，右下角圓圈勾選，一次最多 \(limit) 張")
                .font(.caption2)
                .foregroundStyle(Theme.sub)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Theme.panel)
    }

    private func selectAll() {
        let first = Array(group.ids.prefix(limit))
        selected = Set(first)
        if group.ids.count > limit {
            hint = "一次最多 \(limit) 張，已勾選前 \(limit) 張"
        } else {
            hint = nil
        }
    }

    private func invert() {
        let complement = group.ids.filter { !selected.contains($0) }
        if complement.count > limit {
            selected = Set(complement.prefix(limit))
            hint = "反轉後超過 \(limit) 張，已改為勾選前 \(limit) 張未選的"
        } else {
            selected = Set(complement)
            hint = nil
        }
    }

    private func toggle(_ id: String) {
        if selected.contains(id) {
            selected.remove(id)
            hint = nil
        } else {
            if selected.count >= limit {
                hint = "一次最多 \(limit) 張，請先取消一些或分組處理"
                return
            }
            selected.insert(id)
            hint = nil
        }
    }

    private func cell(_ id: String) -> some View {
        let isKeep = keepID == id
        let isOn = selected.contains(id)
        let suggested = model.suggestedIDs.contains(id)
        return ZStack(alignment: .bottomTrailing) {
            Button {
                previewID = id
            } label: {
                AsyncPhoto(id: id, size: 300)
                    .frame(width: 104, height: 104)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(isOn ? Theme.danger : (isKeep ? Theme.keep : (suggested ? Theme.suggest.opacity(0.5) : Color.white.opacity(0.12))),
                                    lineWidth: isOn ? 2.5 : 1.5)
                    )
            }
            .buttonStyle(.plain)

            Button {
                toggle(id)
            } label: {
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 19))
                    .foregroundStyle(isOn ? Theme.danger : Color.white.opacity(0.9))
                    .padding(3)
                    .background(Color.black.opacity(0.45))
                    .clipShape(Circle())
            }
            .padding(3)
        }
        .overlay(alignment: .bottomLeading) {
            if isKeep {
                badge("建議保留", Theme.keep)
            } else if suggested {
                badge("建議刪除", Theme.suggest)
            }
        }
    }

    private func badge(_ text: String, _ color: Color) -> some View {
        Text(text)
            .font(.system(size: 9))
            .foregroundStyle(.black)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(color)
            .clipShape(Capsule())
            .padding(4)
    }
}

struct MinorButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.caption.bold())
            .foregroundStyle(Theme.sub)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Theme.card)
            .clipShape(Capsule())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

enum DeletePrompt: Identifiable {
    case split(Int)
    case next(batch: Int, remaining: Int)
    case done(Int)
    case stopped(String)

    var id: String {
        switch self {
        case .split(let total): return "split-\(total)"
        case .next(let batch, let remaining): return "next-\(batch)-\(remaining)"
        case .done(let total): return "done-\(total)"
        case .stopped(let text): return "stop-\(text)"
        }
    }
}

struct ReviewView: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) var dismiss

    @State private var prompt: DeletePrompt?
    @State private var deleting = false
    @State private var deletedTotal = 0
    @State private var batchNo = 0

    private let batchSize = 400

    private var pendingItems: [PhotoItem] {
        model.items.values.filter { $0.mark == .marked }.sorted { $0.creation > $1.creation }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("待刪 \(pendingItems.count) 張 · 預計釋放 \(byteText(model.pendingBytes))")
                            .font(.headline)
                            .foregroundStyle(.white)
                        Text("刪除後可在系統「最近刪除」還原 30 天；一次最多刪 \(batchSize) 張，超過會分批。")
                            .font(.caption2)
                            .foregroundStyle(Theme.sub)

                        if pendingItems.isEmpty {
                            EmptyHint(text: "還沒有標記任何照片")
                        } else {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 94), spacing: 6)], spacing: 6) {
                                ForEach(pendingItems.prefix(200)) { item in
                                    cell(item)
                                }
                            }
                            if pendingItems.count > 200 {
                                Text("僅顯示前 200 張（刪除仍會處理全部）")
                                    .font(.caption2)
                                    .foregroundStyle(Theme.suggest)
                            }
                        }
                    }
                    .padding(14)
                }
            }
            .navigationTitle("待刪審核")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("關閉") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                bottomBar
            }
        }
        .alert(item: $prompt) { item in
            switch item {
            case .split(let total):
                let batches = (total + batchSize - 1) / batchSize
                return Alert(
                    title: Text("將分 \(batches) 批刪除"),
                    message: Text("共 \(total) 張，每批最多 \(batchSize) 張。每批都會彈出一次系統確認，全部完成後才算結束。"),
                    primaryButton: .destructive(Text("開始第 1 批")) {
                        startBatch()
                    },
                    secondaryButton: .cancel(Text("取消"))
                )
            case .next(let batch, let remaining):
                return Alert(
                    title: Text("第 \(batch) 批完成"),
                    message: Text("已刪 \(deletedTotal) 張，還剩 \(remaining) 張。要繼續下一批嗎？"),
                    primaryButton: .default(Text("繼續")) {
                        startBatch()
                    },
                    secondaryButton: .cancel(Text("稍後再刪"))
                )
            case .done(let total):
                return Alert(
                    title: Text("刪除完成"),
                    message: Text("本次共刪除 \(total) 張，可在「最近刪除」還原 30 天。"),
                    dismissButton: .default(Text("好"))
                )
            case .stopped(let text):
                return Alert(
                    title: Text("已停止"),
                    message: Text(text),
                    dismissButton: .default(Text("知道了"))
                )
            }
        }
    }

    private var bottomBar: some View {
        VStack(spacing: 8) {
            if deleting {
                HStack(spacing: 8) {
                    ProgressView().tint(Theme.danger)
                    Text("正在刪除第 \(batchNo) 批 · 已刪 \(deletedTotal) 張")
                        .font(.caption)
                        .foregroundStyle(.white)
                }
                .padding(.vertical, 4)
            } else {
                HStack(spacing: 10) {
                    Button("清空標記") {
                        model.clearPending()
                    }
                    .font(.caption)
                    .foregroundStyle(Theme.sub)

                    Spacer()

                    Button {
                        requestDelete()
                    } label: {
                        Text(buttonTitle)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 11)
                            .background(pendingItems.isEmpty ? Theme.card : Theme.danger)
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                    }
                    .disabled(pendingItems.isEmpty)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Theme.panel)
    }

    private var buttonTitle: String {
        let count = pendingItems.count
        if count > batchSize {
            let batches = (count + batchSize - 1) / batchSize
            return "分批刪除（\(count) 張 / \(batches) 批）"
        }
        return "確認刪除 \(count) 張"
    }

    private func requestDelete() {
        let count = model.pendingCount
        guard count > 0 else { return }
        deletedTotal = 0
        batchNo = 0
        if count > batchSize {
            prompt = .split(count)
        } else {
            startBatch()
        }
    }

    private func startBatch() {
        let ids = Array(model.pendingIDs.prefix(batchSize))
        guard !ids.isEmpty else {
            prompt = .done(deletedTotal)
            return
        }
        deleting = true
        batchNo += 1
        model.deleteItems(ids) { count, error in
            deleting = false
            deletedTotal += count
            if count == 0 {
                let text = error ?? "這一批沒有刪除任何照片（可能在系統確認視窗按了取消）"
                prompt = .stopped(text + "\n已刪 \(deletedTotal) 張，剩餘的仍保留在待刪清單。")
                return
            }
            if model.pendingCount > 0 {
                prompt = .next(batch: batchNo, remaining: model.pendingCount)
            } else {
                prompt = .done(deletedTotal)
            }
        }
    }

    private func cell(_ item: PhotoItem) -> some View {
        ZStack(alignment: .topTrailing) {
            AsyncPhoto(id: item.id, size: 260)
                .frame(width: 94, height: 94)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Theme.danger.opacity(0.65), lineWidth: 1.5)
                )

            Button {
                model.mark(item.id, .none)
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(Theme.danger)
                    .padding(4)
            }
        }
    }
}
