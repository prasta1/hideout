# Hideout

Hideout is now a native SwiftUI iOS app that scans terrain across the Northeast US and ranks candidate hideouts by natural enclosure.

## Native app

The app now lives in:

```text
Project.json
App/
```

Key native features:

- Region picker covering the same Northeast scan areas as the original web prototype
- MapKit-based live map with ranked site pins
- Native terrain scan pipeline using Open-Meteo elevation data and Overpass forest polygons
- Score filtering for concavity, canopy, and ruggedness
- GPS-assisted "Run From Here" flow that finds the closest ranked site to the user

## Original web prototype

The original single-file web prototype is still kept in `index.html` as a reference while the native port evolves.

## Build

Open the project in Bitrig and run the iOS target. The app uses these network services:

- Open-Meteo Elevation API
- Overpass API mirrors

Location permission is required only for the live "Run From Here" workflow.
