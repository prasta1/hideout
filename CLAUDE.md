# hideout

## Project Overview

Single-page web app for terrain analysis — scores locations by natural concealment in Northeast US.

## Tech Stack

- Vanilla HTML/CSS/JS
- Leaflet.js (OpenStreetMap tiles)
- Open-Meteo Elevation API
- Overpass API (OpenStreetMap)

## Run Locally

```bash
python3 -m http.server 8080
open http://localhost:8080
```

Note: Must use HTTP server on mobile (not file://) due to CORS.

## Hosted

https://prasta1.github.io/hideout/

## Scoring

- Concavity (45%) — terrain depth + directional enclosure
- Canopy coverage (35%) — forest density from OSM
- Ruggedness (20%) — elevation spread

## Notes

- Single file: `index.html`
- Rate-limited APIs (batches of 100, 200ms delay)
- CORS blocks file:// URLs on mobile