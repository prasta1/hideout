import CoreLocation
import Foundation
import MapKit
import Observation
import SwiftUI

@MainActor
@Observable
final class HideoutViewModel {
  private let scanner = TerrainScanner()
  private(set) var hasBootstrapped = false

  var selectedRegion: ScanRegion = .adirondacks
  var mapStyleChoice: MapStyleChoice = .hybrid
  var filterScore: Double = 0 {
    didSet {
      applyFilter()
    }
  }

  var allSites: [HideoutSite] = []
  var visibleSites: [HideoutSite] = []
  var logs: [ScanLogEntry] = []
  var selectedSiteID: HideoutSite.ID?
  var cameraPosition: MapCameraPosition = .region(ScanRegion.adirondacks.mapRegion)
  var isScanning = false
  var isLocating = false
  var stageLabel = "Ready to scan"
  var statusTitle = "SELECT REGION"
  var statusMessage = "READY"

  let locationController = LocationController()

  func bootstrapIfNeeded() async {
    guard !hasBootstrapped else { return }
    hasBootstrapped = true
    focusOnRegion()
    await scanSelectedRegion()
  }

  func regionDidChange() {
    selectedSiteID = nil
    statusTitle = selectedRegion.title.uppercased()
    statusMessage = allSites.isEmpty ? "READY" : "REGION SELECTED"
    focusOnRegion()
  }

  func scanSelectedRegion() async {
    guard !isScanning else { return }

    isScanning = true
    selectedSiteID = nil
    logs.removeAll()
    allSites.removeAll()
    visibleSites.removeAll()
    stageLabel = "Preparing scanner…"
    statusTitle = selectedRegion.title.uppercased()
    statusMessage = "SCANNING"
    focusOnRegion()

    let results = await scanner.scan(
      region: selectedRegion,
      progress: { [weak self] message in
        self?.stageLabel = message
      },
      log: { [weak self] message, kind in
        self?.logs.append(.init(message: message, kind: kind))
      }
    )

    allSites = results
    applyFilter()
    stageLabel = results.isEmpty ? "No high-value sites found." : "\(visibleSites.count) candidate sites ready."
    statusMessage = results.isEmpty ? "NO SITES FOUND" : "SCAN COMPLETE"
    isScanning = false
  }

  func locateNearestSite() async {
    guard !isLocating else { return }

    isLocating = true
    statusTitle = "GPS LOCATE"
    statusMessage = "ACQUIRING"

    do {
      let userCoordinate = try await locationController.requestCurrentLocation()
      let nearestRegion = ScanRegion.nearest(to: userCoordinate)
      selectedRegion = nearestRegion
      focusOnRegion()
      await scanSelectedRegion()

      guard let nearestSite = allSites.min(by: {
        distance(from: userCoordinate, to: $0.coordinate) < distance(from: userCoordinate, to: $1.coordinate)
      }) else {
        statusTitle = selectedRegion.title.uppercased()
        statusMessage = "NO SITES FOUND"
        isLocating = false
        return
      }

      selectedSiteID = nearestSite.id
      focus(on: nearestSite)

      let distanceInKilometers = distance(from: userCoordinate, to: nearestSite.coordinate) / 1_000
      statusTitle = "GO \(distanceInKilometers.formatted(.number.precision(.fractionLength(1)))) KM"
      statusMessage = "SITE #\(nearestSite.rank) SCORE \(nearestSite.score)"
      stageLabel = "Nearest ranked site locked from your current location."
    } catch {
      statusTitle = "GPS FAILED"
      statusMessage = error.localizedDescription.uppercased()
      stageLabel = "Location access is required for live routing."
      logs.append(.init(message: error.localizedDescription, kind: .warning))
    }

    isLocating = false
  }

  func select(_ site: HideoutSite) {
    selectedSiteID = site.id
    focus(on: site)
  }

  func focusOnRegion() {
    cameraPosition = .region(selectedRegion.mapRegion)
  }

  func resetOverview() {
    selectedSiteID = nil
    focusOnRegion()
  }

  private func focus(on site: HideoutSite) {
    cameraPosition = .region(
      MKCoordinateRegion(
        center: site.coordinate,
        span: .init(latitudeDelta: 0.18, longitudeDelta: 0.18)
      )
    )
  }

  private func applyFilter() {
    let minimum = Int(filterScore.rounded())
    visibleSites = allSites.filter { $0.score >= minimum }
    if let selectedSiteID, !visibleSites.contains(where: { $0.id == selectedSiteID }) {
      self.selectedSiteID = nil
      focusOnRegion()
    }
  }

  private func distance(from first: CLLocationCoordinate2D, to second: CLLocationCoordinate2D) -> CLLocationDistance {
    CLLocation(latitude: first.latitude, longitude: first.longitude)
      .distance(from: CLLocation(latitude: second.latitude, longitude: second.longitude))
  }
}
