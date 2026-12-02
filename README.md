<p align="center">
  <img src="assets/identity/mussol-dock.png" width="180" alt="Mussol Feiner">
</p>

# Mussol Feiner

Mussol Feiner is a private, local-first macOS time tracker for understanding how your working energy is spent.

The menu bar shows a small owl, a work-mode dot, and the project name. Elapsed time is optional:

```text
● Mussol Feiner 84:08
```

Project names are free-form: spaces, numbers, accents and emoji are supported. Only surrounding whitespace is removed; names retain their capitalization. Long names are shortened only in the menu bar, with the full name available in its tooltip. The colored dot identifies the work mode:

- Deep Work
- Shallow Work
- Active Meeting
- Passive Meeting

There is no project catalogue to maintain. Sessions with exactly the same name are grouped automatically, and entries can be edited later to rename them. Existing three-letter names and JSON files remain compatible.

## Workspace

The app starts quietly in the menu bar. Its compact timer shows the active project, exact elapsed time, work mode, start time and a chronograph. When idle, you can resume the last project or enter another. Backdating is available under “Started earlier?”. History opens the full workspace when needed:

- **Today**: start or switch a timer, resume a recent project, review a daily timeline and edit sessions.
- **This week**: daily workload, work-mode distribution and project totals.
- **Insights**: eight-week trends and duration-weighted focus.
- **History**: select a day on the week strip, choose a month or search across all sessions. The session map shows actual start and end times on four work-mode tracks. Click a session to inspect or edit it. Click a track label to filter the list, or choose an untracked interval to draft an entry with those times.

Control-Option-M opens the quick timer from any app. Command-1 through Command-4 switch workspace tabs. In the workspace, Command-N focuses the project field, Command-Return starts a timer and Command-period stops it.

Click the running duration to correct it. “Started earlier?” supports `25m`, `1h 30m`, `1:30` or `01:30:00`. A plain number means minutes. Preferences include System/Light/Dark appearance, work-mode colors and compact menu-bar display.

The images under `assets/screenshots/` document the previous interface.

## Features

- One active timer at a time
- Free-form project names
- On-demand windows and a compact menu-bar panel
- Clock ticks only while a running duration is visible; analytics refresh at most once a minute
- Local JSON persistence with active-timer recovery
- Optional 1 to 5 Focus Score when stopping
- Manual entry creation and editing
- Backdating, elapsed correction, recent projects and persistent favorites
- Searchable history, Continue actions and undo for the most recent deletion
- Today and Monday-to-Sunday week views
- Eight-week trends
- Duration-weighted focus analytics
- Work-mode breakdown first, project breakdown second
- JSON, CSV, and Markdown export
- Custom colors for each work mode
- No account, cloud sync, or idle detection

## Lightweight update

The clock has its own observable state, so second-by-second updates do not rebuild the workspace. No clock timer runs while stopped, or while all windows and the menu-bar elapsed display are hidden. Windows and the popover release their content when closed. The release build uses size optimization and a small runtime brand image.

## Status

MVP Universal 2 for macOS 13 or newer. Local bundles are ad hoc signed and are not notarized by Apple. This repository currently publishes source code only.

## Requirements

- macOS 13 or newer
- Swift 5.8 or newer

## Develop

```bash
./scripts/test.sh
bash scripts/test-workspace.sh
```

`test.sh` runs the XCTest suite when full Xcode platform metadata is available. On a Command Line Tools-only machine, it runs the equivalent direct core harness instead.

`swift run mussol-feiner` is also available on machines with full Xcode platform metadata. Command Line Tools-only machines should use the app-bundle script below.

## Build the app bundle

```bash
./scripts/build-app.sh
```

The local build for the current Mac architecture is written to `dist/Mussol Feiner.app`.

To build a Universal 2 bundle:

```bash
MUSSOL_ARCHES="arm64 x86_64" ./scripts/build-app.sh
```

## Install locally

```bash
./scripts/install-app.sh
```

This installs the app at `/Applications/Mussol Feiner.app`.

## Data

Mussol Feiner stores its local state under:

```text
~/Library/Application Support/Mussol Feiner/
```

Exports are user-selected and never uploaded.

## Isolated UI checks

Launch the bundle with --data-file /absolute/path/test-data.json --workspace to inspect the workspace against disposable data. Test preferences are separate from normal app preferences. Never run start/stop tests against personal records.
