// Проверяет секундомер на Rust. Время настоящее, поэтому ждём по-настоящему.
import 'package:flutter_test/flutter_test.dart';
import 'package:rust_counter/timer/timer_ffi.dart';

void main() {
  test('Rust-секундомер считает время и стоит на паузе', () async {
    timerReset();
    expect(timerIsRunning(), isFalse);
    expect(timerElapsedMs(), 0);

    timerStart();
    expect(timerIsRunning(), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final paused = timerPause();
    expect(paused, greaterThanOrEqualTo(50));
    expect(timerIsRunning(), isFalse);

    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(timerElapsedMs(), paused, reason: 'на паузе время не идёт');

    expect(timerReset(), 0);
  });
}
