# Demo script (about 5 minutes)

**One sentence to remember:** SACHET tells you there is danger. SafeEvac gets you out, even with no internet.

These steps were rehearsed on an Android emulator set to Coimbatore. Place names and times depend on where you stand,
so practise once in the room where you will present.

## Rules

- **Never press Call in the phone's dialler.** 112 and 108 are real emergency lines. Tapping a Call button in the app
  only opens the dialler, so go back.
- **Do not hold the red SOS button** unless you warned the room. The siren plays at full volume.
- Never say a place is open. The app says "not confirmed open", and so should you.

## Before you start (15 minutes earlier)

- [ ] SafeEvac is installed and opens on the right part of the map. Do this near a window, because GPS is weak indoors
- [ ] Language is English, and **Spoken directions** is on if you want sound
- [ ] **Alerts** was opened once with internet on, so the last check is saved
- [ ] The whole demo was run once, and the drill was ended
- [ ] The phone is charged, bright, and set to Do Not Disturb
- [ ] A screen recording of the demo is ready as a backup

## The demo

| Time | Do this | Say this |
|---|---|---|
| 0:00 | Hold up the phone. Do not open the app yet. | "In a flood or cyclone, the mobile network can fail just when you need it. The government's SACHET app warns you. My app answers the next question: where do I go, and which way?" |
| 0:30 | Turn on **airplane mode** where everyone can see. Check that **Location** is still on. Open SafeEvac. | "No internet from here on. The map, 2.3 million pieces of road and 11,672 places are inside the app." |
| 1:00 | Point at the dark card on the home screen. | "I haven't typed anything. It already shows the nearest safe place, the walking time and the way there." |
| 1:15 | Tap **Earthquake**, then **Cyclone**. | "The answer changes with the danger. After an earthquake you need open ground, not a building. In a cyclone you need a solid building away from the sea." |
| 1:45 | **Me**, scroll down, **Practice drill**, **Cyclone**. | "Nobody should learn this during a real disaster, so there is a drill. The purple bar shows that it is pretend." |
| 2:15 | Point at the advice, then scroll the list. | "First the advice, then places in order of real walking time. It says 'not confirmed open', because the app cannot know that." |
| 2:30 | Tap **Start**. | "Now it guides me, with spoken turns." |
| 2:45 | Tap **Road blocked**. Wait for the new route. | "Say this road is under water. I mark it, and the phone works out another way, still with no internet." |
| 3:10 | If a green card offers a **Closer safe place**, tap **Go there**. | "That made the way much longer, so the phone compared every place again and found a closer one. I decide whether to change." |
| 3:25 | Tap **End** and confirm, then **End drill**. Open the **SOS** tab. Do not hold the button. | "If I am trapped, holding this for two seconds starts a siren and sends my position over Bluetooth to nearby phones. They pass it on." |
| 3:50 | Open **Learn**, then **Not breathing (CPR)**. Go back. | "First aid is saved on the phone too." |
| 4:10 | **Me**, scroll down, **Language**, **தமிழ்**. Open **Map**. | "The main screens and the spoken directions also work in Tamil." |
| 4:30 | Put the phone down. | "It can't know whether a building is open or how deep the water is, and it says so. My next step is adding the official shelter lists from the district plans." |

### What you may see

- **No green card after Road blocked.** It only appears when another place saves at least 5 minutes and a third of the
  time. If the detour is short, say "it found a short way around" and tap **End**. In the rehearsal the way went from
  6 to 30 minutes, and the card offered a place 6 minutes away.
- **"No safe way".** Every road out is blocked, which can happen if you tap **Road blocked** twice on a bridge. Tap
  **Choose another**.
- **"Turn around when it is safe" as the first step.** The shortest way starts behind you. It is not a mistake.
- **The map goes black for a moment** when the drill starts or ends. It comes back in under a second.
- **"Location not clear".** The phone is only guessing where it is. Move to a window, or tap the place name at the top
  and choose your district.

### Bluetooth SOS with two phones

Only show this if it passed on your two phones ([phone-test.md](phone-test.md), part 3). Otherwise say: "I built
this, but I have not proved it on two real phones yet."

1. Both phones: airplane mode on, then Bluetooth and Location back on.
2. Phone B: **SOS**, then **Listen for people who need help**.
3. Phone A: **SOS**, then **Send SOS to nearby phones**. This does not start the siren.
4. Phone B shows phone A with its need and a **Directions to them** button.
5. Switch both off afterwards.

## Questions you may get

**Why doesn't it change the place by itself?**
A sudden change could confuse people, or split a family that agreed where to meet. So it offers, and the person
decides.

**Google Maps has offline maps. Why not use that?**
[Google says](https://support.google.com/maps/answer/6291838) walking directions are not available offline, and you
have to download the area before the disaster. It also doesn't choose a place to suit the danger.

**How is this different from SACHET?**
SACHET sends official warnings, and SafeEvac shows those same warnings. SafeEvac adds where to go and how to get
there, and that part works offline.

**How does it find the route?**
The road network is a graph. Junctions are points, and each road has a travel time. The app uses Dijkstra's algorithm
with a priority queue (a binary heap). A road inside a danger area gets an infinite cost, so it is never used. In a
flood, underpasses are closed and low roads cost more.

**Why Dijkstra and not A\*?**
A\* is faster for one destination, because it aims at that place. Here there are up to 24 possible places, and one
Dijkstra search reaches all of them in a single run.

**Doesn't that freeze the screen?**
No. The search runs in a separate Dart isolate, which is like a background thread. On a PC, comparing 24 places took
under 0.3 seconds. It has not been timed on a phone yet.

**Where does the data come from?**
OpenStreetMap for the map, roads and places, saved on 9 December 2026. Height comes from Terrain Tiles on AWS.
Warnings are from SACHET and weather is from Open-Meteo.

**Are these official shelters?**
Mostly not. Only 3 are marked as shelters in the map data. The rest are schools, colleges and public halls, which are
often used as relief camps. The app calls them possible shelters and gives 1077 to check.

**How far does the Bluetooth SOS reach?**
About 15 metres was reliable in [one study](https://doi.org/10.1109/ACCESS.2022.3204272), and less through walls. Each
phone that hears it can pass it on, up to three times. Every phone needs SafeEvac.

**Could someone send a false SOS?**
Yes. There is no login, so nothing proves who sent it. The app says under the list that nobody has checked the senders.

**What about privacy?**
No account and no SafeEvac server. Contacts and medical details stay on the phone. Your position is
rounded before it is sent: to about 1 km for weather and about 11 km for earthquakes.

**How did you test it?**
94 automated tests, including ones that check routes stay out of danger areas and that beachside places are never
offered in a cyclone. I also tested it on an emulator in airplane mode. *(Add your own phone results here.)*

## Read these before you present

You should be able to explain these three files in your own words:

1. [router.dart](../lib/features/routing/router.dart): the road search. Look at `_Search.run` and `_penalty`.
2. [place_rules.dart](../lib/features/places/place_rules.dart): which places are safe for which danger. Look at
   `isSuitable`.
3. [practice.dart](../lib/features/practice/practice.dart): how the drill makes its pretend danger.

## If something goes wrong

1. The app acts strangely: close it, open it again, and carry on from the same step.
2. The phone fails: play the screen recording.
3. No recording: use [screens.jpg](screens.jpg) and [offline-and-drill.jpg](offline-and-drill.jpg).
