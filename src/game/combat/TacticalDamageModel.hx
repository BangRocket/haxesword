package game.combat;

typedef TacticalDamageInput = {
	var attackerType:TacticalUnitType;
	var attackerHp:Int;
	var attackerAmmo:Int;
	var defenderType:TacticalUnitType;
	var defenderHp:Int;
	var terrain:TerrainProfile;
	var luck:Int;
}

class TacticalDamageModel {
	public static function visualHp(internalHp:Int):Int {
		if (internalHp <= 0) return 0;
		if (internalHp > 100) internalHp = 100;
		return Std.int(Math.ceil(internalHp / 10.0));
	}

	public static function canAttackAfterMove(type:TacticalUnitType):Bool {
		return TacticalUnitDefs.get(type).canAttackAfterMove();
	}

	public static function calculateDamage(input:TacticalDamageInput):Int {
		var weapon = WeaponTable.select(input.attackerType, input.defenderType, input.attackerAmmo);
		if (weapon == null) return 0;
		var attackerVisualHp = visualHp(input.attackerHp);
		var defenderVisualHp = visualHp(input.defenderHp);
		if (attackerVisualHp <= 0 || defenderVisualHp <= 0) return 0;
		var luck = input.luck;
		if (luck < 0) luck = 0;
		if (luck > 9) luck = 9;

		var scaled = weapon.baseDamage * (attackerVisualHp / 10.0);
		var withLuck = scaled + luck;
		var coverReduction = input.terrain.cover * defenderVisualHp;
		return Std.int(Math.floor(Math.max(0, withLuck - coverReduction)));
	}

	public static function weaponUsesPrimaryAmmo(attacker:TacticalUnitType, defender:TacticalUnitType, ammo:Int):Bool {
		var weapon = WeaponTable.select(attacker, defender, ammo);
		return weapon != null && weapon.usesPrimaryAmmo;
	}

	public static function inRange(attacker:TacticalUnitType, distance:Int):Bool {
		var def = TacticalUnitDefs.get(attacker);
		return def.canAttack() && distance >= def.minRange && distance <= def.maxRange;
	}

	public static function canCounter(originalAttacker:TacticalUnitType, defender:TacticalUnitType,
	                                  distance:Int, originalAttackWasDirect:Bool,
	                                  defenderHpAfter:Int, defenderAmmo:Int):Bool {
		if (!originalAttackWasDirect) return false;
		if (defenderHpAfter <= 0) return false;
		var def = TacticalUnitDefs.get(defender);
		if (def.indirect) return false;
		if (!inRange(defender, distance)) return false;
		return WeaponTable.canTarget(defender, originalAttacker, defenderAmmo);
	}
}
