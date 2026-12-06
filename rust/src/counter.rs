//! Счётчик. Dart вызывает эти функции через lib/counter_ffi.dart.
//!
//! Правила для функций, которые видит Dart:
//! - `#[no_mangle]`: имя в библиотеке остаётся ровно `counter_add`,
//!   по нему Dart и находит функцию;
//! - `extern "C"`: функция вызывается по правилам языка C, их понимает Dart;
//! - аргументы и результат только простые типы (числа, bool, указатели).

use std::sync::atomic::{AtomicI64, Ordering};

/// Значение счётчика. Живёт в памяти Rust, пока работает приложение.
/// `AtomicI64` безопасно читать и менять из разных потоков.
static COUNTER: AtomicI64 = AtomicI64::new(0);

/// Прибавляет `delta` (может быть отрицательным) и возвращает новое значение.
#[no_mangle]
pub extern "C" fn counter_add(delta: i64) -> i64 {
    COUNTER.fetch_add(delta, Ordering::SeqCst) + delta
}

/// Сбрасывает счётчик в 0 и возвращает 0.
#[no_mangle]
pub extern "C" fn counter_reset() -> i64 {
    COUNTER.store(0, Ordering::SeqCst);
    0
}

/// Текущее значение.
#[no_mangle]
pub extern "C" fn counter_value() -> i64 {
    COUNTER.load(Ordering::SeqCst)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn adds_and_resets() {
        counter_reset();
        assert_eq!(counter_add(1), 1);
        assert_eq!(counter_add(5), 6);
        assert_eq!(counter_add(-2), 4);
        assert_eq!(counter_value(), 4);
        assert_eq!(counter_reset(), 0);
    }
}
