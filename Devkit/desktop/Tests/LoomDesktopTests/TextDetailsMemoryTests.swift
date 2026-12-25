import LoomCompiler
import LoomCore
import XCTest
@testable import LoomDesktop

final class TextDetailsMemoryTests: XCTestCase {
    private static let texts: [Value] = [
        "office", "Привет, мир", "שלום עולם 12", "👩‍👧 family", "one\ntwo", "a longer text that wraps",
        [["text": "12", "size": 20], ["text": ".50", "size": 12]], [["text": "bold ", "weight": "bold"], ["text": "and plain"]],
    ]
    private static let fonts: [Value] = [13, ["size": 15, "weight": "medium"], ["style": "title"], ["size": 12, "name": "Menlo"]]
    private static let questions: [(name: String, args: [Value])] = texts.flatMap { text in
        fonts.flatMap { font in
            ["text.clusters", "text.lines", "text.frames", "text.containerSize", "text.ink", "text.measure"].flatMap { name in
                [(name, [text, font]), (name, [text, font, 60]), (name, [text, font, 60, 1])]
            }
        }
    } + fonts.map { ("text.font", [$0]) }

    private func makeType() throws -> Typesetter {
        prepareDesktopText()
        return try Typesetter(palette: Palette(file: nil, name: "Day"), images: Images(icons: nil, media: nil))
    }

    private func answers(_ environment: Environment) throws -> [Value] {
        try Self.questions.map { try XCTUnwrap(LoomStandardLibrary.environmentQueries[$0.name])($0.args, environment) }
    }

    private func environment(_ type: Typesetter) throws -> Environment {
        let environment = try Environment(nil)
        environment.type = type
        return environment
    }

    func testRememberedAnswersAreThoseOfANewMeasurement() throws {
        let type = try makeType(), environment = try environment(type)
        let fresh = try Self.questions.map { question -> Value in
            let type = try makeType()
            return try XCTUnwrap(LoomStandardLibrary.environmentQueries[question.name])(question.args, try self.environment(type))
        }
        for _ in 0..<2 {
            for (index, answer) in try answers(environment).enumerated() { XCTAssertEqual(answer, fresh[index], "\(Self.questions[index])") }
        }
    }

    func testAKnownAnswerLaysOutNoText() throws {
        let type = try makeType(), environment = try environment(type)
        let details: [(String, [Value])] = [
            ("text.clusters", ["office", 13]), ("text.lines", ["office", 13]), ("text.frames", ["office", 13]), ("text.font", [13]),
            ("text.ink", ["office", 13]), ("text.containerSize", ["office", 13]), ("text.measure", ["office", ["name": "Menlo", "size": 13]]),
        ]
        func answers() throws -> [Value] { try details.map { try XCTUnwrap(LoomStandardLibrary.environmentQueries[$0.0])($0.1, environment) } }
        let first = try answers()
        XCTAssertFalse(first.contains(.null))
        for _ in 0..<136 { type.sweep() }
        XCTAssertTrue(type.blocks.isEmpty)
        XCTAssertEqual(try answers(), first)
        XCTAssertTrue(type.blocks.isEmpty)
    }

    func testLettersArePlacedAgainWithTheFontsOfANewTheme() throws {
        let fresh = try makeType(), type = try makeType(), environment = try environment(type), first = try answers(environment)
        var fonts = type.palette.fonts
        fonts["title"] = (40, "bold")
        type.palette.adopt([:], fonts: fonts)
        fresh.palette.adopt([:], fonts: fonts)
        let changed = try answers(environment)
        XCTAssertNotEqual(changed, first)
        for (index, answer) in try answers(self.environment(fresh)).enumerated() { XCTAssertEqual(changed[index], answer, "\(Self.questions[index])") }
    }
}
