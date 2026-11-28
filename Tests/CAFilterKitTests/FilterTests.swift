import XCTest
import QuartzCore
import CAFilterKit

final class FilterTests: XCTestCase {

    func testCompositingFilterSetsLayerProperty() {
        let layer = CALayer()
        CompositingFilter.plusL.apply(to: layer)
        XCTAssertEqual(layer.compositingFilter as? String, "plusL")
        CompositingFilter.clear(from: layer)
        XCTAssertNil(layer.compositingFilter)
    }

    func testApplyingFilterDoesNotCrash() throws {
        try XCTSkipUnless(LayerFilter.isAvailable, "private CAFilter is unavailable on this OS")
        guard let filter = LayerFilter.gaussianBlur(radius: 8) else {
            throw XCTSkip("gaussianBlur filter name unavailable")
        }
        let layer = CALayer()
        filter.apply(to: layer)
        XCTAssertEqual(layer.filters?.count, 1)
        LayerFilter.removeAll(from: layer)
        XCTAssertNil(layer.filters)
    }

    #if canImport(UIKit)
    // `inputColorMatrix` is the iOS CAFilter input; the macOS CAFilter class
    // has a different shape, so this assertion only runs on iOS.
    func testColorMatrixFilterConstructs() throws {
        try XCTSkipUnless(LayerFilter.isAvailable, "private CAFilter is unavailable on this OS")
        guard let filter = LayerFilter.colorMatrix(.identity) else {
            throw XCTSkip("colorMatrix filter name unavailable")
        }
        let value = filter.raw.value(forKey: "inputColorMatrix")
        XCTAssertNotNil(value)
    }

    func testGaussianBlurSetsRadius() throws {
        try XCTSkipUnless(LayerFilter.isAvailable, "private CAFilter is unavailable on this OS")
        guard let filter = LayerFilter.gaussianBlur(radius: 7) else {
            throw XCTSkip("gaussianBlur filter name unavailable")
        }
        let radius = (filter.raw.value(forKey: "inputRadius") as? NSNumber)?.doubleValue
        XCTAssertEqual(radius ?? -1, 7, accuracy: 0.0001)
    }
    #endif

    func testBackdropBlurAvailabilityIsConsistent() {
        if BackdropBlur.isAvailable {
            XCTAssertNotNil(BackdropBlur.makeLayer(size: CGSize(width: 10, height: 10), radius: 4))
        } else {
            XCTAssertNil(BackdropBlur.makeLayer(size: CGSize(width: 10, height: 10), radius: 4))
        }
    }
}
