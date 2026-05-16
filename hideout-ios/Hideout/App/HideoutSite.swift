import CoreLocation

struct HideoutSite: Identifiable, Hashable {
  var id: String
  var rank: Int
  var latitude: Double
  var longitude: Double
  var score: Int
  var concavity: Double
  var forest: Double
  var ruggedness: Double
  var elevation: Double

  var coordinate: CLLocationCoordinate2D {
    CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
  }
}
