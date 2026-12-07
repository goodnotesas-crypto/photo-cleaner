import SwiftUI
import Photos

struct ContentView: View {
    @State private var authStatus: PHAuthorizationStatus = .notDetermined
    @State private var totalCount: Int = 0
    @State private var libraryCount: Int = 0

    private let buildTag = "build v2"

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 26) {
                Text("相簿整理")
                    .font(.largeTitle.bold())
                    .foregroundStyle(.purple)

                Text(buildTag)
                    .font(.caption2)
                    .foregroundStyle(.purple.opacity(0.7))

                switch authStatus {
                case .authorized, .limited:
                    VStack(spacing: 8) {
                        Text("\(libraryCount)")
                            .font(.system(size: 68, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("張照片在使用者圖庫")
                            .font(.subheadline)
                            .foregroundStyle(.gray)
                        Text("全部可見 \(totalCount) 張")
                            .font(.caption)
                            .foregroundStyle(.gray.opacity(0.6))
                    }

                    if authStatus == .limited {
                        Text("目前是「有限存取」，只看到部分照片")
                            .font(.caption)
                            .foregroundStyle(.orange)
                            .multilineTextAlignment(.center)
                    }

                    Button("重新掃描") {
                        scan()
                    }
                    .buttonStyle(.bordered)
                    .tint(.purple)

                case .denied, .restricted:
                    Text("相簿權限被拒絕")
                        .foregroundStyle(.orange)
                    Text("請到「設定 → 隱私權與安全性 → 照片」開啟")
                        .font(.caption)
                        .foregroundStyle(.gray)
                        .multilineTextAlignment(.center)

                default:
                    Text("需要相簿權限才能開始")
                        .foregroundStyle(.gray)
                    Button("允許存取相簿") {
                        requestPermission()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.purple)
                }

                Text("所有運算都在本機完成，不會上傳任何照片")
                    .font(.caption2)
                    .foregroundStyle(.gray.opacity(0.5))
                    .padding(.top, 18)
            }
            .padding(28)
        }
        .onAppear {
            authStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)
            if authStatus == .authorized || authStatus == .limited {
                scan()
            }
        }
    }

    private func requestPermission() {
        PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
            DispatchQueue.main.async {
                authStatus = status
                if status == .authorized || status == .limited {
                    scan()
                }
            }
        }
    }

    private func scan() {
        let options = PHFetchOptions()
        options.includeHiddenAssets = false
        let result = PHAsset.fetchAssets(with: options)

        var library = 0
        result.enumerateObjects { asset, _, _ in
            if asset.sourceType == .typeUserLibrary {
                library += 1
            }
        }

        let total = result.count
        DispatchQueue.main.async {
            totalCount = total
            libraryCount = library
        }
    }
}