# Security Policy

## Supported Versions

Security fixes are developed directly on the `main` branch and included in the next SPANDIX release. Please verify whether an issue reproduces on `main` or the latest release before reporting.

## Reporting a Vulnerability

**Please do not report security vulnerabilities in public GitHub issues, discussions, or pull requests.**

Report vulnerabilities privately via GitHub Security Advisories:

1. Open [Report a vulnerability](https://github.com/balavardhanthota/SPANDIX/security/advisories/new) (under the repository's **Security** tab).
2. Include the affected SPANDIX version, macOS version, reproduction steps or proof of concept, and impact assessment.

We will acknowledge receipt, investigate, and coordinate a fix before public disclosure.

## Scope

- **In scope:** The SPANDIX macOS application (`com.balavardhanthota.spandix`), its Sparkle update feeds in `Updates/`, its Mach XPC service (`com.balavardhanthota.spandix.xpc`), and its loopback WebSocket JSON-RPC server (`127.0.0.1:9020` / `[::1]:9020`).
- **Out of scope:** Vulnerabilities in macOS itself or in third-party applications/services SPANDIX integrates with (e.g., Spotify, Apple Music, BetterDisplay, Lunar, AI API providers), which should be reported to their respective vendors.

## Privacy & Security Architecture

For an accurate breakdown of permissions, Keychain storage, local files, and outbound network connections, see [docs/SECURITY.md](docs/SECURITY.md).
