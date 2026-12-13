# SafeEvac

**SACHET tells you there is danger. SafeEvac gets you out, even with no internet.**

SafeEvac is an Android app for Tamil Nadu. It finds the nearest sensible safe place for the danger you face, shows
the way on real roads, and keeps working in airplane mode. The map, the roads and the list of places are all inside
the app.

> **In an emergency in India, call 112.** SafeEvac is a student project, not a government app. It does not replace
> official warnings, and it cannot tell you whether a building is open.

![Eight screens: the home map with the nearest safe place, safe places for a flood, directions, warnings and weather, SOS, first aid, the Me page, and dark mode](docs/screens.jpg)

## What it does

| | |
|---|---|
| **Answers first** | The home screen names the nearest safe place, how long it takes to walk there, and draws the way. Tap another danger and the answer changes. |
| **Directions offline** | Walking and driving routes with spoken turns, for all of Tamil Nadu, Puducherry and Karaikal, worked out on the phone. |
| **Goes around danger** | Mark a blocked road or a flooded street and routes avoid it. If that makes the way much longer, the app offers a closer safe place. |
| **Official warnings** | Government warnings from SACHET for where you are and for saved places such as home or school, plus weather, air quality and recent earthquakes. |
| **SOS with no network** | Sends your position, what you need and how many people are with you to nearby phones over Bluetooth. Those phones pass it on. There is also a siren and a flashing torch. |
| **Family** | Prepares an "I'm safe" text or WhatsApp message with your location. You press send. |
| **Guides** | First aid and what to do in each disaster, saved on the phone and read aloud. |
| **Get ready** | Medical ID, family contacts, an emergency bag checklist and practice drills. |
| **English and Tamil** | The main screens and spoken directions are in both. |

## No internet, and a drill you can try

![Four screens: nearest open ground after an earthquake in airplane mode, a practice cyclone warning, directions during the drill offering a closer safe place after a road was blocked, and the home screen in Tamil](docs/offline-and-drill.jpg)

From left: the nearest open ground after an earthquake, in airplane mode. A practice cyclone. The same drill
after marking a road as blocked: the way is now 30 minutes, so the app offers a place 6 minutes away. The home screen
in Tamil.

To try a drill, open **Me → Practice drill** and choose a danger. The app puts a pretend warning and three pretend
danger areas around you. A purple bar says PRACTICE the whole time, and nothing is saved or sent.

There is a [five-minute demo script](docs/demo.md) and a [checklist for testing on real phones](docs/phone-test.md).

## How it works

```mermaid
flowchart LR
  subgraph you["You"]
    gps["Phone location"]
    user["Danger you choose<br/>and roads you mark"]
  end
  subgraph inside["Inside the app, always works"]
    places["11,672 places<br/>with height and distance from the sea"]
    roads["2.3 million pieces of road<br/>64 files, 48 MB"]
    map["Map of Tamil Nadu<br/>50 MB"]
  end
  subgraph online["Only with internet"]
    sachet["SACHET warnings"]
    weather["Wind direction"]
  end
  you --> rules["Safety rules<br/>keep up to 24<br/>suitable places"]
  places --> rules
  online --> rules
  rules --> search["Road search<br/>in the background"]
  roads --> search
  search --> screen["Best place,<br/>route and<br/>spoken directions"]
  map --> screen
```

There is no account and no SafeEvac server.

### Choosing a safe place

The closest building is often the wrong one, so unsafe places are removed before distances are compared.

| Danger | Where it sends you |
|---|---|
| Flood | A building that is not more than 2 m lower than you, and not on low ground by the sea |
| Cyclone | A building at least 5 km from the sea, or 2 km if it stands 8 m or higher |
| Tsunami | At least 3 km from the sea, or 30 m above it |
| Earthquake | Open ground, not buildings |
| Gas leak | Not downwind of you, when the wind direction is known |
| Medical help | Hospitals, leaving out eye, dental and other specialist ones where the name shows it |

Places inside a danger area are always left out. Marked shelters and government schools count as closer than they
are, because those are more likely to be opened as relief camps.

### Finding the way

The road network is stored in squares of about 55 km. The app loads the ones around you and runs one shortest-time
search (Dijkstra's algorithm) that spreads out from your position until every shortlisted place is reached. Comparing
24 places therefore costs about the same as finding the way to the furthest one.

- Routes do not cross a marked danger area. If you are already inside one, the search lets you out of it.
- In a flood, underpasses, tunnels and fords are closed, and lower roads and bridges cost more.
- If every way crosses a danger area, the app says so and does not show a risky route.
- When a new danger makes the way much longer, the app compares all the places again. It offers the best one if that
  saves at least 5 minutes and a third of the time. You decide whether to change.

On a PC, loading the roads took 63 to 435 ms, comparing up to 24 places 68 to 288 ms, and one route 3 to 51 ms. It
has not been timed on a phone yet.

### SOS over Bluetooth

```mermaid
flowchart LR
  a["Phone A<br/>sends SOS"] -- "17 bytes" --> b["Phone B<br/>shows it and passes it on"] -- "17 bytes" --> c["Phone C<br/>out of reach of A"]
```

A small Kotlin service sends a 17-byte message holding a random sender number, what you need, the number of people,
battery level, position and time. It keeps running with the screen off. Each phone that hears a message passes it on,
up to three times.

## Honest limits

- **It cannot know what is true on the ground today:** whether a building is open, full or damaged, how deep water
  is, or whether a road was cut off this morning. Possible shelters say "not confirmed open" and give 1077, the
  district helpline.
- **Very few marked shelters.** Only 3 of the 11,672 places are marked as emergency shelters in the map data. Most suggestions are schools, colleges
  and public halls, which are the kinds of building often used as relief camps.
- **Large warnings are advice only.** Routes go around marked dangers and official areas smaller than 12 km². Most
  warnings cover a whole district, and there is no way around those.
- **Notifications can be late or missing.** Android checks every 15 minutes at best.
- **Bluetooth is short range.** [One study](https://doi.org/10.1109/ACCESS.2022.3204272) detected devices reliably up
  to 15 m away. It only reaches phones running SafeEvac, and nothing proves who sent a message.
- **Close-up maps cover Chennai and Coimbatore.** Other districts show a simpler base map, with small streets drawn
  from the road data near you. Routes work everywhere in the state.
- **Guides and long texts are in English only.**
- **Android only,** version 7.0 or newer.

### What has been tested

`flutter analyze` finds no problems and all 94 automated tests pass. The app has been used on an Android emulator
online and in airplane mode. **Still to be proven on real phones:** SOS between two phones, spoken directions, the
torch, a real warning notification and how fast routes are.

## Run it

You need [Flutter](https://docs.flutter.dev/install) 3.50.2 or newer and the Android SDK. The map, road and place
files are in this repository (about 100 MB), so there is nothing else to download and no API key to set up.

```sh
git clone https://github.com/Asif1011a/disaster-evacuation.git
cd disaster-evacuation
flutter pub get
flutter run
```

Run the tests:

```sh
flutter analyze
flutter test
```

Build an app file to install on a phone:

```sh
flutter build apk --split-per-abi
```

For most phones, use `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` (about 130 MB). It is signed with the
debug key of the computer that built it, which is fine for testing but not for the Play Store.

## Project layout

```
lib/app/         Theme, navigation and shared widgets
lib/core/        Storage, distances, Tamil words, voice
lib/features/    One folder per feature: alerts, routing, places, journey, sos, guides and more
android/app/src/main/kotlin/    Bluetooth SOS service, siren and torch
assets/          Map, roads, places and map lettering
tool/data/       Python scripts that make the files in assets/
test/            Automated tests
docs/            Pictures, demo script and phone checklist
```

Good places to start reading:
[router.dart](lib/features/routing/router.dart) (the road search),
[place_rules.dart](lib/features/places/place_rules.dart) (which places are safe) and
[BeaconService.kt](android/app/src/main/kotlin/io/github/asif1011a/safeevac/sos/BeaconService.kt) (Bluetooth SOS).

### Updating the map data

The scripts in `tool/data/` each explain how to run them at the top. Use them in this order: `read_osm.py`,
`make_places.py`, `make_roads.py`, `extract_map.py`. They need `numpy`, `scipy`, `shapely`, `osmium`, `pillow` and
`pmtiles`. The lettering script, `make_glyphs.py`, also needs `freetype-py`.

## Data and credits

| What | Source |
|---|---|
| Map, roads and places | © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), under the [Open Database Licence](https://opendatacommons.org/licenses/odbl/). Saved on 9 December 2026 from [Geofabrik](https://download.geofabrik.de/asia/india.html) and [Protomaps](https://protomaps.com) |
| Ground height | [Terrain Tiles](https://registry.opendata.aws/terrain-tiles/) on AWS |
| Official warnings | [SACHET](https://sachet.ndma.gov.in), National Disaster Management Authority |
| Weather, air and sea | [Open-Meteo](https://open-meteo.com), under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Your position is rounded to about 1 km before it is sent |
| Rain radar | [RainViewer](https://www.rainviewer.com). Off until you turn it on |
| Earthquakes | [US Geological Survey](https://earthquake.usgs.gov). Your position is rounded to about 11 km before it is sent |
| Map display | [MapLibre](https://maplibre.org) |
