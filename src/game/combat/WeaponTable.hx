package game.combat;

class WeaponTable {
	static inline var N = 18;
	static var primary:Array<Array<Int>> = null;
	static var secondary:Array<Array<Int>> = null;

	public static function select(attacker:TacticalUnitType, defender:TacticalUnitType, ammo:Int):Null<WeaponProfile> {
		init();
		var a = TacticalUnitDefs.typeIndex(attacker);
		var d = TacticalUnitDefs.typeIndex(defender);
		var primaryDamage = primary[a][d];
		if (primaryDamage >= 0 && ammo > 0) return new WeaponProfile(primaryDamage, true);
		var secondaryDamage = secondary[a][d];
		if (secondaryDamage >= 0) return new WeaponProfile(secondaryDamage, false);
		if (primaryDamage >= 0 && TacticalUnitDefs.get(attacker).maxAmmo <= 0) return new WeaponProfile(primaryDamage, false);
		return null;
	}

	public static function canTarget(attacker:TacticalUnitType, defender:TacticalUnitType, ammo:Int):Bool {
		return select(attacker, defender, ammo) != null;
	}

	static function init():Void {
		if (primary != null) return;
		primary = emptyTable();
		secondary = emptyTable();

		// Source columns: LightInfantry, HeavyInfantry, Scout, Cavalry, HeavyCavalry,
		// Catapult, Trebuchet, Ballista, SkyBallista, FlyingSkirmisher, AirTransport,
		// Interceptor, SiegeFlier, Ferry, Warship, Submersible, Bombard, SupplyWagon.
		setSecondary(LightInfantry, [55, 45, 12, 5, 1, 14, 15, 5, 25, 7, 30, -1, -1, -1, -1, -1, -1, 14]);

		setPrimary(HeavyInfantry,   [65, 55, 85, 55, 15, 75, 70, 65, 85, -1, -1, -1, -1, -1, -1, -1, -1, 75]);
		setSecondary(HeavyInfantry, [55, 45, 85, 55, 15, 75, 70, 65, 85, -1, -1, -1, -1, -1, -1, -1, -1, 75]);

		setSecondary(Scout, [70, 65, 18, 6, 1, 20, 32, 6, 35, 9, 35, -1, -1, -1, -1, -1, -1, 20]);

		setPrimary(Cavalry,   [75, 65, 35, 55, 15, 45, 45, 5, 55, 10, 40, -1, -1, -1, -1, -1, -1, 45]);
		setSecondary(Cavalry, [70, 55, 6, 6, 1, 45, 45, 5, 55, 10, 35, -1, -1, -1, -1, -1, -1, 45]);

		setPrimary(HeavyCavalry,   [105, 95, 85, 55, 15, 65, 70, 15, 80, 35, 45, -1, -1, -1, -1, -1, -1, 65]);
		setSecondary(HeavyCavalry, [95, 90, 8, 5, 1, 55, 55, 8, 55, 10, 40, -1, -1, -1, -1, -1, -1, 55]);

		setPrimary(Catapult, [90, 85, 80, 70, 45, 75, 80, 75, 85, 65, 95, -1, -1, -1, -1, -1, -1, 75]);
		setPrimary(Trebuchet, [95, 90, 90, 80, 55, 80, 85, 80, 90, 75, 105, -1, -1, -1, -1, -1, -1, 80]);
		setPrimary(Ballista, [105, 95, 45, 8, 1, 50, 55, 7, 55, 12, 45, -1, -1, -1, -1, -1, -1, 50]);
		setPrimary(SkyBallista, [95, 90, 55, 25, 10, 65, 75, 35, 65, 65, 95, -1, -1, -1, -1, -1, -1, 65]);

		setPrimary(FlyingSkirmisher,   [75, 70, 55, 55, 25, 65, 60, 25, 65, -1, -1, -1, -1, -1, -1, -1, -1, 65]);
		setSecondary(FlyingSkirmisher, [35, 35, 20, 10, 1, 25, 30, 10, 10, -1, -1, -1, -1, -1, -1, -1, -1, 25]);

		setPrimary(Interceptor, [-1, -1, -1, -1, -1, -1, -1, -1, -1, 100, 100, 55, 65, -1, -1, -1, -1, -1]);
		setPrimary(SiegeFlier, [-1, -1, -1, -1, -1, -1, -1, -1, -1, 120, 120, 100, 100, 95, 85, -1, 75, -1]);

		setPrimary(Warship,   [-1, -1, -1, -1, -1, -1, -1, -1, -1, 115, 115, 55, 65, 25, 25, 90, 55, -1]);
		setSecondary(Warship, [-1, -1, -1, -1, -1, -1, -1, -1, -1, 115, 115, 55, 65, 25, 25, 90, 95, -1]);

		setPrimary(Submersible, [-1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 95, 95, 55, 50, -1]);
		setPrimary(Bombard, [95, 90, 90, 80, 55, 85, 85, 85, 95, -1, -1, -1, -1, 95, 95, 95, 50, 85]);
	}

	static function emptyTable():Array<Array<Int>> {
		return [for (_ in 0...N) [for (_ in 0...N) -1]];
	}

	static function setPrimary(type:TacticalUnitType, values:Array<Int>):Void {
		primary[TacticalUnitDefs.typeIndex(type)] = values;
	}

	static function setSecondary(type:TacticalUnitType, values:Array<Int>):Void {
		secondary[TacticalUnitDefs.typeIndex(type)] = values;
	}
}
