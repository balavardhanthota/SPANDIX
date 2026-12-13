# SPANDIX Licensing & Third-Party Asset Compliance

## 1. Governing License

SPANDIX is licensed under the **GNU General Public License v3.0 (GPL-3.0)** (see [`LICENSE`](../LICENSE)).

SPANDIX is a derivative work based on:
1. **Atoll (DynamicIsland)** — Copyright (C) 2024–2026 Atoll Contributors (GPL-3.0)
2. **boring.notch** — Copyright (C) TheBoredTeam / boring.notch Contributors (GPL-3.0)

Under GPL-3.0:
- You must preserve all original copyright, license, and warranty notices across source files, `LICENSE`, `NOTICE`, `COPYRIGHT_ASSETS`, and `THIRD_PARTY_LICENSES`.
- Any distribution of compiled binaries (`.app` or `.dmg`) must be accompanied by the corresponding complete source code (or a valid written offer/link per GPL-3.0 §6) under GPL-3.0.
- All modifications made for SPANDIX are likewise licensed under GPL-3.0 and documented in [`CHANGELOG.md`](../CHANGELOG.md).

---

## 2. Third-Party Asset & Dependency Audit

Do **not** assume third-party assets bundled in upstream repositories carry GPL-3.0. Below is the audited status of all non-SPANDIX components:

| Component / Asset | Location | License | Audit Notes |
|---|---|---|---|
| **MediaRemoteAdapter** | `Frameworks/MediaRemoteAdapter.framework`, `mediaremote-adapter/mediaremote-adapter.pl` | **BSD 3-Clause** (Jonas van den Berg, 2025) | Permissive, GPL-3.0 compatible. Copyright notice preserved in `mediaremote-adapter.pl`, `NOTICE`, and `THIRD_PARTY_LICENSES`. |
| **NowPlayingTestClient** | `Contents/Helpers/NowPlayingTestClient` | Companion binary to MediaRemoteAdapter | Verify binary provenance/rebuild source if shipping broadly. |
| **FingerprintScan.json** | `LottieAnimations/FingerprintScan.json` | **Lottie Simple License** (Eddy Gann) | Attribution & URL preserved in `NOTICE` and `THIRD_PARTY_LICENSES`. |
| **Other Lottie JSONs** | `LottieAnimations/{Dog waiting,Lock,Moody Dog,Orange Cat Peeping,Reindeer}.json` | Inherited from upstream Atoll / boring.notch | Original creator licenses not individually recorded in upstream `NOTICE`; if redistributing broadly or commercially, audit/replace or verify upstream LottieFiles licenses. |
| **Bluetooth HUD `.mov`s & audio** | `DynamicIsland/BluetoothHUDAnimations/*.mov`, `timer.mp3`, `unlock.mp3` | Inherited from upstream Atoll | Depict Apple/Beats hardware silhouettes; retained for parity with upstream feature. Do not claim Apple affiliation (`TRADEMARKS`). |
| **Service Icons** | `Assets.xcassets/{AmazonMusicLogo,CiderLogo,TidalLogo,YouTubeMusicLogo,LocalSend,Github,LinkedIn,chrome}.imageset` | Third-party trademarks / logos | Used strictly to identify supported integrations. |
| **SPANDIX Icons & Logos** | `Assets.xcassets/AppIcon*.appiconset`, `logo*`, `MenuBarLogo`, `.github/assets/spandix-logo.*` | **GPL-3.0** (Copyright 2026 SPANDIX Contributors) | Original geometric assets generated cleanly for SPANDIX. |
| **SPM Packages** | `DynamicIsland.xcodeproj/project.pbxproj` | MIT / Apache-2.0 / GPL-3.0 | Listed in `THIRD_PARTY_LICENSES`. Verify `AtollExtensionKit` and `open-meteo` resolved licenses in Xcode `Package.resolved` when building. |

---

## 3. Practical GPL-3.0 & Distribution Compliance Checklist

Before publishing any binary release of SPANDIX:

- [ ] `LICENSE` (full GPL-3.0 text) is present in the repository and tagged release source archive.
- [ ] `NOTICE`, `TRADEMARKS`, `COPYRIGHT_ASSETS`, and `THIRD_PARTY_LICENSES` are included in the repository and tagged release.
- [ ] Original copyright headers (`Atoll Contributors`, `boring.notch`, `Richard Kunkli`, etc.) remain intact in source files.
- [ ] Source code corresponding to the exact release tag (`vX.Y.Z`) is publicly available on `https://github.com/balavardhanthota/SPANDIX` (and GitHub Releases automatically attaches source `.tar.gz`/`.zip`).
- [ ] `About` window and `README.md` clearly disclose that SPANDIX is a GPL-3.0 derivative based on Atoll & boring.notch, and is not affiliated with Apple.
- [ ] `Package.resolved` (generated on first Xcode SPM resolution) is inspected to confirm no GPL-incompatible dependency licenses were introduced.
