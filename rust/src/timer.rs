//! Секундомер. Dart вызывает эти функции через lib/timer_ffi.dart.
//!
//! Время считает Rust (`Instant`). Dart только спрашивает, сколько прошло,
//! и показывает это на экране.

use std::sync::Mutex;
use std::time::{Duration, Instant};

struct Stopwatch {
    /// Когда запустили в последний раз; `None`, если сейчас на паузе.
    started_at: Option<Instant>,
    /// Сколько набежало до последней паузы.
    accumulated: Duration,
}

impl Stopwatch {
    fn elapsed(&self) -> Duration {
        match self.started_at {
            Some(started_at) => self.accumulated + started_at.elapsed(),
            None => self.accumulated,
        }
    }
}

/// Состояние секундомера. `Mutex`, потому что здесь несколько полей,
/// и менять их нужно вместе.
static STOPWATCH: Mutex<Stopwatch> = Mutex::new(Stopwatch {
    started_at: None,
    accumulated: Duration::ZERO,
});

fn with_stopwatch<T>(f: impl FnOnce(&mut Stopwatch) -> T) -> T {
    // Если код с захваченным Mutex когда-то упал (poison), всё равно
    // берём данные: они простые и остаются корректными.
    let mut guard = STOPWATCH.lock().unwrap_or_else(|e| e.into_inner());
    f(&mut guard)
}

fn millis(duration: Duration) -> i64 {
    duration.as_millis() as i64
}

/// Запускает секундомер (если уже идёт, ничего не меняет).
/// Возвращает прошедшее время в миллисекундах.
#[no_mangle]
pub extern "C" fn timer_start() -> i64 {
    with_stopwatch(|s| {
        if s.started_at.is_none() {
            s.started_at = Some(Instant::now());
        }
        millis(s.elapsed())
    })
}

/// Ставит на паузу. Возвращает прошедшее время в миллисекундах.
#[no_mangle]
pub extern "C" fn timer_pause() -> i64 {
    with_stopwatch(|s| {
        s.accumulated = s.elapsed();
        s.started_at = None;
        millis(s.accumulated)
    })
}

/// Останавливает и обнуляет. Возвращает 0.
#[no_mangle]
pub extern "C" fn timer_reset() -> i64 {
    with_stopwatch(|s| {
        s.started_at = None;
        s.accumulated = Duration::ZERO;
        0
    })
}

/// Сколько прошло, в миллисекундах.
#[no_mangle]
pub extern "C" fn timer_elapsed_ms() -> i64 {
    with_stopwatch(|s| millis(s.elapsed()))
}

/// Идёт ли секундомер сейчас.
#[no_mangle]
pub extern "C" fn timer_is_running() -> bool {
    with_stopwatch(|s| s.started_at.is_some())
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::thread::sleep;

    #[test]
    fn starts_pauses_and_resets() {
        timer_reset();
        assert!(!timer_is_running());
        assert_eq!(timer_elapsed_ms(), 0);

        timer_start();
        assert!(timer_is_running());
        sleep(Duration::from_millis(30));
        let paused = timer_pause();
        assert!(paused >= 30, "прошло {paused} мс");
        assert!(!timer_is_running());

        sleep(Duration::from_millis(20));
        assert_eq!(timer_elapsed_ms(), paused, "на паузе время не идёт");

        assert_eq!(timer_reset(), 0);
        assert_eq!(timer_elapsed_ms(), 0);
    }
}
