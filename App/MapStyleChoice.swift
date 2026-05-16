import MapKit
import SwiftUI

enum MapStyleChoice: String, CaseIterable, Identifiable {
  case standard
  case hybrid

  var id: String { rawValue }

  var title: String {
    switch self {
    case .standard: "Map"
    case .hybrid: "Satellite"
    }
  }

  var style: MapStyle {
    switch self {
    case .standard:
      .standard(elevation: .realistic)
    case .hybrid:
      .hybrid(elevation: .realistic)
    }
  }
}
