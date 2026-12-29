//
//  FileHelper.swift
//  EkaMedicalRecordsCoreSdk
//
//  Created by Arya Vashisht on 03/01/25.
//

import Foundation

public enum FileType: String {
  case pdf = "PDF"
  case image = "IMG"
  case markdown = "MD"
  
  public var fileExtension: String {
    switch self {
    case .pdf:
      return ".pdf"
    case .image:
      return ".jpg"
    case .markdown:
      return ".md"
    }
  }
  
  public static func getTypeFromFileExtension(fileExtension: String) -> FileType? {
    switch fileExtension {
    case ".pdf":
      return .pdf
    case ".jpg":
      return .image
    case ".md":
      return .markdown
    default:
      return nil
    }
  }
  
  public static func getFileTypeFromFilePath(filePath: String) -> FileType? {
    let fileExtension = (filePath as NSString).pathExtension.lowercased()
    switch fileExtension {
    case "pdf":
      return .pdf
    case "jpg", "jpeg", "png", "gif", "heic", "bmp", "tiff", "webp":
      return .image
    case "md", "markdown":
      return .markdown
    default:
      return nil
    }
  }
}

public final class FileHelper {
  /// Get Document directory url
  static func getDocumentDirectoryURL() -> URL {
    let paths = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
    let documentsDirectory = paths[0]
    return documentsDirectory
  }
  
  /// Used to get file size in bytes from a url
  static func getFileSizeInBytes(from url: URL) -> Int? {
    do {
      let fileAttributes = try FileManager.default.attributesOfItem(atPath: url.path)
      if let fileSize = fileAttributes[.size] as? NSNumber {
        return fileSize.intValue
      } else {
        return nil
      }
    } catch {
      EkaMedicalRecordsCoreLogger.capture("Error: \(error)")
      return nil
    }
  }
  
  /// Request used to download a file.
  /// Only `client-id` is added, and only for Eka hosts. File URLs can point to external storage, so the auth token is never sent.
  static func makeDownloadRequest(for url: URL) -> URLRequest {
    var request = URLRequest(url: url)
    if ClientIDHeader.isRequired(for: url) {
      request.setValue(ClientIDHeader.value, forHTTPHeaderField: ClientIDHeader.name)
    }
    return request
  }
  
  /// To Download data from URL
  /// Completion is always called on the main queue. A non 2xx response is an error, so an error body is never saved as a file.
  static func downloadData(
    from url: URL,
    session: URLSession = .shared,
    completion: @escaping (Data?, Error?) -> Void
  ) {
    let task = session.dataTask(with: makeDownloadRequest(for: url)) { (data, response, error) in
      var downloadError = error
      if downloadError == nil,
         let statusCode = (response as? HTTPURLResponse)?.statusCode,
         !(200..<300).contains(statusCode) {
        EkaMedicalRecordsCoreLogger.capture("File download failed with status code \(statusCode)")
        downloadError = URLError(.badServerResponse)
      }
      DispatchQueue.main.async {
        completion(downloadError == nil ? data : nil, downloadError)
      }
    }
    task.resume()
  }
  
  /// To write data to document directory and get file name
  static func writeDataToDocumentDirectoryAndGetFileName(
    _ data: Data,
    fileExtension: String
  ) -> String? {
    let fileName = UUID().uuidString + fileExtension
    let fileURL = FileHelper.getDocumentDirectoryURL().appendingPathComponent(fileName)
    EkaMedicalRecordsCoreLogger.capture("File Url is -> \(fileURL)")
    do {
      try data.write(to: fileURL, options: .atomic)
      return fileName
    } catch {
      EkaMedicalRecordsCoreLogger.capture("Couldn't write data to document directory \(error)")
      return nil
    }
  }
  
  /// Writing documents into local document directory
  /// Documents are stored in Local URIs
  static func writeMultipleDataToDocumentDirectoryAndGetFileNames(_ data: [Data], fileExtension: String) -> [String]? {
    var recordsURL: [String] = []
    for datum in data {
      let fileName = UUID().uuidString + fileExtension
      let urlRecordItem = FileHelper.getDocumentDirectoryURL().appendingPathComponent(fileName)
      do {
        try datum.write(to: urlRecordItem, options: .atomic)
        recordsURL.append(fileName)
      } catch {
        EkaMedicalRecordsCoreLogger.capture("Couldn't write data files to document directory \(error.localizedDescription)")
        return nil
      }
    }
    EkaMedicalRecordsCoreLogger.capture("Record file names are \(recordsURL)")
    return recordsURL
  }
  
  /// Used to update file mime type from a given string
  static func updateFileMimeType(fileExtension: String) -> EkaFileMimeType {
    switch fileExtension {
    case ".pdf":
      return .pdf
    case ".mp4":
      return .video
    case ".jpg", "jpeg", "jpg", ".jpeg", "png", ".png", "bpm", ".bpm", "tiff", ".tiff":
      return .imageJpg
    case ".m4a":
      return .audio
    default:
      return .pdf
    }
  }
}
