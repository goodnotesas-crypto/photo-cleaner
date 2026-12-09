import SwiftUI
import Photos

enum BrowseMode: String, CaseIterable, Hashable {
    case all = "全部"
    case year = "年份"
}

struct PreviewTarget: Identifiable {
    let id: String
    let ids: [String]
}

struct MonthSection: Identifiable {
    var id: Int { month }
    let month: Int
    let ids: [String]
}

struct FreeBrowseView: View {
    @ObservedObject var model: AppModel

    @State private var mode: BrowseMode = .all
    @State private var visibleCount = 300
    @State private var preview: PreviewTarget?
    @StateObject private var box = SelectionBox(direct: true)
    @State private var showReview = false

    private let gridColumns = [
        GridItem(.flexible(), spacing: 3),
        GridItem(.flexible(), spacing: 3),
        GridItem(.flexible(), spacing: 3),
        GridItem(.flexible(), spacing: 3)
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()

                VStack(spacing: 0) {
                    modeSwitch
                    content
                }
            }
            .safeAreaInset(edge: .bottom) {
                if markedCount > 0 {
                    DirectMarkBar(model: model, count: markedCount, scope: model.order) {
                        showReview = true
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.easeOut(duration: 0.22), value: markedCount > 0)
            .navigationTitle("自由瀏覽")
            .sheet(isPresented: $showReview) {
                NavigationStack {
                    ReviewView(model: model)
                }
            }
        }
        .fullScreenCover(item: $preview) { target in
            PhotoPagerView(model: model, ids: target.ids, startID: target.id, box: box)
        }
    }

    private var markedCount: Int {
        model.order.reduce(0) { partial, id in
            partial + ((model.items[id]?.mark == .marked) ? 1 : 0)
        }
    }

    private var modeSwitch: some View {
        HStack(spacing: 4) {
            ForEach(BrowseMode.allCases, id: \.self) { item in
                Button {
                    withAnimation(.easeOut(duration: 0.15)) {
                        mode = item
                    }
                } label: {
                    Text(item.rawValue)
                        .font(.subheadline.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(mode == item ? Theme.accent : Color.clear)
                        .foregroundStyle(mode == item ? Color.white : Theme.sub)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Theme.card)
        .clipShape(Capsule())
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private var content: some View {
        if mode == .all {
            allGrid
        } else {
            yearList
        }
    }

    private var allGrid: some View {
        ScrollView {
            LazyVGrid(columns: gridColumns, spacing: 3) {
                ForEach(Array(model.order.prefix(visibleCount)), id: \.self) { id in
                    Button {
                        preview = PreviewTarget(id: id, ids: model.order)
                    } label: {
                        AsyncPhoto(id: id, size: 220)
                            .frame(height: 96)
                            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)

            if visibleCount < model.order.count {
                Button {
                    visibleCount += 300
                } label: {
                    Text("載入更多（已顯示 \(min(visibleCount, model.order.count)) / \(model.order.count)）")
                        .font(.caption)
                        .foregroundStyle(Theme.accent)
                        .padding(.vertical, 14)
                }
            }
        }
    }

    private var yearList: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                ForEach(model.years, id: \.self) { year in
                    NavigationLink {
                        YearDetailView(model: model, year: year)
                    } label: {
                        yearCard(year)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
    }

    private func yearCard(_ year: Int) -> some View {
        let ids = model.ids(inYear: year)
        let suggest = model.suggestCount(ids: ids)
        return HStack(spacing: 12) {
            HStack(spacing: 2) {
                if let first = ids.first {
                    AsyncPhoto(id: first, size: 160)
                        .frame(width: 34, height: 64)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                if ids.count > 1 {
                    AsyncPhoto(id: ids[1], size: 160)
                        .frame(width: 34, height: 64)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(String(year))
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("\(ids.count) 張 · \(byteText(model.bytes(ids: ids)))")
                    .font(.caption)
                    .foregroundStyle(Theme.sub)
                if suggest > 0 {
                    Text("建議清理 \(suggest) 張")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.suggest)
                }
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(Theme.sub)
        }
        .padding(12)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct YearDetailView: View {
    @ObservedObject var model: AppModel
    let year: Int

    @State private var descending = false
    @State private var preview: PreviewTarget?
    @State private var showReview = false
    @StateObject private var box = SelectionBox(direct: true)

    private let gridColumns = [
        GridItem(.flexible(), spacing: 3),
        GridItem(.flexible(), spacing: 3),
        GridItem(.flexible(), spacing: 3),
        GridItem(.flexible(), spacing: 3)
    ]

    private var yearIDs: [String] {
        model.ids(inYear: year)
    }

    private var orderedIDs: [String] {
        descending ? yearIDs : Array(yearIDs.reversed())
    }

    private var markedCount: Int {
        yearIDs.reduce(0) { partial, id in
            partial + ((model.items[id]?.mark == .marked) ? 1 : 0)
        }
    }

    private var sections: [MonthSection] {
        let calendar = Calendar.current
        var buckets: [Int: [String]] = [:]
        for id in orderedIDs {
            guard let item = model.items[id] else { continue }
            let month = calendar.component(.month, from: item.creation)
            buckets[month, default: []].append(id)
        }
        let keys = descending ? buckets.keys.sorted(by: >) : buckets.keys.sorted(by: <)
        return keys.map { MonthSection(month: $0, ids: buckets[$0] ?? []) }
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()

            ScrollView {
                LazyVStack(spacing: 6, pinnedViews: [.sectionHeaders]) {
                    ForEach(sections) { section in
                        Section {
                            LazyVGrid(columns: gridColumns, spacing: 3) {
                                ForEach(section.ids, id: \.self) { id in
                                    Button {
                                        preview = PreviewTarget(id: id, ids: orderedIDs)
                                    } label: {
                                        AsyncPhoto(id: id, size: 220)
                                            .frame(height: 96)
                                            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.bottom, 8)
                        } header: {
                            HStack {
                                Text("\(section.month)月")
                                    .font(.subheadline.bold())
                                    .foregroundStyle(.white)
                                Text("\(section.ids.count) 張")
                                    .font(.caption2)
                                    .foregroundStyle(Theme.sub)
                                Spacer()
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Theme.bg.opacity(0.96))
                        }
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if markedCount > 0 {
                DirectMarkBar(model: model, count: markedCount, scope: yearIDs) {
                    showReview = true
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.22), value: markedCount > 0)
        .sheet(isPresented: $showReview) {
            NavigationStack {
                ReviewView(model: model)
            }
        }
        .navigationTitle(String(year))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    descending.toggle()
                } label: {
                    Image(systemName: "arrow.up.arrow.down")
                        .foregroundStyle(Theme.accent)
                }
            }
        }
        .fullScreenCover(item: $preview) { target in
            PhotoPagerView(model: model, ids: target.ids, startID: target.id, box: box)
        }
    }
}
