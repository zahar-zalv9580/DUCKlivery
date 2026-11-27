class_name RatingCalculator
extends RefCounted

## Максимум 5 балів = 5 зірок: якість до +2, час до +2, спроба з першого разу +1
static func calculate(data: DeliveryLevelData, time_sec: float, quality: float, attempts: int) -> Dictionary:
	var q := roundi(quality)   # рахуємо за тим, що гравець бачить на екрані

	var quality_points := 0
	if q >= data.quality_for_2_points:
		quality_points = 2
	elif q >= data.quality_for_1_point:
		quality_points = 1

	var time_points := 0
	if time_sec < data.time_for_2_points:
		time_points = 2
	elif time_sec < data.time_for_1_point:
		time_points = 1

	var attempt_points := 1 if attempts <= 1 else 0

	var total := quality_points + time_points + attempt_points
	return {
		"time": time_sec,
		"quality": q,
		"attempts": attempts,
		"quality_points": quality_points,
		"time_points": time_points,
		"attempt_points": attempt_points,
		"points": total,
		"stars": clampi(total, 0, 5),
	}
