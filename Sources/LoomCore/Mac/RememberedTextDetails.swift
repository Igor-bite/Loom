#if canImport(AppKit) && canImport(CoreText)
import Foundation

extension LoomTextMeasure {
    static var details = TextDetails()

    static func namedStyle(_ source: Value, font: Value, fonts: LoomTextFontProvider?) -> StyleKey? {
        guard case let .list(spans) = source else { return styleKey(font, fonts: fonts) }
        return spanStyleIdentity(spans, base: font, fonts: fonts)
    }

    private static func remembered(_ question: TextDetails.Question?, _ measure: () -> Value) -> Value {
        guard let question else { return measure() }
        lock.lock()
        let known = details.answer(to: question)
        let resolvedRevision = revision
        lock.unlock()
        if let known { return known }
        let answer = measure()
        lock.lock()
        if revision == resolvedRevision { details.keep(answer, for: question) }
        lock.unlock()
        return answer
    }

    public static func clusterValues(_ source: Value, font: Value, maxWidth: Value?, lineLimit: Value?, fonts: LoomTextFontProvider? = nil) -> Value {
        remembered(TextDetails.Question(.clusters, source, font: font, extent: maxWidth, lineLimit: lineLimit, style: namedStyle(source, font: font, fonts: fonts))) {
            measuredClusters(source, font: font, maxWidth: maxWidth, lineLimit: lineLimit, fonts: fonts)
        }
    }

    static func lineValues(_ source: Value, font: Value, maxWidth: Value?) -> Value {
        remembered(TextDetails.Question(.lines, source, font: font, extent: maxWidth)) { measuredLines(source, font: font, maxWidth: maxWidth) }
    }

    static func ink(_ text: String, font: Value, scale: Value) -> Value {
        remembered(TextDetails.Question(.ink, .string(text), font: font, extent: scale)) { measuredInk(text, font: font, scale: scale) }
    }

    static func fontMetrics(_ font: Value) -> Value {
        remembered(TextDetails.Question(.font, font: font)) { measuredMetrics(font) }
    }
}
#endif
