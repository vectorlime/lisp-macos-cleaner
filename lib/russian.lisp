;;;; Russian messages. The key set must match the other translations.

(in-package :cleaner)

(defparameter *russian*
  '(:units ("Б" "КБ" "МБ" "ГБ" "ТБ")
    :usage "Использование:
  cleaner [опции]                     интерактивный выбор
  cleaner scan [категории] [опции]    показать, что можно удалить (ничего не удаляет)
  cleaner clean категории [опции]     удалить, с подтверждением

Категории:
  rust        папки target и вынесенные кэши сборки в ~~/.cache
  flutter     папки build, .dart_tool, Pods, android/.gradle
  node        папки node_modules
  java        Java и Kotlin: build, .gradle, .kotlin, .cxx, target от Maven
  cpp         C и C++: папки сборки CMake и Meson
  zig         .zig-cache и zig-out
  nim         nimcache
  python      __pycache__ и кэши pytest, mypy, ruff (.venv не трогает)
  containers  остановленные контейнеры и старые образы podman и docker (тома не трогает)
  models      модели ollama, Hugging Face и файлы весов в ~~/Models — по одной
  caches      скачанные пакеты и кэши компиляторов: npm, gradle, cargo, go, pip, brew и др.
  sdk         версии Flutter, Rust и Node.js, которые не нужны ни одному проекту — по одной
  xcode       старые симуляторы и файлы отладки прошлых версий iOS — по одному
  android     эмуляторы без запуска 30 дней, ненужные версии SDK и NDK — по одной
  apps        кэши и логи программ, от 10 МБ
  browsers    кэш браузеров, без истории, паролей и входов — по одному
  trash       Корзина
  files       старые установщики в Загрузках, прошивки и резервные копии iPhone — по одному

Опции:
  --days N    только то, что не менялось N дней (по умолчанию 14 для containers, 30 для эмуляторов и установщиков)
  --root DIR  где искать проекты (по умолчанию ~~/Projects, можно повторять)
  --yes       не спрашивать (для clean); на models, sdk, xcode, android, browsers, files не действует
  --lang КОД  язык: en или ru (по умолчанию как в терминале или macOS)
  --version   название и версия
  --help      эта справка"
    :rust "Rust: сборки"
    :flutter "Flutter: сборки"
    :node "Node.js: node_modules"
    :java "Java и Kotlin: сборки"
    :cpp "C и C++: сборки"
    :zig "Zig: сборки"
    :nim "Nim: сборки"
    :python "Python: кэши"
    :containers "Контейнеры"
    :models "Нейронки"
    :caches "Кэши (скачаются заново)"
    :sdk "Неиспользуемые версии Flutter, Rust, Node.js"
    :xcode "Xcode: старые версии"
    :android "Android: эмуляторы и старые SDK"
    :runtime "система симулятора ~a ~a"
    :simulator "симулятор ~a, его система удалена"
    :emulator "эмулятор ~a"
    :apps "Программы: кэши и логи"
    :browsers "Браузеры: только кэш"
    :trash "Корзина"
    :files "Установщики и копии iPhone"
    :backup "резервная копия iPhone или iPad ~a"
    :build-cache "~a: кэш сборки"
    :no-access "  нет доступа к ~a: дай терминалу «Полный доступ к диску» в настройках macOS~%"
    :container "~a: контейнер ~a (~a)"
    :image "~a: образ ~a"
    :row "  ~8@a  ~8@a  ~a~%"
    :days "~d дн."
    :subtotal "  ~8@a  итого~%"
    :shared-layers "            у образов есть общие слои, освободится меньше~%"
    :unchecked "            проекты не проверены: что-то из этого может быть нужно, удаляй на свой риск~%"
    :total "~%Всего можно освободить: ~a. Удалить: cleaner clean <категории>~%"
    :nothing "  пусто~%"
    :scanning "Ищу…~%"
    :no-projects "  нет ~~/Projects: проекты не ищу, укажи их папку через --root DIR~%"
    :confirm-all "Удалить всё из списка? [y/N] "
    :confirm-one "Удалить ~a (~a)? [y/N] "
    :deleted "  удалено: ~a~%"
    :busy "  пропущено, сейчас используется: ~a~%"
    :changed "  пропущено, изменилось с момента поиска: ~a~%"
    :failed "  не удалось: ~a~%    ~a~%"
    :ollama-hint "ollama должна быть запущена: ollama serve"
    :podman-hint "  Место на диске вернётся после: podman machine ssh sudo fstrim -a~%"
    :engine-down "  ~a не отвечает: ~a~%"
    :freed "~%Свободно на диске: было ~a, стало ~a~%"
    :need-category "Укажи, что чистить: rust flutter node java cpp zig nim python containers models caches sdk xcode android apps browsers trash files"
    :unknown "Неизвестный аргумент: ~a"
    :bad-days "--days: нужно целое число от 0"
    :bad-lang "--lang: нужно одно из значений: ~{~a~^, ~}"
    :no-value "~a: нужно значение"
    :bad-root "Нет такой папки: ~a"
    :interrupted "~%Прервано~%"
    :searching "  ~a…~%"
    :title " Очистка диска   свободно ~a"
    :selected " Выбрано: ~d, ~a"
    :keys " ↑↓ ходить  пробел отметить  →← раскрыть/свернуть  Enter удалить  q выход"
    :only-one-by-one " Здесь отмечай по одной: раскрой список стрелкой →"
    :nothing-selected " Ничего не отмечено"
    :to-delete "Будет удалено:~%"))
