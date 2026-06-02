import Foundation

final class RawFileReader: FrameProvider, @unchecked Sendable {
    let layout: FrameLayout
    let frameCount: Int
    private let fileData: Data

    init?(url: URL, layout: FrameLayout) {
        guard layout.frameSize > 0 else { return nil }
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }
        guard data.count >= layout.frameSize else { return nil }

        self.fileData = data
        self.layout = layout
        self.frameCount = data.count / layout.frameSize
    }

    func frame(at index: Int) -> Data? {
        guard index >= 0, index < frameCount else { return nil }
        let offset = index * layout.frameSize
        let end = offset + layout.frameSize
        guard end <= fileData.count else { return nil }
        return fileData[offset..<end]
    }
}
