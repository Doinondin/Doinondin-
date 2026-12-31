# Doinondin-
Doinondin - Your Everyday Smart Toolkit

## Android release APK

The `Build Android APK` GitHub Actions workflow builds a release APK and uploads it as the `doinondin-release-apk` artifact. Push a version tag such as `v1.0.1` to also publish the APK as `app-release.apk` on a GitHub Release. Tags containing a hyphen (for example, `v1.1.0-rc.1`) create prereleases.

Tagged releases require a production signing key. Add these repository Actions secrets before pushing a version tag:

- `ANDROID_KEYSTORE_BASE64`: Base64-encoded upload keystore
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

The workflow writes the decoded keystore and `android/key.properties` only during the build; both are excluded from version control. Builds from branches, pull requests, or manual runs without these secrets use Android's debug signing key and are intended for CI/testing, not Play Store distribution. Download published APKs from the repository's [Releases](https://github.com/Doinondin/Doinondin-/releases) page.
