# lisp-macos-cleaner

[Русская версия](README.ru.md)

A disk cleaner for a developer Mac, written in Common Lisp. It started as an experiment: to try Lisp on a small but useful everyday tool. It uses no libraries; the interactive screen is written from scratch too.

## Requirements

- macOS
- [SBCL](https://www.sbcl.org), a Common Lisp implementation

If [Homebrew](https://brew.sh) is not installed yet, install it first and run the commands it prints under "Next steps":

```sh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

Then install SBCL:

```sh
brew install sbcl
```

## Usage

```sh
./cleaner                       # choose interactively
./cleaner scan                  # only show what can be removed
./cleaner clean rust flutter    # remove, with confirmation
./cleaner clean rust --days 30  # only builds untouched for 30 days
```

On the interactive screen:

| Key | Action |
|---|---|
| ↑ ↓ | move |
| Space | mark an item or a whole category |
| → ← | open or close a category |
| Enter | review the list and confirm removal |
| q, Esc | quit |

The screen appears once all sizes are counted, which can take about half a minute on a full disk.

## What it cleans

| Category | What is removed |
|---|---|
| `rust` | `target` directories, and cargo build directories moved to `~/.cache` |
| `flutter` | `build`, `.dart_tool`, `Pods`, `android/.gradle`, `android/app/.cxx` |
| `node` | `node_modules` |
| `java` | Java and Kotlin: Gradle `build`, `.gradle`, `.kotlin`, `.cxx`; Maven `target` |
| `cpp` | C and C++: CMake and Meson build directories with any name |
| `zig` | `.zig-cache`, `zig-cache`, `zig-out` |
| `nim` | `nimcache` |
| `python` | `__pycache__`, caches of pytest, mypy and ruff; `.venv` is never touched |
| `containers` | podman and docker: stopped containers and unused images older than 14 days, untagged images of any age; docker build cache |
| `models` | ollama and Hugging Face models, weight files in `~/Models` |
| `caches` | packages downloaded by npm, yarn, bun, uv, pip, Gradle, Maven, cargo, pub, Go and brew; Puppeteer browsers; caches of node-gyp, Go, Zig, Nim and ccache; Xcode DerivedData |
| `sdk` | versions of Flutter (fvm), Rust (rustup) and Node.js (nvm) that are neither default nor asked for by any project |
| `xcode` | simulator systems except the newest, simulators left without a system, device support files except those of the newest version |
| `android` | emulators not started for 30 days (with their data), system images without an emulator, old versions of platforms, sources, build-tools, NDK and CMake in `~/Library/Android/sdk` |
| `apps` | caches and logs of applications from 10 MB, except those of macOS itself |
| `browsers` | caches of Chrome, Brave, Firefox, Edge, Arc, Opera, Vivaldi and others; history, passwords and cookies are not touched |
| `trash` | the Trash |
| `files` | installers in Downloads older than 30 days (`dmg`, `pkg`, `iso`, `xip`), iPhone firmware, iPhone and iPad backups |

Projects are searched for in `~/Projects`; use `--root DIR` for another place. Without that directory everything else is still cleaned, but there is no telling which versions of Flutter, Rust, Node.js and Android SDK parts are needed: they are listed with a warning, remove them at your own risk. All options: `./cleaner --help`.

After cleaning, the first build takes longer and packages are downloaded again. Flutter projects need `flutter pub get` (and `pod install` for iOS), Node.js projects need `npm install`.

The Trash and iPhone backups are protected by macOS: to see them, give your terminal Full Disk Access in System Settings → Privacy & Security.

## Safety

- The newest version of every Xcode and Android component is kept, and so is any Android version mentioned in the build files of projects or installed Flutter versions.
- Xcode archives are never touched: they hold the symbols of released apps.
- Files are removed permanently, not moved to the Trash, and only after confirmation. `--yes` skips the question, except for `models`, `sdk`, `xcode`, `android`, `browsers` and `files`.
- Build directories containing files tracked by git are left alone, and so are container volumes and a Maven repository with artifacts installed from this machine.
- Caches and builds are skipped while the tool that uses them is running.
- Every directory is checked again right before removal.

To remove ollama models, start `ollama serve` first.

## Language

English and Russian. The language comes from `LC_ALL`, `LC_MESSAGES` or `LANG`, and from the macOS settings when the terminal sets none. Use `--lang en` or `--lang ru` to choose another:

```sh
./cleaner --lang en
```

To add a translation, copy [lib/english.lisp](lib/english.lisp), translate the strings, add the file to the list in [cleaner](cleaner) and select the table in [lib/main.lisp](lib/main.lisp).

## Layout

| File | Contents |
|---|---|
| [cleaner](cleaner) | entry point, loads `lib/` |
| [lib/categories.lisp](lib/categories.lisp) | the category list |
| [lib/items.lisp](lib/items.lisp) | search for projects, sizes and ages |
| [lib/builds.lisp](lib/builds.lisp) | build output in projects, by language |
| [lib/containers.lisp](lib/containers.lisp) | podman and docker |
| [lib/downloads.lisp](lib/downloads.lisp) | models and caches |
| [lib/toolchains.lisp](lib/toolchains.lisp) | versions of Flutter, Rust and Node.js |
| [lib/mac.lisp](lib/mac.lisp) | application caches, the Trash, installers, backups |
| [lib/platforms.lisp](lib/platforms.lisp) | Xcode and Android |
| [lib/removal.lisp](lib/removal.lisp) | report, checks and removal |
| [lib/banner.lisp](lib/banner.lisp) | name, version and year shown at start |
| [lib/screen.lisp](lib/screen.lisp) | interactive screen |
| [lib/main.lisp](lib/main.lisp) | command-line options |
| [lib/system.lisp](lib/system.lisp) | processes, files, sizes |
| [lib/messages.lisp](lib/messages.lisp), [english](lib/english.lisp), [russian](lib/russian.lisp) | interface texts |

## Tests

```sh
./test.sh
```

The tests use a temporary home directory and stand-ins for podman, docker, ollama and pgrep, so real files are not touched.

## License

[MIT](LICENSE)
