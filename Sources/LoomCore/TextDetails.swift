import Foundation

struct TextDetails {
    enum Query: String { case clusters, lines, frames, ink, font, containerSize, measure, size, drawingSize }

    struct Question: Hashable {
        let query: Query
        let source: KConstant
        let font: KConstant
        let extent: KConstant
        let lineLimit: KConstant
        let style: LoomTextMeasure.StyleKey?

        init?(_ query: Query, _ source: Value = .null, font: Value, extent: Value? = nil, lineLimit: Value? = nil, style: @autoclosure () -> LoomTextMeasure.StyleKey? = nil) {
            guard TextDetails.keeps(source) else { return nil }
            self.query = query
            self.source = KConstant(value: source)
            self.font = KConstant(value: font)
            self.extent = KConstant(value: extent ?? .null)
            self.lineLimit = KConstant(value: lineLimit ?? .null)
            self.style = style()
        }

        init?(_ name: String, _ args: [Value]) {
            guard name.hasPrefix("text."), let query = Query(rawValue: String(name.dropFirst(5))), !args.isEmpty else { return nil }
            func argument(_ index: Int) -> Value { args.indices.contains(index) ? args[index] : .null }
            if query == .font {
                self.init(query, font: args[0])
            } else {
                guard !TextDetails.showsPictures(args[0]) else { return nil }
                self.init(query, args[0], font: argument(1), extent: argument(2), lineLimit: argument(3))
            }
        }
    }

    static let capacity = 1024
    static let recordLimit = 4096
    static let answerLimit = 256
    static let spanLimit = 32
    static let byteLimit = 1024

    private(set) var recent: [Question: Value] = [:]
    private(set) var earlier: [Question: Value] = [:]
    private(set) var records = 0

    static func keeps(_ source: Value) -> Bool {
        switch source {
        case .null, .bool, .int, .double: return true
        case let .string(text): return text.utf8.count <= byteLimit
        case let .list(spans): return spans.count <= spanLimit && spans.reduce(0) { $0 + LoomSpans.text($1).utf8.count } <= byteLimit
        default: return false
        }
    }

    static func showsPictures(_ source: Value) -> Bool {
        guard case let .list(spans) = source else { return false }
        return spans.contains { span in
            guard case let .record(record) = span else { return false }
            return record["image"] != nil || record["emoji"] != nil
        }
    }

    mutating func answer(to question: Question) -> Value? {
        if let known = recent[question] { return known }
        guard let known = earlier[question] else { return nil }
        keep(known, for: question)
        return known
    }

    mutating func keep(_ answer: Value, for question: Question) {
        let count = answer.asList?.count ?? 1
        guard count <= Self.answerLimit else { return }
        if recent.count >= Self.capacity || records + count > Self.recordLimit { (earlier, recent, records) = (recent, [:], 0) }
        if recent.updateValue(answer, forKey: question) == nil { records += count }
    }
}
