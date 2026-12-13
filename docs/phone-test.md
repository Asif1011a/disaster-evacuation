# Phone test

Takes about 30 minutes with two Android phones. Write down anything that fails, with the phone model and Android version.

**Do not press Call while testing. 112 and 108 are real emergency lines.**

## 1. Install (both phones)

`SafeEvac.apk` is in `build/phone/`. It works on phones with a 64-bit processor, which is most phones sold since about 2018.

1. Connect the phone to the PC with a USB cable and choose "File transfer" on the phone.
2. Copy `SafeEvac.apk` into the phone's Download folder.
3. On the phone, open Files, then Download, and tap `SafeEvac.apk`. Allow installing from this source if asked.
4. Open SafeEvac, tap **Use my location**, and choose **Precise** and **While using the app**.

- [ ] The app installs and opens
- [ ] The map shows the right place, with street names and green pins. If it does not, go outside or near a window, tap the place name at the top, then **Use my location**
- [ ] Indoors, the app says **Location not clear** when the phone is only guessing. It should not show another city

## 2. One phone, with no internet

Switch on airplane mode, then switch Location back on if it went off.

- [ ] The dark card shows the nearest safe place and the walking time, and the way there is drawn on the map
- [ ] Tapping **Cyclone** or **Earthquake** changes the answer, and **Go** shows the advice and more places
- [ ] Walk a short way with **Start**. The arrow follows you and the turns are right
- [ ] Directions are spoken aloud, in English and in Tamil. Tamil needs the Tamil voice from the phone's text-to-speech settings
- [ ] **Road blocked** finds another way. If that way is much longer, a green card offers a **Closer safe place**, and
      **Go there** leads to it

## 3. SOS between two phones

Keep airplane mode on and switch **Bluetooth** back on. Keep **Location** on. Start with the phones 2 metres apart.

1. Phone B: open **SOS** and switch on **Listen for people who need help**. Allow "Nearby devices".
2. Phone A: open **SOS** and switch on **Send SOS to nearby phones**. This sends without the siren.

- [ ] Phone B shows phone A under **SOS from nearby phones** within about 10 seconds
- [ ] **Directions to them** on phone B leads to phone A
- [ ] Switch both screens off for 5 minutes, then wake phone B only. The time on the SOS is 1 or 2 minutes old, not 5
- [ ] Leave phone A and walk away with phone B, stopping 2 minutes every few steps. Write down the distance where the time stops updating: ______ metres
- [ ] Switch **Listen** and **Send** on and off a few times. The screen never goes black. It did on one emulator graphics setting but not on another, so a real phone has to settle it

## 4. Siren and torch

The siren plays at full volume, so warn people nearby.

- [ ] Hold the red **SOS** button for 2 seconds. The siren starts and the torch flashes
- [ ] **Stop** ends both, and the alarm volume goes back to what it was

## 5. With internet back on

- [ ] **Alerts** shows the weather for your area
- [ ] **Me**, then **Warning notifications** can be switched on. A warning only arrives when there is a real one for your area
- [ ] **Me**, then **Language**: the Tamil on the main screens reads naturally. First aid guides and long texts are still in English
