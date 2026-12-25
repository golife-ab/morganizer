# Releasing Morganizer

Morganizer ships as a Developer ID signed, notarized, and stapled `Morganizer.dmg`.

## Cut a release

1. Confirm `main` is green.
2. Tag the commit: `git tag v1.2.3 && git push origin v1.2.3`.
3. GitHub Actions runs `.github/workflows/release.yml` on `macos-15`.
4. The workflow builds, signs, notarizes, staples, verifies, and attaches `Morganizer.dmg` to the GitHub Release for that tag.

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

If a required secret is missing, the workflow fails before importing certificates.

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
