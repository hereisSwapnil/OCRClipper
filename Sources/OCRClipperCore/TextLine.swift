import CoreGraphics

/// One line of recognized text together with its normalized Vision bounding box.
/// Vision coordinates use a bottom-left origin in the unit square.
public struct TextLine: Equatable {
    public let text: String
    public let boundingBox: CGRect

    public init(text: String, boundingBox: CGRect) {
        self.text = text
        self.boundingBox = boundingBox
    }

    var midY: CGFloat { boundingBox.midY }
    var minX: CGFloat { boundingBox.minX }
    var height: CGFloat { max(boundingBox.height, 0.0001) }
}
