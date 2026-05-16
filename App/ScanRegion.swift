import CoreLocation
import MapKit

enum ScanRegion: String, CaseIterable, Identifiable {
  case adirondacks
  case catskills
  case maineWest
  case maineNorth
  case maineDowneast
  case maineMidcoast
  case nhWhites
  case nhMonadnock
  case nhLakes
  case vtGreen
  case vtNortheast
  case maBerkshires
  case maCentralHighlands
  case maBlueHills
  case ctLitchfield
  case ctValley
  case riWest

  var id: String { rawValue }

  var title: String {
    switch self {
    case .adirondacks: "Adirondacks, NY"
    case .catskills: "Catskills, NY"
    case .maineWest: "Western Maine Highlands"
    case .maineNorth: "Northern Maine Woods"
    case .maineDowneast: "Downeast & Acadia"
    case .maineMidcoast: "Midcoast Hills"
    case .nhWhites: "White Mountains, NH"
    case .nhMonadnock: "Monadnock Region, NH"
    case .nhLakes: "Lakes Region, NH"
    case .vtGreen: "Green Mountains, VT"
    case .vtNortheast: "Northeast Kingdom, VT"
    case .maBerkshires: "Berkshires, MA"
    case .maCentralHighlands: "Central Highlands, MA"
    case .maBlueHills: "Blue Hills & SE, MA"
    case .ctLitchfield: "Litchfield Hills, CT"
    case .ctValley: "CT River Valley, CT"
    case .riWest: "Western RI Woods"
    }
  }

  var stateGroup: String {
    switch self {
    case .adirondacks, .catskills:
      "New York"
    case .maineWest, .maineNorth, .maineDowneast, .maineMidcoast:
      "Maine"
    case .nhWhites, .nhMonadnock, .nhLakes:
      "New Hampshire"
    case .vtGreen, .vtNortheast:
      "Vermont"
    case .maBerkshires, .maCentralHighlands, .maBlueHills:
      "Massachusetts"
    case .ctLitchfield, .ctValley:
      "Connecticut"
    case .riWest:
      "Rhode Island"
    }
  }

  var southWest: CLLocationCoordinate2D {
    switch self {
    case .maineWest: .init(latitude: 44.8, longitude: -70.8)
    case .maineNorth: .init(latitude: 46.0, longitude: -69.8)
    case .maineDowneast: .init(latitude: 44.2, longitude: -68.5)
    case .maineMidcoast: .init(latitude: 43.9, longitude: -69.8)
    case .nhWhites: .init(latitude: 43.9, longitude: -71.8)
    case .nhMonadnock: .init(latitude: 42.7, longitude: -72.3)
    case .nhLakes: .init(latitude: 43.4, longitude: -71.8)
    case .vtGreen: .init(latitude: 43.5, longitude: -73.2)
    case .vtNortheast: .init(latitude: 44.5, longitude: -72.2)
    case .maBerkshires: .init(latitude: 42.1, longitude: -73.4)
    case .maCentralHighlands: .init(latitude: 42.3, longitude: -72.3)
    case .maBlueHills: .init(latitude: 42.0, longitude: -71.3)
    case .ctLitchfield: .init(latitude: 41.6, longitude: -73.4)
    case .ctValley: .init(latitude: 41.3, longitude: -72.8)
    case .riWest: .init(latitude: 41.4, longitude: -71.9)
    case .adirondacks: .init(latitude: 43.5, longitude: -74.8)
    case .catskills: .init(latitude: 41.8, longitude: -74.7)
    }
  }

  var northEast: CLLocationCoordinate2D {
    switch self {
    case .maineWest: .init(latitude: 45.8, longitude: -69.8)
    case .maineNorth: .init(latitude: 47.2, longitude: -68.5)
    case .maineDowneast: .init(latitude: 44.8, longitude: -67.5)
    case .maineMidcoast: .init(latitude: 44.5, longitude: -69.0)
    case .nhWhites: .init(latitude: 44.5, longitude: -71.0)
    case .nhMonadnock: .init(latitude: 43.2, longitude: -71.7)
    case .nhLakes: .init(latitude: 43.9, longitude: -71.1)
    case .vtGreen: .init(latitude: 44.5, longitude: -72.4)
    case .vtNortheast: .init(latitude: 45.0, longitude: -71.5)
    case .maBerkshires: .init(latitude: 42.7, longitude: -72.9)
    case .maCentralHighlands: .init(latitude: 42.7, longitude: -71.8)
    case .maBlueHills: .init(latitude: 42.3, longitude: -70.8)
    case .ctLitchfield: .init(latitude: 42.0, longitude: -72.8)
    case .ctValley: .init(latitude: 41.8, longitude: -72.3)
    case .riWest: .init(latitude: 41.8, longitude: -71.5)
    case .adirondacks: .init(latitude: 44.6, longitude: -73.6)
    case .catskills: .init(latitude: 42.4, longitude: -73.9)
    }
  }

  var center: CLLocationCoordinate2D {
    .init(
      latitude: (southWest.latitude + northEast.latitude) / 2,
      longitude: (southWest.longitude + northEast.longitude) / 2
    )
  }

  var mapRegion: MKCoordinateRegion {
    let latitudeDelta = max((northEast.latitude - southWest.latitude) * 1.35, 0.2)
    let longitudeDelta = max((northEast.longitude - southWest.longitude) * 1.35, 0.2)
    return MKCoordinateRegion(
      center: center,
      span: .init(latitudeDelta: latitudeDelta, longitudeDelta: longitudeDelta)
    )
  }

  static let sections: [ScanRegionSection] = [
    .init(title: "New York", regions: [.adirondacks, .catskills]),
    .init(title: "Maine", regions: [.maineWest, .maineNorth, .maineDowneast, .maineMidcoast]),
    .init(title: "New Hampshire", regions: [.nhWhites, .nhMonadnock, .nhLakes]),
    .init(title: "Vermont", regions: [.vtGreen, .vtNortheast]),
    .init(title: "Massachusetts", regions: [.maBerkshires, .maCentralHighlands, .maBlueHills]),
    .init(title: "Connecticut", regions: [.ctLitchfield, .ctValley]),
    .init(title: "Rhode Island", regions: [.riWest])
  ]

  static func nearest(to coordinate: CLLocationCoordinate2D) -> ScanRegion {
    allCases.min {
      $0.center.distanceSquared(to: coordinate) < $1.center.distanceSquared(to: coordinate)
    } ?? .adirondacks
  }
}

struct ScanRegionSection: Identifiable {
  var title: String
  var regions: [ScanRegion]

  var id: String { title }
}

private extension CLLocationCoordinate2D {
  func distanceSquared(to other: CLLocationCoordinate2D) -> Double {
    let lat = latitude - other.latitude
    let lng = longitude - other.longitude
    return lat * lat + lng * lng
  }
}
