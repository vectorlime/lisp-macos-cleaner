# lisp-macos-cleaner

[English version](README.md)

Очистка диска на Mac разработчика, написанная на Common Lisp. Проект начался как эксперимент: попробовать Lisp на небольшой, но полезной в быту утилите. Сторонних библиотек нет, интерактивный экран тоже написан с нуля.

## Что нужно

- macOS
- [SBCL](https://www.sbcl.org), реализация Common Lisp

Если [Homebrew](https://brew.sh) ещё не установлен, сначала поставьте его и выполните команды, которые он покажет в разделе «Next steps»:

```sh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

Затем установите SBCL:

```sh
brew install sbcl
```

## Запуск

```sh
./cleaner                       # интерактивный выбор
./cleaner scan                  # только показать, что можно удалить
./cleaner clean rust flutter    # удалить, с подтверждением
./cleaner clean rust --days 30  # только сборки, которые не менялись 30 дней
```

На интерактивном экране:

| Клавиша | Действие |
|---|---|
| ↑ ↓ | ходить по списку |
| Пробел | отметить строку или всю категорию |
| → ← | раскрыть или свернуть категорию |
| Enter | посмотреть итоговый список и подтвердить удаление |
| q, Esc | выйти |

Экран появляется, когда посчитаны все размеры. На заполненном диске это может занять около полуминуты.

## Что чистит

| Категория | Что удаляется |
|---|---|
| `rust` | папки `target` и сборки cargo, вынесенные в `~/.cache` |
| `flutter` | `build`, `.dart_tool`, `Pods`, `android/.gradle`, `android/app/.cxx` |
| `node` | `node_modules` |
| `java` | Java и Kotlin: `build`, `.gradle`, `.kotlin`, `.cxx` от Gradle; `target` от Maven |
| `cpp` | C и C++: папки сборки CMake и Meson с любым именем |
| `zig` | `.zig-cache`, `zig-cache`, `zig-out` |
| `nim` | `nimcache` |
| `python` | `__pycache__`, кэши pytest, mypy и ruff; `.venv` не удаляется |
| `containers` | podman и docker: остановленные контейнеры и неиспользуемые образы старше 14 дней, образы без имени любого возраста; кэш сборки docker |
| `models` | модели ollama и Hugging Face, файлы весов в `~/Models` |
| `caches` | пакеты, скачанные npm, yarn, bun, uv, pip, Gradle, Maven, cargo, pub, Go и brew; браузеры Puppeteer; кэши node-gyp, Go, Zig, Nim и ccache; DerivedData от Xcode |
| `sdk` | версии Flutter (fvm), Rust (rustup) и Node.js (nvm), которые не стоят по умолчанию и не нужны ни одному проекту |
| `xcode` | системы симуляторов, кроме самой новой; симуляторы, у которых система уже удалена; файлы отладки устройств, кроме самой новой версии |
| `android` | эмуляторы, которые не запускали 30 дней (вместе с их данными); образы систем без эмулятора; старые версии platforms, sources, build-tools, NDK и CMake в `~/Library/Android/sdk` |
| `apps` | кэши и логи программ от 10 МБ, кроме самой macOS |
| `browsers` | кэш Chrome, Brave, Firefox, Edge, Arc, Opera, Vivaldi и других; история, пароли и cookie остаются |
| `trash` | Корзина |
| `files` | установщики в «Загрузках» старше 30 дней (`dmg`, `pkg`, `iso`, `xip`), прошивки iPhone, резервные копии iPhone и iPad |

Проекты ищутся в `~/Projects`, другое место задаётся через `--root DIR`. Если такой папки нет, остальное чистится как обычно, но неизвестно, какие версии Flutter, Rust, Node.js и части Android SDK нужны: они показываются с предупреждением, удаляйте их на свой риск. Все параметры: `./cleaner --help`.

После чистки первая сборка идёт дольше, а пакеты скачиваются заново. Flutter-проектам понадобится `flutter pub get` (для iOS ещё `pod install`), проектам на Node.js — `npm install`.

Корзину и резервные копии iPhone защищает macOS: чтобы их увидеть, дайте терминалу «Полный доступ к диску» в разделе «Конфиденциальность и безопасность» Системных настроек.

## Безопасность

- Самая новая версия каждого компонента Xcode и Android остаётся. Остаётся и любая версия Android, которая упомянута в файлах сборки проектов или установленных версий Flutter.
- Архивы Xcode не удаляются: в них символы выпущенных приложений.
- Файлы удаляются насовсем, мимо Корзины, и только после подтверждения. `--yes` отключает вопрос, но не для `models`, `sdk`, `xcode`, `android`, `browsers` и `files`.
- Папки сборки, в которых есть файлы под git, не удаляются. Тома контейнеров и репозиторий Maven, в котором есть собранные на этой машине пакеты, тоже.
- Кэши и сборки пропускаются, пока работает программа, которая их использует.
- Каждая папка проверяется ещё раз прямо перед удалением.

Чтобы удалить модели ollama, сначала запустите `ollama serve`.

## Язык

Русский и английский. Язык берётся из `LC_ALL`, `LC_MESSAGES` или `LANG`, а если терминал их не задаёт, то из настроек macOS. Другой язык задаётся через `--lang en` или `--lang ru`:

```sh
./cleaner --lang ru
```

Чтобы добавить перевод, скопируйте [lib/english.lisp](lib/english.lisp), переведите строки, добавьте файл в список в [cleaner](cleaner) и подключите таблицу в [lib/main.lisp](lib/main.lisp).

## Устройство

| Файл | Что в нём |
|---|---|
| [cleaner](cleaner) | точка входа, загружает `lib/` |
| [lib/categories.lisp](lib/categories.lisp) | список категорий |
| [lib/items.lisp](lib/items.lisp) | поиск проектов, размеры и возраст |
| [lib/builds.lisp](lib/builds.lisp) | сборки в проектах, по языкам |
| [lib/containers.lisp](lib/containers.lisp) | podman и docker |
| [lib/downloads.lisp](lib/downloads.lisp) | модели и кэши |
| [lib/toolchains.lisp](lib/toolchains.lisp) | версии Flutter, Rust и Node.js |
| [lib/mac.lisp](lib/mac.lisp) | кэши программ, Корзина, установщики, резервные копии |
| [lib/platforms.lisp](lib/platforms.lisp) | Xcode и Android |
| [lib/removal.lisp](lib/removal.lisp) | отчёт, проверки и удаление |
| [lib/banner.lisp](lib/banner.lisp) | название, версия и год при запуске |
| [lib/screen.lisp](lib/screen.lisp) | интерактивный экран |
| [lib/main.lisp](lib/main.lisp) | параметры командной строки |
| [lib/system.lisp](lib/system.lisp) | процессы, файлы, размеры |
| [lib/messages.lisp](lib/messages.lisp), [english](lib/english.lisp), [russian](lib/russian.lisp) | тексты интерфейса |

## Тесты

```sh
./test.sh
```

Тесты работают во временной домашней папке с подставными podman, docker, ollama и pgrep и не трогают настоящие файлы.

## Лицензия

[MIT](LICENSE)
