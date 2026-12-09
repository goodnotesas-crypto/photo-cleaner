import SwiftUI
import Photos

enum HomeRoute: Identifiable {
    case stats
    case review
    case group(PhotoGroup)

    var id: String {
        switch self {
        case .stats: return "stats"
        case .review: return "review"
        case .group(let g): return g.id
        }
    }
}

struct HomeView: View {
    @ObservedObject var model: AppModel
    @State private var route: HomeRoute?

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 12) {
                        if model.isScanning {
                            scanningCard
                        }

                        ForEach(sortedGroups) { group in
                            groupCard(group)
                        }

                        if !model.isScanning && sortedGroups.isEmpty {
                            EmptyHint(text: "還沒有分組結果，按右上角重新掃描")
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle("智能整理")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Group {
                        if model.pendingCount > 0 {
                            Button {
                                route = .review
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "trash")
                                    Text("\(model.pendingCount)")
                                }
                                .foregroundStyle(Theme.danger)
                            }
                        }
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    HStack(spacing: 14) {
                        Button {
                            route = .stats
                        } label: {
                            Image(systemName: "chart.bar")
                        }
                        Button {
                            model.scan()
                        } label: {
                            Image(systemName: "arrow.clockwise")
                        }
                        .disabled(model.isScanning)
                    }
                }
            }
        }
        .sheet(item: $route) { route in
            switch route {
            case .stats:
                StatsView(model: model)
            case .review:
                ReviewView(model: model)
            case .group(let group):
                GroupPickView(model: model, group: group)
            }
        }
    }

    private var sortedGroups: [PhotoGroup] {
        model.groups.sorted { model.bytes(of: $0) > model.bytes(of: $1) }
    }

    private var scanningCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                ProgressView().tint(Theme.accent)
                Text(model.progressText)
                    .font(.caption)
                    .foregroundStyle(.white)
            }
            ProgressView(value: model.progress)
                .tint(Theme.accent)
            Text("全部在本機完成，不上傳任何照片")
                .font(.caption2)
                .foregroundStyle(Theme.sub)
        }
        .padding(14)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func groupCard(_ group: PhotoGroup) -> some View {
        Button {
            route = .group(group)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: group.kind.symbol)
                    .font(.title3)
                    .foregroundStyle(Theme.accent)
                    .frame(width: 36, height: 36)
                    .background(Theme.accent.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text(group.kind.title)
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text("\(group.ids.count) 張 · \(byteText(model.bytes(of: group)))")
                        .font(.caption)
                        .foregroundStyle(Theme.sub)
                    Text(group.kind.note)
                        .font(.caption2)
                        .foregroundStyle(Theme.sub.opacity(0.8))
                        .lineLimit(1)
                }

                Spacer()

                if group.suggestCount > 0 {
                    VStack(spacing: 1) {
                        Text("\(group.suggestCount)")
                            .font(.title3.bold())
                            .foregroundStyle(Theme.suggest)
                        Text("建議清理")
                            .font(.system(size: 10))
                            .foregroundStyle(Theme.suggest)
                    }
                }

                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(Theme.sub)
            }
            .padding(14)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct StatsView: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        VStack(spacing: 4) {
                            Text("\(model.photoCount)")
                                .font(.system(size: 64, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white)
                            Text("張照片")
                                .font(.subheadline)
                                .foregroundStyle(Theme.sub)
                        }
                        .padding(.top, 10)

                        HStack(spacing: 10) {
                            StatChip(title: "視頻", value: "\(model.videoCount)", color: .white)
                            StatChip(title: "已隱藏", value: "\(model.hiddenCount)", color: .white)
                            StatChip(title: "已歸檔", value: "\(model.archivedCount)", color: Theme.accent)
                        }

                        HStack(spacing: 10) {
                            StatChip(title: "待刪", value: "\(model.pendingCount)", color: Theme.danger)
                            StatChip(title: "耗時", value: String(format: "%.1fs", model.scanSeconds), color: .white)
                            StatChip(title: "分組", value: "\(model.groups.count)", color: .white)
                        }

                        VStack(spacing: 8) {
                            ForEach(model.groups.sorted { model.bytes(of: $0) > model.bytes(of: $1) }) { group in
                                HStack {
                                    Image(systemName: group.kind.symbol)
                                        .foregroundStyle(Theme.accent)
                                    Text(group.kind.title)
                                        .foregroundStyle(.white)
                                    Spacer()
                                    Text("\(group.ids.count)")
                                        .foregroundStyle(Theme.sub)
                                    Text(byteText(model.bytes(of: group)))
                                        .foregroundStyle(Theme.sub)
                                        .frame(width: 70, alignment: .trailing)
                                }
                                .font(.caption)
                                .padding(.vertical, 4)
                            }
                        }
                        .padding(14)
                        .background(Theme.card)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                        Text("所有運算都在本機完成，不會上傳任何照片")
                            .font(.caption2)
                            .foregroundStyle(Theme.sub)
                            .padding(.top, 6)
                    }
                    .padding(16)
                }
            }
            .navigationTitle("相簿統計")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("關閉") { dismiss() }
                }
            }
        }
    }
}
