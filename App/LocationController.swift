import CoreLocation
import Foundation
import Observation

@Observable
final class LocationController: NSObject, CLLocationManagerDelegate {
  private let manager: CLLocationManager
  private var authorizationContinuation: CheckedContinuation<Void, Error>?
  private var locationContinuation: CheckedContinuation<CLLocationCoordinate2D, Error>?

  var authorizationStatus: CLAuthorizationStatus
  var currentLocation: CLLocationCoordinate2D?

  override init() {
    let manager = CLLocationManager()
    self.manager = manager
    authorizationStatus = manager.authorizationStatus
    super.init()
    manager.delegate = self
    manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
  }

  func requestCurrentLocation() async throws -> CLLocationCoordinate2D {
    guard CLLocationManager.locationServicesEnabled() else {
      throw LocationError.servicesDisabled
    }

    try await ensureAuthorization()

    return try await withCheckedThrowingContinuation { continuation in
      locationContinuation = continuation
      manager.requestLocation()
    }
  }

  private func ensureAuthorization() async throws {
    switch authorizationStatus {
    case .authorizedAlways, .authorizedWhenInUse:
      return
    case .denied, .restricted:
      throw LocationError.permissionDenied
    case .notDetermined:
      manager.requestWhenInUseAuthorization()
      try await withCheckedThrowingContinuation { continuation in
        authorizationContinuation = continuation
      }
    @unknown default:
      throw LocationError.permissionDenied
    }
  }

  nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    Task { @MainActor in
      authorizationStatus = manager.authorizationStatus

      switch authorizationStatus {
      case .authorizedAlways, .authorizedWhenInUse:
        authorizationContinuation?.resume()
        authorizationContinuation = nil
      case .denied, .restricted:
        authorizationContinuation?.resume(throwing: LocationError.permissionDenied)
        authorizationContinuation = nil
      case .notDetermined:
        break
      @unknown default:
        authorizationContinuation?.resume(throwing: LocationError.permissionDenied)
        authorizationContinuation = nil
      }
    }
  }

  nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    guard let location = locations.last?.coordinate else { return }
    Task { @MainActor in
      currentLocation = location
      locationContinuation?.resume(returning: location)
      locationContinuation = nil
    }
  }

  nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    Task { @MainActor in
      locationContinuation?.resume(throwing: error)
      locationContinuation = nil
    }
  }
}

private enum LocationError: LocalizedError {
  case servicesDisabled
  case permissionDenied

  var errorDescription: String? {
    switch self {
    case .servicesDisabled:
      "Location Services are disabled on this device."
    case .permissionDenied:
      "Location access is required to find the nearest scanned hideout."
    }
  }
}
