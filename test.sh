#!/bin/bash
# Runs the cleaner against a throwaway home directory; the real one is never touched.
set -euo pipefail

if [ $# -eq 0 ]; then
  "$0" categories & first=$!
  "$0" screen & second=$!
  code=0
  wait "$first" || code=1
  wait "$second" || code=1
  exit "$code"
fi

cleaner="$(cd "$(dirname "$0")" && pwd)/cleaner"
sandbox="$(mktemp -d)"
trap 'rm -rf "$sandbox"' EXIT
export HOME="$sandbox/home" LOG="$sandbox/log"
mkdir -p "$HOME/Projects" "$sandbox/bin"
export PATH="$sandbox/bin:$PATH"
export LANG=ru_RU.UTF-8
unset LC_ALL LC_MESSAGES
failures=0

check() { # description, command...
  local name="$1"; shift
  if "$@"; then echo "ok    $name"; else echo "FAIL  $name"; failures=$((failures + 1)); fi
}
gone() { [ ! -e "$1" ]; }
kept() { [ -e "$1" ]; }
has() { grep -qF -- "$1" <<<"$output"; }
lacks() { ! has "$1"; }
logged() { grep -qxF -- "$1" "$LOG"; }
status() { [ "$code" -eq "$1" ]; }
repeat() { local i; for ((i = 0; i < $1; i++)); do printf "%s" "$2"; done; }
clean() { code=0; output="$("$cleaner" "$@" 2>&1 <<<"${answers:-}")" || code=$?; }

# Fake tools: record removals, report a running program only when BUSY is set.
cat > "$sandbox/bin/pgrep" <<'STUB'
#!/bin/bash
[ -n "${BUSY:-}" ]
STUB
cat > "$sandbox/bin/podman" <<'STUB'
#!/bin/bash
case "$*" in
  ps*) echo "c1|old-db|postgres:16" ;;
  images*until=*) echo "i1|69.1 MB|docker.io/library/nginx:1" ;;
  images*dangling*) echo "i2|1.5 GB|<none>:<none>" ;;
  *) echo "podman $*" >> "$LOG" ;;
esac
STUB
cat > "$sandbox/bin/docker" <<'STUB'
#!/bin/bash
now="$(date -u '+%Y-%m-%d %H:%M:%S +0000 UTC')" old="2020-01-01 00:00:00 +0000 UTC"
case "$*" in
  --version) echo "Docker version 29.0.0" ;;
  ps*) echo "d1|old-web|web:1|exited|$old"
       echo "d2|new-web|web:1|exited|$now"
       echo "d3|live|live:1|running|$old" ;;
  inspect*) printf '%s\n' sha256:web sha256:web sha256:live ;;
  "image ls"*) echo "sha256:web|10MB|web:1|$old"
       echo "sha256:live|10MB|live:1|$old"
       echo "sha256:stale|1.5GB|stale:1|$old"
       echo "sha256:fresh|10MB|fresh:1|$now"
       echo "sha256:none|8.3kB|<none>:<none>|$now" ;;
  "system df"*) echo "Images|1GB (50%)"; echo "Build Cache|2GB" ;;
  *) echo "docker $*" >> "$LOG" ;;
esac
STUB
# Keeps the search for Flutter away from the real installation.
printf '#!/bin/bash\n' > "$sandbox/bin/flutter"
cat > "$sandbox/bin/rustup" <<'STUB'
#!/bin/bash
case "$*" in
  "override list") echo "no overrides" ;;
  "toolchain list")
    echo "stable-aarch64-apple-darwin (active, default)"
    printf '%s-aarch64-apple-darwin\n' nightly nightly-2025-06-12 1.85 1.70 ;;
  *) echo "rustup $*" >> "$LOG" ;;
esac
STUB
cat > "$sandbox/bin/xcode-select" <<'STUB'
#!/bin/bash
echo /Applications/Xcode.app
STUB
cat > "$sandbox/bin/xcrun" <<'STUB'
#!/bin/bash
runtime() { # id, platform, version, deletable
  cat <<JSON
  "$1" : {
    "deletable" : $4,
    "identifier" : "$1",
    "lastUsedAt" : "2026-01-01T00:00:00Z",
    "platformIdentifier" : "com.apple.platform",
    "runtimeIdentifier" : "com.apple.CoreSimulator.SimRuntime.$2-${3/./-}",
    "sizeBytes" : 1073741824,
    "supportedArchitectures" : [
      "arm64"
    ],
    "version" : "$3"
  },
JSON
}
case "$*" in
  "simctl runtime list -j")
    echo "{"
    runtime R-IOS-9 iOS 9.3 true
    runtime R-IOS-26 iOS 26.5 true
    runtime R-IOS-LOCKED iOS 8.0 false
    runtime R-TV-18 tvOS 18.0 true
    echo "}" ;;
  "simctl list devices unavailable")
    echo "== Devices =="
    echo "-- Unavailable: com.apple.CoreSimulator.SimRuntime.iOS-15-0 --"
    echo "    iPad Pro (M5) (11111111-2222-3333-4444-555555555555) (Shutdown) (unavailable)" ;;
  *) echo "xcrun $*" >> "$LOG" ;;
esac
STUB
cat > "$sandbox/bin/ollama" <<'STUB'
#!/bin/bash
echo "ollama $*" >> "$LOG"
STUB
chmod +x "$sandbox"/bin/*
touch "$LOG"

rust_project() {
  mkdir -p "$1/src" "$1/target/debug"
  touch "$1/Cargo.toml" "$1/src/main.rs" "$1/target/.rustc_info.json"
}
P="$HOME/Projects"

if [ "$1" = categories ]; then

rust_project "$P/app"
rust_project "$P/with space"
rust_project "$P/tracked"
git -C "$P/tracked" init -q
git -C "$P/tracked" add -f target/.rustc_info.json
rust_project "$P/old"
find "$P/old/target" -exec touch -t 202001010000 {} +
mkdir -p "$P/not-cargo/target" "$P/unmarked/target" "$sandbox/outside"
touch "$P/unmarked/Cargo.toml" "$sandbox/outside/.rustc_info.json"
mkdir "$P/linked" && touch "$P/linked/Cargo.toml"
ln -s "$sandbox/outside" "$P/linked/target"
mkdir -p "$HOME/.cache/moved-build" "$HOME/.cache/other"
touch "$HOME/.cache/moved-build/.rustc_info.json"

mkdir -p "$P/mobile/build" "$P/mobile/.dart_tool" "$P/mobile/lib" "$P/web/build"
touch "$P/mobile/pubspec.yaml"
echo '{ "flutter": "3.1.0" }' > "$P/mobile/.fvmrc"
mkdir -p "$HOME/fvm/versions/3.1.0" "$HOME/fvm/versions/3.2.0"

mkdir -p "$HOME/.npm/_cacache" "$HOME/Models"
echo token > "$HOME/.npm/keep"
mkfile -n 60m "$HOME/Models/a.gguf"
mkfile -n 60m "$HOME/Models/b.gguf"
manifests="$HOME/.ollama/models/manifests/registry.ollama.ai"
mkdir -p "$manifests/library/qwen" "$manifests/someone/tiny"
echo '{"layers":[{"size":1048576},{"size":1048576}]}' > "$manifests/library/qwen/7b"
echo '{"layers":[{"size":10}]}' > "$manifests/someone/tiny/latest"

# Both languages must have the same messages taking the same arguments.
cat > "$sandbox/shape.lisp" <<LISP
(defpackage :cleaner (:use :cl))
(in-package :cleaner)
(load "$(dirname "$cleaner")/lib/english.lisp")
(load "$(dirname "$cleaner")/lib/russian.lisp")
LISP
cat >> "$sandbox/shape.lisp" <<'LISP'
(flet ((shape (messages)
         (loop for (key text) on messages by #'cddr
               collect (cons key (if (listp text)
                                     (length text)
                                     (loop for (mark next) on (coerce text 'list)
                                           count (and (eql mark #\~)
                                                      (find next "ad@0123456789"))))))))
  (sb-ext:exit :code (if (equal (shape *english*) (shape *russian*)) 0 1)))
LISP
check "translations match" sbcl --script "$sandbox/shape.lisp"
LANG=en_US.UTF-8 clean scan
check "English report" has "Can be freed"
check "English sizes" has "2.0 MB       0 d  ollama qwen:7b"
LC_ALL=ru_RU.UTF-8 LANG=en_US.UTF-8 clean --help
check "LC_ALL wins over LANG" has "Использование"
clean --lang en --help
check "--lang wins over the environment" has "Usage"
LANG=en_US.UTF-8 clean scan trash --lang ru
check "--lang works after a command" has "Корзина"
clean --lang xx; check "unknown --lang is an error" status 2
clean --lang; check "--lang needs a value" status 2
LANG=de_DE.UTF-8 clean --help
check "other languages fall back to English" has "Usage"

ln -s "$cleaner" "$sandbox/bin/linked-cleaner"
check "works through a symlink" "$sandbox/bin/linked-cleaner" --help

clean scan
check "report succeeds" status 0
check "report deletes nothing" kept "$P/app/target"
check "report lists moved cargo output" has "~/.cache/moved-build"
check "report skips unmarked target" lacks "~/Projects/unmarked/target"
check "report skips symlinked target" lacks "~/Projects/linked/target"
check "report skips git-tracked output" lacks "~/Projects/tracked/target"
check "ollama size is the sum of layers" has "2.0 МБ     0 дн.  ollama qwen:7b"
check "podman sizes are parsed" has "1.4 ГБ            podman: образ i2"

clean; check "piped run without arguments prints the report" has "Всего можно освободить"
clean rust; check "categories alone print the report" lacks "[flutter]"
clean clean; check "clean needs a category" status 2
clean bogus; check "unknown argument is an error" status 2
clean --days x; check "bad --days is an error" status 2
clean --root /nope; check "missing root is an error" status 2
clean --help; check "help succeeds" status 0
clean --version
check "--version succeeds" status 0
check "--version prints only the name and version" [ "$output" = "LISP-MACOS-CLEANER v1.0.0" ]

answers=n clean clean rust; check "answering no keeps files" kept "$P/app/target"
clean clean rust; check "empty answer keeps files" kept "$P/app/target"
BUSY=1 clean clean rust --yes
check "running cargo blocks removal" kept "$P/app/target"
check "skipping is reported in the exit code" status 1

clean clean rust --yes --days 30
check "--days removes old output" gone "$P/old/target"
check "--days keeps fresh output" kept "$P/app/target"

answers=y clean clean rust
check "rust clean succeeds" status 0
check "target removed" gone "$P/app/target"
check "target removed in a path with a space" gone "$P/with space/target"
check "moved cargo output removed" gone "$HOME/.cache/moved-build"
check "sources kept" kept "$P/app/src/main.rs"
check "git-tracked target kept" kept "$P/tracked/target"
check "target outside cargo kept" kept "$P/not-cargo/target"
check "unmarked target kept" kept "$P/unmarked/target"
check "symlink destination kept" kept "$sandbox/outside/.rustc_info.json"
check "other cache kept" kept "$HOME/.cache/other"
check "other categories untouched" kept "$P/mobile/build"

clean clean flutter --yes
check "flutter build removed" gone "$P/mobile/build"
check ".dart_tool removed" gone "$P/mobile/.dart_tool"
check "flutter sources kept" kept "$P/mobile/lib"
check "non-flutter build kept" kept "$P/web/build"

# Other languages.
mkdir -p "$P/js/node_modules/dep/node_modules" "$P/gradle/app/build" "$P/gradle/.gradle" \
  "$P/maven/target" "$P/cmake/out/_deps/sub" "$P/insource" "$P/meson/out/meson-private" \
  "$P/z/.zig-cache" "$P/z/zig-out" "$P/n/nimcache" "$P/py/__pycache__" "$P/py/.pytest_cache" \
  "$P/py/.venv/lib/__pycache__" "$P/mobile/ios/Pods" "$P/mobile/android/.gradle" \
  "$P/mobile/android/app/build" "$P/nojs/node_modules"
touch "$P/js/package.json" "$P/js/node_modules/dep/package.json" "$P/gradle/settings.gradle" \
  "$P/gradle/app/build.gradle.kts" "$P/maven/pom.xml" "$P/cmake/CMakeLists.txt" \
  "$P/cmake/out/CMakeCache.txt" "$P/cmake/out/_deps/sub/CMakeCache.txt" \
  "$P/insource/CMakeCache.txt" "$P/insource/CMakeLists.txt" "$P/z/build.zig" \
  "$P/mobile/android/settings.gradle" "$P/mobile/android/app/build.gradle"
clean scan cpp
check "nested CMake builds are listed once" lacks "_deps"
clean clean java --yes
check "gradle module build removed" gone "$P/gradle/app/build"
check "gradle project cache removed" gone "$P/gradle/.gradle"
check "maven target removed" gone "$P/maven/target"
check "flutter android left to the flutter category" kept "$P/mobile/android/.gradle"
clean clean flutter node cpp zig nim python --yes
check "all languages cleaned" status 0
check "Pods removed" gone "$P/mobile/ios/Pods"
check "flutter .gradle removed" gone "$P/mobile/android/.gradle"
check "node_modules removed" gone "$P/js/node_modules"
check "node_modules without package.json kept" kept "$P/nojs/node_modules"
check "cmake build removed" gone "$P/cmake/out"
check "cmake sources kept" kept "$P/cmake/CMakeLists.txt"
check "in-source cmake build kept" kept "$P/insource/CMakeCache.txt"
check "meson build removed" gone "$P/meson/out"
check "zig output removed" gone "$P/z/zig-out"
check "zig cache removed" gone "$P/z/.zig-cache"
check "nimcache removed" gone "$P/n/nimcache"
check "__pycache__ removed" gone "$P/py/__pycache__"
check ".venv kept" kept "$P/py/.venv/lib/__pycache__"

mkdir -p "$HOME/go/pkg/mod/lib@v1" "$HOME/.m2/repository/mine"
touch "$HOME/go/pkg/mod/lib@v1/a.go" "$HOME/.m2/repository/mine/maven-metadata-local.xml"
chmod -R a-w "$HOME/go/pkg/mod/lib@v1"
clean clean caches --yes
check "read-only go modules removed" gone "$HOME/go/pkg/mod"
check "maven repository with local artifacts kept" kept "$HOME/.m2/repository/mine"
check "npm cache removed" gone "$HOME/.npm/_cacache"
check "rest of .npm kept" kept "$HOME/.npm/keep"

clean clean containers --yes
check "container removed" logged "podman rm c1"
check "old image removed by name" logged "podman rmi docker.io/library/nginx:1"
check "untagged image removed by id" logged "podman rmi i2"
check "old docker container removed" logged "docker rm d1"
check "unused old docker image removed" logged "docker rmi stale:1"
check "untagged docker image removed" logged "docker rmi sha256:none"
check "nothing else removed from docker" [ "$(grep -c '^docker' "$LOG")" -eq 4 ]
check "docker build cache removed" logged "docker builder prune --all --force"
check "docker sizes are parsed" has "1.4 ГБ            docker: образ stale:1"

clean clean models sdk --yes
check "--yes does not remove models" kept "$HOME/Models/a.gguf"
check "--yes does not remove sdk" kept "$HOME/fvm/versions/3.2.0"
answers=$'y\ny\ny\ny' clean clean models
check "model file removed" gone "$HOME/Models/a.gguf"
check "ollama library model removed" logged "ollama rm qwen:7b"
check "ollama user model removed" logged "ollama rm someone/tiny:latest"
answers=y clean clean sdk
check "unused flutter removed" gone "$HOME/fvm/versions/3.2.0"
check "used flutter kept" kept "$HOME/fvm/versions/3.1.0"

# Xcode and Android.
support="$HOME/Library/Developer/Xcode/iOS DeviceSupport"
devices="$HOME/Library/Developer/CoreSimulator/Devices"
sdk="$HOME/Library/Android/sdk"
mkdir -p "$support/iPhone18,2 9.3.1 (13E238)" "$support/iPhone12,1 27.2 (24B1)" \
  "$devices/11111111-2222-3333-4444-555555555555" \
  "$sdk"/platforms/android-{33,34,35,36,37.0} "$sdk"/ndk/{9.1.1,27.0.1,28.0.1,30.0.1} \
  "$sdk"/system-images/android-{35,36}/google/arm64 "$HOME"/.android/avd/{old,new}.avd \
  "$HOME/fvm/versions/3.1.0/packages/flutter_tools/gradle"
printf '%s\n' 'compileSdkVersion 33 // 134' 'version = "0.4.34"' > "$P/mobile/android/app/build.gradle"
echo 'compileSdk = 36; ndkVersion = "27.0.1"' \
  > "$HOME/fvm/versions/3.1.0/packages/flutter_tools/gradle/flutter.kt"
echo "image.sysdir.1=system-images/android-36/google/arm64/" > "$HOME/.android/avd/new.avd/config.ini"
touch "$HOME"/.android/avd/{old,new}.ini
touch -t 202001010000 "$HOME/.android/avd/old.avd"
clean clean xcode android --yes
check "--yes does not remove xcode parts" kept "$support/iPhone18,2 9.3.1 (13E238)"
check "--yes does not remove emulators" kept "$HOME/.android/avd/old.avd"
answers="$(repeat 20 $'y\n')" clean clean xcode
check "xcode clean succeeds" status 0
check "old device support removed" gone "$support/iPhone18,2 9.3.1 (13E238)"
check "newest device support kept" kept "$support/iPhone12,1 27.2 (24B1)"
check "old simulator system removed" logged "xcrun simctl runtime delete R-IOS-9"
check "orphan simulator removed" logged "xcrun simctl delete 11111111-2222-3333-4444-555555555555"
check "nothing else removed from xcode" [ "$(grep -c '^xcrun' "$LOG")" -eq 2 ]
check "simulator is named" has "симулятор iPad Pro (M5),"
answers="$(repeat 20 $'y\n')" clean clean android
check "android clean succeeds" status 0
check "unused emulator removed" gone "$HOME/.android/avd/old.avd"
check "its description removed" gone "$HOME/.android/avd/old.ini"
check "recent emulator kept" kept "$HOME/.android/avd/new.avd"
check "system image without emulator removed" gone "$sdk/system-images/android-35/google/arm64"
check "system image in use kept" kept "$sdk/system-images/android-36/google/arm64"
check "platforms used or newest kept" [ "$(cd "$sdk/platforms" && echo * )" = "android-33 android-36 android-37.0" ]
check "ndk used or newest kept" [ "$(cd "$sdk/ndk" && echo *)" = "27.0.1 30.0.1" ]

# Versions of Rust and Node.js.
mkdir -p "$HOME"/.rustup/toolchains/{stable,nightly,nightly-2025-06-12,1.85,1.70}-aarch64-apple-darwin \
  "$HOME"/.nvm/versions/node/{v16.20.2,v18.20.4,v20.1.0,v22.3.0,v23.2.0} "$HOME/.nvm/alias"
echo 23.2.0 > "$HOME/.nvm/alias/default"
echo 22 > "$P/js/.nvmrc"
echo '{ "engines": { "node": ">=18.0" } }' > "$P/js/package.json"
echo 'channel = "1.85"' > "$P/app/rust-toolchain.toml"
echo 'cargo +nightly-2025-06-12 fmt' > "$P/app/check.sh"
answers="$(repeat 20 $'y\n')" clean clean sdk
check "unused nightly removed" logged "rustup toolchain uninstall nightly-aarch64-apple-darwin"
check "unused rust version removed" logged "rustup toolchain uninstall 1.70-aarch64-apple-darwin"
check "rust versions in use kept" [ "$(grep -c '^rustup' "$LOG")" -eq 2 ]
check "node versions in use kept" [ "$(cd "$HOME/.nvm/versions/node" && echo * )" = "v18.20.4 v22.3.0 v23.2.0" ]
echo 'lts/*' > "$P/js/.nvmrc"
mkdir "$HOME/.nvm/versions/node/v16.20.2"
answers="$(repeat 20 $'y\n')" clean clean sdk
check "node kept when a project asks for lts" kept "$HOME/.nvm/versions/node/v16.20.2"

# No ~/Projects.
bare="$sandbox/bare"
mkdir -p "$bare/.Trash/folder" "$bare/fvm/versions/3.2.0" "$bare/Library/Android/sdk/ndk"/{9.1.1,30.0.1} \
  "$bare/.nvm/versions/node"/{v16.20.2,v23.2.0} "$bare/.nvm/alias"
echo 23.2.0 > "$bare/.nvm/alias/default"
HOME="$bare" clean scan
check "report works without ~/Projects" status 0
check "missing ~/Projects is reported" has "нет ~/Projects"
check "unchecked versions come with a warning" has "на свой риск"
HOME="$bare" clean clean sdk android --yes
check "--yes does not remove unchecked versions" kept "$bare/fvm/versions/3.2.0"
answers="$(repeat 20 $'y\n')" HOME="$bare" clean clean sdk android trash
check "clean works without ~/Projects" status 0
check "Trash emptied without ~/Projects" gone "$bare/.Trash/folder"
check "chosen flutter removed without ~/Projects" gone "$bare/fvm/versions/3.2.0"
check "chosen node removed without ~/Projects" gone "$bare/.nvm/versions/node/v16.20.2"
check "default node kept without ~/Projects" kept "$bare/.nvm/versions/node/v23.2.0"
check "chosen ndk removed without ~/Projects" gone "$bare/Library/Android/sdk/ndk/9.1.1"
check "newest ndk kept without ~/Projects" kept "$bare/Library/Android/sdk/ndk/30.0.1"

# Any Mac.
mkdir -p "$HOME/Library/Caches/Google/Chrome" "$HOME/Library/Caches/Google/Studio" \
  "$HOME/Library/Application Support/Google/Chrome/Default"
touch "$HOME/Library/Application Support/Google/Chrome/Default/History"
mkdir -p "$HOME"/Library/Caches/{big.app,small.app,com.apple.x,open.app,Homebrew} "$HOME/Library/Logs/app" \
  "$HOME/.Trash/folder" "$HOME/Downloads" "$HOME/Library/Application Support/MobileSync/Backup/0001"
for d in Caches/big.app Caches/com.apple.x Caches/open.app Caches/Homebrew \
  Caches/Google/Chrome Caches/Google/Studio Logs/app; do
  dd if=/dev/zero of="$HOME/Library/$d/data" bs=1m count=11 2>/dev/null
done
touch "$HOME/.Trash/a file" "$HOME/Downloads/new.dmg" "$HOME/Downloads/old.txt"
touch -t 202001010000 "$HOME/Downloads/old.dmg" "$HOME/Downloads/old.txt"
exec 9< "$HOME/Library/Caches/open.app/data"
clean clean apps browsers trash files --yes
exec 9<&-
check "application cache removed" gone "$HOME/Library/Caches/big.app"
check "neighbour of a browser cache removed" gone "$HOME/Library/Caches/Google/Studio"
check "--yes does not remove browser caches" kept "$HOME/Library/Caches/Google/Chrome"
check "application log removed" gone "$HOME/Library/Logs/app"
check "small cache kept" kept "$HOME/Library/Caches/small.app"
check "macOS cache kept" kept "$HOME/Library/Caches/com.apple.x"
check "cache with open files kept" kept "$HOME/Library/Caches/open.app"
check "caches of other categories kept" kept "$HOME/Library/Caches/Homebrew"
check "Trash emptied" gone "$HOME/.Trash/a file"
check "--yes does not remove backups" kept "$HOME/Library/Application Support/MobileSync/Backup/0001"
check "--yes does not remove installers" kept "$HOME/Downloads/old.dmg"
answers=y clean clean browsers
check "browser cache removed" gone "$HOME/Library/Caches/Google/Chrome"
check "browser history kept" kept "$HOME/Library/Application Support/Google/Chrome/Default/History"
answers="$(repeat 20 $'y\n')" clean clean files
check "old installer removed" gone "$HOME/Downloads/old.dmg"
check "new installer kept" kept "$HOME/Downloads/new.dmg"
check "other downloads kept" kept "$HOME/Downloads/old.txt"
check "backup removed" gone "$HOME/Library/Application Support/MobileSync/Backup/0001"

else

# Interactive screen, driven through a pseudo-terminal.
screen() { # keys and answers as expect commands
  code=0
  output="$(expect -c "
    set timeout 20
    set stty_init {${size:-rows 30 columns 100}}
    spawn -noecho {$cleaner}
    # After spawn, or expect would watch its own input instead of the screen.
    expect_after {
      timeout { exit 99 }
    }
    expect {q выход}
    $1
    expect eof
    exit [lindex [wait] 3]")" || code=$?
}
down='\033\[B' right='\033\[C'
rust_project "$P/one"
rust_project "$P/two"
mkdir -p "$HOME/fvm/versions/4.1.0" "$HOME/fvm/versions/4.2.0"
mkdir -p "$HOME/Models" "$HOME/fvm/versions/3.1.0" "$P/mobile"
echo '{ "flutter": "3.1.0" }' > "$P/mobile/.fvmrc"
mkfile -n 60m "$HOME/Models/c.gguf"

screen 'send q'
check "q leaves the screen" status 0
check "short banner is shown in a usual window" has "███████╗██║ ╚═╝ ██║╚██████╗"
check "version and year are shown" has "v1.0.0  2026"
check "q deletes nothing" kept "$P/one/target"
size="rows 30 columns 142" screen 'send q'
check "full banner is shown on one line in a wide window" has "██║     ██║███████╗██████╔╝█████╗██╔████╔██║███████║██║     ██║   ██║███████╗ █████╗██║     ██║     █████╗  ███████║██╔██╗ ██║█████╗  ██████╔╝"
size="rows 30 columns 141" screen 'send q'
check "short banner is shown when the full one does not fit" has "███████╗██║ ╚═╝ ██║╚██████╗"
screen 'send "\003"'
check "Ctrl-C leaves the screen" status 0
burst="$(repeat 50 "$down")"
screen "send \"$burst \"; expect {по одной}; send q"
check "a burst of arrow keys is not taken for Esc" status 0
screen 'send "\033"'
check "Esc leaves the screen" status 0
screen 'send "\r"; expect {Ничего не отмечено}; send q'
check "Enter without marks deletes nothing" status 0
screen "send \"$(repeat 9 "$down") \"; expect {по одной}; send \"\r\"; expect {Ничего не отмечено}; send q"
check "models cannot be marked all at once" status 0

screen 'send " "; expect {Выбрано: 2}; send "\r"; expect {y/N}; send "n\r"
  expect {Выбрано: 2}; send q'
check "declining returns with marks intact" status 0
check "declining deletes nothing" kept "$P/one/target"

screen "send \"$right$down \"; expect {Выбрано: 1}; send \"\r\"; expect {y/N}; send \"y\r\""
check "marking one item succeeds" status 0
left=0; for d in one two; do [ ! -e "$P/$d/target" ] || left=$((left + 1)); done
check "only the marked item is removed" [ "$left" -eq 1 ]

screen "send \"$(repeat 11 "$down") \"; expect {Выбрано: 2}; send \"\r\"; expect {y/N}; send \"y\r\""
check "all unused flutter versions removed at once" gone "$HOME/fvm/versions/4.1.0"
check "second flutter version removed too" gone "$HOME/fvm/versions/4.2.0"
check "used flutter version still kept" kept "$HOME/fvm/versions/3.1.0"

fi

echo
if [ "$failures" -eq 0 ]; then echo "$1: all passed"; else echo "$1: $failures failed"; exit 1; fi
