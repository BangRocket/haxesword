package game.combat;

typedef TacticalDamageInput = {
	var attackerType:TacticalUnitType;
	var attackerHp:Int;
	var attackerAmmo:Int;
	var defenderType:TacticalUnitType;
	var defenderHp:Int;
	var terrain:TerrainProfile;
	var luck:Int;
	@:optional var defenderDefending:Bool;
	@:optional var attackerAtkMod:Int;  // percent; 100 = baseline
	@:optional var defenderDefMod:Int;  // percent; 100 = baseline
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

		// AW formula stages: HP scale → attack CO mod → luck → defense CO mod → terrain.
		var scaled = weapon.baseDamage * (attackerVisualHp / 10.0);
		var atkMod = (input.attackerAtkMod != null) ? input.attackerAtkMod : 100;
		var atkScaled = scaled * (atkMod / 100.0);
		var withLuck = atkScaled + luck;
		var defMod = (input.defenderDefMod != null && input.defenderDefMod > 0) ? input.defenderDefMod : 100;
		var afterDef = withLuck * (100.0 / defMod);
		var effectiveCover = input.terrain.cover + (input.defenderDefending == true ? 1 : 0);
		var coverReduction = effectiveCover * defenderVisualHp;
		return Std.int(Math.floor(Math.max(0, afterDef - coverReduction)));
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
