# rust_counter

Минимальное Flutter-приложение, которое вызывает Rust. Без пакетов-обёрток и без platform channels.

На экране две части:

- **Счётчик:** кнопки `−1`, `+1`, `+10`, «Сбросить». Значение хранится в Rust: каждая кнопка вызывает Rust-функцию, та меняет счётчик и возвращает новое значение, а Flutter его показывает.
- **Секундомер:** «Старт», «Пауза», «Сбросить». Время считает Rust, а Flutter 10 раз в секунду спрашивает у Rust, сколько прошло, и показывает `мм:сс.д`.

Платформы: Android, iOS, macOS, Windows, Linux. Web не поддерживается (см. [Web](#web)).

Проверено на Flutter 3.50.2 на Mac: `flutter test` (4 теста) и `cargo test` (2 теста) проходят; `flutter build macos`, `flutter build ios --simulator` и `flutter build ios --no-codesign` собирают приложение вместе с Rust. Android, Windows и Linux написаны, но здесь не собирались (см. [Что проверено](#что-проверено)).

## Как запустить

Нужно один раз установить Rust:

```bash
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh
```

Потом для каждой платформы один раз поставить её Rust-платформы и запустить как обычно:

| Платформа | Rust-платформы | Где собирать | Ещё нужно |
| --- | --- | --- | --- |
| macOS | `aarch64-apple-darwin` (или `x86_64-apple-darwin` на Intel) | Mac | Xcode |
| iOS | `aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios` | Mac | Xcode |
| Android | `aarch64-linux-android armv7-linux-androideabi x86_64-linux-android` | любой компьютер | Android NDK (Android Studio → SDK Manager → SDK Tools → NDK) |
| Windows | `x86_64-pc-windows-msvc` (+ `aarch64-pc-windows-msvc` для ARM) | Windows | Visual Studio с «Desktop development with C++» (Flutter и так его требует) |
| Linux | `x86_64-unknown-linux-gnu` (+ `aarch64-unknown-linux-gnu` для ARM) | Linux | `clang` / `gcc` (Flutter и так их требует) |

Rust-платформа ставится командой `rustup target add`, например для iOS:

```bash
rustup target add aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios
```

Для iOS-симулятора нужны **обе** `aarch64-apple-ios-sim` и `x86_64-apple-ios`: Flutter собирает приложение для симулятора сразу под две архитектуры. Без `x86_64-apple-ios` сборка падает с `can't find crate for std`.

Запуск:

```bash
flutter run -d macos
```

```bash
flutter run -d <id телефона, эмулятора или симулятора>
```

Приложение под Windows собирается только на Windows, под Linux только на Linux, под iOS и macOS только на Mac. Это правило самого Flutter, Rust тут ничего не меняет.

Больше ничего делать не нужно: Rust компилируется сам при `flutter run`.

## Что происходит при нажатии на кнопку

```
Кнопка "+1"
  → _add(1) в lib/counter_section.dart
  → counterAdd(1)                  Dart-функция, объявленная в lib/counter_ffi.dart
  → counter_add(1) в Rust          прямой вызов через FFI, в том же потоке
  → COUNTER = COUNTER + 1          rust/src/counter.rs
  → return 1                       результат сразу возвращается в Dart
  → setState(() => _count = 1)     экран показывает 1
```

Нет очереди, нет сериализации, нет `Future`. Вызов Rust выглядит как вызов обычной Dart-функции и возвращает `int` сразу.

## Файлы

```
rust_counter/
├── rust/                     ← одна Rust-библиотека (libnative)
│   ├── Cargo.toml            # настройки Rust-проекта
│   ├── build.rs              # настройки линкера для Android и Apple
│   └── src/
│       ├── lib.rs            # подключает модули
│       ├── counter.rs        # счётчик
│       └── timer.rs          # секундомер
├── hook/build.dart           # компилирует Rust при flutter run / build / test
├── lib/
│   ├── counter_ffi.dart      # Dart-объявления функций из counter.rs
│   ├── timer_ffi.dart        # Dart-объявления функций из timer.rs
│   ├── counter_section.dart  # экран счётчика
│   ├── timer_section.dart    # экран секундомера
│   └── main.dart             # собирает обе части на одной странице
├── test/
│   ├── counter_test.dart     # проверяет Rust-функции счётчика
│   ├── timer_test.dart       # проверяет Rust-функции секундомера
│   └── widget_test.dart      # проверяет кнопки
└── pubspec.yaml              # + зависимости hooks и code_assets
```

Это обычный `flutter create`. Добавлены папки `rust/` и `hook/`, файлы `*_ffi.dart` и `*_section.dart`.

Каждая тема лежит в своей паре файлов: `counter.rs` ↔ `counter_ffi.dart`, `timer.rs` ↔ `timer_ffi.dart`. При этом **Rust-библиотека одна**, и обе Dart-части берут функции из неё (подробнее в разделе [Одна библиотека или несколько](#одна-библиотека-или-несколько)).

### `rust/Cargo.toml`

```toml
[package]
name = "native"

[lib]
crate-type = ["cdylib"]
```

`cdylib` говорит Rust собрать **динамическую библиотеку** с C-функциями. Имя `native` берётся из `name = "native"`:

| Платформа | Файл | В приложении |
| --- | --- | --- |
| Android | `libnative.so` | APK, `lib/<архитектура>/libnative.so` |
| iOS, macOS | `libnative.dylib` | `Frameworks/native.framework` |
| Windows | `native.dll` | рядом с `.exe` |
| Linux | `libnative.so` | `lib/` рядом с программой |

### `rust/build.rs`

Cargo запускает его перед сборкой библиотеки. Он добавляет настройки линкера, которые нужны только некоторым платформам:

- **Android:** `-z max-page-size=16384`. Android 15+ на части устройств использует страницы памяти по 16 КБ, и Google Play требует, чтобы `.so` это поддерживала.
- **iOS и macOS:** `-headerpad_max_install_names` и `-install_name @rpath/libnative.dylib`. Flutter упаковывает библиотеку в `native.framework` и меняет её внутреннее имя; для этого в заголовке файла нужно свободное место.

Для Windows и Linux ничего не нужно.

### `rust/src/lib.rs`

```rust
pub mod counter;
pub mod timer;
```

Только подключает модули. Каждый модуль — отдельный файл с функциями на свою тему. Все функции с `#[no_mangle]` попадают в одну библиотеку, в каком бы модуле они ни лежали.

### `rust/src/counter.rs`

```rust
static COUNTER: AtomicI64 = AtomicI64::new(0);

#[no_mangle]
pub extern "C" fn counter_add(delta: i64) -> i64 {
    COUNTER.fetch_add(delta, Ordering::SeqCst) + delta
}
```

- `static COUNTER` — само значение. Оно живёт в памяти Rust, пока работает приложение. `AtomicI64` можно безопасно менять из разных потоков.
- `#[no_mangle]` — сохранить имя функции в библиотеке ровно `counter_add`. Без этого Rust поменяет имя, и Dart не найдёт функцию.
- `extern "C"` — функция вызывается по правилам языка C. Их понимает Dart FFI.
- Аргументы и результат — простые типы (`i64`). Строки, списки и структуры через FFI тоже можно передавать, но это сложнее: через указатели и ручное освобождение памяти.

### `rust/src/timer.rs`

```rust
struct Stopwatch {
    started_at: Option<Instant>, // когда запустили; None — на паузе
    accumulated: Duration,       // сколько набежало до последней паузы
}

static STOPWATCH: Mutex<Stopwatch> = ...;

#[no_mangle]
pub extern "C" fn timer_start() -> i64 { ... }      // запустить, вернуть мс
#[no_mangle]
pub extern "C" fn timer_pause() -> i64 { ... }      // пауза, вернуть мс
#[no_mangle]
pub extern "C" fn timer_reset() -> i64 { ... }      // обнулить, вернуть 0
#[no_mangle]
pub extern "C" fn timer_elapsed_ms() -> i64 { ... } // сколько прошло
#[no_mangle]
pub extern "C" fn timer_is_running() -> bool { ... }
```

- Время считает `Instant` из стандартной библиотеки Rust: это монотонные часы, их не сбивает смена системного времени.
- Здесь `Mutex`, а не атомик, потому что у секундомера два поля, и менять их нужно вместе.
- Rust ничего не «тикает» сам. Он только запоминает момент старта и по запросу считает, сколько прошло. Поэтому функции мгновенные, и их можно вызывать хоть 10 раз в секунду.

Тесты на Rust лежат внизу каждого модуля: `cd rust && cargo test`.

### `hook/build.dart`

Главный файл. **Без него Flutter не знает про Rust и ничего не компилирует.**

Flutter сам запускает его при `flutter run`, `flutter build` и `flutter test`, до сборки Dart-кода. Hook делает три вещи:

1. **Узнаёт платформу сборки** из `input.config.code`: Android arm64, iOS-симулятор, Windows x64 и т. д. Функция `_rustTarget` переводит её в имя платформы Rust, например `aarch64-linux-android`. У iOS одной архитектуры мало: arm64 бывает и у iPhone, и у симулятора, поэтому hook смотрит ещё на `code.iOS.targetSdk`.
2. **Компилирует Rust:**
   ```
   cargo build --release --target aarch64-linux-android --target-dir .dart_tool/.../cargo/
   ```
   `_cargoEnvironment` добавляет переменные окружения, которые зависят от платформы:
   - **Android:** линкер из NDK. Flutter передаёт путь к clang из NDK (`code.cCompiler`), а hook говорит cargo его использовать через `CARGO_TARGET_..._LINKER`;
   - **iOS / macOS:** минимальная версия системы (`IPHONEOS_DEPLOYMENT_TARGET` / `MACOSX_DEPLOYMENT_TARGET`), такая же, как у Flutter-приложения;
   - **Windows / Linux:** ничего, cargo сам находит компилятор системы.
3. **Сообщает Flutter результат:**
   ```dart
   CodeAsset(
     package: input.packageName,   // rust_counter
     name: 'native',               // вместе: id package:rust_counter/native
     linkMode: DynamicLoadingBundled(),
     file: ...libnative.so,
   )
   ```
   Flutter кладёт этот файл внутрь приложения (см. таблицу в разделе `rust/Cargo.toml`) и запоминает: id → файл.

В конце hook перечисляет файлы, от которых зависит (`Cargo.toml`, `build.rs` и все `.rs` в `src/`). Если вы поменяли Rust-код, Flutter при следующем `flutter run` запустит hook снова. Если ничего не меняли, возьмёт готовую библиотеку из кэша. Новые модули (`.rs`) подхватываются сами.

Всегда собирается профиль `--release`, даже при debug-запуске приложения: Rust в debug-профиле работает в разы медленнее.

### `lib/counter_ffi.dart` и `lib/timer_ffi.dart`

```dart
@DefaultAsset('package:rust_counter/native')
library;

@Native<Int64 Function(Int64)>(symbol: 'counter_add')
external int counterAdd(int delta);
```

```dart
@DefaultAsset('package:rust_counter/native')   // тот же id
library;

@Native<Bool Function()>(symbol: 'timer_is_running')
external bool timerIsRunning();
```

- `@DefaultAsset(...)` — **тот же id**, что hook передал Flutter. По нему Dart находит библиотеку. Путь к `.so` нигде не пишется. В обоих файлах id одинаковый, потому что библиотека одна.
- `@Native<Int64 Function(Int64)>` — сигнатура в C-типах: принимает `i64`, возвращает `i64`. Должна совпадать с Rust.
- `symbol: 'counter_add'` — имя функции в Rust. Dart-имя (`counterAdd`) может быть любым.
- `external` — тела функции в Dart нет, оно в библиотеке.

При первом вызове Dart загружает библиотеку по id, находит в ней функцию по имени и вызывает её.

| Rust | C-тип в `@Native` | Dart |
| --- | --- | --- |
| `i64` | `Int64` | `int` |
| `i32` | `Int32` | `int` |
| `f64` | `Double` | `double` |
| `bool` | `Bool` | `bool` |
| `*const u8` | `Pointer<Uint8>` | `Pointer<Uint8>` |

### `lib/counter_section.dart`

```dart
int _count = counterValue();

void _add(int delta) => setState(() => _count = counterAdd(delta));
```

Rust-функции вызываются как обычные: без `async`, `await` и `Future`. `_count` — только копия для экрана, настоящее значение хранится в Rust.

### `lib/timer_section.dart`

```dart
_ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
  setState(() => _elapsedMs = timerElapsedMs());
});
```

Dart-`Timer` здесь только обновляет экран: 10 раз в секунду спрашивает у Rust время. Сам отсчёт идёт в Rust. Если остановить Dart-таймер, время в Rust не пропадёт: при следующем `timerElapsedMs()` Rust вернёт правильное значение.

При паузе и сбросе Dart-таймер отменяется, а в `dispose` отменяется всегда, чтобы не обновлять закрытый экран.

## Одна библиотека или несколько

Разделить код по темам можно двумя способами.

**1. Одна библиотека, разные модули** (так сделано здесь):

```
rust/src/counter.rs  ─┐
rust/src/timer.rs    ─┴→ libnative.so ←─┬─ lib/counter_ffi.dart
                                         └─ lib/timer_ffi.dart
```

Один `Cargo.toml`, один hook, один id. Новая тема — это новый `.rs` в `rust/src/`, строка `pub mod ...;` в `lib.rs` и новый `*_ffi.dart` с тем же `@DefaultAsset`. Hook менять не нужно.

**2. Несколько библиотек, по одной на тему:**

```
rust/counter/  → libcounter.so ← lib/counter_ffi.dart  (@DefaultAsset 'package:rust_counter/counter')
rust/timer/    → libtimer.so   ← lib/timer_ffi.dart    (@DefaultAsset 'package:rust_counter/timer')
```

Каждая тема — отдельный Rust-проект со своим `Cargo.toml`. Hook вызывает `cargo build` для каждого и добавляет столько `CodeAsset`, сколько библиотек, каждый со своим `name`.

| | Одна библиотека | Несколько |
| --- | --- | --- |
| Hook | один `cargo build`, один `CodeAsset` | цикл по проектам, `CodeAsset` на каждый |
| Размер приложения | меньше: общий код Rust (стандартная библиотека) один раз | больше: каждая `.so` несёт свою копию |
| Общие данные между темами | просто: модули видят друг друга | только через Dart или C-функции |
| Когда нужно | почти всегда | темы независимы, разные авторы, нужно подключать по отдельности |

Для одного приложения почти всегда хватает первого варианта: разделение по модулям и `*_ffi.dart` даёт порядок в коде, а библиотека остаётся одна.

## Как добавить свою Rust-функцию

Например, умножение счётчика:

1. **Rust** (`rust/src/counter.rs`):
   ```rust
   #[no_mangle]
   pub extern "C" fn counter_multiply(factor: i64) -> i64 {
       let new_value = COUNTER.load(Ordering::SeqCst) * factor;
       COUNTER.store(new_value, Ordering::SeqCst);
       new_value
   }
   ```
2. **Dart** (`lib/counter_ffi.dart`):
   ```dart
   @Native<Int64 Function(Int64)>(symbol: 'counter_multiply')
   external int counterMultiply(int factor);
   ```
3. **Вызов** (`lib/counter_section.dart`):
   ```dart
   FilledButton(
     onPressed: () => setState(() => _count = counterMultiply(2)),
     child: const Text('×2'),
   ),
   ```
4. **Остановить приложение и заново запустить `flutter run`.** Hot reload и hot restart меняют только Dart. Новая Rust-функция появится только после пересборки, а её делает hook при новом `flutter run`.

## Как добавить новую тему (как секундомер)

1. Создать `rust/src/<тема>.rs` с функциями `#[no_mangle] pub extern "C" fn <тема>_...`.
2. Добавить `pub mod <тема>;` в `rust/src/lib.rs`.
3. Создать `lib/<тема>_ffi.dart` с `@DefaultAsset('package:rust_counter/native')` и объявлениями `@Native`.
4. Использовать функции в виджете.
5. Перезапустить `flutter run`.

Hook и `Cargo.toml` не меняются.

## Долгая работа в Rust

Сейчас каждая функция работает мгновенно, поэтому её можно вызывать прямо из кнопки. Пока Rust-функция работает, поток Flutter ждёт, и интерфейс стоит. Если функция долгая (обработка файла, большие вычисления), вызывайте её в фоновом изоляте:

```dart
final result = await Isolate.run(() => heavyRustFunction());
```

Rust-функция остаётся той же, синхронной. `Future` появляется на стороне Dart, а интерфейс не замирает.

## Если что-то не работает

| Что видно | Причина | Что сделать |
| --- | --- | --- |
| Hook падает, cargo не найден | Rust не установлен или не в `PATH` | установить Rust (`rustup`), перезапустить терминал и IDE |
| Ошибка cargo про отсутствующий target (`aarch64-linux-android` и т. п.) | не установлена Rust-платформа | `rustup target add <платформа>` |
| `Flutter не передал компилятор из Android NDK` или ошибки линковки на Android | нет Android NDK | установить NDK в Android Studio |
| `can't find crate for std`, «target may not be installed» | не установлена Rust-платформа (для iOS-симулятора часто забывают `x86_64-apple-ios`) | `rustup target add <платформа из сообщения>` |
| `rust_counter не умеет собирать Rust для ...` | редкая платформа (например, Linux riscv64) | добавить строку в `_rustTarget` |
| Ошибка Xcode `could not compile native` | ошибка cargo внутри hook | полный текст лежит в `.dart_tool/hooks_runner/rust_counter/<хеш>/stderr.txt` |
| Ошибка при вызове функции: Dart не нашёл символ | имя в `symbol:` не совпадает с Rust, нет `#[no_mangle]` или модуль не подключён в `lib.rs` | сверить имена и `pub mod`, перезапустить `flutter run` |
| Ошибка при вызове: Dart не нашёл asset | id в `@DefaultAsset` не совпадает с `package:<пакет>/<name из hook>` | сверить id |
| Поменял Rust, а ничего не изменилось | был hot reload | остановить приложение и снова `flutter run` |

## Web

В браузере нет `dart:ffi` и `@Native`, поэтому этот пример под web не собирается. Чтобы добавить web, нужно:

1. Собрать Rust в WebAssembly: `cargo build --release --target wasm32-unknown-unknown` → `native.wasm`, и положить файл в `web/` (hooks пока не умеют добавлять файлы в web-сборку).
2. Написать вторую реализацию `counter_ffi.dart` / `timer_ffi.dart`, которая загружает `native.wasm` через `dart:js_interop` и вызывает его функции.
3. Выбирать реализацию условным импортом: `export 'counter_native.dart' if (dart.library.js_interop) 'counter_web.dart';`.
4. Перед первым вызовом ждать загрузку wasm: `await init()`.

## Что проверено

| Что | Результат |
| --- | --- |
| `cargo test` | 2 теста прошли |
| `flutter test` | 4 теста прошли (Rust собирается hook-ом под macOS) |
| `flutter build macos --debug` | собрано, `native.framework` в приложении |
| `flutter build ios --simulator --debug` | собрано, `native.framework` для x86_64 и arm64 |
| `flutter build ios --debug --no-codesign` | собрано, `native.framework` для arm64 (iPhone) |
| Android | не собиралось: на этом Mac не установлены Rust-платформы Android |
| Windows, Linux | не собиралось: нужна машина с этой ОС |

## Что дальше

- Подробное объяснение, чем FFI отличается от platform channels, про потоки, `Future` и Pigeon: [flutter-native-calls.md](../flutter-native-calls.md).
- Если нужно много функций, строки, структуры и `async` в Rust, посмотрите `flutter_rust_bridge`: он генерирует Dart-привязки и сборку сам.
