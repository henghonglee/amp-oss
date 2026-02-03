# Amp OSS

A lightweight, open-source macOS menu bar app that keeps your Mac awake. Inspired by the original Amphetamine app, this is a free and open-source alternative.

## Features

- **Indefinite Sessions** - Keep your Mac awake indefinitely
- **Timed Sessions** - Set specific durations (minutes or hours)
- **Until Time** - Keep awake until a specific time
- **While App Running** - Stay awake while a specific app is running
- **While Downloading** - Stay awake during active downloads
- **While Claude Code Running** - Stay awake while Claude Code CLI is running
- **Auto-Awake for Claude Code** - Automatically keep awake when Claude Code starts
- **Quick Settings** - Toggle display sleep and screen saver
- **Launch at Login** - Automatically start with your Mac

## Requirements

- macOS 12.0 (Monterey) or later
- Xcode 15+ or Swift 5.9+ toolchain

## Building

### Using Swift Package Manager

```bash
# Build the app
swift build -c release

# The binary will be at .build/release/amp-oss
```

### Using Make

```bash
# Build release version
make build

# Build and create .app bundle
make app

# Clean build artifacts
make clean
```

### Creating the App Bundle

To create a proper macOS .app bundle:

```bash
make app
```

This creates `amp-oss.app` that you can drag to your Applications folder.

## Installation

1. Build the app using the instructions above
2. Move `amp-oss.app` to your `/Applications` folder
3. Launch the app - it will appear in your menu bar
4. (Optional) Enable "Launch at Login" in settings

## Usage

Click the bolt icon in the menu bar to:

1. **Start a session** - Choose from various duration options
2. **End session** - Stop the current keep-awake session
3. **Quick Settings** - Toggle display sleep and screen saver options
4. **Settings** - Configure app behavior

### Session Types

| Type | Description |
|------|-------------|
| Indefinitely | Keeps Mac awake until manually ended |
| Minutes/Hours | Timed session that auto-ends |
| Until Time | Keeps awake until specified time |
| While App Running | Stays awake while selected app runs |
| While Downloading | Monitors download folders for active downloads |
| While Claude Code Running | Stays awake while Claude Code CLI is active |

### Auto-Awake for Claude Code

Enable "Auto-Awake While Claude Code Runs" in Quick Settings or Settings to automatically keep your Mac awake whenever Claude Code is detected. The app monitors for the `claude` process and will:

1. Automatically start a session when Claude Code launches
2. End the session when Claude Code exits
3. Prevent your Mac from sleeping during long AI processing tasks

## How It Works

The app uses macOS's `IOPMAssertionCreateWithName` API to create power assertions that prevent the system from sleeping. This is the same mechanism used by system apps and is safe and efficient.

## Privacy

This app:
- Does not collect any data
- Does not require network access
- Only monitors the Downloads folder for download detection
- All settings are stored locally in UserDefaults

## License

MIT License - see [LICENSE](LICENSE) file for details.

## Contributing

Contributions are welcome! Please feel free to submit pull requests or open issues.

## Credits

This is an open-source alternative inspired by [Amphetamine](https://apps.apple.com/app/amphetamine/id937984704) by William Gustafson.
