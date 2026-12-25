;;;; English messages. The key set must match the other translations.

(in-package :cleaner)

(defparameter *english*
  '(:units ("B" "KB" "MB" "GB" "TB")
    :usage "Usage:
  cleaner [options]                      choose interactively
  cleaner scan [categories] [options]    show what can be removed (removes nothing)
  cleaner clean categories [options]     remove, with confirmation

Categories:
  rust        target directories and build caches moved to ~~/.cache
  flutter     build, .dart_tool, Pods and android/.gradle directories
  node        node_modules directories
  java        Java and Kotlin: build, .gradle, .kotlin, .cxx, Maven target
  cpp         C and C++: CMake and Meson build directories
  zig         .zig-cache and zig-out
  nim         nimcache
  python      __pycache__ and caches of pytest, mypy, ruff (.venv is never touched)
  containers  stopped containers and old images of podman and docker (volumes are never touched)
  models      ollama and Hugging Face models, weight files in ~~/Models - one by one
  caches      downloaded packages and compiler caches: npm, gradle, cargo, go, pip, brew etc.
  sdk         versions of Flutter, Rust and Node.js that no project needs - one by one
  xcode       old simulators and debug files of past iOS versions - one by one
  android     emulators not started for 30 days, unneeded SDK and NDK versions - one by one
  apps        caches and logs of applications, from 10 MB
  browsers    browser caches, not history, passwords or logins - one by one
  trash       the Trash
  files       old installers in Downloads, iPhone firmware and backups - one by one

Options:
  --days N    only what has not changed for N days (default 14 for containers, 30 for emulators and installers)
  --root DIR  where to look for projects (default ~~/Projects, repeatable)
  --yes       do not ask (for clean); has no effect on models, sdk, xcode, android, browsers, files
  --lang CODE language: en or ru (default from the terminal or macOS)
  --version   name and version
  --help      this help"
    :rust "Rust builds"
    :flutter "Flutter builds"
    :node "Node.js: node_modules"
    :java "Java and Kotlin builds"
    :cpp "C and C++ builds"
    :zig "Zig builds"
    :nim "Nim builds"
    :python "Python caches"
    :containers "Containers"
    :models "AI models"
    :caches "Caches (downloaded again on demand)"
    :sdk "Unused versions of Flutter, Rust, Node.js"
    :xcode "Xcode: old versions"
    :android "Android: emulators and old SDKs"
    :runtime "simulator system ~a ~a"
    :simulator "simulator ~a, its system is removed"
    :emulator "emulator ~a"
    :apps "Applications: caches and logs"
    :browsers "Browsers: cache only"
    :trash "Trash"
    :files "Installers and iPhone backups"
    :backup "iPhone or iPad backup ~a"
    :build-cache "~a: build cache"
    :no-access "  no access to ~a: give the terminal Full Disk Access in macOS settings~%"
    :container "~a: container ~a (~a)"
    :image "~a: image ~a"
    :row "  ~8@a  ~8@a  ~a~%"
    :days "~d d"
    :subtotal "  ~8@a  total~%"
    :shared-layers "            images share layers, less will be freed~%"
    :unchecked "            projects were not checked: some of these may be needed, remove at your own risk~%"
    :total "~%Can be freed: ~a. To remove: cleaner clean <categories>~%"
    :nothing "  nothing found~%"
    :scanning "Searching…~%"
    :no-projects "  no ~~/Projects: projects are not searched, name their directory with --root DIR~%"
    :confirm-all "Remove everything listed? [y/N] "
    :confirm-one "Remove ~a (~a)? [y/N] "
    :deleted "  removed: ~a~%"
    :busy "  skipped, in use right now: ~a~%"
    :changed "  skipped, changed since the search: ~a~%"
    :failed "  failed: ~a~%    ~a~%"
    :ollama-hint "ollama must be running: ollama serve"
    :podman-hint "  Disk space returns after: podman machine ssh sudo fstrim -a~%"
    :engine-down "  ~a does not respond: ~a~%"
    :freed "~%Free disk space: was ~a, now ~a~%"
    :need-category "Name what to clean: rust flutter node java cpp zig nim python containers models caches sdk xcode android apps browsers trash files"
    :unknown "Unknown argument: ~a"
    :bad-days "--days: a whole number from 0 is required"
    :bad-lang "--lang: one of these is required: ~{~a~^, ~}"
    :no-value "~a: a value is required"
    :bad-root "No such directory: ~a"
    :interrupted "~%Interrupted~%"
    :searching "  ~a…~%"
    :title " Disk cleaner   free ~a"
    :selected " Selected: ~d, ~a"
    :keys " ↑↓ move  space mark  →← open/close  Enter remove  q quit"
    :only-one-by-one " Mark these one by one: open the list with →"
    :nothing-selected " Nothing is marked"
    :to-delete "Will be removed:~%"))
