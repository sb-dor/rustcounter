// Объявления Rust-функций счётчика (rust/src/counter.rs).
//
// @DefaultAsset — id библиотеки. Он совпадает с тем, что hook/build.dart
// сообщил Flutter, поэтому Dart знает, в какой библиотеке искать функции.
// Путь к файлу .so нигде не пишется.
@DefaultAsset('package:rust_counter/native')
library;

import 'dart:ffi';

// @Native<тип в C>: Int64 в Rust это i64.
// symbol: имя функции в Rust-библиотеке (то, что под #[no_mangle]).
//   Dart-имя может быть любым, здесь оно в стиле Dart (camelCase).
// `external` значит, что тела функции в Dart нет, оно в библиотеке.

@Native<Int64 Function(Int64)>(symbol: 'counter_add')
external int counterAdd(int delta);

@Native<Int64 Function()>(symbol: 'counter_reset')
external int counterReset();

@Native<Int64 Function()>(symbol: 'counter_value')
external int counterValue();
