import Foundation
import SwiftUI

enum GroupKind: String, CaseIterable, Identifiable, Codable {
    case screenshot, burst, similar, solid, video, lowRes

    var id: String { rawValue }

    var title: String {
        switch self {
        case .screenshot: return "截圖"
        case .burst: return "連拍"
        case .similar: return "相似照片"
        case .solid: return "純色 / 黑屏"
        case .video: return "視頻"
        case .lowRes: return "低解析度"
        }
    }

    var symbol: String {
        switch self {
        case .screenshot: return "crop"
        case .burst: return "square.stack.3d.up"
        case .similar: return "square.on.square"
        case .solid: return "rectangle.fill"
        case .video: return "video"
        case .lowRes: return "arrow.down.right.and.arrow.up.left"
        }
    }

    var autoSuggest: Bool {
        switch self {
        case .screenshot, .burst, .similar, .solid, .video: return true
        case .lowRes: return false
        }
    }

    var note: String {
        switch self {
        case .screenshot: return "系統標記的螢幕截圖"
        case .burst: return "同一段連拍，只留最清晰的一張"
        case .similar: return "時間相近、畫面高度相似"
        case .solid: return "整張幾乎單一顏色或黑屏"
        case .video: return "按檔案大小排序，先處理最大的"
        case .lowRes: return "短邊小於 1000 像素"
        }
    }
}

enum MarkState: String, Codable {
    case none
    case suggest
    case marked
}

struct PhotoItem: Identifiable, Codable {
    var id: String
    var creation: Date
    var width: Int
    var height: Int
    var fileSize: Int
    var isScreenshot: Bool
    var isVideo: Bool
    var isFavorite: Bool
    var isHidden: Bool
    var duration: Double
    var burstID: String?
    var hash: String
    var sharpness: Double
    var purity: Double
    var isRemoteOnly: Bool
    var archived: Bool
    var mark: MarkState

    var shortSide: Int { min(width, height) }
}

struct PhotoGroup: Identifiable {
    var id: String
    var kind: GroupKind
    var ids: [String]
    var keepID: String?

    var suggestCount: Int {
        guard kind.autoSuggest else { return 0 }
        if let keep = keepID, ids.contains(keep) { return max(ids.count - 1, 0) }
        return ids.count
    }
}

enum Theme {
    static let bg = Color(red: 0.04, green: 0.04, blue: 0.06)
    static let panel = Color(red: 0.09, green: 0.09, blue: 0.12)
    static let card = Color(red: 0.12, green: 0.12, blue: 0.15)
    static let accent = Color(red: 0.56, green: 0.37, blue: 0.97)
    static let keep = Color(red: 0.20, green: 0.82, blue: 0.47)
    static let suggest = Color(red: 1.00, green: 0.62, blue: 0.15)
    static let danger = Color(red: 0.96, green: 0.28, blue: 0.24)
    static let sub = Color.white.opacity(0.55)
}

func byteText(_ bytes: Int) -> String {
    let f = ByteCountFormatter()
    f.countStyle = .file
    f.allowedUnits = [.useMB, .useGB]
    return f.string(fromByteCount: Int64(bytes))
}

func dateText(_ date: Date) -> String {
    let f = DateFormatter()
    f.dateFormat = "yyyy年M月d日 HH:mm"
    return f.string(from: date)
}

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
