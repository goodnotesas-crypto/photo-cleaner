import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: AppModel
    @State private var showStats = false
    @State private var message: String?
    @State private var confirmClearCache = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        showStats = true
                    } label: {
                        Label("相簿統計", systemImage: "chart.bar")
                            .foregroundStyle(Theme.accent)
                    }
                    .listRowBackground(Theme.card)

                    Button {
                        model.scan()
                    } label: {
                        Label("重新完整掃描", systemImage: "arrow.clockwise")
                            .foregroundStyle(Theme.accent)
                    }
                    .disabled(model.isScanning)
                    .listRowBackground(Theme.card)

                    if model.isScanning {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(model.progressText)
                                .font(.caption)
                                .foregroundStyle(.white)
                            ProgressView(value: model.progress)
                                .tint(Theme.accent)
                        }
                        .listRowBackground(Theme.card)
                    }
                } header: {
                    Text("資料").foregroundStyle(Theme.sub)
                }

                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("相似判定寬鬆度：\(Int(model.similarThreshold))")
                            .font(.caption)
                            .foregroundStyle(.white)
                        Slider(value: Binding(
                            get: { model.similarThreshold },
                            set: { model.similarThreshold = $0; model.savePrefs() }
                        ), in: 4...24, step: 1)
                        .tint(Theme.accent)
                        Text("數字越小越嚴格。改完需要重新掃描才生效。")
                            .font(.caption2)
                            .foregroundStyle(Theme.sub)
                    }
                    .listRowBackground(Theme.card)

                    Toggle(isOn: Binding(
                        get: { model.skipRemoteOnly },
                        set: { model.skipRemoteOnly = $0; model.savePrefs() }
                    )) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("跳過僅存在 iCloud 的照片")
                                .foregroundStyle(.white)
                            Text("不觸發下載，避免流量與時間浪費")
                                .font(.caption2)
                                .foregroundStyle(Theme.sub)
                        }
                    }
                    .tint(Theme.accent)
                    .listRowBackground(Theme.card)
                } header: {
                    Text("分析").foregroundStyle(Theme.sub)
                }

                Section {
                    Toggle(isOn: Binding(
                        get: { !model.onboardingDone },
                        set: { model.onboardingDone = !$0; model.savePrefs() }
                    )) {
                        Text("顯示手勢提示").foregroundStyle(.white)
                    }
                    .tint(Theme.accent)
                    .listRowBackground(Theme.card)

                    Button {
                        model.onboardingDone = false
                        message = "手勢提示已重新開啟"
                    } label: {
                        Label("重新播放手勢引導", systemImage: "hand.draw")
                            .foregroundStyle(Theme.accent)
                    }
                    .listRowBackground(Theme.card)
                } header: {
                    Text("手勢").foregroundStyle(Theme.sub)
                }

                Section {
                    Button {
                        confirmClearCache = true
                    } label: {
                        Label("清除本機索引快取", systemImage: "trash")
                            .foregroundStyle(Theme.danger)
                    }
                    .listRowBackground(Theme.card)
                } header: {
                    Text("疑難排解").foregroundStyle(Theme.sub)
                }

                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("全部在本機完成")
                            .font(.subheadline.bold())
                            .foregroundStyle(.white)
                        Text("照片分析（截圖判斷、相似比對、純色偵測）都只在你的 iPhone 上運算，不上傳任何伺服器。App 也不主動從 iCloud 下載原圖。")
                            .font(.caption)
                            .foregroundStyle(Theme.sub)
                        Text("隱私類照片（證件、護照、體檢）目前不會被自動隱藏，iOS 也不允許第三方 App 修改「已隱藏」狀態，需要你在系統相簿手動操作。")
                            .font(.caption)
                            .foregroundStyle(Theme.sub)
                    }
                    .listRowBackground(Theme.card)
                } header: {
                    Text("隱私").foregroundStyle(Theme.sub)
                }

                Section {
                    HStack {
                        Text("版本").foregroundStyle(Theme.sub)
                        Spacer()
                        Text("build v11").foregroundStyle(.white)
                    }
                    .listRowBackground(Theme.card)
                    HStack {
                        Text("已索引").foregroundStyle(Theme.sub)
                        Spacer()
                        Text("\(model.items.count) 項").foregroundStyle(.white)
                    }
                    .listRowBackground(Theme.card)
                } header: {
                    Text("關於").foregroundStyle(Theme.sub)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle("設定")
            .confirmationDialog("清除本機快取？", isPresented: $confirmClearCache, titleVisibility: .visible) {
                Button("清除", role: .destructive) {
                    model.clearCacheAndReset()
                    message = "快取已清除，下次掃描會重新分析"
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("只刪除本機的索引資料，不會影響任何照片。")
            }
        }
        .sheet(isPresented: $showStats) {
            StatsView(model: model)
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
}
