import XCTest
import Foundation
import QuartzCore
import CAPrivate

private final class SampleObject: NSObject {
    @objc dynamic var flag = false
    @objc dynamic var title: String?
    @objc dynamic var view: NSObject?
}

final class KVCAccessTests: XCTestCase {

    func testBoolRoundTrip() {
        let object = SampleObject()
        XCTAssertTrue(KVCAccess.setBool(object, "flag", true))
        XCTAssertEqual(KVCAccess.getBool(object, "flag"), true)
        XCTAssertTrue(KVCAccess.setBool(object, "flag", false))
        XCTAssertEqual(KVCAccess.getBool(object, "flag"), false)
    }

    func testObjectRoundTrip() {
        let object = SampleObject()
        let value = NSObject()
        XCTAssertTrue(KVCAccess.set(object, "view", value))
        XCTAssertTrue((KVCAccess.get(object, "view") as? NSObject) === value)
    }

    func testUnknownKeyIsNoOp() {
        let object = SampleObject()
        XCTAssertFalse(KVCAccess.canGet(object, "missingProperty"))
        XCTAssertFalse(KVCAccess.canSet(object, "missingProperty"))
        XCTAssertNil(KVCAccess.get(object, "missingProperty"))
        XCTAssertFalse(KVCAccess.set(object, "missingProperty", 1))
    }

    func testPrivateClassResolution() {
        XCTAssertTrue(PrivateClass.isAvailable("NSObject"))
        XCTAssertNotNil(PrivateClass.type(named: "NSObject"))
        XCTAssertFalse(PrivateClass.isAvailable("ThisClassDoesNotExist_12345"))
        XCTAssertTrue(PrivateLayer.isAvailable("CALayer"))
    }
}
