# rust_counter

Минимальное Flutter-приложение, которое вызывает Rust. Без пакетов-обёрток и без platform channels.

На экране две части:

- **Счётчик:** кнопки `−1`, `+1`, `+10`, «Сбросить». Значение хранится в Rust: каждая кнопка вызывает Rust-функцию, та меняет счётчик и возвращает новое значение, а Flutter его показывает.
- **Секундомер:** «Старт», «Пауза», «Сбросить». Время считает Rust, а Flutter 10 раз в секунду спрашивает у Rust, сколько прошло, и показывает `мм:сс.д`.

Проверено на Flutter 3.50.2 (macOS): `flutter test` (4 теста) и `cargo test` (2 теста) проходят, `flutter build macos` собирает приложение вместе с Rust.

## Как запустить

Нужно один раз установить Rust:

```bash
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh
```

**macOS:**

```bash
flutter run -d macos
```

**Android** — дополнительно поставить Rust-платформы Android и Android NDK (в Android Studio: SDK Manager → SDK Tools → NDK):

```bash
rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android
```

```bash
flutter run -d <id телефона или эмулятора>
```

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

`cdylib` говорит Rust собрать **динамическую библиотеку** с C-функциями: `libnative.so` для Android, `libnative.dylib` для macOS. Имя `native` берётся из `name = "native"`.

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

1. **Узнаёт платформу сборки** из `input.config.code`: Android arm64, Android x64 (эмулятор), macOS arm64 и т. д. Функция `_rustTarget` переводит её в имя платформы Rust, например `aarch64-linux-android`.
2. **Компилирует Rust:**
   ```
   cargo build --release --target aarch64-linux-android --target-dir .dart_tool/.../cargo/
   ```
   Для Android cargo нужен линкер из NDK. Flutter передаёт путь к clang из NDK (`code.cCompiler`), а `_cargoEnvironment` говорит cargo его использовать через переменную `CARGO_TARGET_..._LINKER`. Для macOS это не нужно.
3. **Сообщает Flutter результат:**
   ```dart
   CodeAsset(
     package: input.packageName,   // rust_counter
     name: 'native',               // вместе: id package:rust_counter/native
     linkMode: DynamicLoadingBundled(),
     file: ...libnative.so,
   )
   ```
   Flutter кладёт этот файл внутрь приложения (на Android в APK, `lib/arm64-v8a/libnative.so`, на macOS в `Contents/Frameworks/native.framework`) и запоминает: id → файл.

В конце hook перечисляет файлы, от которых зависит (`Cargo.toml` и все `.rs` в `src/`). Если вы поменяли Rust-код, Flutter при следующем `flutter run` запустит hook снова. Если ничего не меняли, возьмёт готовую библиотеку из кэша. Новые модули (`.rs`) подхватываются сами.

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
| `rust_counter собирает Rust только для Android и macOS` | запуск на iOS, Windows, Linux или web | этот пример их не поддерживает; нужно добавить платформу в `_rustTarget` |
| Ошибка при вызове функции: Dart не нашёл символ | имя в `symbol:` не совпадает с Rust, нет `#[no_mangle]` или модуль не подключён в `lib.rs` | сверить имена и `pub mod`, перезапустить `flutter run` |
| Ошибка при вызове: Dart не нашёл asset | id в `@DefaultAsset` не совпадает с `package:<пакет>/<name из hook>` | сверить id |
| Поменял Rust, а ничего не изменилось | был hot reload | остановить приложение и снова `flutter run` |

## Что дальше

- Подробное объяснение, чем FFI отличается от platform channels, про потоки, `Future` и Pigeon: [flutter-native-calls.md](../flutter-native-calls.md).
- Если нужно много функций, строки, структуры и `async` в Rust, посмотрите `flutter_rust_bridge`: он генерирует Dart-привязки и сборку сам.
