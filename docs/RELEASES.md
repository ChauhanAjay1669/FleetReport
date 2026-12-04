# FleetReport Releases & Versioning

## Semantic Versioning

- `v1.0.0` — Initial release (`versionCode: 1` in `mobile/pubspec.yaml` as `1.0.0+1`)
- `v1.0.1` — Bug fix (`1.0.1+2`)
- `v1.1.0` — Minor feature update (`1.1.0+3`)
- `v2.0.0` — Major update (`2.0.0+4`)

Always increment the `+versionCode` in `mobile/pubspec.yaml` before tagging a new release.

## GitHub Secrets for Production Signing

Configure these secrets in **GitHub Repository → Settings → Secrets and variables → Actions**:

- `API_BASE_URL` — Production HTTPS backend URL
- `ANDROID_KEYSTORE_BASE64` — Base64-encoded `.jks` release keystore
- `ANDROID_KEYSTORE_PASSWORD` — Keystore password
- `ANDROID_KEY_ALIAS` — Key alias
- `ANDROID_KEY_PASSWORD` — Key password

If signing secrets are not set, `.github/workflows/android-release.yml` produces a `-test.apk` build clearly labeled as a test build.

## Publishing a Release

1. Update `version:` in `mobile/pubspec.yaml` and commit to `main`.
2. Create and push a version tag:
   ```bash
   git tag v1.0.0
   git push origin v1.0.0
   ```
3. GitHub Actions builds, tests, verifies the APK, and attaches `FleetReport-v1.0.0.apk` to the GitHub Release.
