// Объявления Rust-функций секундомера (rust/src/timer.rs).
//
// Тот же id, что в counter_ffi.dart: функции лежат в той же библиотеке
// (libnative.so), просто в другом Rust-модуле. Разделение на файлы здесь
// только для удобства чтения.
@DefaultAsset('package:rust_counter/native')
library;

import 'dart:ffi';

/// Запускает секундомер. Возвращает прошедшее время в миллисекундах.
@Native<Int64 Function()>(symbol: 'timer_start')
external int timerStart();

/// Ставит на паузу. Возвращает прошедшее время в миллисекундах.
@Native<Int64 Function()>(symbol: 'timer_pause')
external int timerPause();

/// Останавливает и обнуляет. Возвращает 0.
@Native<Int64 Function()>(symbol: 'timer_reset')
external int timerReset();

/// Сколько прошло, в миллисекундах.
@Native<Int64 Function()>(symbol: 'timer_elapsed_ms')
external int timerElapsedMs();

/// Идёт ли секундомер. `Bool` в C это `bool` в Rust и в Dart.
@Native<Bool Function()>(symbol: 'timer_is_running')
external bool timerIsRunning();
