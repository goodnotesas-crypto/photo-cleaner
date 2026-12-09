import SwiftUI
import Photos

struct NewAlbumSheet: View {
    @ObservedObject var model: AppModel
    @State private var name = ""
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                VStack(spacing: 16) {
                    TextField("相冊名稱", text: $name)
                        .textFieldStyle(.plain)
                        .padding(12)
                        .background(Theme.card)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    Spacer()
                }
                .padding(16)
            }
            .navigationTitle("新建歸檔相冊")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("建立") {
                        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        model.createAlbum(trimmed.isEmpty ? "歸檔" : trimmed) {
                            dismiss()
                        }
                    }
                    .foregroundStyle(Theme.accent)
                }
            }
        }
    }
}

struct ArchiveView: View {
    @ObservedObject var model: AppModel
    @State private var showNew = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if model.albums.isEmpty {
                        Text("還沒有相冊，點右上角新建")
                            .foregroundStyle(Theme.sub)
                            .listRowBackground(Theme.card)
                    }
                    ForEach(model.albums, id: \.localIdentifier) { album in
                        NavigationLink {
                            AlbumDetailView(model: model, album: album)
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "folder.fill")
                                    .foregroundStyle(Theme.accent)
                                Text(album.localizedTitle ?? "未命名")
                                    .foregroundStyle(.white)
                                Spacer()
                                Text("\(model.albumCounts[album.localIdentifier] ?? 0)")
                                    .font(.caption)
                                    .foregroundStyle(Theme.sub)
                            }
                        }
                        .listRowBackground(Theme.card)
                        .swipeActions {
                            Button(role: .destructive) {
                                model.deleteAlbum(album)
                                message = "已刪除相冊（照片仍保留在相簿）"
                            } label: {
                                Label("刪除", systemImage: "trash")
                            }
                        }
                    }
                } header: {
                    Text("歸檔相冊").foregroundStyle(Theme.sub)
                }

                Section {
                    Text("歸檔＝把照片加入相冊（引用），原圖仍在系統相簿，不佔額外空間。")
                        .font(.caption2)
                        .foregroundStyle(Theme.sub)
                        .listRowBackground(Theme.card)
                    Text("iOS 不允許第三方 App 重命名系統相冊，改名請在系統「照片」App 操作。")
                        .font(.caption2)
                        .foregroundStyle(Theme.sub)
                        .listRowBackground(Theme.card)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle("歸檔")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showNew = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
        }
        .sheet(isPresented: $showNew) {
            NewAlbumSheet(model: model)
        }
        .alert("提示", isPresented: Binding(
            get: { message != nil },
            set: { if !$0 { message = nil } }
        )) {
            Button("知道了") { message = nil }
        } message: {
            Text(message ?? "")
        }
        .onAppear {
            model.reloadAlbums()
        }
    }
}

struct AlbumDetailView: View {
    @ObservedObject var model: AppModel
    let album: PHAssetCollection

    @State private var assets: [PHAsset] = []

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()

            if assets.isEmpty {
                EmptyHint(text: "這個相冊還沒有照片")
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 6)], spacing: 6) {
                        ForEach(assets.prefix(300), id: \.localIdentifier) { asset in
                            AsyncPhoto(id: asset.localIdentifier, size: 300)
                                .frame(width: 104, height: 104)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }
                    .padding(14)
                }
            }
        }
        .navigationTitle(album.localizedTitle ?? "相冊")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: load)
    }

    private func load() {
        let fetched = PHAsset.fetchAssets(in: album, options: nil)
        var result: [PHAsset] = []
        fetched.enumerateObjects { asset, _, _ in
            result.append(asset)
        }
        assets = result
    }
}

struct ArchiveSheet: View {
    @ObservedObject var model: AppModel
    let assetID: String

    @Environment(\.dismiss) var dismiss
    @State private var containing: Set<String> = []
    @State private var showNew = false

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()

                List {
                    Section {
                        if model.albums.isEmpty {
                            Text("還沒有相冊，先新建一個")
                                .foregroundStyle(Theme.sub)
                                .listRowBackground(Theme.card)
                        }
                        ForEach(model.albums, id: \.localIdentifier) { album in
                            row(album)
                        }
                    } header: {
                        Text("歸檔到相冊").foregroundStyle(Theme.sub)
                    }

                    Section {
                        Button {
                            showNew = true
                        } label: {
                            Label("新建歸檔相冊", systemImage: "plus.circle")
                                .foregroundStyle(Theme.accent)
                        }
                        .listRowBackground(Theme.card)
                    }

                    Section {
                        Text("歸檔只是把照片加入相冊（一條引用），原圖仍留在系統相簿，不額外佔空間。")
                            .font(.caption2)
                            .foregroundStyle(Theme.sub)
                            .listRowBackground(Theme.card)
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("歸檔")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("關閉") { dismiss() }
                }
            }
        }
        .sheet(isPresented: $showNew) {
            NewAlbumSheet(model: model)
        }
        .onAppear {
            model.reloadAlbums()
            model.albumsContaining(assetID) { set in
                containing = set
            }
        }
    }

    private func row(_ album: PHAssetCollection) -> some View {
        let already = containing.contains(album.localIdentifier)
        return HStack(spacing: 10) {
            Image(systemName: "folder")
                .foregroundStyle(Theme.accent)
            Text(album.localizedTitle ?? "未命名")
                .foregroundStyle(.white)
            Spacer()
            if already {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark")
                    Text("已在此相冊")
                }
                .font(.caption)
                .foregroundStyle(Theme.accent)
            } else {
                Button("加入") {
                    model.archive(ids: [assetID], to: album) { _ in
                        containing.insert(album.localIdentifier)
                    }
                }
                .buttonStyle(.bordered)
                .tint(Theme.accent)
            }
        }
        .listRowBackground(Theme.card)
    }
}
