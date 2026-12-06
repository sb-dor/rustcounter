// Проверяет, что Rust собрался и Dart его вызывает.
// `flutter test` тоже запускает hook, поэтому Rust компилируется сам.
import 'package:flutter_test/flutter_test.dart';
import 'package:rust_counter/counter/counter_ffi.dart';

void main() {
  test('Rust-счётчик считает', () {
    expect(counterReset(), 0);
    expect(counterAdd(1), 1);
    expect(counterAdd(10), 11);
    expect(counterAdd(-1), 10);
    expect(counterValue(), 10);
  });
}
