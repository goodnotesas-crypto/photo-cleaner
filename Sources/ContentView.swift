import SwiftUI
import Photos
import UIKit

struct ContentView: View {
    @State private var authStatus: PHAuthorizationStatus = .notDetermined
    @State private var photoCount: Int = 0
    @State private var videoCount: Int = 0
    @State private var hiddenCount: Int = 0
    @State private var isScanning = false
    @State private var scanSeconds: Double = 0
    @State private var alertMessage = ""
    @State private var showAlert = false

    private let buildTag = "build v4"

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 22) {
                Text("相簿整理")
                    .font(.largeTitle.bold())
                    .foregroundStyle(.purple)

                Text(buildTag)
                    .font(.caption2)
                    .foregroundStyle(.purple.opacity(0.7))

                content

                Text("所有運算都在本機完成，不會上傳任何照片")
                    .font(.caption2)
                    .foregroundStyle(.gray.opacity(0.5))
                    .padding(.top, 12)
            }
            .padding(28)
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

    @ViewBuilder
    private var content: some View {
        if authStatus == .authorized || authStatus == .limited {
            VStack(spacing: 14) {
                Text("\(photoCount)")
                    .font(.system(size: 72, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)

                Text("張照片")
                    .font(.subheadline)
                    .foregroundStyle(.gray)

                HStack(spacing: 18) {
                    statChip(title: "視頻", value: "\(videoCount)")
                    statChip(title: "已隱藏", value: "\(hiddenCount)")
                    statChip(title: "耗時", value: String(format: "%.1fs", scanSeconds))
                }
                .padding(.top, 6)

                if authStatus == .limited {
                    Text("目前是「有限存取」，只看到你授權的部分照片")
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .multilineTextAlignment(.center)
                        .padding(.top, 4)

                    Button("去設定開放更多照片") {
                        openSystemSettings()
                    }
                    .font(.caption)
                    .foregroundStyle(.purple)
                }

                Button {
                    startScan()
                } label: {
                    HStack(spacing: 8) {
                        if isScanning {
                            ProgressView()
                                .tint(.white)
                        }
                        Text(isScanning ? "掃描中…" : "重新掃描")
                    }
                    .padding(.horizontal, 30)
                    .padding(.vertical, 12)
                    .background(isScanning ? Color.purple.opacity(0.4) : Color.purple)
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
                }
                .disabled(isScanning)
                .padding(.top, 10)
            }
        } else if authStatus == .denied || authStatus == .restricted {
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
        } else {
            VStack(spacing: 14) {
                Text("需要相簿權限才能開始")
                    .foregroundStyle(.gray)
                Button("允許存取相簿") {
                    requestPermission()
                }
                .buttonStyle(.borderedProminent)
                .tint(.purple)
            }
        }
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

    private func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    private func refreshStatus() {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        authStatus = status
        if status == .authorized || status == .limited {
            startScan()
        }
    }

    private func requestPermission() {
        PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
            DispatchQueue.main.async {
                self.authStatus = status
                if status == .authorized || status == .limited {
                    self.startScan()
                } else {
                    self.alertMessage = "沒有取得相簿權限。請到「設定 → 相簿整理 → 照片」開啟「所有照片」。"
                    self.showAlert = true
                }
            }
        }
    }

    private func startScan() {
        guard !isScanning else { return }
        isScanning = true
        let started = Date()

        let options = PHFetchOptions()
        options.includeHiddenAssets = true
        let assets = PHAsset.fetchAssets(with: options)
        let total = assets.count

        DispatchQueue.global(qos: .userInitiated).async {
            var photos = 0
            var videos = 0
            var hidden = 0

            for index in 0..<total {
                let asset = assets.object(at: index)
                if asset.isHidden { hidden += 1 }
                if asset.mediaType == .video {
                    videos += 1
                } else if asset.mediaType == .image {
                    photos += 1
                }
            }

            let elapsed = Date().timeIntervalSince(started)

            DispatchQueue.main.async {
                self.photoCount = photos
                self.videoCount = videos
                self.hiddenCount = hidden
                self.scanSeconds = elapsed
                self.isScanning = false
            }
        }
    }
}