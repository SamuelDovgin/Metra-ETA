# Metra ETA

Metra ETA is an independent SwiftUI framework for following Metra Rock Island Line trains at Tinley Park – 80th Avenue. It is not an official Metra product.

## What works now

- SwiftUI station and upcoming-arrivals interface
- Editable Rock Island departure stop, destination, and preferred arrival time
- Persisted default commute: train #305 from 35th St. – Lou Jones at 5:12 PM to Tinley–80th at 5:50 PM, based on the supplied weekday schedule
- Scheduled-only mode when no API key is present
- GTFS Realtime trip-update decoding, including predicted stop times and delays
- A nested line → live trains → train detail browser with per-train tracking
- Selecting a train returns home, persists it as the tracked train, and starts its Live Activity
- Live-train tracking setup lets the rider choose the exact stop where tracking should end
- Separate Hide from Home and Stop Live Activity controls, plus success feedback after tracking starts
- Up to three simultaneous train Live Activities using iOS’s native multi-activity presentation
- A default-on 30-second refresh ring that turns green when on time and red when delayed
- Matching high-detail tracking cards in the app with countdown, ETA, target stop, status, and update age
- Emoji-inspired train-and-countdown app icon artwork
- iPhone-only deployment with lock-screen and Dynamic Island countdown layouts
- Live Rock Island results ranked by proximity to the selected arrival time, with the known schedule as a fallback
- Live Activity and Dynamic Island countdown layouts
- Metra endpoint configuration, bearer authentication, HTTP validation, and a 30-second in-memory request cache
- Unit coverage for missing-key, authorization, and default-commute behavior

The train browser currently lists trips that are active in Metra’s realtime feed. Browsing every future scheduled train will be added with the local static GTFS database.

## Open the project

1. Install XcodeGen (`brew install xcodegen`) if needed.
2. Run `xcodegen generate` from this directory.
3. Open `MetraETA.xcodeproj` and select the `MetraETA` scheme.
4. Choose an iPhone simulator running iOS 17 or newer.

## Add the Metra key

Copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig` and add the key there—the `.example` file is only a template and is not read by the app. The project includes the local file through `Config/App.xcconfig`; regenerate the project and rebuild. Do not commit the key. For a public release, keep credentials on a small server-side proxy because keys embedded in an iOS app can be extracted.

## Next implementation milestones

1. Parse `schedule.zip` files (`stops.txt`, `routes.txt`, `trips.txt`, `stop_times.txt`, and `calendar*.txt`) into a local database.
2. Decode vehicle positions and service alerts alongside the trip updates already supported.
3. Match realtime trip IDs to the local schedule and expose future scheduled trains in the browser.
4. Persist the selected train and update/end its Live Activity as new predictions arrive.
5. Add app icon artwork, a route map, alerts, and background refresh behavior.
