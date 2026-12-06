import 'package:material_ui/material_ui.dart';

import 'counter_ffi.dart';

/// Счётчик: значение хранится в Rust, кнопки вызывают Rust-функции.
class CounterSection extends StatefulWidget {
  const CounterSection({super.key});

  @override
  State<CounterSection> createState() => _CounterSectionState();
}

class _CounterSectionState extends State<CounterSection> {
  // Значение хранится в Rust. Здесь только копия для показа на экране.
  // counterValue() — синхронный вызов Rust: без Future и без await.
  int _count = counterValue();

  // Каждая кнопка вызывает Rust-функцию и показывает то, что она вернула.
  void _add(int delta) => setState(() => _count = counterAdd(delta));
  void _reset() => setState(() => _count = counterReset());

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Счётчик', style: Theme.of(context).textTheme.titleMedium),
        Text('$_count', style: Theme.of(context).textTheme.displayMedium),
        const SizedBox(height: 12),
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            FilledButton.tonal(
              onPressed: () => _add(-1),
              child: const Text('−1'),
            ),
            FilledButton(onPressed: () => _add(1), child: const Text('+1')),
            FilledButton(onPressed: () => _add(10), child: const Text('+10')),
          ],
        ),
        TextButton(onPressed: _reset, child: const Text('Сбросить')),
      ],
    );
  }
}
