package game.combat;

class DamageModel {
	public static function rollMelee(attacker:BattleUnit, defender:BattleUnit, rng:() -> Float):{ damage:Int, killed:Int, defenderTopHpAfter:Int } {
		return roll(attacker, defender, rng);
	}

	public static function rollShoot(attacker:BattleUnit, defender:BattleUnit, rng:() -> Float):{ damage:Int, killed:Int, defenderTopHpAfter:Int } {
		return roll(attacker, defender, rng);
	}

	static function roll(attacker:BattleUnit, defender:BattleUnit, rng:() -> Float):{ damage:Int, killed:Int, defenderTopHpAfter:Int } {
		var damage = TacticalDamageModel.calculateDamage({
			attackerType: attacker.unitType,
			attackerHp: attacker.internalHp,
			attackerAmmo: attacker.ammo,
			defenderType: defender.unitType,
			defenderHp: defender.internalHp,
			terrain: TerrainProfile.plain(),
			luck: Std.int(rng() * 10)
		});
		var hpAfter = defender.internalHp - damage;
		if (hpAfter < 0) hpAfter = 0;
		return { damage: damage, killed: hpAfter <= 0 ? 1 : 0, defenderTopHpAfter: hpAfter };
	}

	public static function killCalc(damage:Int, defender:BattleUnit):{ damage:Int, killed:Int, defenderTopHpAfter:Int } {
		var hpAfter = defender.internalHp - damage;
		if (hpAfter < 0) hpAfter = 0;
		return { damage: damage, killed: hpAfter <= 0 ? 1 : 0, defenderTopHpAfter: hpAfter };
	}
}
