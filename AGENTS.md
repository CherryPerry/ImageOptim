# Guidance for coding agents

## Architecture

Read **[docs/architecture.md](docs/architecture.md)** first when exploring this repo. It describes the AppKit UI, `Backend` / `ImageOptimGPL.framework`, workers, bundled CLIs, submodules, and Xcode targets.

Build and submodule setup are in the root [README.md](README.md).

## Build and release policy (this fork / workspace)

We **only build and run ImageOptim locally** on a developer machine (Xcode or `xcodebuild`). We are **not** notarizing, **not** shipping Developer ID builds, and **not** distributing the app (Mac App Store, downloads, or otherwise).

When changing signing, entitlements, or `release.xcconfig`:

- Optimize for **ad-hoc / “Sign to Run Locally”** workflows.
- Do not add notarization stapling, distribution entitlements templates, or release pipelines unless explicitly requested.
- Prefer simple local fixes (e.g. settings in `imageoptim/release.xcconfig`) over packaging aimed at external users.

Open the project via **`imageoptim/ImageOptim.xcodeproj`**, scheme **ImageOptim**.

**PNGOUT** is a proprietary prebuilt (`imageoptim/pngout`, via `make pngout` / the `downloads` target). It is not in git.