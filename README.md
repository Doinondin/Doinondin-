# Doinondin-
Doinondin - Your Everyday Smart Toolkit

## Android release APK

The `Build Android APK` GitHub Actions workflow builds a release APK and uploads it as the `doinondin-release-apk` artifact. Without signing secrets, the build uses Android's debug signing key and is intended for CI/testing, not Play Store distribution.

For a production-signed build, add these repository Actions secrets:

- `ANDROID_KEYSTORE_BASE64`: Base64-encoded upload keystore
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

The workflow writes the decoded keystore and `android/key.properties` only during the build; both are excluded from version control.
