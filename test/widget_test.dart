import 'package:flutter_test/flutter_test.dart';
import 'package:rust_counter/counter/counter_ffi.dart';
import 'package:rust_counter/main.dart';
import 'package:rust_counter/timer/timer_ffi.dart';

void main() {
  setUp(() {
    counterReset();
    timerReset();
  });

  testWidgets('кнопки счётчика меняют значение через Rust', (tester) async {
    await tester.pumpWidget(const RustApp());
    expect(find.text('0'), findsOneWidget);

    await tester.tap(find.text('+1'));
    await tester.pump();
    expect(find.text('1'), findsOneWidget);

    await tester.tap(find.text('+10'));
    await tester.pump();
    expect(find.text('11'), findsOneWidget);

    await tester.tap(find.text('Сбросить').first);
    await tester.pump();
    expect(find.text('0'), findsOneWidget);
  });

  testWidgets('кнопки секундомера запускают и останавливают Rust', (
    tester,
  ) async {
    await tester.pumpWidget(const RustApp());
    expect(find.text('00:00.0'), findsOneWidget);

    await tester.tap(find.text('Старт'));
    await tester.pump();
    expect(timerIsRunning(), isTrue);
    expect(find.text('Пауза'), findsOneWidget);

    await tester.tap(find.text('Пауза'));
    await tester.pump();
    expect(timerIsRunning(), isFalse);
    expect(find.text('Старт'), findsOneWidget);
  });
}
