extends RefCounted

const AUTO_DELAYS := {"short": 1.0, "normal": 2.0, "long": 4.0}
const VALIDATION_INTERVAL := 0.25
const HALF_NANOSECOND := 0.0000000005


static func remaining(seconds: float, delta: float) -> float:
	if not is_finite(delta) or delta < 0.0: return seconds
	var left := seconds - delta
	return left if left > HALF_NANOSECOND else 0.0


static func periods(elapsed: float, interval: float) -> int:
	return floori((elapsed + HALF_NANOSECOND) / interval)


static func remainder(elapsed: float, interval: float) -> float:
	return maxf(0.0, elapsed - periods(elapsed, interval) * interval)
