import SwiftUI
import Photos
import UIKit

struct ContentView: View {
    @State private var authStatus: PHAuthorizationStatus = .notDetermined
    @State private var photoCount = 0
    @State private var videoCount = 0
    @State private var hiddenCount = 0
    @State private var isScanning = false
    @State private var scanSeconds: Double = 0
    @State private var alertMessage = ""
    @State private var showAlert = false

    @State private var duplicateGroups: [[PHAsset]] = []
    @State private var largeVideos: [PHAsset] = []
    @State private var screenshots: [PHAsset] = []
    @State private var lowResPhotos: [PHAsset] = []
    @State private var selected: Set<String> = []
    @State private var selectedTab = 0

    private let buildTag = "build v5"

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 6) {
                VStack(spacing: 2) {
                    Text("相簿整理")
                        .font(.title2.bold())
                        .foregroundStyle(.purple)
                    Text(buildTag)
                        .font(.caption2)
                        .foregroundStyle(.purple.opacity(0.7))
                }
                .padding(.top, 6)

                if authStatus == .authorized || authStatus == .limited {
                    tabs
                } else if authStatus == .denied || authStatus == .restricted {
                    deniedView
                } else {
                    requestView
                }
            }
        }
        .alert("提示", isPresented: $showAlert) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text(alertMessage)
        }
        .onAppear {
            refreshStatus()
        }
    }

    private var tabs: some View {
        TabView(selection: $selectedTab) {
            statsPage
                .tag(0)
                .tabItem { Label("統計", systemImage: "chart.bar") }
            duplicatePage
                .tag(1)
                .tabItem { Label("重複", systemImage: "square.on.square") }
            gridPage(items: largeVideos, title: "大檔影片",
                     hint: "檔案超過 200MB 或時長超過 3 分鐘")
                .tag(2)
                .tabItem { Label("大影片", systemImage: "video") }
            gridPage(items: screenshots, title: "截圖",
                     hint: "系統標記的螢幕截圖，通常價值最高")
                .tag(3)
                .tabItem { Label("截圖", systemImage: "crop") }
            gridPage(items: lowResPhotos, title: "低解析度",
                     hint: "短邊小於 1000 像素，多是轉存或縮圖")
                .tag(4)
                .tabItem { Label("低清", systemImage: "arrow.down.right.and.arrow.up.left") }
        }
        .tint(.purple)
    }

    private var statsPage: some View {
        ScrollView {
            VStack(spacing: 14) {
                Text("\(photoCount)")
                    .font(.system(size: 68, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                Text("張照片")
                    .font(.subheadline)
                    .foregroundStyle(.gray)

                HStack(spacing: 16) {
                    statChip(title: "視頻", value: "\(videoCount)")
                    statChip(title: "已隱藏", value: "\(hiddenCount)")
                    statChip(title: "耗時", value: String(format: "%.1fs", scanSeconds))
                }

                HStack(spacing: 16) {
                    statChip(title: "重複組", value: "\(duplicateGroups.count)")
                    statChip(title: "截圖", value: "\(screenshots.count)")
                    statChip(title: "大影片", value: "\(largeVideos.count)")
                }

                if authStatus == .limited {
                    Text("目前是有限存取，只看到部分照片")
                        .font(.caption)
                        .foregroundStyle(.orange)
                    Button("去設定開放更多照片") {
                        openSystemSettings()
                    }
                    .font(.caption)
                    .foregroundStyle(.purple)
                }

                Button {
                    startFullScan()
                } label: {
                    HStack(spacing: 8) {
                        if isScanning {
                            ProgressView().tint(.white)
                        }
                        Text(isScanning ? "掃描中…" : "重新完整掃描")
                    }
                    .padding(.horizontal, 30)
                    .padding(.vertical, 12)
                    .background(isScanning ? Color.purple.opacity(0.4) : Color.purple)
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
                }
                .disabled(isScanning)
                .padding(.top, 6)

                Text("所有運算都在本機完成，不會上傳任何照片")
                    .font(.caption2)
                    .foregroundStyle(.gray.opacity(0.5))
                    .padding(.top, 8)
            }
            .padding()
        }
    }

    private var duplicatePage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("重複組：\(duplicateGroups.count) 組")
                        .foregroundStyle(.white)
                        .font(.headline)
                    Spacer()
                    deleteButton
                }
                Text("以檔案大小與解析度判定，同一張圖存了多次")
                    .font(.caption2)
                    .foregroundStyle(.gray)

                if duplicateGroups.isEmpty {
                    Text("沒有找到重複照片")
                        .foregroundStyle(.gray)
                        .padding(.top, 30)
                } else {
                    ForEach(Array(duplicateGroups.enumerated()), id: \.offset) { index, group in
                        VStack(alignment: .leading, spacing: 6) {
                            Text("第 \(index + 1) 組 · \(group.count) 張")
                                .font(.caption)
                                .foregroundStyle(.purple)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 88), spacing: 6)], spacing: 6) {
                                ForEach(group.prefix(6), id: \.localIdentifier) { asset in
                                    cell(asset)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 12)
        }
    }

    private var deleteButton: some View {
        Group {
            if selected.isEmpty {
                Text("")
            } else {
                Button("刪除 \(selected.count) 張") {
                    deleteSelected()
                }
                .font(.caption)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.red)
                .foregroundStyle(.white)
                .clipShape(Capsule())
            }
        }
    }

    private func gridPage(items: [PHAsset], title: String, hint: String) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("\(title)：\(items.count)")
                        .foregroundStyle(.white)
                        .font(.headline)
                    Spacer()
                    deleteButton
                }
                Text(hint)
                    .font(.caption2)
                    .foregroundStyle(.gray)

                if items.isEmpty {
                    Text("沒有結果")
                        .foregroundStyle(.gray)
                        .padding(.top, 30)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 88), spacing: 6)], spacing: 6) {
                        ForEach(items.prefix(300), id: \.localIdentifier) { asset in
                            cell(asset)
                        }
                    }
                    if items.count > 300 {
                        Text("僅顯示前 300 張，共 \(items.count) 張")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                    }
                }
            }
            .padding(.horizontal, 12)
        }
    }

    private func cell(_ asset: PHAsset) -> some View {
        let id = asset.localIdentifier
        let isOn = selected.contains(id)
        return Button {
            if isOn {
                selected.remove(id)
            } else {
                selected.insert(id)
            }
        } label: {
            ZStack {
                ThumbnailView(asset: asset)
                    .frame(width: 88, height: 88)
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                if isOn {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.black.opacity(0.45))
                        .frame(width: 88, height: 88)
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.purple)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func statChip(title: String, value: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(.gray)
        }
        .frame(minWidth: 62)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.07))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var deniedView: some View {
        VStack(spacing: 12) {
            Text("相簿權限被拒絕")
                .foregroundStyle(.orange)
                .font(.headline)
            Text("請到「設定 → 相簿整理 → 照片」選擇「所有照片」")
                .font(.caption)
                .foregroundStyle(.gray)
                .multilineTextAlignment(.center)
            Button("重新檢查權限") {
                refreshStatus()
            }
            .buttonStyle(.bordered)
            .tint(.purple)
        }
        .padding()
    }

    private var requestView: some View {
        VStack(spacing: 14) {
            Text("需要相簿權限才能開始")
                .foregroundStyle(.gray)
            Button("允許存取相簿") {
                requestPermission()
            }
            .buttonStyle(.borderedProminent)
            .tint(.purple)
        }
        .padding()
    }

    private func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    private func refreshStatus() {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        authStatus = status
        if status == .authorized || status == .limited {
            startFullScan()
        }
    }

    private func requestPermission() {
        PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
            DispatchQueue.main.async {
                self.authStatus = status
                if status == .authorized || status == .limited {
                    self.startFullScan()
                } else {
                    self.alertMessage = "沒有取得相簿權限。請到「設定 → 相簿整理 → 照片」開啟「所有照片」。"
                    self.showAlert = true
                }
            }
        }
    }

    private func fileSize(of asset: PHAsset) -> Int {
        let resources = PHAssetResource.assetResources(for: asset)
        let value = resources.first?.value(forKey: "fileSize")
        return (value as? Int) ?? 0
    }

    private func startFullScan() {
        guard !isScanning else { return }
        isScanning = true
        selected.removeAll()
        let started = Date()

        DispatchQueue.global(qos: .userInitiated).async {
            let options = PHFetchOptions()
            options.includeHiddenAssets = true
            let assets = PHAsset.fetchAssets(with: options)

            var photos = 0
            var videos = 0
            var hidden = 0
            var shotList: [PHAsset] = []
            var largeList: [PHAsset] = []
            var lowResList: [PHAsset] = []
            var buckets: [String: [PHAsset]] = [:]

            for index in 0..<assets.count {
                let asset = assets.object(at: index)
                if asset.isHidden { hidden += 1 }

                if asset.mediaType == .video {
                    videos += 1
                    let size = self.fileSize(of: asset)
                    if size > 200 * 1024 * 1024 || asset.duration > 180 {
                        largeList.append(asset)
                    }
                } else if asset.mediaType == .image {
                    photos += 1

                    if asset.mediaSubtypes.contains(.photoScreenshot) {
                        shotList.append(asset)
                    }
                    if asset.pixelWidth < 1000 || asset.pixelHeight < 1000 {
                        lowResList.append(asset)
                    }

                    let size = self.fileSize(of: asset)
                    if size > 0 {
                        let key = "\(asset.pixelWidth)x\(asset.pixelHeight)-\(size)"
                        buckets[key, default: []].append(asset)
                    }
                }
            }

            let groups = buckets.values.filter { $0.count > 1 }
            let elapsed = Date().timeIntervalSince(started)

            DispatchQueue.main.async {
                self.photoCount = photos
                self.videoCount = videos
                self.hiddenCount = hidden
                self.scanSeconds = elapsed
                self.screenshots = shotList
                self.largeVideos = largeList
                self.lowResPhotos = lowResList
                self.duplicateGroups = Array(groups)
                self.isScanning = false
            }
        }
    }

    private func deleteSelected() {
        let ids = Array(selected)
        guard !ids.isEmpty else { return }
        let fetched = PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil)
        var toDelete: [PHAsset] = []
        fetched.enumerateObjects { asset, _, _ in
            toDelete.append(asset)
        }
        guard !toDelete.isEmpty else { return }

        PHPhotoLibrary.shared().performChanges({
            PHAssetChangeRequest.deleteAssets(toDelete as NSArray)
        }) { success, error in
            DispatchQueue.main.async {
                if success {
                    self.alertMessage = "已刪除 \(toDelete.count) 張，可在「最近刪除」還原 30 天"
                    self.selected.removeAll()
                    self.showAlert = true
                    self.startFullScan()
                } else {
                    self.alertMessage = error?.localizedDescription ?? "刪除失敗，確認權限為「所有照片」"
                    self.showAlert = true
                }
            }
        }
    }
}

struct ThumbnailView: View {
    let asset: PHAsset
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Color.white.opacity(0.06)
            if let image = image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ProgressView().tint(.gray)
            }
        }
        .onAppear {
            load()
        }
    }

    private func load() {
        guard image == nil else { return }
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = false
        PHImageManager.default().requestImage(
            for: asset,
            targetSize: CGSize(width: 220, height: 220),
            contentMode: .aspectFill,
            options: options
        ) { img, _ in
            if let img = img {
                DispatchQueue.main.async {
                    self.image = img
                }
            }
        }
    }
}