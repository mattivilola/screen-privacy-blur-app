# Screen Privacy

[![CI](https://github.com/mattivilola/screen-privacy-blur-app/actions/workflows/ci.yml/badge.svg)](https://github.com/mattivilola/screen-privacy-blur-app/actions/workflows/ci.yml)

<p align="center">
  <img src="Assets/Logo.png" width="560" alt="Screen Privacy by ILO apps">
</p>

<p align="center">
  <img src="Assets/AppIcon.png" width="128" alt="Screen Privacy App Icon">
</p>

A small native macOS menu bar app that covers your displays when you look away and uncovers them when you face the camera again. When macOS allows screen capture, each cover uses one frozen, blurred snapshot of that display; it is not a live screen-blur feed.

**Early prototype.** Camera accuracy, display coverage, and energy use need hardware validation before relying on it. Requires macOS 14 or later and a camera. Written in Swift 6 with AppKit, AVFoundation, Vision, and [Sparkle](https://sparkle-project.org/) for signed updates.

## Use

1. Download the free, signed and notarized app from the [latest release](https://github.com/mattivilola/screen-privacy-blur-app/releases/latest), or build the MIT-licensed open source app using the commands below.
2. Choose **Enable protection** (or press **⌥⌘P**) and allow camera access.
3. Face the camera. The screen uncovers after steady attention is detected.
4. Click the eye icon in the menu bar to open the control panel, where you can pause protection, change settings, or quit.

Press **⌥⌘P** (Option-Command-P) at any time to immediately toggle protection on or off with a global shortcut without opening the panel.

Choose **Preview for 5 seconds** to see the frozen blur, logo, and message without looking away. It works while protection is paused. Preview and enabling protection can ask for Screen Recording permission because they may create a snapshot; select **Blurred cover permission…** in the panel to request it directly. Selecting Preview again restarts its five-second timer. Afterward, the app returns to normal protection behavior; an active cover stays on if attention detection still requires it.

**Head movement** controls how far you can turn or tilt before the screen is covered. Move right for more forgiving detection. The percentage and Strict, Balanced, or Relaxed label explain the setting at a glance; hover for the exact angles and delay.

**Blur level** controls the frozen cover’s strength, from Heavy to Light. Lighter blur can leave content recognizable. The setting explains the effect in plain language, with the blur radius available on hover.

The eye at the top of the panel shows whether you are looking at the screen, looking away, or need to adjust the camera or lighting. Frosted glass slides across it as you turn away and covers it at the look-away limit; ticks mark that limit and the return range. Color supports the written status, and technical head angles are available on hover.

Use the **Camera** row to select between available FaceTime, external webcams, or Continuity Cameras, or leave it on **Automatic**. If your MacBook is closed in clamshell mode, it automatically ignores the suspended internal camera and falls back to connected external cameras.

Choose **Launch at Login** to launch Screen Privacy automatically whenever you log into your Mac.

Choose **Updates** to check the signed release feed. Sparkle also checks automatically; update downloads come from this project's GitHub Releases.

Choose **Screen message…** to set the text beneath the logo. It is limited to 120 characters and displayed in at most three lines, with automatic font sizing. The centered overlay stays within one third of each screen's width and height; unusually wide text is truncated if needed to keep it readable. Leave the message blank to show “Screen Privacy”.

All preferences are stored locally and persist between launches. Protection also resumes on subsequent launches if it was enabled and camera permission remains available.

Keep your camera close to your screen's center. This app estimates head direction relative to the camera, not your eye gaze or which monitor you are reading. Looking only with your eyes may not trigger the cover.

## Alarm mode

Enable **Alarm mode** in the panel, face the camera until the display is uncovered, then look away. The app covers the display and starts the arm countdown (10 seconds by default). Looking back before it finishes cancels the countdown. Camera attention starts the countdown. With fresh sensor readings, the Mac must be still long enough to establish a physical reference before arming; otherwise the camera scene must settle. The red **Alarm mode** banner shows the countdown and monitoring status.

Once armed, a fresh, calibrated physical sensor is the primary movement source. Sustained acceleration or tilt triggers a repeating siren and a red/white **ALARM!** display (one color cycle per second). With macOS Reduce Motion enabled, the alarm stays solid red instead of flashing. The cover and alarm stay latched when a face returns: face detection cannot identify the owner. Disarm using **Alarm mode** in the panel, **⌥⌘P** (also pauses protection), or quit. There is no PIN or automatic macOS locking; use macOS locking separately for access control.

**Alarm settings** opens a second page with movement **Sensitivity**, **Siren volume**, **Time to leave** (3–30 seconds), and **Test siren and flashing for 3 seconds**. Siren volume defaults to 100%. The app temporarily unmutes verified built-in speakers and sets their hardware output to maximum; the slider controls the siren's own loudness. It does not change the default audio output device. Prior volume and mute are saved before changing anything and restored on disarm, test completion, playback failure, and quit. Tests do not arm the real movement trigger. If the original speaker route is unavailable, restoration stays pending until that route returns and disarm/relaunch retries it. After an app crash, next-launch recovery preserves any intervening user volume changes. Force quitting cannot guarantee immediate volume restoration.

**Alarm on closed lid or camera loss**, on by default, treats a closed lid, missing camera frames, or an almost black/white camera image as possible tampering once armed. It triggers after a short grace period; a camera fault or very dark/bright scene can also trigger it. Camera frames are considered missing after about 1.5 seconds, followed by a two-second grace period. Switch this off if you only want positive movement detection. A closed lid with a working external camera still counts as tampering when the setting is on.

Alarm mode opens the dedicated Apple Silicon SPU accelerometer directly and requests reports by changing only its known, initially zero `ReportInterval`. Administrator permission is not required on the tested Mac. The app records the original numeric value and driver/boot identity before activation, explicitly restores it on stop/timeout/quit, and retries a pending restoration at app launch or the next sensor start. The driver can continue showing zero after activation, so fresh reports establish success; registry read-back does not. A per-user exclusive lease prevents two Screen Privacy processes from managing the same setting. Other utilities do not share that lease, so avoid simultaneous sensor-control sessions. Force quitting cannot guarantee immediate restoration; next-launch recovery is best effort. Reporting/power-state properties and macOS sleep policy are untouched by sensor tests.

Its settings page distinguishes missing hardware, denied access, no readings, and active reporting. This is an undocumented, model-dependent interface. While fresh, calibrated physical readings are available, camera scene motion neither triggers the alarm nor delays physical arming. Camera motion resumes as a fallback when the sensor becomes unavailable, and source changes clear accumulated trigger evidence. Camera movement detects changes in the scene, not proof that the laptop moved. People walking past, lighting, or a moving background can cause false alarms, and an external camera may remain still while the laptop moves.

### Test the physical motion sensor

Choose **Alarm settings → Test motion sensor…**. This opens a silent diagnostic window without starting the camera or siren. Opening the test disarms Alarm mode and temporarily pauses normal screen protection; closing it restores screen protection if it was previously enabled. Alarm mode stays off until you enable it again.

The window guides you through checking the sensor, keeping the Mac still, and lifting or tilting it. A live movement meter shows progress toward the trigger threshold. Expand **Sensor details** for raw X/Y/Z acceleration in g, total acceleration (normally near 1 g at rest), valid report count and rate, reading age, 0.25-second motion RMS and peak, tilt relative to the arming reference, and a six-second RMS graph with the current alarm threshold. Interface presence alone does not establish working detection. Missing, denied, or stale readings are shown explicitly rather than as a successful test.

Keep the Mac still through the three-second countdown and stationary calibration, then lift, carry, or slowly tilt it. **Motion detected** means fresh physical readings sustained the same sensitivity threshold and timing used by the real alarm. The test receives no camera or tamper events, so that result comes from the physical sensor alone. **Test again** clears the graph, peak, and test result; **Retry sensor** reopens the interface. Sensor readings remain in memory and are never saved or uploaded. Undocumented sensor access can still be unavailable on a particular Mac or macOS release; a test result does not establish theft-prevention reliability.

Physical sensitivity uses separate units from camera scores:

| Sensitivity | Acceleration RMS for 0.35 s | Tilt for 0.5 s |
| --- | --- | --- |
| 0% | 0.200 g | 20° |
| 50% (default) | 0.063 g | 10° |
| 100% | 0.020 g | 5° |

The physical policy rejects short bumps and compares tilt with a frozen stationary reference, so slow rotation cannot adapt away. Sample gaps over 0.2 seconds reset physical readiness and pending evidence; after recovery, a new stationary reference is required. The silent test uses exactly the same policy as Alarm mode. Try table bumps, lifting/carrying, and slow tilting at your preferred sensitivity, choosing Test again between trials. These are starting thresholds: a very brief level lift can resemble a bump, and constant-speed movement produces no acceleration. Initial live testing on the owner's Mac confirmed sustained readings around 796 reports/s, quiet light bumps, and detection while lifting/carrying/tilting; other hardware and environments remain unverified.

### Keep awake and a closed lid

Alarm mode holds a process-scoped display-sleep assertion. Like Nomad Dashboard, actual closed-lid operation uses a separate, signed privileged helper. Choose **Keep awake with the lid closed…** in Alarm settings, approve Screen Privacy in System Settings → Login Items, and enable Alarm mode. Local ad-hoc builds cannot use the helper. Approval is optional; the panel reports when closed-lid protection is unavailable.

The helper only changes macOS's sleep policy during its owned session. It records the previous setting before changing it, restores on disarm/disconnection/quit, retries failed restoration, and recovers after helper failure/restart. It stops for battery at or below 10% when on battery power, unavailable power status, or critical heat. If another utility already disabled sleep, Screen Privacy reports that it is externally managed and declines ownership. Independent utilities changing the same global sleep setting cannot provide coordinated ownership; avoid simultaneous closed-lid sessions in multiple utilities.

Keeping the Mac awake does not keep its built-in camera usable behind a closed lid. With the tamper option on, closing the lid is itself an alarm trigger; without it, continued monitoring needs an accessible physical sensor or external camera. Actual system sleep stops Alarm mode and sound; forced shutdown, depleted battery, and app termination can stop the alarm. Locked/inactive sessions stop camera/screen capture; the panel reports monitoring availability and optional tamper detection may sound the siren. The app cannot draw over the macOS lock screen.

## Build

Install Xcode with the Swift 6 toolchain and select it with `xcode-select`, then clone the source:

```sh
git clone https://github.com/mattivilola/screen-privacy-blur-app.git
cd screen-privacy-blur-app
```

Run `make` to see every local and release command. Build and launch locally:

```sh
make run
```

This builds an ad-hoc signed app and opens it in the menu bar. Quit an already running copy before launching an updated build.

Build and test separately:

```sh
swift test
./scripts/test-release-tools.sh
./scripts/build-local-app.sh
```

The script prints the path of a locally signed `.app`. Open that bundle so macOS can associate camera permission with the application. `swift run` is not the recommended camera workflow. Local ad-hoc signatures are for development; public downloads should be Developer ID signed and notarized.

See [release instructions](docs/RELEASING.md) for universal builds, Developer ID signing, notarization, DMG packaging, a signed Sparkle feed, and GitHub Releases. Signing credentials and the private update key belong in your Keychain, not this repository.

## Privacy and limitations

- Camera frames are analyzed in memory on your Mac and discarded. The app has no accounts, analytics, or camera/screen uploads. Sparkle makes network requests to GitHub to check for and download signed app updates.
- Camera permission is required for attention detection. The camera indicator remains visible while camera capture is active. Microphone and Accessibility permissions are not requested.
- Screen Recording permission is optional and is requested only when you choose **Blurred cover permission…**, enable protection, or start Preview. With permission, the app takes at most one ScreenCaptureKit snapshot (with CoreGraphics fallback) per display when making a cover, capturing below its own cover window so the cover is not captured into itself. It downsizes each image to a longest edge of at most 1600 pixels, applies a Gaussian blur (adjustable in the panel, by default about 12 screen points), and keeps only that blurred image for the visible cover. It does not capture audio, make video recordings, or continuously capture the screen. The unblurred image is transient memory only; no screen image is written to disk or sent over the network.
- If Screen Recording permission is missing or capture fails, the app keeps an opaque neutral cover. Protected/DRM content may be blanked by macOS within an otherwise usable snapshot. macOS can require the app to relaunch after a Screen Recording permission change.
- A frozen snapshot is safer than a live transparent or continuously updated blur for this purpose: once the snapshot is captured, later messages and window changes are not revealed beneath it. It also avoids the washed-out appearance of a system material blur and limits screen capture to cover transitions. This is a relative privacy benefit, not a security guarantee: the original scene can remain recognizable through blur.
- Update downloads are separate from the capture path: the screen image and camera frames are never sent to Sparkle or GitHub. The update feed and archives must be signed by the project's update key; the app checks these signatures before installing an update.
- This is **not authentication or a screen lock**. Any single person facing the camera can uncover the screen. Face detection can miss bystanders, fail in low light, or be fooled by an image.
- Multiple detected faces, unclear pose information, and camera errors cannot uncover a covered screen. Several faces and camera errors cover immediately. A single face whose pose is unclear (a low-confidence detection) is treated like a missing face: it covers only after the look-away delay, so a brief detection dropout does not flash the cover. Brief attention loss is debounced; lack of fresh camera frames triggers a cover after about 1.5 seconds.
- The overlay uses a frozen, Gaussian-blurred screen image where available, with the app icon and your message in a centered, rounded panel on each display. There is no white tint over the snapshot, and the blur strength can be changed in the panel. It stays static until the cover is removed or reset by a display/lifecycle change, so ordinary content changes behind it are not reflected. An opaque neutral fallback is used when a snapshot cannot be made. Blur can leave content recognizable. Menu bar and higher-level system UI may remain visible. Full-screen apps, Spaces, Mission Control, and display changes require verification on your setup.
- The overlay is mouse-transparent: applications keep running and keyboard/mouse input still reaches them. Pause from the menu bar before interacting with a covered display. It is not a guarantee of concealment in screenshots or screen sharing.
- The app cancels pending work and starts no new screen captures after receiving workspace sleep, inactivity, or lock notifications. Late results are discarded. Resuming or changing the display arrangement clears stale images and can create a fresh snapshot. These notifications are not a security boundary.

Use the macOS lock screen when you need access control or dependable concealment.

## Performance approach

The app requests 1280×720 camera capture (falling back to 640×480 or the low preset) and a 4 FPS camera stream where supported, then runs face detection at most roughly 4 times per second on a serial utility queue. Late frames are dropped. Each cover capture performs one still capture per display, scales it to a longest edge of 1600 pixels, blurs it once, and reuses the result until uncovering. There is no screen-capture loop or per-frame screen redraw. Camera hardware, snapshot creation, and the compositor still consume power. CPU, memory, latency, and battery claims have not yet been measured.

Lighting adjustment is automatic indoors and outdoors. The app enables continuous auto-exposure and white balance when the camera supports them, with center exposure metering where available. If a frame has no face or no usable head direction, it can try up to two corrected copies of that same frame, stopping when detection is conclusive. Shadow lift and highlight reduction adapt to the measured center brightness and highlight coverage; a shaded center against a bright background is recognized as backlight. A correction that recently worked is tried first. Retries preserve the number of faces already detected and keep the same confidence threshold and attention delays. When normal detection works, the extra passes are skipped. Corrected images exist only in memory; frames are never saved or sent anywhere. The status details, shown on hover, note when light assist helped. Very dark or clipped camera images can still lack enough detail to detect a face.

To save power, the app limits these retries to once per second while it keeps finding no faces in normal light. Low Power Mode skips them in that situation. The primary check still runs on every analyzed frame. If only a corrected image reveals your face, the screen may take longer to uncover or stay covered in Low Power Mode. Try improving the lighting. A partial face detection or an empty frame classified as dark, bright, or backlit still gets immediate correction. The attention meter updates only while the panel is open.

The detection pipeline deliberately uses face rectangles with head angles instead of detailed eye landmarks or a separate neural model. Tolerance adjusts yaw (12–35°), pitch (12–30°), and look-away delay (0.35–1.25 seconds). Returning requires a narrower head-angle range and 0.35 seconds of steady attention, quantized by the frame cadence.

## Development

- `Sources/AttentionCore`: deterministic attention policy, timing, limits, and detection merging.
- `Sources/OverlayUI`: message editing, responsive overlay layout, and the control panel views.
- `Sources/SnapshotCore`: one-shot screen capture and local, color-preserving blur.
- `Sources/ScreenPrivacy`: menu bar app, camera pipeline, display covers.
- `Tests/AttentionCoreTests`: regression tests without camera access.
- [PLAN.md](PLAN.md): implementation scope and progress.
- [Manual validation](docs/VALIDATION.md): hardware checks and performance procedure.
- [App icon](docs/ICON.md): source artwork and macOS icon rebuild tooling.

See [CONTRIBUTING.md](CONTRIBUTING.md) for development and bug-report guidance and [SECURITY.md](SECURITY.md) for private vulnerability reporting.

## License

[MIT](LICENSE). Anyone may use, modify, and distribute the source under those terms. The bundled Sparkle framework's notices are in [THIRD_PARTY_NOTICES.txt](THIRD_PARTY_NOTICES.txt) and inside each app bundle.
