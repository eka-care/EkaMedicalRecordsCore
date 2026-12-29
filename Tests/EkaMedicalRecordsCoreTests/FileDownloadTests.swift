import Alamofire
import Network
import XCTest
@testable import EkaMedicalRecordsCore

/// Downloads from a local server that, like the firewall, returns 400 without a client-id
final class FileDownloadTests: XCTestCase {
  
  private var listener: NWListener!
  
  override func setUpWithError() throws {
    listener = try NWListener(using: .tcp)
    let ready = expectation(description: "server ready")
    listener.stateUpdateHandler = { if case .ready = $0 { ready.fulfill() } }
    listener.newConnectionHandler = { connection in
      connection.start(queue: .global())
      connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { data, _, _, _ in
        let request = String(decoding: data ?? Data(), as: UTF8.self).lowercased()
        let status = request.contains("client-id: test-client") ? "200 OK" : "400 Bad Request"
        let response = "HTTP/1.1 \(status)\r\nContent-Length: 4\r\nConnection: close\r\n\r\nbody"
        connection.send(content: Data(response.utf8), completion: .contentProcessed { _ in connection.cancel() })
      }
    }
    listener.start(queue: .global())
    wait(for: [ready], timeout: 5)
  }
  
  override func tearDown() {
    listener.cancel()
    CoreInitConfigurations.shared.requestInterceptor = MRNetworkRequestInterceptor()
  }
  
  func testDownloadSendsClientIDFromConfig() throws {
    let response = try download(clientID: "test-client")
    XCTAssertEqual(response.data, Data("body".utf8))
    XCTAssertNil(response.error)
  }
  
  func testBlockedDownloadReturnsError() throws {
    let response = try download(clientID: nil)
    XCTAssertNil(response.data)
    XCTAssertEqual(response.error?.asAFError?.responseCode, 400)
  }
  
  private func download(clientID: String?) throws -> (data: Data?, error: Error?) {
    CoreInitConfigurations.shared.requestInterceptor = Interceptor(
      adaptHandler: { request, _, completion in
        var request = request
        request.setValue(clientID, forHTTPHeaderField: "client-id")
        completion(.success(request))
      },
      retryHandler: { _, _, _, completion in completion(.doNotRetry) }
    )
    let port = try XCTUnwrap(listener.port?.rawValue)
    let url = try XCTUnwrap(URL(string: "http://127.0.0.1:\(port)/a.pdf"))
    let done = expectation(description: "completion called")
    var result: (data: Data?, error: Error?)
    FileHelper.downloadData(from: url) {
      result = ($0, $1)
      done.fulfill()
    }
    wait(for: [done], timeout: 5)
    return result
  }
}
