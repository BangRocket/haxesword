package game.combat;

/**
 * Hero archetype identity. Each hero owns exactly one doctrine, which
 * applies passive atk/def modifiers to units in matching categories.
 *
 * Categories are EXCLUSIVE — every unit type maps to exactly one. This
 * keeps balancing predictable; future revisions could let units belong to
 * multiple categories (a Bombard would be both Naval and Indirect, etc.)
 * but that's a follow-up.
 */
enum DoctrineCategory {
	Foot;
	Direct;
	Indirect;
	Air;
	Naval;
}

/**
 * Per-category atk/def deltas added to the existing flat hero level
 * scalar. Math is additive: `mod% = 100 + heroLevelStat·5 + delta`. AW
 * uses multiplicative composition; we go additive at our 1–20 stat range
 * to avoid 3× damage explosions.
 */
class Doctrine {
	public var name:String;
	public var description:String;
	public var atkByCategory:Map<DoctrineCategory, Int>;
	public var defByCategory:Map<DoctrineCategory, Int>;

	public function new(name:String, description:String) {
		this.name = name;
		this.description = description;
		this.atkByCategory = new Map();
		this.defByCategory = new Map();
	}

	public inline function atk(c:DoctrineCategory):Int {
		var v = atkByCategory.get(c);
		return v == null ? 0 : v;
	}

	public inline function def(c:DoctrineCategory):Int {
		var v = defByCategory.get(c);
		return v == null ? 0 : v;
	}

	function setAtk(c:DoctrineCategory, v:Int):Doctrine { atkByCategory.set(c, v); return this; }
	function setDef(c:DoctrineCategory, v:Int):Doctrine { defByCategory.set(c, v); return this; }

	/**
	 * Maps a tactical unit type to its primary doctrine category. Air > Sea
	 * > Indirect > Foot > Direct, so a flying indirect (none today) would
	 * still register as Air, and Bombard (sea + indirect) registers as Naval.
	 */
	public static function categoryOf(type:TacticalUnitType):DoctrineCategory {
		var def = TacticalUnitDefs.get(type);
		return switch (def.movementType) {
			case Air: Air;
			case Sea, Lander: Naval;
			default:
				if (def.indirect) Indirect;
				else if (def.movementType == Foot || def.movementType == Boot) Foot;
				else Direct;
		};
	}

	// ---- starter doctrines ----

	public static function disciplined():Doctrine {
		var d = new Doctrine("Disciplined", "Steady leader. Modest bonus to all troops.");
		for (c in [Foot, Direct, Indirect, Air, Naval]) { d.setAtk(c, 5); d.setDef(c, 5); }
		return d;
	}

	public static function frontliner():Doctrine {
		var d = new Doctrine("Frontliner", "Direct combat specialist.");
		d.setAtk(Direct, 20); d.setDef(Direct, 5);
		d.setAtk(Indirect, -5);
		return d;
	}

	public static function bowmaster():Doctrine {
		var d = new Doctrine("Bowmaster", "Indirect-fire specialist.");
		d.setAtk(Indirect, 25);
		d.setAtk(Direct, -10);
		return d;
	}

	public static function skylord():Doctrine {
		var d = new Doctrine("Skylord", "Air superiority commander.");
		d.setAtk(Air, 20); d.setDef(Air, 10);
		d.setAtk(Naval, -10);
		return d;
	}

	public static function seaCaptain():Doctrine {
		var d = new Doctrine("Sea Captain", "Naval specialist.");
		d.setAtk(Naval, 15); d.setDef(Naval, 15);
		return d;
	}

	public static function vanguard():Doctrine {
		var d = new Doctrine("Vanguard", "Foot-soldier captain.");
		d.setAtk(Foot, 20); d.setDef(Foot, 10);
		return d;
	}
}
