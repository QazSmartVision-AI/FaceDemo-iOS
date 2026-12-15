<div align="center">

<img src="https://github.com/user-attachments/assets/68c41b0f-2298-420b-b847-31165faaa502" alt="QazSmartVision.ai" width="480">

# Face SDK — iOS samples

**Face detection, face sharpness, passive liveness and face recognition for iOS.**<br>
**Face SDK Pro** adds face attribute analysis. Everything runs on the device, with no network connection.

![iOS 16+](https://img.shields.io/badge/iOS-16%2B-000000?logo=apple&logoColor=white)
![Arch](https://img.shields.io/badge/arch-arm64-blue)
![On-device](https://img.shields.io/badge/runs-100%25%20on--device-success)

[SDK highlights](#sdk-highlights) · [Sample apps](#sample-apps) · [SDK editions](#sdk-editions) · [Build and run](#build-and-run) · [Using the SDK](#using-the-sdk-in-your-app) · [Licenses](#licenses)

</div>

## SDK highlights

- 🎯 **High accuracy.** Dedicated models for detection, landmarks, liveness and recognition.
  Passive liveness works from a single image, so users don't have to blink or turn their head,
  and it catches screen attacks, such as a face shown on an **iPhone screen**.
- ⚡ **Fast.** Models load once, in a few hundred milliseconds. After that, each call runs in
  real time on the phone, fast enough for the live camera.
- 📦 **Small footprint.** All of Face SDK's models together are less than **30 MB**. Face SDK Pro
  adds the face attribute models.
- 🔒 **Private and offline.** Images and face templates never leave the device. There's no
  server to run and no network connection to depend on.
- 🧩 **Easy to integrate.** One XCFramework with no other dependencies, a small Swift API, and
  thread-safe calls.
- 📱 **Wide device support.** iOS 16 or later, on iPhone and iPad.

## Sample apps

This repository contains the prebuilt SDK frameworks (`Frameworks/`) and two sample apps in one
Xcode project (`Samples/Samples.xcodeproj`). Each app comes in a **Basic** and a **Pro**
version.

```text
FaceDemo-iOS/
├── Samples/                          Quickstart and Face Demo samples (SwiftUI)
│   └── Samples.xcodeproj
├── Frameworks/                       the prebuilt SDK
│   ├── QSVFace.xcframework           Face SDK
│   └── QSVFacePro.xcframework        Face SDK Pro
└── Package.swift                     Swift Package Manager manifest for the frameworks
```

- **Quickstart:** walks through the SDK calls for 1:1 verification and 1:N identification.
  Every screen lists each call and its result. **Start here to learn the API.**
- **Face Demo:** a product-style app. Enroll faces from the photo library or the camera,
  identify from a photo or the live camera, and browse or delete enrolled faces.
  **Use it to try the SDK the way an end user would.**

The Face Demo live camera has two modes. **Stop on match** (the default) stops as soon as a
live, enrolled person is recognized and shows the camera face next to the enrolled photo, with
the match score, liveness and sharpness. **Real-time** keeps identifying every frame. Each
frame is identified on its own, so a person is recognized from the first frame that matches.
Every screen shows the face's liveness and sharpness.

The Pro apps also show face attributes: for each photo in the Quickstart, and on the enroll,
identify and live camera screens in Face Demo.

| Xcode scheme | Basic | Pro |
| --- | --- | --- |
| **Quickstart** | `Quickstart` | `QuickstartPro` |
| **Face Demo** | `FaceDemo` | `FaceDemoPro` |

## SDK editions

| | Face SDK (Basic) | Face SDK Pro |
| --- | :---: | :---: |
| Face detection with bounding boxes | ✓ | ✓ |
| Face sharpness score (OFIQ, 0–100) | ✓ | ✓ |
| Passive liveness (anti-spoofing) score | ✓ | ✓ |
| Face templates and 1:1 verification | ✓ | ✓ |
| Face attributes: head pose (yaw, pitch, roll), estimated age, gender, mask, glasses, eye state, facial expression | — | ✓ |
| Framework | `Frameworks/QSVFace.xcframework` | `Frameworks/QSVFacePro.xcframework` |

There is no separate call for 1:N identification. Compare a template with each stored
template using `FaceTemplate.verify`, then keep the highest scores. Both sample apps show how.

## Requirements

- Xcode 15 or later
- An iPhone or iPad with iOS 16 or later

> [!NOTE]
> The frameworks are built for devices (arm64) only, so the samples don't run in the iOS
> Simulator. If you need a Simulator build, [contact us](#licenses) and we can provide one.

## Build and run

1. Clone the repository and open `Samples/Samples.xcodeproj` in Xcode.
2. Set up signing once, for all four apps. Select the **Samples** project (not a target), open
   **Build Settings**, and set:
   - **Development Team** to your Apple developer team.
   - **QSV_BUNDLE_ID_SUFFIX** to a suffix of your own, such as `.acme`. A bundle identifier
     can belong to only one team, so the samples need their own, for example
     `ai.qazsmartvision.facedemo.acme`. The included sample licenses cover these.
3. Pick a scheme, such as `FaceDemoPro`, and run it on your device.

## Using the SDK in your app

1. Drag the XCFramework for your edition into your app target and choose **Embed & Sign**. It
   needs no other libraries. You can also add it with Swift Package Manager: this repository's
   `Package.swift` provides the `QSVFace` and `QSVFacePro` libraries.

2. Create one `QsvFace` and reuse it. Creating it checks the license and loads the models. This
   takes a few hundred milliseconds, so create it and call the analysis methods off the main
   thread.

   ```swift
   import QSVFace                                        // or QSVFacePro

   let qsv = try QsvFace(license: license)               // throws FaceError

   let image = try FaceImage(uiImage)                    // applies the photo's orientation
   let faces = try qsv.detect(image)                     // largest face first
   let face = faces[0]
   let sharpness = face.sharpness                        // 0..100, higher is sharper

   let liveness = try qsv.checkLiveness(image, face: face)
   let live = liveness.score >= 0.5                      // your threshold

   let template = try qsv.extractTemplate(image, face: face)
   let score = FaceTemplate.verify(template, enrolledTemplate)
   let samePerson = score >= 0.80                        // your threshold

   // Face SDK Pro only
   let attributes = try qsv.analyzeAttributes(image, face: face)
   let yaw = attributes.yaw                              // degrees
   let age = Int(attributes.ageYears.rounded())

   qsv.close()                                           // when you no longer need it
   ```

- **Images.** `FaceImage(uiImage)` applies the photo's orientation. `FaceImage(cgImage)`
  expects an upright, unmirrored image, so rotate camera frames first, as the Face Demo live
  camera does.
- **Scores.** The SDK returns scores, and your app chooses the thresholds. The samples use 0.5
  for liveness and 0.80 for a match (`Sdk.swift` in the Quickstart, `Config.swift` in Face
  Demo).
- **Sharpness.** `Face.sharpness` is 0 to 100, higher is sharper. It measures blur only, not
  pose, lighting or occlusion. A small face in a low-resolution camera frame scores lower than
  the same face in a full-resolution photo.
- **Storing templates.** Save them with `template.serialized()` and load them with
  `FaceTemplate(serialized: data)`. Face Demo stores enrolled faces this way in
  `FaceStore.swift`.
- **Threads.** `QsvFace` is thread-safe, so the camera and other screens can share one instance.

### Face attributes (Pro only)

| Property | Meaning |
| --- | --- |
| `yaw`, `pitch`, `roll` | Head pose in degrees. `yaw` is positive when the face turns toward the image's right, `pitch` when looking up, `roll` when tilted counterclockwise in the image. |
| `ageYears` | Estimated age in years |
| `gender`, `femaleScore` | `.female` or `.male`, decided at a 0.5 threshold, and the score behind it |
| `hasMask`, `maskScore` | Whether the person wears a face mask |
| `hasGlasses`, `glassesScore` | Whether the person wears glasses |
| `isImageLeftEyeOpen`, `isImageRightEyeOpen` and closure scores | Eye state. Left and right refer to the input image, not the person. |
| `emotion`, `emotionScore(_:)` | Most likely expression: `.angry`, `.disgusted`, `.scared`, `.happy`, `.neutral`, `.sad` or `.surprised`, and the score for each |

## Licenses

The SDK needs a license to run. Pass it to `QsvFace(license:)` as a string that starts with
`QSVL1.`. Each license covers one SDK edition (Face SDK or Face SDK Pro) and one or more bundle
identifiers. The sample apps include development licenses, so they run as soon as you set up
signing, but those licenses don't unlock your own app.

### Get a license

**Free 30-day trial (self-service).** Sign up at [lic.qazsmartvision.com](https://lic.qazsmartvision.com/)
with your company name and work email. The sign-in code arrives by email. Then:

1. Choose **Face SDK** or **Face SDK Pro**, and **iOS**.
2. Enter your bundle identifier, for example `com.yourcompany.yourapp`. You can enter several,
   one per line or separated by commas, or a prefix ending in `.*` to cover every identifier
   under it.
3. Click **Generate trial license**. The key appears in a dialog. Copy it, and it stays under
   **License history**. Download the `.txt` file if you prefer.

iOS bundle identifiers use letters, digits, hyphens and dots, and must not contain underscores.
Use the identifier that is set in your Xcode target.

**Perpetual license (paid).** For a license with no expiry date, or for longer terms, email
[info@qazsmartvision.com](mailto:info@qazsmartvision.com) with your company, the edition you need,
and your bundle identifier. Our team issues the license after payment, and it appears in your
License history.

The license is checked on the device, without a network call. If the check fails, creating
`QsvFace` throws a `FaceError`, and its `code` tells you why:

| `FaceError.code` | Cause |
| --- | --- |
| `.licenseInvalid` | The license is missing or malformed, is for another platform, or doesn't cover this SDK edition. |
| `.licenseAppMismatch` | The license doesn't cover this app's bundle identifier. |
| `.licenseExpired` | The license has expired. |

### Licenses in the samples

The samples read their license from `Samples/Shared/Licenses.plist`, under their bundle
identifier (`SampleLicense.swift`). The included development licenses expire on December 31,
2027, and cover these bundle identifiers, with or without a suffix:

| Bundle identifier | Edition |
| --- | --- |
| `ai.qazsmartvision.quickstart` | Face SDK |
| `ai.qazsmartvision.quickstart.pro` | Face SDK Pro |
| `ai.qazsmartvision.facedemo` | Face SDK |
| `ai.qazsmartvision.facedemo.pro` | Face SDK Pro |

To use your own license in a sample, replace its entry in `Licenses.plist` and rebuild. The
entry is keyed by the app's bundle identifier, so it must match the Xcode target exactly. Trial
and perpetual keys are private to you, so keep your copy of `Licenses.plist` out of public source
control.
