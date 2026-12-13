# SPANDIX macOS Distribution & Release Guide

This guide documents the exact steps and commands required to build, sign, notarize, package, and publish an independent **SPANDIX** release.

> **Important:** Do **not** publish public releases or automatic Sparkle updates until you have configured your own Apple Developer ID certificate, App Store Connect notarization API key, and Sparkle EdDSA signing key pair. Ad-hoc signed builds (`CODE_SIGN_IDENTITY="-"`) are strictly for local development/CI compilation and will trigger Gatekeeper blocks for end users.

---

## 1. Prerequisites

1. **Mac build machine** with **Xcode 16+** installed (`xcode-select -p` pointing to `/Applications/Xcode.app/Contents/Developer`) and macOS 15+ / 26 SDKs.
2. **Paid Apple Developer Program membership** with:
   - `Developer ID Application` certificate (exported as `.p12` for CI).
   - App Store Connect API Key (`.p8` file, Key ID, and Issuer ID) for `notarytool`.
3. **Sparkle 2 EdDSA key pair** (never reuse upstream Atoll's keys).
4. **Node.js / `create-dmg`** (`npm install -g create-dmg` or `npx create-dmg`).

---

## 2. One-Time Setup: Sparkle EdDSA Keys & Project Signing

### A. Generate SPANDIX Sparkle EdDSA Keys
After resolving SPM packages in Xcode (`File → Packages → Resolve Package Versions` or `xcodebuild -resolvePackageDependencies`), locate Sparkle's `generate_keys` binary in DerivedData:

```sh
GENERATE_KEYS=$(find ~/Library/Developer/Xcode/DerivedData -name "generate_keys" -type f | head -n 1)
"$GENERATE_KEYS"
```

1. Copy the printed **public key** (`SUPublicEDKey`) into `DynamicIsland/Info.plist`:
   ```xml
   <key>SUPublicEDKey</key>
   <string>YOUR_BASE64_PUBLIC_ED_KEY</string>
   ```
2. Export the **private key** (`SPARKLE_ED_PRIVATE_KEY`) for GitHub Actions:
   ```sh
   "$GENERATE_KEYS" -x sparkle_ed.key
   ```
   Store the contents of `sparkle_ed.key` in GitHub repository secret **`SPARKLE_ED_PRIVATE_KEY`**, then delete the local `sparkle_ed.key` file (`rm -P sparkle_ed.key`). Never commit private keys.

### B. Configure Apple Team ID
1. In `ExportOptions.plist`, replace `YOUR_APPLE_TEAM_ID` with your 10-character Apple Developer Team ID.
2. In GitHub repository settings (**Settings → Secrets and variables → Actions**), add:
   - `APPLE_TEAM_ID` — Your 10-character Team ID.
   - `APPLE_DEVELOPER_IDENTITY` — e.g. `Developer ID Application: Your Name (TEAMID)`.
   - `DEVELOPER_ID_APPLICATION_CERTIFICATE_P12` — Base64-encoded `.p12` certificate.
   - `DEVELOPER_ID_APPLICATION_CERTIFICATE_PASSWORD` — Password for `.p12`.
   - `KEYCHAIN_PASSWORD` — Temporary CI keychain password.
   - `APPLE_API_KEY_P8` — Base64-encoded App Store Connect `.p8` key.
   - `APPLE_API_KEY_ID` — Key ID.
   - `APPLE_API_KEY_ISSUER_ID` — Issuer ID.
   - `SPARKLE_ED_PRIVATE_KEY` — Sparkle EdDSA private key.
   - `APP_ID` & `APP_PRIVATE_KEY` — GitHub App credentials for pushing `Updates/appcast*.xml` and `CHANGELOG.md` updates to `main`.

---

## 3. Architecture Support

- **Apple Silicon (`arm64`):** Fully supported natively.
- **Intel (`x86_64`) / Universal Binaries:** By default, Xcode Release archives build `$(ARCHS_STANDARD)` (`arm64` + `x86_64`) when `ONLY_ACTIVE_ARCH = NO` in Release. Before distributing a universal binary, verify that `Frameworks/MediaRemoteAdapter.framework` and `Contents/Helpers/NowPlayingTestClient` contain both slices using:
  ```sh
  lipo -info Frameworks/MediaRemoteAdapter.framework/MediaRemoteAdapter
  lipo -info Contents/Helpers/NowPlayingTestClient
  ```
  If either binary is single-architecture (`arm64` only), ship `ARCHS=arm64` (Apple Silicon) unless both slices are rebuilt/verified.

---

## 4. Manual Local Release Pipeline (Exact Commands)

### Step 1: Set Version & Build Number
```sh
VERSION="3.1.0"
BUILD_NUMBER="1638"
xcrun agvtool new-marketing-version "$VERSION"
xcrun agvtool new-version -all "$BUILD_NUMBER"
```

### Step 2: Archive & Export
```sh
xcodebuild archive \
  -project DynamicIsland.xcodeproj \
  -scheme DynamicIsland \
  -archivePath build/SPANDIX.xcarchive \
  -configuration Release \
  CODE_SIGN_IDENTITY="Developer ID Application" \
  DEVELOPMENT_TEAM="YOUR_APPLE_TEAM_ID" \
  CODE_SIGN_STYLE=Manual

xcodebuild -exportArchive \
  -archivePath build/SPANDIX.xcarchive \
  -exportPath build/export \
  -exportOptionsPlist ExportOptions.plist
```

### Step 3: Verify Embedded Resources & Re-sign Sparkle XPCs with Hardened Runtime
```sh
APP_PATH="build/export/SPANDIX.app"
cp -n DynamicIsland/BluetoothHUDAnimations/*.mov "$APP_PATH/Contents/Resources/BluetoothHUDAnimations/" || true

codesign -d --entitlements :- "$APP_PATH" > build/app.entitlements

find "$APP_PATH" -name "*.xpc" -print0 | while IFS= read -r -d '' xpc; do
  codesign --force --options runtime --sign "Developer ID Application: Your Name (TEAMID)" "$xpc"
done

codesign --force --options runtime --sign "Developer ID Application: Your Name (TEAMID)" "$APP_PATH/Contents/Frameworks/Sparkle.framework"
codesign --force --options runtime --entitlements build/app.entitlements --sign "Developer ID Application: Your Name (TEAMID)" "$APP_PATH"

codesign --verify --deep --strict --verbose=2 "$APP_PATH"
```

### Step 4: Create & Sign DMG
```sh
npx create-dmg "$APP_PATH" build/ --overwrite --no-code-sign
mv build/SPANDIX*.dmg "build/SPANDIX-${VERSION}.dmg"
codesign --force -s "Developer ID Application: Your Name (TEAMID)" "build/SPANDIX-${VERSION}.dmg"
codesign --verify --verbose "build/SPANDIX-${VERSION}.dmg"
```

### Step 5: Notarize, Staple & Check Gatekeeper
```sh
xcrun notarytool submit "build/SPANDIX-${VERSION}.dmg" \
  --key ~/private_keys/AuthKey_KEYID.p8 \
  --key-id "KEYID" \
  --issuer "ISSUER_ID" \
  --wait \
  --timeout 30m

xcrun stapler staple "build/SPANDIX-${VERSION}.dmg"
xcrun stapler validate "build/SPANDIX-${VERSION}.dmg"
spctl -a -vvv -t install "build/SPANDIX-${VERSION}.dmg"
```

### Step 6: Generate SHA-256 Checksum & Sparkle Appcast Signature
```sh
shasum -a 256 "build/SPANDIX-${VERSION}.dmg" > "build/SPANDIX-${VERSION}.dmg.sha256"

SIGN_UPDATE=$(find ~/Library/Developer/Xcode/DerivedData -name "sign_update" -type f | head -n 1)
"$SIGN_UPDATE" "build/SPANDIX-${VERSION}.dmg"
```

Update `Updates/appcast.xml` (or channel feed) with the new `<item>` containing the GitHub Release download URL, byte length, and `sparkle:edSignature`, or let `.github/workflows/release.yml` automate Steps 1–6 when pushing to `main`, `beta`, `alpha`, or `nightly`.

---

## 5. Automated GitHub Actions Release Workflow

`.github/workflows/release.yml` runs on version tag pushes (`v*`) or manual **Actions → Release → Run workflow** dispatch from `main`, supporting `stable`, `beta`, `alpha`, and `nightly` channel outputs:
- `stable` → `Updates/appcast.xml`
- `beta` → `Updates/appcast-beta.xml`
- `alpha` → `Updates/appcast-alpha.xml`
- `nightly` → `Updates/appcast-nightly.xml`

You can run a non-publishing test build via **Actions → Release → Run workflow (`dry_run = true`)** before cutting a public release.
