import AdServices
import Flutter
import XCTest

@testable import wherefrom

/// The Swift dispatch of `read`: AdServices is asked only with the opt-in.
class RunnerTests: XCTestCase {

  private func read(_ plugin: WherefromPlugin, _ arguments: Any?) -> [String: Any]? {
    var reply: [String: Any]?
    let replied = expectation(description: "read replies")
    plugin.handle(FlutterMethodCall(methodName: "read", arguments: arguments)) { value in
      reply = value as? [String: Any]
      replied.fulfill()
    }
    wait(for: [replied], timeout: 60)
    return reply
  }

  func testReadWithoutTheOptInNeverFetchesAToken() {
    let plugin = WherefromPlugin()
    plugin.fetchToken = {
      XCTFail("AdServices must not be called")
      return "token"
    }
    let withoutOptIn: [Any?] = [
      nil,
      ["timeoutMs": 60_000],
      ["timeoutMs": 60_000, "appleAdsToken": false],
      ["timeoutMs": 60_000, "appleAdsToken": "true"],
    ]
    for arguments in withoutOptIn {
      let reply = read(plugin, arguments)
      XCTAssertEqual(reply?["status"] as? String, "unavailable")
      XCTAssertEqual(reply?["reason"] as? String, "notRequested")
      XCTAssertNil(reply?["token"])
    }
  }

  func testReadWithTheOptInReturnsTheToken() {
    let plugin = WherefromPlugin()
    plugin.fetchToken = {
      XCTAssertFalse(Thread.isMainThread)
      return "token"
    }
    let reply = read(plugin, ["timeoutMs": 60_000, "appleAdsToken": true])
    XCTAssertEqual(reply?["status"] as? String, "token")
    XCTAssertEqual(reply?["token"] as? String, "token")
  }

  func testAFailedFetchIsATypedReason() {
    let plugin = WherefromPlugin()
    plugin.fetchToken = { throw AAAttributionError(.networkError) }
    let reply = read(plugin, ["timeoutMs": 60_000, "appleAdsToken": true])
    XCTAssertEqual(reply?["status"] as? String, "unavailable")
    XCTAssertEqual(reply?["reason"] as? String, "networkError")
  }

  func testASlowFetchEndsAsATimeout() {
    let plugin = WherefromPlugin()
    plugin.fetchToken = {
      Thread.sleep(forTimeInterval: 1)
      return "late"
    }
    let reply = read(plugin, ["timeoutMs": 50, "appleAdsToken": true])
    XCTAssertEqual(reply?["reason"] as? String, "timeout")
  }

  #if targetEnvironment(simulator)
    func testTheSimulatorIsNotSupported() {
      let reply = read(WherefromPlugin(), ["timeoutMs": 60_000, "appleAdsToken": true])
      XCTAssertEqual(reply?["reason"] as? String, "notSupported")
    }
  #endif
}
