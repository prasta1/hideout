import Foundation

struct ScanLogEntry: Identifiable {
  enum Kind {
    case neutral
    case success
    case warning
  }

  var id = UUID()
  var timestamp = Date()
  var message: String
  var kind: Kind = .neutral
}
