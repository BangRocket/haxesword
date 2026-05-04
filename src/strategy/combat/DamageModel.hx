package strategy.combat;

class DamageModel {
	/**
	 * HoMM3-style damage modifier from attack/defense delta.
	 * +5% per attack point above defense, capped at +300%.
	 * -2.5% per defense point above attack, capped at -70%.
	 */
	public static function applyAtkDef(base:Int, atk:Int, def:Int):Int {
		if (atk > def) {
			var bonus = 0.05 * (atk - def);
			if (bonus > 3.0) bonus = 3.0;
			return Std.int(base * (1.0 + bonus));
		} else if (def > atk) {
			var penalty = 0.025 * (def - atk);
			if (penalty > 0.7) penalty = 0.7;
			return Std.int(base * (1.0 - penalty));
		}
		return base;
	}

	public static function rollMelee(attacker:BattleUnit, defender:BattleUnit, rng:() -> Float):{ damage:Int, killed:Int, defenderTopHpAfter:Int } {
		return roll(attacker, defender, rng);
	}

	public static function rollShoot(attacker:BattleUnit, defender:BattleUnit, rng:() -> Float):{ damage:Int, killed:Int, defenderTopHpAfter:Int } {
		return roll(attacker, defender, rng);
	}

	static function roll(attacker:BattleUnit, defender:BattleUnit, rng:() -> Float):{ damage:Int, killed:Int, defenderTopHpAfter:Int } {
		var dmin = attacker.creature.damageMin;
		var dmax = attacker.creature.damageMax;
		var base = 0;
		for (_ in 0...attacker.count) base += dmin + Std.int(rng() * (dmax - dmin + 1));
		var defStat = defender.creature.defense + (defender.defending ? Std.int(defender.creature.defense / 5 + 1) : 0);
		var modified = applyAtkDef(base, attacker.creature.attack, defStat);
		return killCalc(modified, defender);
	}

	/**
	 * Drains damage through the top creature first; on kill, restore the
	 * next creature's HP and continue subtracting the remainder.
	 */
	public static function killCalc(damage:Int, defender:BattleUnit):{ damage:Int, killed:Int, defenderTopHpAfter:Int } {
		var killed = 0;
		var rem = damage;
		var topHp = defender.topHp;
		var count = defender.count;
		while (rem > 0 && count > 0) {
			if (rem >= topHp) {
				rem -= topHp;
				killed++;
				count--;
				topHp = defender.creature.hp;
			} else {
				topHp -= rem;
				rem = 0;
			}
		}
		if (count <= 0) topHp = 0;
		return { damage: damage, killed: killed, defenderTopHpAfter: topHp };
	}
}
