import Foundation
import SwiftUI
import Photos

final class AppModel: ObservableObject {

    @Published var items: [String: PhotoItem] = [:]
    @Published var order: [String] = []
    @Published var groups: [PhotoGroup] = []
    @Published var suggestedIDs: Set<String> = []
    @Published var albums: [PHAssetCollection] = []
    @Published var albumCounts: [String: Int] = [:]

    @Published var isScanning = false
    @Published var progress: Double = 0
    @Published var progressText = "尚未掃描"
    @Published var scanSeconds: Double = 0

    @Published var photoCount = 0
    @Published var videoCount = 0
    @Published var hiddenCount = 0

    @Published var similarThreshold: Double = 10
    @Published var skipRemoteOnly: Bool = true
    @Published var onboardingDone: Bool = false

    private let library = Library.shared

    init() {
        let defaults = UserDefaults.standard
        let threshold = defaults.object(forKey: "similarThreshold") as? Double
        similarThreshold = threshold ?? 10
        skipRemoteOnly = defaults.object(forKey: "skipRemoteOnly") as? Bool ?? true
        onboardingDone = defaults.object(forKey: "onboardingDone") as? Bool ?? false
    }

    func savePrefs() {
        let defaults = UserDefaults.standard
        defaults.set(similarThreshold, forKey: "similarThreshold")
        defaults.set(skipRemoteOnly, forKey: "skipRemoteOnly")
        defaults.set(onboardingDone, forKey: "onboardingDone")
    }

    var pendingIDs: [String] {
        items.values.filter { $0.mark == .marked }.map { $0.id }
    }

    var pendingCount: Int {
        pendingIDs.count
    }

    var pendingBytes: Int {
        items.values.filter { $0.mark == .marked }.reduce(0) { $0 + $1.fileSize }
    }

    var archivedCount: Int {
        items.values.reduce(0) { $0 + ($1.archived ? 1 : 0) }
    }

    // MARK: 启动

    func loadCache() {
        items = library.loadItems()
        order = sortedOrder()
        photoCount = items.values.reduce(0) { $0 + ($1.isVideo ? 0 : 1) }
        videoCount = items.values.reduce(0) { $0 + ($1.isVideo ? 1 : 0) }
        hiddenCount = items.values.reduce(0) { $0 + ($1.isHidden ? 1 : 0) }
        rebuildGroups()
        reloadAlbums()
    }

    private func sortedOrder() -> [String] {
        items.values.sorted { $0.creation > $1.creation }.map { $0.id }
    }

    // MARK: 扫描

    func scan() {
        guard !isScanning else { return }
        isScanning = true
        progress = 0
        progressText = "讀取相簿…"

        let assets = library.allAssets()
        let total = assets.count
        let previous = items
        let skipRemote = skipRemoteOnly
        let started = Date()

        DispatchQueue.global(qos: .userInitiated).async {
            var result: [String: PhotoItem] = [:]

            for i in 0..<total {
                let asset = assets.object(at: i)

                if i % 150 == 0 || i == total - 1 {
                    let p = total == 0 ? 1.0 : Double(i + 1) / Double(total)
                    DispatchQueue.main.async {
                        self.progress = p
                        self.progressText = "分析 \(i + 1) / \(total)"
                    }
                }

                let id = asset.localIdentifier
                let cached = previous[id]
                let mark = cached?.mark ?? .none
                let archived = cached?.archived ?? false
                let favorite = asset.isFavorite
                let isShot = asset.mediaSubtypes.contains(.photoScreenshot)
                let isVideo = asset.mediaType == .video

                var hash = cached?.hash ?? ""
                var sharpness = cached?.sharpness ?? 0
                var purity = cached?.purity ?? 0
                var remote = cached?.isRemoteOnly ?? false

                if hash.isEmpty && !isVideo {
                    if let image = self.library.syncImage(for: asset, size: 64),
                       let cg = image.cgImage {
                        hash = ImageAnalysis.dHash(cg)
                        let s = ImageAnalysis.stats(cg)
                        sharpness = s.sharpness
                        purity = s.purity
                    } else {
                        remote = true
                    }
                }

                var fileSize = cached?.fileSize ?? 0
                if fileSize == 0 {
                    let resources = PHAssetResource.assetResources(for: asset)
                    if let first = resources.first,
                       first.responds(to: NSSelectorFromString("fileSize")),
                       let value = first.value(forKey: "fileSize") as? Int {
                        fileSize = value
                    }
                }

                result[id] = PhotoItem(
                    id: id,
                    creation: asset.creationDate ?? Date(timeIntervalSince1970: 0),
                    width: asset.pixelWidth,
                    height: asset.pixelHeight,
                    fileSize: fileSize,
                    isScreenshot: isShot,
                    isVideo: isVideo,
                    isFavorite: favorite,
                    isHidden: asset.isHidden,
                    duration: asset.duration,
                    burstID: asset.burstIdentifier,
                    hash: hash,
                    sharpness: sharpness,
                    purity: purity,
                    isRemoteOnly: remote && skipRemote,
                    archived: archived,
                    mark: mark
                )
            }

            let elapsed = Date().timeIntervalSince(started)
            let finished = result

            DispatchQueue.main.async {
                self.items = finished
                self.order = finished.values.sorted { $0.creation > $1.creation }.map { $0.id }
                self.photoCount = finished.values.reduce(0) { $0 + ($1.isVideo ? 0 : 1) }
                self.videoCount = finished.values.reduce(0) { $0 + ($1.isVideo ? 1 : 0) }
                self.hiddenCount = finished.values.reduce(0) { $0 + ($1.isHidden ? 1 : 0) }
                self.scanSeconds = elapsed
                self.isScanning = false
                self.progress = 1
                self.progressText = "完成 \(finished.count) 項"
                self.library.saveItems(finished)
                self.rebuildGroups()
                self.reloadAlbums()
            }
        }
    }

    // MARK: 分组

    func rebuildGroups() {
        var list: [PhotoGroup] = []

        let shots = order.filter { items[$0]?.isScreenshot == true }
        if !shots.isEmpty {
            list.append(PhotoGroup(id: "screenshot", kind: .screenshot, ids: shots, keepID: nil))
        }

        var bursts: [String: [String]] = [:]
        for id in order {
            if let burst = items[id]?.burstID, !burst.isEmpty {
                bursts[burst, default: []].append(id)
            }
        }
        for (key, ids) in bursts where ids.count > 1 {
            list.append(PhotoGroup(id: "burst-\(key)", kind: .burst, ids: ids, keepID: best(among: ids)))
        }

        var clusters: [[String]] = []
        var current: [String] = []
        var anchor: Date?
        let timeSorted = order.sorted {
            (items[$0]?.creation ?? Date.distantPast) < (items[$1]?.creation ?? Date.distantPast)
        }
        for id in timeSorted {
            guard let item = items[id], !item.hash.isEmpty, !item.isScreenshot, !item.isVideo else { continue }
            if item.isRemoteOnly { continue }
            if let start = anchor,
               item.creation.timeIntervalSince(start) <= 90,
               let first = current.first,
               let firstHash = items[first]?.hash,
               ImageAnalysis.hamming(firstHash, item.hash) <= Int(similarThreshold) {
                current.append(id)
            } else {
                if current.count > 1 { clusters.append(current) }
                current = [id]
                anchor = item.creation
            }
        }
        if current.count > 1 { clusters.append(current) }
        for (index, ids) in clusters.enumerated() {
            list.append(PhotoGroup(id: "similar-\(index)", kind: .similar, ids: ids, keepID: best(among: ids)))
        }

        let solids = order.filter { items[$0]?.purity == 1.0 }
        if !solids.isEmpty {
            list.append(PhotoGroup(id: "solid", kind: .solid, ids: solids, keepID: nil))
        }

        let videos = order.filter { items[$0]?.isVideo == true }.sorted {
            (items[$0]?.fileSize ?? 0) > (items[$1]?.fileSize ?? 0)
        }
        if !videos.isEmpty {
            list.append(PhotoGroup(id: "video", kind: .video, ids: videos, keepID: nil))
        }

        let lowRes = order.filter {
            guard let item = items[$0], !item.isVideo, !item.isScreenshot else { return false }
            return item.shortSide > 0 && item.shortSide < 1000
        }
        if !lowRes.isEmpty {
            list.append(PhotoGroup(id: "lowres", kind: .lowRes, ids: lowRes, keepID: nil))
        }

        groups = list

        var suggest = Set<String>()
        for group in list where canSuggest(group) {
            if let keep = group.keepID {
                suggest.formUnion(group.ids.filter { $0 != keep })
            } else {
                suggest.formUnion(group.ids)
            }
        }
        suggestedIDs = suggest
    }

    // MARK: 年份

    var years: [Int] {
        var set = Set<Int>()
        let calendar = Calendar.current
        for item in items.values {
            set.insert(calendar.component(.year, from: item.creation))
        }
        return set.sorted(by: >)
    }

    func ids(inYear year: Int) -> [String] {
        let calendar = Calendar.current
        return order.filter {
            guard let item = items[$0] else { return false }
            return calendar.component(.year, from: item.creation) == year
        }
    }

    func bytes(ids: [String]) -> Int {
        ids.reduce(0) { $0 + (items[$1]?.fileSize ?? 0) }
    }

    func suggestCount(ids: [String]) -> Int {
        ids.reduce(0) { $0 + (suggestedIDs.contains($1) ? 1 : 0) }
    }

    func best(among ids: [String]) -> String? {
        ids.max { a, b in
            let sa = items[a]?.sharpness ?? 0
            let sb = items[b]?.sharpness ?? 0
            if abs(sa - sb) < 0.02 {
                return (items[a]?.fileSize ?? 0) < (items[b]?.fileSize ?? 0)
            }
            return sa < sb
        }
    }

    func canSuggest(_ group: PhotoGroup) -> Bool {
        group.kind.autoSuggest && group.ids.count > 1
    }

    func bytes(of group: PhotoGroup) -> Int {
        group.ids.reduce(0) { $0 + (items[$1]?.fileSize ?? 0) }
    }

    // MARK: 标记

    func mark(_ id: String, _ state: MarkState) {
        guard var item = items[id] else { return }
        item.mark = state
        items[id] = item
    }

    func accept(group: PhotoGroup) {
        let targets: [String]
        if let keep = group.keepID {
            targets = group.ids.filter { $0 != keep }
        } else {
            targets = group.ids
        }
        for id in targets {
            mark(id, .marked)
        }
        library.saveItems(items)
    }

    func markMany(_ ids: [String]) {
        for id in ids { mark(id, .marked) }
        library.saveItems(items)
    }

    func persistMarks() {
        library.saveItems(items)
    }

    func clearMarks(in ids: [String]) {
        for id in ids where items[id]?.mark == .marked {
            mark(id, .none)
        }
        library.saveItems(items)
    }

    func clearPending() {
        for id in pendingIDs {
            mark(id, .none)
        }
        library.saveItems(items)
    }

    func deleteItems(_ ids: [String], completion: @escaping (Int, String?) -> Void) {
        guard !ids.isEmpty else {
            completion(0, "沒有可刪除的項目")
            return
        }
        library.delete(ids: ids) { count, error in
            DispatchQueue.main.async {
                if count > 0 {
                    for id in ids {
                        self.items.removeValue(forKey: id)
                    }
                    self.order = self.sortedOrder()
                    self.rebuildGroups()
                    self.library.saveItems(self.items)
                }
                completion(count, error)
            }
        }
    }

    func deletePending(completion: @escaping (Int, String?) -> Void) {
        deleteItems(pendingIDs, completion: completion)
    }

    // MARK: 归档

    func archive(ids: [String], to album: PHAssetCollection, completion: @escaping (Bool) -> Void) {
        library.add(ids: ids, to: album) { success in
            DispatchQueue.main.async {
                if success {
                    for id in ids {
                        if var item = self.items[id] {
                            item.archived = true
                            self.items[id] = item
                        }
                    }
                    self.library.saveItems(self.items)
                }
                completion(success)
            }
        }
    }

    func albumsContaining(_ assetID: String, completion: @escaping (Set<String>) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let list = self.library.albums(containing: assetID)
            let set = Set(list.map { $0.localIdentifier })
            DispatchQueue.main.async {
                completion(set)
            }
        }
    }

    func reloadAlbums() {
        let albums = library.userAlbums()
        self.albums = albums

        DispatchQueue.global(qos: .userInitiated).async {
            var counts: [String: Int] = [:]
            for album in albums {
                counts[album.localIdentifier] = self.library.assets(in: album).count
            }
            DispatchQueue.main.async {
                self.albumCounts = counts
            }
        }
    }

    func createAlbum(_ name: String, completion: @escaping () -> Void) {
        library.createAlbum(named: name) { _ in
            DispatchQueue.main.async {
                self.reloadAlbums()
                completion()
            }
        }
    }

    func deleteAlbum(_ album: PHAssetCollection) {
        library.deleteAlbums([album]) { _ in
            DispatchQueue.main.async {
                self.reloadAlbums()
            }
        }
    }

    func clearCacheAndReset() {
        library.clearCache()
        items = [:]
        order = []
        groups = []
        photoCount = 0
        videoCount = 0
        hiddenCount = 0
        progressText = "快取已清除"
    }
}
