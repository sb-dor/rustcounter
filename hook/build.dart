// Build hook: Flutter запускает этот файл сам при `flutter run`,
// `flutter build` и `flutter test`, ещё до сборки Dart-кода.
//
// Что он делает:
// 1. узнаёт, под какую платформу идёт сборка (Android arm64, macOS ...);
// 2. запускает `cargo build` для папки rust/ под эту платформу;
// 3. сообщает Flutter, где лежит готовая библиотека и под каким id её искать.

import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';

void main(List<String> args) async {
  await build(args, (input, output) async {
    // Сборка без нативного кода (например, web) — делать нечего.
    if (!input.config.buildCodeAssets) return;

    final code = input.config.code;
    final rustTarget = _rustTarget(code.targetOS, code.targetArchitecture);
    final crateDir = input.packageRoot.resolve('rust/');
    // Папка для файлов cargo внутри .dart_tool/, переживает перезапуски.
    final cargoTargetDir = input.outputDirectoryShared.resolve('cargo/');

    final result = await Process.run(
      'cargo',
      [
        'build',
        '--release',
        '--target',
        rustTarget,
        '--target-dir',
        cargoTargetDir.toFilePath(),
      ],
      workingDirectory: crateDir.toFilePath(),
      environment: _cargoEnvironment(code, rustTarget),
    );
    if (result.exitCode != 0) {
      throw Exception('cargo build failed for $rustTarget:\n${result.stderr}');
    }

    // libnative.so на Android, libnative.dylib на macOS
    // (имя из `name = "native"` в rust/Cargo.toml).
    final fileName = code.targetOS.dylibFileName('native');
    output.assets.code.add(
      CodeAsset(
        package: input.packageName,
        // Вместе с именем пакета это даёт id `package:rust_counter/native`.
        // Тот же id стоит в @DefaultAsset в lib/counter_ffi.dart
        // и lib/timer_ffi.dart: обе Dart-части берут функции
        // из одной Rust-библиотеки.
        name: 'native',
        // Положить библиотеку внутрь приложения и загрузить её при запуске.
        linkMode: DynamicLoadingBundled(),
        file: cargoTargetDir.resolve('$rustTarget/release/$fileName'),
      ),
    );

    // Если поменялся любой из этих файлов, Flutter запустит hook снова.
    output.dependencies.addAll([
      crateDir.resolve('Cargo.toml'),
      for (final file in Directory.fromUri(
        crateDir.resolve('src/'),
      ).listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.rs')) file.uri,
    ]);
  });
}

/// Платформа Flutter → имя платформы в Rust.
String _rustTarget(OS os, Architecture arch) => switch ((os, arch)) {
  (OS.android, Architecture.arm64) => 'aarch64-linux-android',
  (OS.android, Architecture.arm) => 'armv7-linux-androideabi',
  (OS.android, Architecture.x64) => 'x86_64-linux-android',
  (OS.macOS, Architecture.arm64) => 'aarch64-apple-darwin',
  (OS.macOS, Architecture.x64) => 'x86_64-apple-darwin',
  _ => throw UnsupportedError(
    'rust_counter собирает Rust только для Android и macOS, а не для $os $arch',
  ),
};

/// На Android cargo не умеет сам собрать .so: ему нужен линкер из Android NDK.
/// Flutter передаёт путь к clang из NDK, а мы говорим cargo использовать его.
Map<String, String> _cargoEnvironment(CodeConfig code, String rustTarget) {
  if (code.targetOS != OS.android) return {};
  final compiler = code.cCompiler?.compiler;
  if (compiler == null) {
    throw StateError('Flutter не передал компилятор из Android NDK');
  }
  // В папке NDK рядом с clang лежат обёртки с платформой и версией Android
  // в имени, например aarch64-linux-android24-clang.
  final clangPrefix = rustTarget == 'armv7-linux-androideabi'
      ? 'armv7a-linux-androideabi'
      : rustTarget;
  final api = code.android.targetNdkApi;
  final ext = Platform.isWindows ? '.cmd' : '';
  final linker = compiler.resolve('$clangPrefix$api-clang$ext').toFilePath();
  final key = rustTarget.toUpperCase().replaceAll('-', '_');
  return {'CARGO_TARGET_${key}_LINKER': linker};
}
