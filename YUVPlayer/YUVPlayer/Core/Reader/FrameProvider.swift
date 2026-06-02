import Foundation

protocol FrameProvider: Sendable {
    var frameCount: Int { get }
    var layout: FrameLayout { get }
    func frame(at index: Int) -> Data?
}
