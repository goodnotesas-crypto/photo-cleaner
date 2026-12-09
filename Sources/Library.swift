import Foundation
import Photos
import UIKit

final class Library {
    static let shared = Library()

    private var cacheURL: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("photo-cache.json")
    }

    // MARK: 缓存

    func loadItems() -> [String: PhotoItem] {
        guard let data = try? Data(contentsOf: cacheURL),
              let dict = try? JSONDecoder().decode([String: PhotoItem].self, from: data) else {
            return [:]
        }
        return dict
    }

    func saveItems(_ items: [String: PhotoItem]) {
        guard let data = try? JSONEncoder().encode(items) else { return }
        try? data.write(to: cacheURL, options: .atomic)
    }

    func clearCache() {
        try? FileManager.default.removeItem(at: cacheURL)
    }

    // MARK: 相簿读取

    func allAssets() -> PHFetchResult<PHAsset> {
        let options = PHFetchOptions()
        options.includeHiddenAssets = true
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        return PHAsset.fetchAssets(with: options)
    }

    func asset(for id: String) -> PHAsset? {
        let result = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil)
        return result.firstObject
    }

    func thumbnail(for asset: PHAsset, size: CGFloat, completion: @escaping (UIImage?) -> Void) {
        let options = PHImageRequestOptions()
        options.deliveryMode = .fastFormat
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = false
        PHImageManager.default().requestImage(
            for: asset,
            targetSize: CGSize(width: size, height: size),
            contentMode: .aspectFill,
            options: options
        ) { image, _ in
            completion(image)
        }
    }

    func previewImage(for asset: PHAsset, completion: @escaping (UIImage?) -> Void) {
        let bounds = UIScreen.main.bounds
        let scale = UIScreen.main.scale
        let target = CGSize(width: bounds.width * scale, height: bounds.height * scale)

        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.resizeMode = .exact
        options.version = .current
        options.isNetworkAccessAllowed = true

        PHImageManager.default().requestImage(
            for: asset,
            targetSize: target,
            contentMode: .aspectFit,
            options: options
        ) { image, _ in
            completion(image)
        }
    }

    func syncImage(for asset: PHAsset, size: CGFloat) -> UIImage? {
        let options = PHImageRequestOptions()
        options.isSynchronous = true
        options.deliveryMode = .fastFormat
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = false
        var result: UIImage?
        PHImageManager.default().requestImage(
            for: asset,
            targetSize: CGSize(width: size, height: size),
            contentMode: .aspectFill,
            options: options
        ) { image, _ in
            result = image
        }
        return result
    }

    // MARK: 删除

    func delete(ids: [String], completion: @escaping (Int, String?) -> Void) {
        let assets = ids.compactMap { asset(for: $0) }
        guard !assets.isEmpty else {
            completion(0, "找不到對應的照片")
            return
        }
        PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.deleteAssets(assets as NSArray)
        } completionHandler: { success, error in
            completion(success ? assets.count : 0, error?.localizedDescription)
        }
    }

    // MARK: 相册

    func userAlbums() -> [PHAssetCollection] {
        let collections = PHAssetCollection.fetchAssetCollections(with: .album, subtype: .any, options: nil)
        var result: [PHAssetCollection] = []
        collections.enumerateObjects { collection, _, _ in
            result.append(collection)
        }
        return result.filter { $0.estimatedAssetCount != 0 }
    }

    func assets(in album: PHAssetCollection) -> [PHAsset] {
        let fetched = PHAsset.fetchAssets(in: album, options: nil)
        var result: [PHAsset] = []
        fetched.enumerateObjects { asset, _, _ in
            result.append(asset)
        }
        return result
    }

    func albums(containing assetID: String) -> [PHAssetCollection] {
        guard let asset = asset(for: assetID) else { return [] }
        let result = PHAssetCollection.fetchAssetCollectionsContaining(asset, with: .album, options: nil)
        var list: [PHAssetCollection] = []
        result.enumerateObjects { collection, _, _ in
            list.append(collection)
        }
        return list
    }

    func createAlbum(named name: String, completion: @escaping (PHAssetCollection?) -> Void) {
        var placeholder: PHObjectPlaceholder?
        PHPhotoLibrary.shared().performChanges {
            let request = PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: name)
            placeholder = request.placeholderForCreatedAssetCollection
        } completionHandler: { success, _ in
            guard success, let placeholder = placeholder else {
                completion(nil)
                return
            }
            let fetched = PHAssetCollection.fetchAssetCollections(
                withLocalIdentifiers: [placeholder.localIdentifier],
                options: nil
            )
            completion(fetched.firstObject)
        }
    }

    func add(ids: [String], to album: PHAssetCollection, completion: @escaping (Bool) -> Void) {
        let assets = ids.compactMap { asset(for: $0) }
        guard !assets.isEmpty else {
            completion(false)
            return
        }
        PHPhotoLibrary.shared().performChanges {
            let request = PHAssetCollectionChangeRequest(for: album)
            request?.addAssets(assets as NSArray)
        } completionHandler: { success, _ in
            completion(success)
        }
    }

    func deleteAlbums(_ albums: [PHAssetCollection], completion: @escaping (Bool) -> Void) {
        guard !albums.isEmpty else {
            completion(false)
            return
        }
        PHPhotoLibrary.shared().performChanges {
            PHAssetCollectionChangeRequest.deleteAssetCollections(albums as NSArray)
        } completionHandler: { success, _ in
            completion(success)
        }
    }
}
