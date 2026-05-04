package strategy.combat;

class DamageForecast {
	public var minDamage:Int = 0;
	public var maxDamage:Int = 0;
	public var midDamage:Int = 0;
	public var killsMin:Int = 0;
	public var killsMax:Int = 0;
	public var killsMid:Int = 0;
	public var counterMinDamage:Int = 0;
	public var counterMaxDamage:Int = 0;
	public var counterKillsMin:Int = 0;
	public var counterKillsMax:Int = 0;
	public var willTriggerRetaliation:Bool = false;

	public function new() {}

	public static function preview(action:BattleAction, scene:BattleScene):DamageForecast {
		var f = new DamageForecast();
		switch (action) {
			case MoveAndAttack(unit, _, target):
				computePair(f, unit, target);
				if (target.retaliationsLeft > 0 && target.isAlive()) {
					f.willTriggerRetaliation = true;
					var c = new DamageForecast();
					computePair(c, target, unit);
					f.counterMinDamage = c.minDamage;
					f.counterMaxDamage = c.maxDamage;
					f.counterKillsMin = c.killsMin;
					f.counterKillsMax = c.killsMax;
				}
			case Shoot(unit, target):
				computePair(f, unit, target);
			default:
		}
		return f;
	}

	static function computePair(out:DamageForecast, atk:BattleUnit, def:BattleUnit):Void {
		var baseMin = atk.creature.damageMin * atk.count;
		var baseMax = atk.creature.damageMax * atk.count;
		var baseMid = Std.int((baseMin + baseMax) / 2);
		var defStat = def.creature.defense + (def.defending ? Std.int(def.creature.defense / 5 + 1) : 0);
		out.minDamage = DamageModel.applyAtkDef(baseMin, atk.creature.attack, defStat);
		out.maxDamage = DamageModel.applyAtkDef(baseMax, atk.creature.attack, defStat);
		out.midDamage = DamageModel.applyAtkDef(baseMid, atk.creature.attack, defStat);
		out.killsMin = killsFor(out.minDamage, def);
		out.killsMid = killsFor(out.midDamage, def);
		out.killsMax = killsFor(out.maxDamage, def);
	}

	static function killsFor(damage:Int, def:BattleUnit):Int {
		var hpPool = (def.count - 1) * def.creature.hp + def.topHp;
		if (damage >= hpPool) return def.count;
		var afterTop = damage - def.topHp;
		if (afterTop < 0) return 0;
		return 1 + Std.int(afterTop / def.creature.hp);
	}
}
