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
    @State private var initialized = false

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
                    .padding(.bottom, 100)
                }
            }
            .navigationTitle(group.kind.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("全選") {
                        selected = Set(group.ids)
                    }
                    .font(.caption)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("關閉") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 8) {
                    Text("點照片可放大查看，右下角圓圈勾選要刪的；確認後才進待刪清單")
                        .font(.caption2)
                        .foregroundStyle(Theme.sub)
                        .multilineTextAlignment(.center)
                    Button {
                        model.markMany(Array(selected))
                        dismiss()
                    } label: {
                        Text("加入待刪（\(selected.count) 張）")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(selected.isEmpty ? Theme.card : Theme.accent)
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                    }
                    .disabled(selected.isEmpty)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Theme.panel)
            }
        }
        .onAppear {
            if !initialized {
                initialized = true
                selected = suggestionSet()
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
            Text("\(group.ids.count) 張 · \(byteText(model.bytes(of: group))) · 已選 \(selected.count) 張")
                .font(.caption)
                .foregroundStyle(Theme.sub)
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
    }

    private func suggestionSet() -> Set<String> {
        guard model.canSuggest(group) else { return [] }
        if let keep = keepID {
            return Set(group.ids.filter { $0 != keep })
        }
        return Set(group.ids)
    }

    private func toggle(_ id: String) {
        if selected.contains(id) {
            selected.remove(id)
        } else {
            selected.insert(id)
        }
    }

    private func cell(_ id: String) -> some View {
        let isKeep = keepID == id
        let isOn = selected.contains(id)
        return ZStack(alignment: .bottomTrailing) {
            Button {
                previewID = id
            } label: {
                AsyncPhoto(id: id, size: 300)
                    .frame(width: 104, height: 104)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(isOn ? Theme.danger : (isKeep ? Theme.keep : Color.white.opacity(0.15)),
                                    lineWidth: isOn || isKeep ? 2.5 : 1)
                    )
            }
            .buttonStyle(.plain)

            Button {
                toggle(id)
            } label: {
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 19))
                    .foregroundStyle(isOn ? Theme.danger : Color.white.opacity(0.85))
                    .padding(3)
                    .background(Color.black.opacity(0.4))
                    .clipShape(Circle())
            }
            .padding(3)
        }
        .overlay(alignment: .bottomLeading) {
            if isKeep {
                Text("建議保留")
                    .font(.system(size: 9))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(Theme.keep)
                    .clipShape(Capsule())
                    .padding(4)
            }
        }
    }
}

struct ReviewView: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) var dismiss
    @State private var message: String?
    @State private var working = false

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
                        Text("刪除後可在系統「最近刪除」還原 30 天")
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
                                Text("僅顯示前 200 張")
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
        .alert("提示", isPresented: Binding(
            get: { message != nil },
            set: { if !$0 { message = nil } }
        )) {
            Button("知道了") { message = nil }
        } message: {
            Text(message ?? "")
        }
    }

    private var bottomBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Button("清空標記") {
                    model.clearPending()
                }
                .font(.caption)
                .foregroundStyle(Theme.sub)

                Spacer()

                if working {
                    ProgressView().tint(Theme.danger)
                } else {
                    Button {
                        confirmDelete()
                    } label: {
                        Text("確認刪除 \(pendingItems.count) 張")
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

    private func confirmDelete() {
        working = true
        model.deletePending { count, error in
            working = false
            if count > 0 {
                message = "已刪除 \(count) 張，可在「最近刪除」還原 30 天"
            } else {
                message = error ?? "刪除失敗，請確認權限為「所有照片」"
            }
        }
    }
}
