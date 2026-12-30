extends RefCounted

## Shared real-volume capacities. Stored inventory levels remain normalized 0..100.
const CAN_LITERS: float = 5.0
const TANK_LITERS: float = 20.0
const AKI_CHARGE_PER_SEC: float = 2.0

static func can_liters(percent: float) -> float:
	return clampf(percent, 0.0, 100.0) * CAN_LITERS / 100.0

static func tank_liters(percent: float) -> float:
	return clampf(percent, 0.0, 100.0) * TANK_LITERS / 100.0
