# Validation

Automated tests exercise the attention state machine, not real-world gaze accuracy. A successful build or launch is not camera, battery, or notarization proof.

## Hardware checklist before a public binary release

- First launch: choose Later; no camera indicator and no Screen Recording prompt. Enable and grant camera access; cover initially appears, then clears after steady attention. Confirm Screen Recording is requested only after selecting **Screen Capture Permission…**, enabling protection, or starting Preview. Denied/restricted camera and Screen Recording permissions each have an understandable recovery flow.
- Turn left/right, look down, leave the chair, and return. Test both tolerance extremes, ordinary blinks, glasses, dim light, camera above/below the display, and reading another monitor. Record false cover/uncover events.
- Test no face, more than one face, and another person replacing the original user. The last case can uncover by design: identity is not verified.
- Pause while covered: cover disappears and camera stops. Quit restores normal display. Relaunch with protection enabled and paused.
- Preview for five seconds while paused and confirm the camera stays off but Screen Recording permission is requested if needed for the preview snapshot. Confirm the cover disappears afterward. While protection is active, verify looking toward the camera does not end the preview early, expiration restores the current attention state, and looking away still keeps the cover on. Repeat Preview to restart its timer; pause, sleep, lock, or cancel before capture completion to cancel the request and avoid showing a late/stale image.
- Unplug/reconnect an external camera; compete for the camera with a call app; test runtime errors and revoked permission. Stale input must not leave the display uncovered indefinitely. Pause then enable to retry failed capture.
- Sleep/wake displays and the Mac; lock/unlock and switch users. Check camera and screen capture stop while suspended or locked, no screen image is captured in those states, and stale attention or stale snapshots cannot uncover or redraw a display after resume.
- Test all connected monitors, hot-plug, arrangement/resolution changes, full-screen apps, Spaces, Stage Manager, Mission Control, auto-hidden menu bar, and Reduce Transparency. Confirm the menu bar pause command is reachable. After a display change, confirm old per-display snapshots are discarded and a fresh cover never assigns the wrong display's image.
- Confirm the cover does not steal focus; document any windows or system UI above it. Test screen sharing/recording separately; do not claim protection there based on local display checks.
- With Screen Recording granted, cover each display and verify there is one frozen snapshot per display: video, clocks, and moving windows behind it remain static until uncovering. Confirm it is scaled to a reasonable low-resolution blur, has a Gaussian-style blur matching the Blur level slider (about 12 screen points at the middle, up to 18 at the far left, 6 at the far right), has no white tint, and centers the app icon/name on each display in light and dark appearances.
- Drag the Blur level slider while a cover is visible and confirm the cover stays visible during the drag and then re-blurs without exposing the desktop; confirm the choice survives relaunch. The raw image must not be visible in the cover, retained after uncovering, written to files, or sent over the network.
- Confirm the intended relative privacy benefit with a controlled check: start a cover, then create a new message or move a window behind it. The later change must not appear until uncovering. Record whether text or window shapes from the initial snapshot remain recognizable; do not describe the result as a lock, authentication, or a general concealment guarantee.
- Deny or revoke Screen Recording permission in System Settings, then cover and Preview. Confirm the opaque neutral fallback appears without a retry loop or a live/partial screen image. Re-grant permission and follow the app's relaunch guidance if macOS requires it. Test a DRM/protected-video window and TCC capture failure: macOS may blank protected regions within a snapshot, while a failed screenshot must keep the opaque fallback. Do not claim protected content was captured or blurred.
- Edit the custom message, save/cancel it, and relaunch. Test blank text, pasted long text, emoji, input-method composition, and very wide characters. Verify the live character count, three-line limit, and centered card bounds on small, large, and portrait displays. Saving while covered should update the message without briefly removing the cover.
- Verify VoiceOver describes the menu bar item, status, and both sliders (Head movement and Blur level); operate the control panel with the keyboard.

## Energy and responsiveness

Use the optimized release build on a known Mac and record macOS version, camera, display count, and power source. Warm up for one minute, then collect at least five minutes each with protection paused, active/uncovered, opaque fallback covered, and snapshot covered. Compare Activity Monitor CPU, memory, and Energy Impact and use Instruments Time Profiler/Energy tooling for any sustained cost. Measure the time to produce covers for one and several displays and confirm there is no continuing screen-capture activity after completion. A camera with a minimum capture rate above 4 FPS can consume more power even though analysis remains throttled.

Measure look-away and return latency at both tolerance extremes. Measure dropped/stalled input recovery. Repeat with a video playing behind the cover to reveal compositor costs. Treat these as observed measurements for that setup, not universal guarantees.

## Distribution

Validate both architectures with `lipo`, inspect the bundle's plist/entitlements and bundled Sparkle notices, verify the Developer ID signature and hardened runtime on the app and Sparkle helpers, and validate stapled app and DMG tickets. Test a quarantined download on another Mac. Once a second version exists, use **Check for Updates…** in the installed older version and confirm the signed feed installs the new notarized DMG. Local ad-hoc builds do not demonstrate Gatekeeper acceptance or the end-to-end update path.

## Current verification

Automated checks can verify state transitions and image-lifecycle rules, but they do not establish macOS TCC behavior, protected-content behavior, real screen-capture performance, or visual quality. Record actual hardware results here before making those claims. Local ad-hoc app signatures may be verified separately.

Live camera checks, energy profiling, and credentialed distribution verification remain manual until recorded here with actual evidence. A successful CI run verifies source builds and tests; it does not establish real-world privacy or performance guarantees.

### 0.2.0 checks, 2026-10-22

- The user tested the updated local build outdoors and confirmed that it uncovers while facing the camera, covers when looking away, and uncovers on returning. This is one reported outdoor setup, not a measurement of accuracy across all lighting conditions.
- All 44 Swift tests passed on the release Mac outside the restricted command sandbox. GitHub CI passed for the initial 0.2.0 source commit, `e6cd43f`.
- The release signing guard reproduced a false rejection of valid hardened-runtime metadata caused by an early-closing `grep -q` pipeline. Its regression test now includes long signature metadata and an ad-hoc signature with otherwise valid fields.
- This check did not repeat the complete hardware matrix, energy profiling, a second-Mac download test, or the interactive Sparkle upgrade path. Signing, notarization, feed, and artifact verification results are retained with the local release artifacts.


### 0.3.0 automated checks, 2026-10-23

- Astra reviewed the plan and implementation. Its helper recovery, XPC timeout, and audio-route restoration findings were corrected and rechecked by inspection.
- The full suite passed outside the restricted execution sandbox: 90 tests across attention/alarm state, camera motion evidence, tamper grace periods, audio restoration, helper recovery/safety/ownership, snapshot blur, menu UI, and rendered alarm colors. Two additional final helper deadline tests passed in the focused app suite (92 distinct tests total). The restricted sandbox could not render the pre-existing CoreImage blur fixture; the approved native run passed that test.
- All release-tool guard tests passed; shell syntax, plist lint, and local ad-hoc bundle signature checks passed. The app's camera-free launch smoke test passed. The locally generated WAV siren decodes through NSSound.
- Offscreen alarm renders were inspected: the armed banner is red at the top, and the triggered cover renders opaque red/white with large ALARM text. The screen alternates at one complete cycle per second. These are rendering checks, not live multi-display or Spaces acceptance.
- The current Mac already reported `SleepDisabled 1` before helper use; this existing state was left unchanged. Privileged helper registration, live crash/restart restoration, battery/thermal behavior, built-in/external camera lid closure, and physical speaker/headphone switching have not been validated. The helper must report existing sleep policy as externally managed instead of taking ownership.
- The user tested the local 0.3.0 app and reported that it looked good and started alarming, then requested publication of the minor release. This confirms alarm activation on that setup; it does not establish which detector triggered it, exact volume/mute restoration, siren loudness, or the remaining hardware matrix. Those checks remain unverified and are not implied by the automated results.


### 0.3.1 physical sensor checks, 2026-10-23

- Direct read-only SPU capture opened successfully but returned no reports. Requesting only the dedicated accelerometer driver's ReportInterval=1000 produced about 796 reports/second. The registry still displayed zero, so activation success is determined by real reports.
- Explicitly restoring the saved zero interval stopped reports while the capture callback remained open. No reporting/power-state properties or sleep settings were changed by the sensor diagnostic.
- The owner tested the updated silent diagnostic and reported that light table bumps stayed quiet while lifting/carrying and slow tilting were detected. This covers one Mac/setup and the owner's saved sensitivity; it is not broad theft-detection validation.
- The native full test suite and release-tool guard tests passed. After Astra review, 32 focused tests passed for monotonic source selection, physical motion/tilt policy, callback validation, journaled activation/restoration, and recovery-only startup. The final local bundle relaunched with fresh physical readings around 796 reports/second.
- The complete camera/display/permission matrix, long energy profiling, second-Mac download, and interactive Sparkle upgrade were not repeated for this patch. Distribution signatures, notarization, stapling, checksums, and public feed are checked separately for the published artifacts.

### 0.4.0 interface checks, 2026-10-23

- Rendered native dashboard, explanation rows, and message-editor accessory in light, dark, and increased-contrast appearances. Visually reviewed the light dashboard, dark message editor, and high-contrast explanation layout; the remaining appearance fixtures rendered successfully.
- Opened the native welcome, About, screen-message, and capture-permission dialogs. Content and actions fit; changing the message updated its preview and count, and Escape cancelled the editor. Existing camera and capture permissions were not granted by these checks.
- Focused sensor-view checks cover real diagnostic states, collapsed/expanded details, prior-protection wording, unavailable/retry guidance, sleep/wake wording, and a cleared live meter after readings become stale. Astra reviewed the UI diff; its stale-meter finding was fixed with a regression assertion.
- The full restricted-context run passed all targets except the existing CoreImage blur-render fixture. All six SnapshotBlurTests passed in the approved native context; release-tool guard checks also passed. The credentialed release pipeline runs the complete suite again outside the restricted context before packaging.
- The native guided sensor window received fresh physical readings around 795 reports/second, reached the sensor-only movement result, and showed live metrics and graph with details expanded. Escape closed the window. A missing visual disclosure title found during this check was corrected before release.
- The alarm presentation has rendered red/white phase and Reduce Motion checks. This is visual/UI validation, not new theft-detection, audio-hardware, broad sensor-model, energy, or interactive Sparkle-upgrade evidence.

### 0.4.1 idle processing checks, 2026-12-18

- GitHub CI passed for `b51bcae`. The native test run passed 134 tests and the release signing guard checks. The opt-in live accelerometer probe was skipped.
- Automated coverage checks the one-second retry boundary, Low Power Mode, partial detections, and dark and backlit frames. The camera still performs primary detection on every analyzed frame.
- The hands-on camera, display, sleep/wake and permission checks remain pending, as do energy profiling, a second-Mac download test and an interactive Sparkle upgrade. Battery savings have not been measured.

### 0.5.0 control panel checks, 2026-12-23

- The full native test run and the release signing guard checks passed. New tests cover the panel's actions and disabled states, fixed page heights with long status texts, the eye and glass geometry, status text splitting, and the click that closes the panel.
- Rendered and visually reviewed the main page while paused, looking at the screen, near the limit, covered without a face, and with the alarm sounding, plus the Alarm settings page.
- The bundled app opened the real panel at the pop-up menu window level, above the privacy cover's level, and used 0.0% CPU while the paused panel was open. Esc, ⌘Q, closing from the status item, and the camera menu worked with synthetic events in a debug build.
- Still pending by hand: the panel over an active cover and in a full-screen Space, live glass movement with the camera, VoiceOver, Increase Contrast, and an interactive Sparkle upgrade.
