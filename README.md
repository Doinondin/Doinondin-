# Doinondin-
Doinondin - Your Everyday Smart Toolkit

## Currency rates

The currency converter downloads USD-based rates from the open.er-api.com
service. Successful responses, including their provider update timestamp, are
stored locally for offline conversions. The app does not bundle a fallback
exchange rate; a first-time conversion needs a network response or a rate
entered manually.

## Fitness data and permissions

Fitness data stays on the device. The tracker can read device step sensors,
or import read-only step totals on user request from Health Connect (Android)
or Apple Health (iOS 15+). Sensor access is foreground-only; Health Connect
availability depends on the Android version and provider installation.
Manual activity entry is available if platform permissions or sensors are
unavailable. Step-based distance and calorie values are explicitly estimates,
not medical measurements.

Step sensor access requests Android Activity Recognition permission or the
iOS motion usage prompt only when enabled. Health platform access requests
read-only step permission only when the user imports steps. The app does not
request location for workout tracking.

## Feature boundaries

- **Document Scanner:** Automatic edge detection currently estimates a
  rectangular crop from image-edge projections. It is not robust four-corner
  detection and does not reliably correct perspective on skewed documents.
  The crop sliders adjust the full sides rather than individual corners.
- **QR export:** The preview and exported PNG use the selected background color.
  Saving to the device gallery uses the platform gallery integration and may
  require permission; gallery behavior still needs verification on physical
  Android and iOS devices.
- **PDF tools:** Page extraction, merge, rotation, deletion, and reconstruction
  preserve page dimensions. Rebuilding pages can discard interactive PDF
  features such as forms, annotations, and links. The compression action only
  rebuilds page content and may not produce a smaller file.
- **Photo editing:** Background replacement is a simple border-connected color
  fill, not AI subject segmentation or transparent background removal.
  Passport-photo sizing and background changes are local edits, not guarantees
  of compliance with a particular authority's biometric photo requirements.
- **Premium:** The Premium badge and banner are presentation only. No
  subscription, payment, or online Premium service is configured.
- **Fitness:** Step sensors are foreground-only and depend on device hardware.
  Health Connect/Apple Health imports require compatible services and user
  authorization. Neither platform integration nor sensors have been tested on
  physical devices in this environment.

## Android release APK

The Android minimum supported SDK is 26 (Android 8.0), required by the
configured Health Connect plugin.

The `Build Android APK` GitHub Actions workflow builds a release APK and uploads it as the `doinondin-release-apk` artifact. Push a version tag such as `v1.0.1` to also publish the APK as `app-release.apk` on a GitHub Release. Tags containing a hyphen (for example, `v1.1.0-rc.1`) create prereleases.

Tagged releases require a production signing key. Add these repository Actions secrets before pushing a version tag:

- `ANDROID_KEYSTORE_BASE64`: Base64-encoded upload keystore
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

The workflow writes the decoded keystore and `android/key.properties` only during the build; both are excluded from version control. Builds from branches, pull requests, or manual runs without these secrets use Android's debug signing key and are intended for CI/testing, not Play Store distribution. Download published APKs from the repository's [Releases](https://github.com/Doinondin/Doinondin-/releases) page.
