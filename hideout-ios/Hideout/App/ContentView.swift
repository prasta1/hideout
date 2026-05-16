import MapKit
import SwiftUI

struct ContentView: View {
  @State private var viewModel = HideoutViewModel()

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 20) {
          statusSection
          mapSection
          controlSection
          resultsSection
          logSection
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
      }
      .background(background.ignoresSafeArea())
      .navigationTitle("Hideout")
    }
    .task {
      await viewModel.bootstrapIfNeeded()
    }
    .onChange(of: viewModel.selectedRegion) { _, _ in
      viewModel.regionDidChange()
    }
  }

  private var statusSection: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text("Terrain Scanner")
        .font(.system(.largeTitle, design: .rounded, weight: .bold))
        .foregroundStyle(.white)

      VStack(alignment: .leading, spacing: 8) {
        Text(viewModel.statusTitle)
          .font(.system(.headline, design: .monospaced))
          .foregroundStyle(.tint)

        Text(viewModel.statusMessage)
          .font(.system(.subheadline, design: .monospaced))
          .foregroundStyle(.white.opacity(0.82))

        Text(viewModel.stageLabel)
          .font(.footnote.monospaced())
          .foregroundStyle(.secondary)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(18)
      .background(panelBackground)
    }
  }

  private var mapSection: some View {
    VStack(alignment: .leading, spacing: 12) {
      ZStack(alignment: .topTrailing) {
        Map(position: mapPositionBinding) {
          UserAnnotation()

          ForEach(viewModel.visibleSites) { site in
            Annotation("Site \(site.rank)", coordinate: site.coordinate, anchor: .center) {
              SitePinView(site: site, isSelected: viewModel.selectedSiteID == site.id)
                .onTapGesture {
                  viewModel.select(site)
                }
            }
          }
        }
        .mapStyle(viewModel.mapStyleChoice.style)
        .mapControls {
          MapCompass()
          MapUserLocationButton()
        }
        .frame(height: 330)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(alignment: Alignment.bottomLeading) {
          VStack(alignment: .leading, spacing: 8) {
            Text(viewModel.selectedRegion.title)
              .font(.headline)
              .foregroundStyle(.white)

            HStack(spacing: 8) {
              ScoreLegend(label: "80-100", subtitle: "High")
              ScoreLegend(label: "50-79", subtitle: "Med")
              ScoreLegend(label: "<50", subtitle: "Low")
            }
          }
          .padding(14)
          .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
          .padding(14)
        }

        Button("Overview", systemImage: "scope") {
          viewModel.resetOverview()
        }
        .buttonStyle(.bordered)
        .tint(.white.opacity(0.9))
        .padding(14)
      }

      Picker("Map Style", selection: $viewModel.mapStyleChoice) {
        ForEach(MapStyleChoice.allCases) { choice in
          Text(choice.title).tag(choice)
        }
      }
      .pickerStyle(.segmented)
    }
  }

  private var controlSection: some View {
    VStack(alignment: .leading, spacing: 16) {
      VStack(alignment: .leading, spacing: 8) {
        Text("Region")
          .font(.caption.weight(.semibold))
          .foregroundStyle(.secondary)

        Picker("Region", selection: selectedRegionBinding) {
          ForEach(ScanRegion.sections) { section in
            Section(section.title) {
              ForEach(section.regions) { region in
                Text(region.title).tag(region)
              }
            }
          }
        }
        .pickerStyle(.menu)
        .buttonStyle(.bordered)
      }

      HStack(spacing: 12) {
        Button("Scan Region", systemImage: "dot.scope.display") {
          Task {
            await self.viewModel.scanSelectedRegion()
          }
        }
        .buttonStyle(.borderedProminent)
        .disabled(self.viewModel.isScanning || self.viewModel.isLocating)

        Button("Run From Here", systemImage: "location.fill") {
          Task {
            await self.viewModel.locateNearestSite()
          }
        }
        .buttonStyle(.bordered)
        .disabled(self.viewModel.isScanning || self.viewModel.isLocating)
      }

      VStack(alignment: .leading, spacing: 10) {
        HStack {
          Text("Minimum Score")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
          Spacer()
          Text("\(Int(self.viewModel.filterScore.rounded()))")
            .font(.caption.monospacedDigit())
            .foregroundStyle(.tint)
        }

        Slider(value: filterScoreBinding, in: 0 ... 100, step: 1) {
          Text("Minimum Score")
        } minimumValueLabel: {
          Text("0")
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
        } maximumValueLabel: {
          Text("100")
            .font(.caption.monospacedDigit())
            .foregroundStyle(Color.accentColor)
        }
      }
    }
    .padding(18)
    .background(panelBackground)
  }

  private var resultsSection: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Text("Candidate Sites")
          .font(.title3.weight(.bold))
          .foregroundStyle(.white)

        Spacer()

        if viewModel.isScanning {
          ProgressView()
            .tint(Color.accentColor)
        } else {
          Text("\(viewModel.visibleSites.count)")
            .font(.headline.monospacedDigit())
            .foregroundStyle(.tint)
        }
      }

      if viewModel.visibleSites.isEmpty {
        ContentUnavailableView(
          "No Scan Data",
          systemImage: "moon.stars.fill",
          description: Text("Select a region and run a scan to surface the strongest natural hideouts.")
        )
        .foregroundStyle(.white, .secondary)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .background(panelBackground)
      } else {
        ForEach(viewModel.visibleSites) { site in
          Button {
            viewModel.select(site)
          } label: {
            HideoutSiteCard(site: site, isSelected: viewModel.selectedSiteID == site.id)
          }
          .buttonStyle(.plain)
        }
      }
    }
  }

  private var logSection: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text("Scan Log")
        .font(.headline)
        .foregroundStyle(.white)

      VStack(alignment: .leading, spacing: 8) {
        ForEach(viewModel.logs.suffix(8).reversed()) { entry in
          HStack(alignment: .top, spacing: 10) {
            Text(entry.timestamp, style: .time)
              .font(.caption.monospacedDigit())
              .foregroundStyle(.secondary)

            Text(entry.message)
              .font(.caption.monospaced())
              .foregroundStyle(color(for: entry.kind))
              .frame(maxWidth: .infinity, alignment: .leading)
          }
        }
      }
      .padding(18)
      .background(panelBackground)
    }
  }

  private var background: some View {
    LinearGradient(
      colors: [
        Color(red: 0.04, green: 0.08, blue: 0.05),
        Color(red: 0.02, green: 0.03, blue: 0.03),
        Color.black
      ],
      startPoint: .topLeading,
      endPoint: .bottomTrailing
    )
  }

  private var panelBackground: some ShapeStyle {
    .regularMaterial
  }

  private var mapPositionBinding: Binding<MapCameraPosition> {
    Binding(
      get: { viewModel.cameraPosition },
      set: { viewModel.cameraPosition = $0 }
    )
  }

  private var selectedRegionBinding: Binding<ScanRegion> {
    Binding(
      get: { viewModel.selectedRegion },
      set: { viewModel.selectedRegion = $0 }
    )
  }

  private var filterScoreBinding: Binding<Double> {
    Binding(
      get: { viewModel.filterScore },
      set: { viewModel.filterScore = $0 }
    )
  }

  private func color(for kind: ScanLogEntry.Kind) -> Color {
    switch kind {
    case .neutral:
      .secondary
    case .success:
      Color.accentColor
    case .warning:
      .orange
    }
  }
}

private struct ScoreLegend: View {
  var label: String
  var subtitle: String

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(label)
        .font(.caption.weight(.semibold))
        .foregroundStyle(.white)
      Text(subtitle)
        .font(.caption2)
        .foregroundStyle(.white.opacity(0.72))
    }
    .padding(.horizontal, 10)
    .padding(.vertical, 8)
    .background(.white.opacity(0.08), in: Capsule())
  }
}

private struct SitePinView: View {
  var site: HideoutSite
  var isSelected: Bool

  var body: some View {
    Text("\(site.rank)")
      .font(.caption.weight(.bold))
      .foregroundStyle(markerForeground)
      .frame(width: isSelected ? 34 : 28, height: isSelected ? 34 : 28)
      .background(markerBackground, in: Circle())
      .overlay {
        Circle()
          .stroke(markerStroke, lineWidth: 2)
      }
      .shadow(color: markerStroke.opacity(0.4), radius: isSelected ? 12 : 8)
      .scaleEffect(isSelected ? 1.08 : 1)
      .animation(.snappy, value: isSelected)
  }

  private var markerForeground: Color {
    site.score >= 80 ? .black : .white
  }

  private var markerBackground: Color {
    scoreTint.opacity(site.score >= 80 ? 0.92 : 0.55)
  }

  private var markerStroke: Color {
    scoreTint
  }

  private var scoreTint: Color {
    let normalized = min(max(Double(site.score - 30) / 60, 0), 1)
    return Color(
      red: 0.16 + (1 - normalized) * 0.2,
      green: 0.47 + normalized * 0.48,
      blue: 0.16 + (1 - normalized) * 0.12
    )
  }
}

private struct HideoutSiteCard: View {
  var site: HideoutSite
  var isSelected: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack(alignment: .top) {
        VStack(alignment: .leading, spacing: 4) {
          Text("Site \(site.rank.formatted(.number.precision(.integerLength(2))))")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)

          Text("\(site.score)")
            .font(.system(size: 34, weight: .bold, design: .rounded))
            .foregroundStyle(scoreTint)

          Text("\(site.latitude.formatted(.number.precision(.fractionLength(4))))°N  \(abs(site.longitude).formatted(.number.precision(.fractionLength(4))))°W")
            .font(.caption.monospaced())
            .foregroundStyle(.secondary)
        }

        Spacer()

        Text("\(Int(site.elevation.rounded())) m")
          .font(.callout.monospacedDigit())
          .foregroundStyle(.white.opacity(0.8))
          .padding(.horizontal, 12)
          .padding(.vertical, 8)
          .background(.white.opacity(0.08), in: Capsule())
      }

      VStack(spacing: 10) {
        ScoreBar(label: "Concavity", value: site.concavity)
        ScoreBar(label: "Canopy", value: site.forest)
        ScoreBar(label: "Ruggedness", value: site.ruggedness)
      }
    }
    .padding(18)
    .background(background, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: 24, style: .continuous)
        .stroke(isSelected ? scoreTint : .white.opacity(0.06), lineWidth: isSelected ? 2 : 1)
    }
  }

  private var background: some ShapeStyle {
    LinearGradient(
      colors: [
        Color.white.opacity(isSelected ? 0.12 : 0.08),
        Color.white.opacity(0.04)
      ],
      startPoint: .topLeading,
      endPoint: .bottomTrailing
    )
  }

  private var scoreTint: Color {
    let normalized = min(max(Double(site.score - 30) / 60, 0), 1)
    return Color(
      red: 0.18 + (1 - normalized) * 0.22,
      green: 0.5 + normalized * 0.46,
      blue: 0.18 + (1 - normalized) * 0.1
    )
  }
}

private struct ScoreBar: View {
  var label: String
  var value: Double

  var body: some View {
    VStack(alignment: .leading, spacing: 5) {
      HStack {
        Text(label)
          .font(.caption)
          .foregroundStyle(.secondary)
        Spacer()
        Text("\(Int((value * 100).rounded()))")
          .font(.caption.monospacedDigit())
          .foregroundStyle(.white)
      }

      GeometryReader { geometry in
        ZStack(alignment: .leading) {
          Capsule()
            .fill(.white.opacity(0.08))

          Capsule()
            .fill(Color.accentColor)
            .frame(width: geometry.size.width * max(min(value, 1), 0))
        }
      }
      .frame(height: 6)
    }
  }
}
