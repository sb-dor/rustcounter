import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'timer_ffi.dart';

/// Секундомер: время считает Rust, Dart только показывает его.
class TimerSection extends StatefulWidget {
  const TimerSection({super.key});

  @override
  State<TimerSection> createState() => _TimerSectionState();
}

class _TimerSectionState extends State<TimerSection> {
  int _elapsedMs = timerElapsedMs();
  bool _running = timerIsRunning();

  /// Dart-таймер только для обновления экрана: 10 раз в секунду
  /// спрашивает у Rust, сколько прошло. Сам отсчёт времени в Rust.
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    if (_running) _startTicker();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
      setState(() => _elapsedMs = timerElapsedMs());
    });
  }

  void _start() {
    setState(() {
      _elapsedMs = timerStart();
      _running = true;
    });
    _startTicker();
  }

  void _pause() {
    _ticker?.cancel();
    setState(() {
      _elapsedMs = timerPause();
      _running = false;
    });
  }

  void _reset() {
    _ticker?.cancel();
    setState(() {
      _elapsedMs = timerReset();
      _running = false;
    });
  }

  /// 83450 мс → "01:23.4"
  static String _format(int ms) {
    final minutes = (ms ~/ 60000).toString().padLeft(2, '0');
    final seconds = (ms ~/ 1000 % 60).toString().padLeft(2, '0');
    final tenths = ms ~/ 100 % 10;
    return '$minutes:$seconds.$tenths';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Секундомер', style: Theme.of(context).textTheme.titleMedium),
        Text(
          _format(_elapsedMs),
          style: Theme.of(context).textTheme.displayMedium,
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            if (_running)
              FilledButton.tonal(onPressed: _pause, child: const Text('Пауза'))
            else
              FilledButton(onPressed: _start, child: const Text('Старт')),
            TextButton(onPressed: _reset, child: const Text('Сбросить')),
          ],
        ),
      ],
    );
  }
}
