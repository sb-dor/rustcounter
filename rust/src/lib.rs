//! Rust-часть приложения. Одна библиотека (libnative.so / libnative.dylib),
//! внутри неё модули по темам. Dart видит все функции с `#[no_mangle]`,
//! в каком бы модуле они ни лежали.

pub mod counter;
pub mod timer;
