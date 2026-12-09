import SwiftUI
import Photos
import UIKit

struct ContentView: View {
    @StateObject private var model = AppModel()
    @State private var status: PHAuthorizationStatus? = nil

    var body: some View {
        Group {
            if let status = status {
                if status == .authorized || status == .limited {
                    mainTabs
                } else {
                    permissionView
                }
            } else {
                ZStack {
                    Theme.bg.ignoresSafeArea()
                    ProgressView().tint(Theme.accent)
                }
            }
        }
        .preferredColorScheme(.dark)
        .onAppear(perform: checkPermission)
    }

    private var mainTabs: some View {
        TabView {
            HomeView(model: model)
                .tabItem { Label("智能整理", systemImage: "sparkles") }

            BrowserView(model: model, ids: model.order, title: "自由瀏覽")
                .tabItem { Label("自由瀏覽", systemImage: "photo.on.rectangle") }

            ArchiveView(model: model)
                .tabItem { Label("歸檔", systemImage: "folder") }

            SettingsView(model: model)
                .tabItem { Label("設定", systemImage: "gearshape") }
        }
        .tint(Theme.accent)
        .onAppear {
            model.loadCache()
            if model.items.isEmpty {
                model.scan()
            }
        }
    }

    private var permissionView: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 18) {
                Image(systemName: "photo.stack")
                    .font(.system(size: 44))
                    .foregroundStyle(Theme.accent)
                Text("需要讀取你的相簿")
                    .font(.title3.bold())
                    .foregroundStyle(.white)
                Text("照片只在你的 iPhone 上分析，不會上傳。\n請選擇「所有照片」以獲得完整結果。")
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Theme.sub)
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    Text("前往設定開啟權限")
                        .font(.headline)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 13)
                        .background(Theme.accent)
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                }
                Button("重新檢查") {
                    checkPermission()
                }
                .font(.caption)
                .foregroundStyle(Theme.sub)
            }
            .padding(28)
        }
    }

    private func checkPermission() {
        let current = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        if current == .notDetermined {
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { newStatus in
                DispatchQueue.main.async {
                    status = newStatus
                }
            }
        } else {
            status = current
        }
    }
}
