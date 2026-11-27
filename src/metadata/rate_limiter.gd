class_name RateLimiter
extends RefCounted
## Allows at most `max_requests` per `window_ms`. Times are passed in, so it is easy to test.

var max_requests: int
var window_ms: int
var _times: Array[int] = []


func _init(max_per_window: int = 4, window: int = 1000) -> void:
	max_requests = max_per_window
	window_ms = window


## How long to wait (ms) before the next request may go out at time `now_ms`.
func wait_ms(now_ms: int) -> int:
	while not _times.is_empty() and _times[0] <= now_ms - window_ms:
		_times.pop_front()
	if _times.size() < max_requests:
		return 0
	return _times[0] + window_ms - now_ms


func record(now_ms: int) -> void:
	_times.append(now_ms)
