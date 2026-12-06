//! Запускается cargo перед сборкой библиотеки и добавляет настройки линкера,
//! которые нужны только некоторым платформам.

fn main() {
    let os = std::env::var("CARGO_CFG_TARGET_OS").unwrap_or_default();
    match os.as_str() {
        // Android 15+ на некоторых устройствах использует страницы памяти
        // 16 КБ, и Google Play требует, чтобы .so их поддерживала.
        "android" => println!("cargo:rustc-cdylib-link-arg=-Wl,-z,max-page-size=16384"),
        // Flutter упаковывает библиотеку в native.framework и меняет её
        // внутреннее имя (install name). Для этого нужно место в заголовке
        // файла и имя через @rpath.
        "macos" | "ios" => {
            println!("cargo:rustc-cdylib-link-arg=-Wl,-headerpad_max_install_names");
            println!("cargo:rustc-cdylib-link-arg=-Wl,-install_name,@rpath/libnative.dylib");
        }
        _ => {}
    }
    println!("cargo:rerun-if-changed=build.rs");
}
