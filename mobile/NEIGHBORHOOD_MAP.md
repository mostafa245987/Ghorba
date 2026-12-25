# Neighborhood map demo

From `mobile/`, build the Android emulator APK with
`flutter build apk --debug --dart-define=GHORBA_API=http://10.0.2.2:31985`.
The connected app needs a reachable Ghorba server and an authenticated session.
Omit `GHORBA_API` for the original mock preview, which never requests map tiles.

Open **الخريطة**. Use the existing filters to choose a governorate and search
radius. The cross and gold circle show the search center and radius. Panning and
zooming change the view only. They do not start new directory searches.
Positions are approximate directory coordinates. The app does not request
device location, track movement or calculate road routes.

Tap a pin for its existing detail view. A number groups nearby results on the
current page. Tap it and scroll to choose an individual result. Zooming can
separate nearby points. Identical coordinates stay together without offsets.
The list remains available for results without usable coordinates.

## Street tiles and privacy

This small university demo uses the [OSM standard tile service](https://operations.osmfoundation.org/policies/tiles/)
on a best-effort basis. Service may be blocked or unavailable. Review capacity
and terms and arrange suitable tile hosting before wider deployment.
The map displays [© OpenStreetMap contributors](https://www.openstreetmap.org/copyright).
If a tile fails, the map keeps the interactive grid, search radius and pins.
Tap **إعادة المحاولة** in the map footer to try loading street tiles again.
A failed Ghorba directory request still uses the existing directory error and retry controls.

The separate tile client requests `https://tile.openstreetmap.org/{z}/{x}/{y}.png`
for the viewed area. The tile server sees the requesting IP, app or browser
identification and tile indices, which reveal the approximate area being
viewed. Ghorba credentials, account identifiers and directory records stay out
of tile requests. Native requests identify `GhorbaUniversityDemo/1.0 (com.ghorb.app.ghorb)`.
Web requests use the browser's identification and normal referrer behavior.

The app uses [flutter_map caching](https://docs.fleaflet.dev/layers/tile-layer/caching)
with HTTP freshness rules and the browser cache on web. The pan buffer is zero.
There is no offline tile download, bulk loading or API key.
The Flutter widget tests inject in-memory tiles, including deliberate failures.
