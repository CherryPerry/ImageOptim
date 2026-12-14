# ImageOptim architecture

This document maps how the [ImageOptim](https://imageoptim.com) macOS app is organized in this repository. It is meant for contributors and coding agents exploring the tree without prior context.

For build prerequisites and submodule checkout, see the root [README.md](../README.md).

## What this project is

ImageOptim is a **Cocoa (AppKit) application** that optimizes images **in place** by running a pipeline of **bundled command-line tools**. For each file it keeps whichever intermediate result is **smallest**, then replaces the original (with revert via Trash or a `~bak` sibling when Trash is unavailable).

Supported inputs (detected by magic bytes in `File.m`): **PNG**, **JPEG**, **GIF**, **SVG**.

Lossy recompression is optional (pngquant, Gifsicle quality, Jpegoptim/Guetzli quality, SVGO/svgcleaner lossy modes) and is controlled from Preferences.

## Repository layout

```
ImageOptim/
├── imageoptim/              # App source, Xcode project, localization, help HTML
│   ├── Backend/             # Optimization engine (also built as Backend.framework)
│   │   ├── Workers/         # One *Worker class per optimizer tool
│   │   └── Tests/           # XCTest against Job + JobQueue
│   ├── ImageOptimize/       # Share/Action extension (ImageOptimize.appex)
│   └── ImageOptim.xcodeproj
├── advpng, gifsicle, guetzli, jpegoptim, jpegtran,
│   libjpeg, libpng, oxipng, pngcrush, pngquant,
│   svgo, svgcleaner, zopfli-png, zlib    # Vendored tools + Xcode/Make (or Rust/Node) builds
├── Sparkle/                 # Auto-update (git submodule)
├── scripts/                 # e.g. fetch-submodule
└── docs/                    # Developer documentation (this file)
```

Third-party sources are pinned in [`.gitmodules`](../.gitmodules) (Sparkle, pngquant, oxipng, mozjpeg, jpegoptim, guetzli, svgcleaner, gifsicle fork, zopfli, etc.).

## Xcode targets (entry points)

| Target | Product | Role |
|--------|---------|------|
| **ImageOptim** | `.app` | UI: `ImageOptimController`, `FilesController`, prefs, drag-and-drop |
| **Backend** | `.framework` | `Job`, `JobQueue`, `File`, workers; hosts bundled tool binaries |
| **BackendTests** | unit tests | End-to-end compress of a fixture PNG via `Job` + `JobQueue` |
| **ImageOptimize** | `.appex` | macOS extension; reuses Backend types via `ExtensionController` |

Open **`imageoptim/ImageOptim.xcodeproj`** to build everything. Subproject builds pull in the sibling directories at the repo root.

## Runtime structure

```mermaid
flowchart TB
    subgraph app [ImageOptim.app]
        IOC[ImageOptimController]
        FC[FilesController]
        IOC --> FC
    end
    subgraph engine [Backend.framework]
        JQ[JobQueue]
        JOB[Job]
        RDB[(ResultsDb SQLite)]
        W[Workers]
        JQ --> JOB
        JOB --> W
        JOB --> RDB
    end
    subgraph tools [Bundled CLIs / scripts]
        CLI[pngcrush, oxipng, jpegoptim, ...]
        NODE[svgo.js via system Node]
    end
    FC --> JQ
    W --> CLI
    W --> NODE
```

### UI layer (`imageoptim/*.m`)

| Component | Responsibility |
|-----------|----------------|
| `ImageOptimController` | `NSApplicationDelegate`; prefs, status bar, Quick Look, services, default `NSUserDefaults` |
| `FilesController` | Table model; owns `JobQueue` and `ResultsDb`; enqueue paths from drag-drop, Open, or `DirScanner` |
| `JobProxy` | KVO-friendly façade for table bindings |
| `PrefsController` | Preference UI; keys live in `NSUserDefaults` (also seeded from `defaults.plist`) |
| `ExtensionController` | `ImageOptimize.appex`: load `public.image`, optimize in temp dir, return to host app |

### Engine layer (`imageoptim/Backend/`)

| Component | Responsibility |
|-----------|----------------|
| `JobQueue` | Three `NSOperationQueue`s: CPU (workers), file I/O (enqueue + save), directory scan |
| `Job` | Per-file state machine: read file, build worker list, track best size, save or mark no-op |
| `File` / `TempFile` | Type detection, paths, sizes; temps under system temp |
| `DirScanner` | `NSFileManager` enumerator → batches paths into `FilesController` |
| `ResultsDb` | SQLite cache in `~/Library/Caches/<bundle id>/Results.db` to skip known-unoptimizable inputs |

Logging: `log.h` — `IODebug` is suppressed when `hideLogs` is set (CLI mode).

## End-to-end flow

1. **Enqueue** — `FilesController` creates a `Job` per file URL and calls `[jobQueue addJob:]`, or starts a `DirScanner` for folders.
2. **Prepare** — `Job` loads file bytes on the file I/O queue, constructs a `File`, checks writability.
3. **Plan workers** — `Job` `doEnqueueWorkersInCPUQueue:defaults:` selects workers from file type + prefs (see below).
4. **Run** — Each `Worker` (`NSOperation`) runs on the CPU queue. `CommandWorker` subclasses spawn `NSTask` and write output to a unique temp path.
5. **Compare** — On success, `[job setFileOptimized:toolName:]` replaces `wipInput` only if the new file is **strictly smaller**.
6. **Save** — A final `Save` operation on the file I/O queue calls `saveResultAndUpdateStatus`: move optimized file over original (Trash/backup for revert), update status icons, record unoptimizable hash in SQLite if nothing helped.

Workers for one file are mostly scheduled **in parallel** (`runLater`). Workers that can change semantics (lossy steps) go in `runFirst` with explicit `NSOperation` dependencies. `Worker.nextOperation` boosts priority so per-file ordering is preserved when the CPU queue is busy.

**Cache skip** — Before running tools, `Job` hashes `(settings identifiers + full file bytes)` with MD5. If `ResultsDb` already marked that hash as unoptimizable, the job ends immediately with the “no further optimization” status.

## Worker model

- **Base:** `Worker` extends `NSOperation`, holds a `Job*`, exposes `settingsIdentifier` (folded into the cache hash) and `makesNonOptimizingModifications` (lossy / metadata-changing).
- **CLI tools:** `CommandWorker` — `taskForKey:bundleName:arguments:` resolves the executable via `NSBundle` auxiliary executables or resources in **Backend.framework**, then `launchTask` / `waitUntilTaskExit`.
- **Exceptions:**
  - `SvgoWorker` runs bundled `svgo.js` with **system Node** (`/usr/local/bin/node` or `/opt/homebrew/bin/node`), not an embedded interpreter.
  - `GuetzliWorker` may use a serial GCD queue (heavy JPEG encoder).

### Worker ↔ bundled binary (representative)

| Worker class | `bundleName` / resource | Notes |
|--------------|-------------------------|--------|
| `PngCrushWorker` | `pngcrush` | |
| `OxiPngWorker` | `oxipng` | Built from Rust in `oxipng/` |
| `PngoutWorker` | `pngout` | Proprietary; not GPL |
| `ZopfliWorker` | `zopflipng` | |
| `AdvCompWorker` | `advpng` | Only if PNG metadata stripping is enabled |
| `PngquantWorker` | `pngquant` | Lossy PNG; runs in `runFirst` when enabled |
| `JpegoptimWorker` | `jpegoptim` | Uses MozJPEG via `libjpeg` submodule build |
| `JpegtranWorker` | `jpegtran` | |
| `GuetzliWorker` | `guetzli` | Optional lossy JPEG |
| `GifsicleWorker` | `gifsicle` | Lossy quality from prefs when enabled |
| `SvgoWorker` | `svgo.js` + Node | |
| `SvgcleanerWorker` | `svgcleaner` | Rust tool in `svgcleaner/` |

MozJPEG does not have its own worker; it is the JPEG backend linked into **jpegoptim** / **jpegtran** builds.

### Worker selection (where to read logic)

All planning lives in **`imageoptim/Backend/Job.m`**, method `doEnqueueWorkersInCPUQueue:serialQueue:defaults:`.

Rough rules:

- **PNG:** Optional lossy `PngquantWorker` first; then enabled lossless tools (`PngCrush`, OxiPNG, PNGOUT, Zopfli, AdvPNG). `AdvPngLevel` and related prefs can disable slower tools at low levels (e.g. skip PNGOUT when Zopfli is on and level &lt; 4).
- **JPEG:** Optional `GuetzliWorker` (if enabled and quality threshold met), then `JpegoptimWorker`, `JpegtranWorker`.
- **GIF:** `GifsicleWorker` (lossy variant or lossless; optional second pass with interlace at higher levels).
- **SVG:** `SvgoWorker`, `SvgcleanerWorker` if enabled.

If every tool is disabled for that type, the job fails with “All necessary tools have been disabled in Preferences”.

Preference keys are string literals throughout `Job.m` and worker `init` methods (e.g. `OptiPngEnabled`, `ZopfliEnabled`, `LossyEnabled`, `PngMinQuality`, `RunConcurrentFiles`). Default registration is in `ImageOptimController` (`defaults.plist` + CPU-based tweaks).

## Concurrency

`JobQueue` is constructed with:

- `RunConcurrentFiles` — max concurrent optimizer operations (default: active processor count).
- `RunConcurrentDirscans` — parallel directory walks.
- `RunConcurrentFileops` — file I/O parallelism (default 2).

`RunLowPriority` lowers QoS on CPU and file I/O queues. `Job` uses a private serial queue where tools need exclusive access (e.g. Guetzli).

## Saving and revert

`Job` `saveResult` (same file):

- Preserves permissions/dates when prefs demand it.
- Moves the previous file to Trash when possible and keeps `revertFile` for **Revert**.
- Dropbox paths include deliberate delays around moves (sync workarounds).
- Strips selected xattrs (`com.apple.quarantine`, Finder info, etc.) after save.

## CLI and automation behavior

`main.m` sets `quitWhenDone` when the process is launched with **file path arguments** (not a normal Finder/GUI launch). In that mode the app hides, suppresses debug logs, quits after the queue drains (`ImageOptimController` observes `kJobQueueFinished`).

`GetQueueCountCommand` exposes queue depth for AppleScript/automation.

## Build system notes

- **App + framework:** Xcode in `imageoptim/`.
- **Tools:** Each optimizer directory typically has an `.xcodeproj` and/or `Makefile`; the main target depends on these products and copies binaries into the Backend bundle.
- **Rust:** Required for OxiPNG, svgcleaner (see README: install via **rustup**, not Homebrew).
- **SVGO:** Built with Node/webpack under `svgo/`; runtime still needs a system `node` for `SvgoWorker`.

Sparkle update signing: `imageoptim/sign_update.rb`.

## Suggested reading order for agents

1. [README.md](../README.md) — tools list and build.
2. [`imageoptim/Backend/Job.h`](../imageoptim/Backend/Job.h) — per-file state and public API.
3. [`imageoptim/Backend/Job.m`](../imageoptim/Backend/Job.m) — worker planning, cache, save (largest single file for behavior).
4. [`imageoptim/Backend/JobQueue.m`](../imageoptim/Backend/JobQueue.m) — queues and concurrency.
5. [`imageoptim/Backend/Workers/CommandWorker.m`](../imageoptim/Backend/Workers/CommandWorker.m) — how CLIs are launched.
6. [`imageoptim/FilesController.m`](../imageoptim/FilesController.m) — how files enter the system.
7. [`imageoptim/Backend/Tests/BackendTests.m`](../imageoptim/Backend/Tests/BackendTests.m) — minimal integration example.

User-facing behavior (not code structure) is documented in localized **`imageoptim/*/Help/*.html`**.

## Licensing note

The app is GPLv2 ([LICENSE](../LICENSE)). **PNGOUT** is bundled under separate permission and is called out in credits HTML; do not assume all binaries share the same license as the Objective-C sources.