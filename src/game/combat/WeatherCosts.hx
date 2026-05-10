package game.combat;

/**
 * Movement-cost adjustments from §6.4 / §10 of the AW spec.
 * Returns the base terrain cost plus a weather penalty; impassable
 * stays impassable. Currently keyed by terrain *name* — if the
 * terrain table grows beyond a handful, replace with an enum tag.
 */
class WeatherCosts {
	public static function adjustedCost(profile:TerrainProfile, mt:TacticalMovementType, weather:Weather):Int {
		var base = profile.costFor(mt);
		if (base <= 0) return base;
		return base + penalty(profile, mt, weather);
	}

	static function penalty(profile:TerrainProfile, mt:TacticalMovementType, weather:Weather):Int {
		return switch (weather) {
			case Clear: 0;
			case Rain:  rainPenalty(profile, mt);
			case Snow:  snowPenalty(profile, mt);
		}
	}

	static function rainPenalty(profile:TerrainProfile, mt:TacticalMovementType):Int {
		// Tires/Treads slowed on Plains and Woods; everyone else unaffected.
		if (mt != Tires && mt != Treads) return 0;
		return (profile.name == "Plain" || profile.name == "Woods") ? 1 : 0;
	}

	static function snowPenalty(profile:TerrainProfile, mt:TacticalMovementType):Int {
		// Air pays +1 on every tile.
		if (mt == Air) return 1;
		// (Old Hill snow penalty removed: elevation is now its own axis on
		// the grid, not a terrain name. Snow + elevation interaction can be
		// added back here once movement rules read elevation directly.)
		// Plains and Woods slow most ground units.
		if (profile.name == "Plain" || profile.name == "Woods") {
			if (mt == Foot || mt == Tires || mt == Treads) return 1;
		}
		// Sea/Lander on water tiles also slow.
		if (profile.name == "Water" && (mt == Sea || mt == Lander)) return 1;
		return 0;
	}
}
