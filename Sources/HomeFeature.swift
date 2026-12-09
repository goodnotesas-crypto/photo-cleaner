import SwiftUI
import Photos

enum HomeRoute: Identifiable {
    case stats
    case review
    case group(PhotoGroup)
    case similar([PhotoGroup])

    var id: String {
        switch self {
        case .stats: return "stats"
        case .review: return "review"
        case .group(let g): return g.id
        case .similar(let list):
            return "similar-" + String(list.count) + (list.first?.id ?? "")
        }
    }
}

struct HomeRow: Identifiable {
    var id: String
    var kind: GroupKind
    var count: Int
    var bytes: Int
    var suggest: Int
    var group: PhotoGroup?
    var clusters: [PhotoGroup]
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

                        ForEach(rows) { row in
                            rowCard(row)
                        }

                        if !model.isScanning && rows.isEmpty {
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
            case .similar(let list):
                SimilarListView(model: model, clusters: list)
            }
        }
    }

    private var sortedGroups: [PhotoGroup] {
        model.groups.sorted { model.bytes(of: $0) > model.bytes(of: $1) }
    }

    private var rows: [HomeRow] {
        var result: [HomeRow] = []
        var clusters: [PhotoGroup] = []

        for group in model.groups {
            if group.kind == .similar {
                clusters.append(group)
                continue
            }
            result.append(HomeRow(
                id: group.id,
                kind: group.kind,
                count: group.ids.count,
                bytes: model.bytes(of: group),
                suggest: group.suggestCount,
                group: group,
                clusters: []
            ))
        }

        if !clusters.isEmpty {
            let ids = clusters.flatMap { $0.ids }
            result.append(HomeRow(
                id: "similar-all",
                kind: .similar,
                count: ids.count,
                bytes: clusters.reduce(0) { $0 + model.bytes(of: $1) },
                suggest: clusters.reduce(0) { $0 + $1.suggestCount },
                group: nil,
                clusters: clusters.sorted { lhs, rhs in
                    (model.items[lhs.ids.first ?? ""]?.creation ?? Date.distantPast) >
                        (model.items[rhs.ids.first ?? ""]?.creation ?? Date.distantPast)
                }
            ))
        }

        return result.sorted { $0.bytes > $1.bytes }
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

    private func rowCard(_ row: HomeRow) -> some View {
        Button {
            if let group = row.group {
                route = .group(group)
            } else if !row.clusters.isEmpty {
                route = .similar(row.clusters)
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: row.kind.symbol)
                    .font(.title3)
                    .foregroundStyle(Theme.accent)
                    .frame(width: 36, height: 36)
                    .background(Theme.accent.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text(row.kind.title)
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text("\(row.count) 張 · \(byteText(row.bytes))")
                        .font(.caption)
                        .foregroundStyle(Theme.sub)
                    Text(row.kind == .similar && !row.clusters.isEmpty
                         ? "共 \(row.clusters.count) 組，點入查看日期與張數"
                         : row.kind.note)
                        .font(.caption2)
                        .foregroundStyle(Theme.sub.opacity(0.8))
                        .lineLimit(1)
                }

                Spacer()

                if row.suggest > 0 {
                    VStack(spacing: 1) {
                        Text("\(row.suggest)")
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

struct SimilarListView: View {
    @ObservedObject var model: AppModel
    let clusters: [PhotoGroup]
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()

                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(Array(clusters.enumerated()), id: \.element.id) { _, cluster in
                            NavigationLink {
                                GroupPickView(model: model, group: cluster)
                            } label: {
                                row(cluster)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(14)
                }
            }
            .navigationTitle("相似照片")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("關閉") { dismiss() }
                }
            }
        }
    }

    private func row(_ cluster: PhotoGroup) -> some View {
        HStack(spacing: 12) {
            if let first = cluster.ids.first {
                AsyncPhoto(id: first, size: 160)
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 3) {
                if let first = cluster.ids.first, let item = model.items[first] {
                    Text(dateText(item.creation))
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                }
                Text("\(cluster.ids.count) 張相似照片 · \(byteText(model.bytes(of: cluster)))")
                    .font(.caption)
                    .foregroundStyle(Theme.sub)
            }

            Spacer()

            if cluster.suggestCount > 0 {
                VStack(spacing: 1) {
                    Text("\(cluster.suggestCount)")
                        .font(.subheadline.bold())
                        .foregroundStyle(Theme.suggest)
                    Text("建議刪除")
                        .font(.system(size: 9))
                        .foregroundStyle(Theme.suggest)
                }
            }

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(Theme.sub)
        }
        .padding(12)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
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
