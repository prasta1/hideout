import CoreLocation
import Foundation

struct TerrainScanner {
  func scan(
    region: ScanRegion,
    progress: @escaping @Sendable @MainActor (String) -> Void,
    log: @escaping @Sendable @MainActor (String, ScanLogEntry.Kind) -> Void
  ) async -> [HideoutSite] {
    await log("Scanning \(region.title)…", .neutral)
    await progress("Querying canopy coverage…")

    let forestElements: [ForestElement]
    do {
      forestElements = try await fetchForestCoverage(in: region)
      await log("Found \(forestElements.count) forest polygons", .success)
    } catch {
      forestElements = []
      await log("Forest lookup failed. Using terrain-only scoring.", .warning)
    }

    await progress("Generating candidate grid…")
    let candidates = generateCandidates(in: region, count: 30)
    await log("Generated \(candidates.count) candidate points", .neutral)

    await progress("Fetching elevation data…")
    let allPoints = candidates.flatMap { point in
      [point] + neighborPoints(around: point)
    }

    let elevations: [Double]
    do {
      elevations = try await fetchElevations(for: allPoints)
      await log("Received \(elevations.count) elevation samples", .success)
    } catch {
      elevations = fallbackElevations(count: allPoints.count)
      await log("Elevation fetch failed. Using fallback terrain simulation.", .warning)
    }

    await progress("Scoring candidate sites…")
    let scoredCandidates = candidates.enumerated().map { index, point in
      let base = index * 9
      let centerElevation = elevations[safe: base] ?? 300
      let neighbors = Array(elevations.dropFirst(base + 1).prefix(8))
      let concavity = concavityScore(
        centerElevation: centerElevation,
        neighborElevations: neighbors.isEmpty ? [centerElevation + 5] : neighbors
      )
      let forest = forestDensity(at: point, in: forestElements)
      let spread = neighbors.isEmpty ? 0 : (neighbors.max() ?? 0) - (neighbors.min() ?? 0)
      let ruggedness = min(spread / 40, 1)
      let score = Int(round((concavity * 0.45 + forest * 0.35 + ruggedness * 0.2) * 100))

      return ScoredCandidate(
        latitude: point.latitude,
        longitude: point.longitude,
        score: score,
        concavity: concavity,
        forest: forest,
        ruggedness: ruggedness,
        elevation: centerElevation
      )
    }

    let topSites = scoredCandidates
      .sorted { $0.score > $1.score }
      .prefix(10)
      .enumerated()
      .map { index, candidate in
        HideoutSite(
          id: "\(candidate.latitude)-\(candidate.longitude)-\(index)",
          rank: index + 1,
          latitude: candidate.latitude,
          longitude: candidate.longitude,
          score: candidate.score,
          concavity: candidate.concavity,
          forest: candidate.forest,
          ruggedness: candidate.ruggedness,
          elevation: candidate.elevation
        )
      }

    await log("Top score: \(topSites.first?.score ?? 0)/100", .success)
    return topSites
  }

  private func fetchElevations(for points: [CoordinateSample]) async throws -> [Double] {
    let chunks = stride(from: 0, to: points.count, by: 100).map { start in
      Array(points[start ..< min(start + 100, points.count)])
    }

    var results: [Double] = []

    for chunk in chunks {
      let latitudes = chunk.map { String($0.latitude) }.joined(separator: ",")
      let longitudes = chunk.map { String($0.longitude) }.joined(separator: ",")
      let urlString = "https://api.open-meteo.com/v1/elevation?latitude=\(latitudes)&longitude=\(longitudes)"
      guard let url = URL(string: urlString) else {
        throw ScanError.invalidRequest
      }

      let (data, response) = try await URLSession.shared.data(from: url)
      guard let http = response as? HTTPURLResponse, 200 ..< 300 ~= http.statusCode else {
        throw ScanError.networkFailure
      }

      let decoded = try JSONDecoder().decode(ElevationResponse.self, from: data)
      results.append(contentsOf: decoded.elevation?.map { $0 ?? 0 } ?? [])
      try await Task.sleep(nanoseconds: 200_000_000)
    }

    return results
  }

  private func fetchForestCoverage(in region: ScanRegion) async throws -> [ForestElement] {
    let bbox = "\(region.southWest.latitude),\(region.southWest.longitude),\(region.northEast.latitude),\(region.northEast.longitude)"
    let query = """
      [out:json][timeout:25];
      (
        way["landuse"="forest"](\(bbox));
        way["natural"="wood"](\(bbox));
        relation["landuse"="forest"](\(bbox));
      );
      out geom;
      """

    let endpoints = [
      "https://overpass-api.de/api/interpreter",
      "https://overpass.kumi.systems/api/interpreter",
      "https://maps.mail.ru/osm/tools/overpass/api/interpreter"
    ]

    for endpoint in endpoints {
      guard let encodedQuery = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
            let url = URL(string: "\(endpoint)?data=\(encodedQuery)") else {
        continue
      }

      var request = URLRequest(url: url)
      request.timeoutInterval = 15

      do {
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, 200 ..< 300 ~= http.statusCode else {
          continue
        }
        let decoded = try JSONDecoder().decode(ForestResponse.self, from: data)
        return decoded.elements
      } catch {
        continue
      }
    }

    throw ScanError.networkFailure
  }

  private func forestDensity(at point: CoordinateSample, in forestElements: [ForestElement]) -> Double {
    guard !forestElements.isEmpty else { return 0 }

    let offsets: [(Double, Double)] = [
      (0, 0),
      (0.0015, 0),
      (-0.0015, 0),
      (0, 0.0015),
      (0, -0.0015),
      (0.001, 0.001),
      (-0.001, 0.001),
      (0.001, -0.001),
      (-0.001, -0.001)
    ]

    let hits = offsets.reduce(into: 0) { total, offset in
      let sample = CoordinateSample(latitude: point.latitude + offset.0, longitude: point.longitude + offset.1)
      if isInForest(sample, elements: forestElements) {
        total += 1
      }
    }

    return Double(hits) / Double(offsets.count)
  }

  private func isInForest(_ point: CoordinateSample, elements: [ForestElement]) -> Bool {
    elements.contains { element in
      guard let geometry = element.geometry, !geometry.isEmpty else { return false }
      return pointInPolygon(point, polygon: geometry)
    }
  }

  private func pointInPolygon(_ point: CoordinateSample, polygon: [ForestNode]) -> Bool {
    var isInside = false
    var previousIndex = polygon.count - 1

    for index in polygon.indices {
      let current = polygon[index]
      let previous = polygon[previousIndex]
      let intersects = ((current.lat > point.latitude) != (previous.lat > point.latitude))
        && (point.longitude < (previous.lon - current.lon) * (point.latitude - current.lat) / (previous.lat - current.lat) + current.lon)
      if intersects {
        isInside.toggle()
      }
      previousIndex = index
    }

    return isInside
  }

  private func concavityScore(centerElevation: Double, neighborElevations: [Double]) -> Double {
    let average = neighborElevations.reduce(0, +) / Double(neighborElevations.count)
    let difference = average - centerElevation
    let enclosureRatio = Double(neighborElevations.filter { $0 > centerElevation }.count) / Double(neighborElevations.count)
    let depthScore = min(max(difference / 25, 0), 1)
    return depthScore * 0.6 + enclosureRatio * 0.4
  }

  private func generateCandidates(in region: ScanRegion, count: Int) -> [CoordinateSample] {
    let latitudeRange = region.northEast.latitude - region.southWest.latitude
    let longitudeRange = region.northEast.longitude - region.southWest.longitude
    let columns = Int(ceil(sqrt(Double(count) * (longitudeRange / latitudeRange))))
    let rows = Int(ceil(Double(count) / Double(columns)))
    var candidates: [CoordinateSample] = []

    for row in 0 ..< rows {
      for column in 0 ..< columns where candidates.count < count {
        let latitude = region.southWest.latitude
          + (Double(row) + 0.3 + Double.random(in: 0 ... 0.4)) * (latitudeRange / Double(rows))
        let longitude = region.southWest.longitude
          + (Double(column) + 0.3 + Double.random(in: 0 ... 0.4)) * (longitudeRange / Double(columns))
        candidates.append(.init(latitude: latitude, longitude: longitude))
      }
    }

    return candidates
  }

  private func neighborPoints(around point: CoordinateSample, offsetDegrees: Double = 0.003) -> [CoordinateSample] {
    let directions: [(Double, Double)] = [
      (1, 0),
      (1, 1),
      (0, 1),
      (-1, 1),
      (-1, 0),
      (-1, -1),
      (0, -1),
      (1, -1)
    ]

    return directions.map { direction in
      CoordinateSample(
        latitude: point.latitude + direction.0 * offsetDegrees,
        longitude: point.longitude + direction.1 * offsetDegrees
      )
    }
  }

  private func fallbackElevations(count: Int) -> [Double] {
    (0 ..< count).map { _ in 300 + Double.random(in: 0 ... 400) }
  }
}

private struct CoordinateSample {
  var latitude: Double
  var longitude: Double
}

private struct ScoredCandidate {
  var latitude: Double
  var longitude: Double
  var score: Int
  var concavity: Double
  var forest: Double
  var ruggedness: Double
  var elevation: Double
}

private struct ElevationResponse: Decodable {
  var elevation: [Double?]?
}

private struct ForestResponse: Decodable {
  var elements: [ForestElement]
}

private struct ForestElement: Decodable {
  var geometry: [ForestNode]?
}

private struct ForestNode: Decodable {
  var lat: Double
  var lon: Double
}

private enum ScanError: Error {
  case invalidRequest
  case networkFailure
}

private extension Array {
  subscript(safe index: Int) -> Element? {
    indices.contains(index) ? self[index] : nil
  }
}
