import SwiftUI
import Photos
import UIKit

struct AsyncPhoto: View {
    let id: String
    let size: CGFloat
    var fill: Bool = true

    @State private var image: UIImage?
    @State private var loadedID: String = ""

    var body: some View {
        ZStack {
            Theme.card
            if let image = image {
                if fill {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                }
            } else {
                ProgressView()
                    .tint(Theme.sub)
            }
        }
        .clipped()
        .onAppear(perform: load)
        .onChange(of: id) { _ in
            image = nil
            loadedID = ""
            load()
        }
    }

    private func load() {
        guard loadedID != id, let asset = Library.shared.asset(for: id) else { return }
        let target = id
        loadedID = target
        Library.shared.thumbnail(for: asset, size: size) { img in
            DispatchQueue.main.async {
                guard loadedID == target else { return }
                self.image = img
            }
        }
    }
}

struct StatChip: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(color)
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(Theme.sub)
        }
        .frame(minWidth: 66)
        .padding(.vertical, 9)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

struct EmptyHint: View {
    let text: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "tray")
                .font(.largeTitle)
                .foregroundStyle(Theme.sub)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Theme.sub)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}
