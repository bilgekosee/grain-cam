# AGENTS.md

Rules for anyone (human or AI agent) changing GrainCam. Read this before
writing code or reviewing a pull request. A PR that breaks a **must** rule
is not merged until it is fixed.

## What this is

A personal camera app for iPhone that helps you frame better photos: live
composition guides that find the subject and show where to move the phone,
a level, and film-look filters. SwiftUI UI, AVFoundation
capture, Core Image filters rendered with Metal. iOS 17+, iPhone only,
portrait only. No backend, no accounts.

## Commands

```bash
xcodegen                                   # regenerate GrainCam.xcodeproj from project.yml
xcodebuild -project GrainCam.xcodeproj -scheme GrainCam \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO build            # compile check
open GrainCam.xcodeproj                    # run on a device from Xcode
```

- `project.yml` is the source of truth. `GrainCam.xcodeproj` is generated
  and gitignored: never edit it by hand, never commit it.
- Run `xcodegen` after adding, moving or deleting a file.

## Layout

| Folder | Holds |
|---|---|
| `GrainCam/App` | App entry point, `AppSettings` (user preferences in `UserDefaults`) |
| `GrainCam/Camera` | `CameraController` (session, capture), `PhotoSaver`, `TestPattern` |
| `GrainCam/Filters` | `CubeLUT`, `LazyLUT`, `FilmPreset` (the looks), `Recipe` (slider recipes), `FilterPipeline` |
| `GrainCam/Guide` | `SceneKind` + `SceneAnalyzer` (Vision: scene, face, body, object), `GuidePlan` (per-scene framing rules), `Composition` (plain templates), `LevelMonitor` (CoreMotion roll/pitch), `Guidance`, `GuideOverlay`, `GuideThumbnail` (picker diagrams) |
| `GrainCam/Views` | `CameraViewModel`, `ContentView`, `MetalPreview`, `SettingsView` |
| `GrainCam/Resources/LUTs` | Bundled `.cube` files |
| `GrainCam/Resources/Assets.xcassets` | App icon and the `Logo` image |

## Must rules

### 1. What you see is what you save
The live preview and the saved photo **must** go through the same
`FilterPipeline.apply(to:)`. Never add an effect to only one of them. An
effect that depends on resolution (grain, blur, halation) **must** scale
with the image so a 12 MP photo looks like the preview.

### 2. Threads
- `AVCaptureSession` work runs on `CameraController.sessionQueue`, never on main.
- Frames arrive on `videoQueue`; drawing happens in `MTKView`'s draw callback.
- `@Published` state and SwiftUI only change on main (`CameraViewModel` is `@MainActor`).
- State read on one thread and written on another **must** be behind a lock
  (see `FilterPipeline.preset`, `PreviewRenderer.latest`).

### 3. The frame path stays fast
Code that runs every frame (`onFrame`, `draw(in:)`, `FilterPipeline.apply`)
**must not**: create a `CIContext`, build or parse a LUT, read files, loop
over pixels on the CPU, or block on locks longer than a pointer swap.
Build LUTs once: each look's LUT is a `LazyLUT`, built on first use and
prepared in the background at launch. The preview only `peek()`s (never
waits); the saved photo waits for `value`.

### 4. Colour
- LUT inputs and outputs are sRGB-encoded values in 0...1, applied with
  `CIColorCubeWithColorSpace` in sRGB.
- Photos are exported as Display P3 JPEG.

### 5. The Simulator keeps working
The Simulator has no camera. `CameraController` feeds `TestPattern` instead.
Any camera change **must** keep that path working, so looks can be checked
without a phone.

### 6. Our own looks only
Preset names and looks are original. **Do not** use real film stock or
brand names (Kodak, Fuji, Portra, Cinestill, ...) or copy another app's
name, icon, presets or UI.

### 7. Privacy
No network calls, analytics or third-party SDKs. Photo library access is
add-only (`NSPhotoLibraryAddUsageDescription`). Permission texts and all
user-facing strings are in Turkish. Look names ("Diner", "Old Cam") are
product names and may stay in English.

### 9. Never capture without a running camera
`AVCapturePhotoOutput.capturePhoto` with no active connection raises an
exception and crashes. The shutter **must** stay disabled until the session
is running (`CameraViewModel.canShoot`). Likewise, set
`photoOutput.maxPhotoDimensions` only after the output is in the session.

### 8. Dependencies
No third-party packages without the owner agreeing first. Apple frameworks only.

### 10. The guide only advises
The composition guide is drawn over the preview and **must never** end up
in the saved photo. Vision runs on `SceneAnalyzer`'s own queue, at most a
few times a second, and skips frames while busy; it must never block
`onFrame` or the draw loop. Positions in `Guide/` are normalized to the
frame: 0...1, origin top-left, y down. Vision's boxes (origin bottom-left)
are flipped once, in `SceneAnalyzer`.

### 11. Device testing needs a clean screen
While the iPhone screen is mirrored to a Mac (iPhone Mirroring, or Xcode's
Device Hub window), iOS sends blank camera frames. To look at the phone
during testing, take one-off screenshots with
`xcrun devicectl device capture screenshot` instead.

### 12. Scene rules live in one place
Framing rules per scene (landscape, person, portrait, food, drink,
building) live only in `GuidePlan`. Each rule says *why* in a comment
(the photography principle it follows). Classifier labels used to detect
a scene **must** exist in `VNClassifyImageRequest().supportedIdentifiers()`.

## Style

- Swift 5 language mode, SwiftUI, no storyboards.
- Small types with one job. Comments say *why*, not *what*.
- No force unwraps except for things that cannot fail on a real iPhone
  (`MTLCreateSystemDefaultDevice()`, `device.makeCommandQueue()`,
  `CGColorSpace(name:)` with a system name).
- No compiler warnings.

## Adding a look

1. Add a `FilmPreset` to `FilmPreset.all`, built from the `Look` helpers
   or from a `.cube` file in `Resources/LUTs` (`lut: .load(named:)`).
2. Check it on the Simulator test pattern: skin tones stay believable, the
   grey ramp does not clip, white stays near white.

## Git and pull requests

- **Never commit to `main`.** Work on `feat/<name>`, `fix/<name>` or
  `chore/<name>`, then open a PR into `main`.
- Commit messages and PR text are in English, imperative mood
  ("Add halation effect"). No AI or co-author attribution lines.
- Never commit personal data: no Apple team ID, no signing files, no
  `build/` output. Set the signing team locally in Xcode.
- A PR description says what changed, what was tested, and what was **not**
  tested (usually: real-device camera behaviour).

## Done means

- [ ] `xcodebuild` build passes with no warnings.
- [ ] On the Simulator: preview is upright, every look renders, the shutter saves a photo.
- [ ] Must rules above still hold.
- [ ] Untested real-device behaviour is listed in the PR.

## Reviewing a PR

Check, in order: the must rules, then threading and the frame path, then
whether preview and export still match, then naming and style. Report each
finding with the file, line, and what goes wrong for the user.
