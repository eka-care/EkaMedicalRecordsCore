//
//  ClientIDHeader.swift
//  EkaMedicalRecordsCore
//

import Foundation
import UIKit

/// `client-id` header. The firewall rejects `*.eka.care` requests that don't have it with a 400.
enum ClientIDHeader {
  static let name = "client-id"
  
  static var value: String {
    UIDevice.current.userInterfaceIdiom == .phone ? "doctor-app-ios" : "doctor-ipad-ios"
  }
  
  /// True for `eka.care` and its subdomains
  static func isRequired(for url: URL) -> Bool {
    guard let host = url.host?.lowercased() else { return false }
    return host == "eka.care" || host.hasSuffix(".eka.care")
  }
}
