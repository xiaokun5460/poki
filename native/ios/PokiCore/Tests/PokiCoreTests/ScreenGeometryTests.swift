import Foundation
import XCTest
@testable import PokiCore

/// A malformed accessibility frame must neither trap in a diagnostic signature nor enter the
/// element list used for planning and taps.
final class ScreenGeometryTests: XCTestCase {
    func testDescribedStaysTotalForNonFiniteAndOutOfRangeValues() {
        XCTAssertEqual(Rect(x: 16.2, y: 100.6, width: 358.4, height: 44).described, "[16,101,358,44]")

        let malformed = Rect(x: .nan, y: .infinity, width: -.infinity, height: 1e300)
        XCTAssertFalse(malformed.hasFiniteValues)
        let description = malformed.described
        XCTAssertTrue(description.contains("nan"), description)
        XCTAssertTrue(description.contains("inf"), description)
        XCTAssertTrue(description.contains("e+300"), description)
    }

    func testJSONTreeDropsNonFiniteFrames() throws {
        let tree: JSON = [
            "type": "XCUIElementTypeApplication",
            "rect": ["x": 0, "y": 0, "width": 402, "height": 874],
            "children": [
                [
                    "type": "XCUIElementTypeButton",
                    "label": "Infinite width",
                    "rect": ["x": 0, "y": 100, "width": JSON.number(.infinity), "height": 44],
                ],
                [
                    "type": "XCUIElementTypeButton",
                    "label": "Overflowing width",
                    "rect": ["x": 0, "y": 150, "width": "1e400", "height": 44],
                ],
                [
                    "type": "XCUIElementTypeButton",
                    "label": "Infinite origin",
                    "rect": ["x": JSON.number(-.infinity), "y": 200, "width": 120, "height": 44],
                ],
                [
                    "type": "XCUIElementTypeButton",
                    "label": "Good",
                    "rect": ["x": 16, "y": 250, "width": 120, "height": 44],
                ],
            ],
        ]

        let elements = flatten(tree)
        XCTAssertEqual(elements.map(\.label), ["Good"])
        XCTAssertEqual(elements[0].frame, Rect(x: 16, y: 250, width: 120, height: 44))
        XCTAssertFalse(elements.map { "\($0.key)@\($0.frame.described)" }.joined().contains("nan"))
    }

    func testXMLTreesDropNonFiniteFramesOnFastAndFoundationPaths() throws {
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <AppiumAUT>
          <XCUIElementTypeApplication type="XCUIElementTypeApplication" name="Demo" label="Demo" x="0" y="0" width="402" height="874">
            <XCUIElementTypeButton type="XCUIElementTypeButton" name="InfWidth" label="Infinite width" x="0" y="100" width="inf" height="44"/>
            <XCUIElementTypeButton type="XCUIElementTypeButton" name="Overflow" label="Overflowing width" x="0" y="150" width="1e400" height="44"/>
            <XCUIElementTypeButton type="XCUIElementTypeButton" name="NaNOrigin" label="NaN origin" x="nan" y="200" width="120" height="44"/>
            <XCUIElementTypeButton type="XCUIElementTypeButton" name="Good" label="Good" x="16" y="250" width="120" height="44"/>
          </XCUIElementTypeApplication>
        </AppiumAUT>
        """

        let fast = try XCTUnwrap(flattenXML(Data(xml.utf8)))
        XCTAssertEqual(fast.elements.map(\.label), ["Good"])
        XCTAssertEqual(fast.elements[0].frame, Rect(x: 16, y: 250, width: 120, height: 44))

        // A comment makes the fast scanner fall back to Foundation's XMLParser.
        let fallbackXML = xml.replacingOccurrences(of: "<AppiumAUT>", with: "<AppiumAUT><!-- fallback -->")
        let fallback = try XCTUnwrap(flattenXML(Data(fallbackXML.utf8)))
        XCTAssertEqual(fallback.elements, fast.elements)
        XCTAssertEqual(fallback.root.label, fast.root.label)
    }
}
