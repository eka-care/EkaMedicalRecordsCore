import XCTest
@testable import EkaMedicalRecordsCore

final class FileDownloadTests: XCTestCase {
  
  private var session: URLSession!
  
  override func setUp() {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [StubURLProtocol.self]
    session = URLSession(configuration: configuration)
  }
  
  func testClientIDIsSentToEkaHostsOnly() throws {
    for url in ["https://eka.care/a.pdf", "https://vault.eka.care/a.pdf", "https://API.DEV.EKA.CARE/a.pdf"] {
      let request = FileHelper.makeDownloadRequest(for: try XCTUnwrap(URL(string: url)))
      XCTAssertEqual(request.value(forHTTPHeaderField: "client-id"), ClientIDHeader.value, url)
      XCTAssertNil(request.value(forHTTPHeaderField: "auth"), url)
    }
    for url in ["https://bucket.s3.amazonaws.com/a.pdf", "https://noteka.care/a.pdf", "https://eka.care.example.com/a.pdf"] {
      let request = FileHelper.makeDownloadRequest(for: try XCTUnwrap(URL(string: url)))
      XCTAssertNil(request.value(forHTTPHeaderField: "client-id"), url)
    }
  }
  
  func testSuccessReturnsData() {
    let (data, error) = download(status: 200)
    XCTAssertEqual(data, StubURLProtocol.body)
    XCTAssertNil(error)
  }
  
  func testBlockedRequestReturnsErrorAndNoData() {
    let (data, error) = download(status: 400)
    XCTAssertNil(data)
    XCTAssertNotNil(error)
  }
  
  func testNetworkFailureReturnsError() {
    let (data, error) = download(status: nil)
    XCTAssertNil(data)
    XCTAssertNotNil(error)
  }
  
  private func download(status: Int?) -> (Data?, Error?) {
    StubURLProtocol.status = status
    let done = expectation(description: "completion called")
    var result: (Data?, Error?) = (nil, nil)
    FileHelper.downloadData(from: URL(string: "https://vault.eka.care/a.pdf")!, session: session) { data, error in
      XCTAssertTrue(Thread.isMainThread)
      result = (data, error)
      done.fulfill()
    }
    wait(for: [done], timeout: 5)
    return result
  }
}

/// Answers every request locally. A nil status simulates a network failure.
private final class StubURLProtocol: URLProtocol {
  static let body = Data("body".utf8)
  static var status: Int?
  
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
  override func stopLoading() {}
  
  override func startLoading() {
    guard let status = Self.status,
          let url = request.url,
          let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil) else {
      client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
      return
    }
    client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
    client?.urlProtocol(self, didLoad: Self.body)
    client?.urlProtocolDidFinishLoading(self)
  }
}
