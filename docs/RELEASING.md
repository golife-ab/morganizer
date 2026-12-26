# Releasing Morganizer

Morganizer ships as a Developer ID signed, notarized, and stapled `Morganizer.dmg`.

## Cut a release

1. Confirm `main` is green.
2. Tag the commit: `git tag v1.2.3 && git push origin v1.2.3`.
3. GitHub Actions runs `.github/workflows/release.yml` on `macos-15`.
4. The workflow builds, signs, notarizes, staples, verifies, signs the DMG with Sparkle EdDSA, generates `appcast.xml`, and attaches both files to the GitHub Release for that tag.

Installed copies read the update feed at:

`https://github.com/golife-ab/morganizer/releases/latest/download/appcast.xml`

You can also start the same workflow with **Actions → Release → Run workflow**. Pass a `v*` tag, or run it from that tag ref.

The tag (without the leading `v`) becomes `CFBundleShortVersionString` and `CFBundleVersion`.

## Required repository secrets

| Secret | Purpose |
|--------|---------|
| `MACOS_CERTIFICATE_P12_BASE64` | Base64 of the `.p12` that contains the Developer ID Application certificate and private key |
| `MACOS_CERTIFICATE_PASSWORD` | Password for that `.p12` |
| `MACOS_SIGN_IDENTITY` | Optional. Defaults to `Developer ID Application: GoLife AB (T3382DSN69)` |
| `APPLE_API_KEY_P8_BASE64` | Base64 of the App Store Connect API `.p8` key |
| `APPLE_API_KEY_ID` | App Store Connect API key ID |
| `APPLE_API_ISSUER_ID` | App Store Connect issuer ID |
| `SPARKLE_PRIVATE_KEY` | Sparkle EdDSA private key used to sign update archives and `appcast.xml` |

If a required secret is missing, the workflow fails before importing certificates.

## One-time Sparkle key setup

Do this once before the first release that should offer automatic updates:

1. Build once so Swift Package Manager downloads Sparkle tools: `./scripts/build.sh`
2. Generate a key pair (stores the private key in the login keychain and prints the public key):

```bash
./.build/artifacts/sparkle/Sparkle/bin/generate_keys
```

3. Copy the printed public key into `SUPublicEDKey` in `assets/Info.plist`, replacing the development key currently committed there. Commit that plist change. The private key that matches `SUPublicEDKey` must be the same key stored as `SPARKLE_PRIVATE_KEY`.
4. Export the private key and store the file contents as the GitHub Actions secret `SPARKLE_PRIVATE_KEY`:

```bash
./.build/artifacts/sparkle/Sparkle/bin/generate_keys -x sparkle_private_key.txt
```

Keep `sparkle_private_key.txt` out of git. The release workflow refuses to publish if `SPARKLE_PRIVATE_KEY` is missing or `SUPublicEDKey` is missing or malformed.

The public key currently in `assets/Info.plist` is a development key generated for this integration. Replace it with the production public key, and store the matching private key as `SPARKLE_PRIVATE_KEY`, before the next `v*` release.

Encode files without wrapping:

```bash
base64 -i DeveloperID.p12 | tr -d '\n'
base64 -i AuthKey_KEYID.p8 | tr -d '\n'
```

## Local signed build

Unsigned local builds still work:

```bash
./scripts/build.sh
```

To sign, notarize, and staple locally, store a notary profile once, then build:

```bash
xcrun notarytool store-credentials "morganizer-notary" \
  --key /path/to/AuthKey_KEYID.p8 \
  --key-id KEYID \
  --issuer ISSUER-UUID

MORGANIZER_SIGN_IDENTITY="Developer ID Application: GoLife AB (T3382DSN69)" \
MORGANIZER_NOTARY_PROFILE="morganizer-notary" \
MORGANIZER_VERSION="1.2.3" \
./scripts/build.sh
```

`MORGANIZER_VERSION` is optional. Without a signing identity, the app is ad hoc signed so it can run locally.
