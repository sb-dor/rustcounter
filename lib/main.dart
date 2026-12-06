import 'package:material_ui/material_ui.dart';

import 'counter/counter_section.dart';
import 'timer/timer_section.dart';

void main() {
  runApp(const RustApp());
}

class RustApp extends StatelessWidget {
  const RustApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Rust counter',
      theme: ThemeData(colorSchemeSeed: Colors.deepOrange),
      home: Scaffold(
        appBar: AppBar(title: const Text('Flutter + Rust')),
        body: const Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [CounterSection(), Divider(height: 48), TimerSection()],
            ),
          ),
        ),
      ),
    );
  }
}
