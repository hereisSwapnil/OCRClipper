import CoreGraphics
import Foundation

/// Turns Vision's unordered observations into human reading order.
///
/// Lines are clustered into visual rows from top to bottom. Because Vision's
/// bounding boxes have a bottom-left origin, "higher on the image" means a
/// larger `midY`. Fragments that share a row are ordered left to right.
public enum TextLayout {
    private struct Row {
        var lines: [TextLine]
        var averageMidY: CGFloat
        var averageHeight: CGFloat
    }

    public static func assemble(_ lines: [TextLine]) -> String {
        let visible = lines.filter {
            !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        guard !visible.isEmpty else { return "" }

        let topToBottom = visible.sorted { lhs, rhs in
            if lhs.midY != rhs.midY { return lhs.midY > rhs.midY }
            return lhs.minX < rhs.minX
        }

        var rows: [Row] = []
        for line in topToBottom {
            if let last = rows.last {
                let tolerance = max(0.004, 0.5 * min(line.height, last.averageHeight))
                if abs(line.midY - last.averageMidY) <= tolerance {
                    let index = rows.count - 1
                    rows[index].lines.append(line)
                    let count = CGFloat(rows[index].lines.count)
                    rows[index].averageMidY += (line.midY - rows[index].averageMidY) / count
                    rows[index].averageHeight += (line.height - rows[index].averageHeight) / count
                    continue
                }
            }
            rows.append(Row(lines: [line], averageMidY: line.midY, averageHeight: line.height))
        }

        return rows
            .map { row in
                row.lines
                    .sorted { lhs, rhs in
                        if lhs.minX != rhs.minX { return lhs.minX < rhs.minX }
                        return lhs.text < rhs.text
                    }
                    .map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .joined(separator: " ")
            }
            .joined(separator: "\n")
    }
}
