extends RefCounted
## Rule shared by every map: exactly one immutable sentinel outside cities.
enum MapKind { CITY, FIELD, DUNGEON, TEST }

static func sentinel_count(kind: MapKind) -> int:
	return 0 if kind == MapKind.CITY else 1
