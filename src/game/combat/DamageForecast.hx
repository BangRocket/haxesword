package game.combat;

class DamageForecast {
	public var minDamage:Int = 0;
	public var maxDamage:Int = 0;
	public var midDamage:Int = 0;
	public var defenderHpAfterMin:Int = 0;
	public var defenderHpAfterMax:Int = 0;
	public var defenderHpAfterMid:Int = 0;
	public var counterMinDamage:Int = 0;
	public var counterMaxDamage:Int = 0;
	public var counterMidDamage:Int = 0;
	public var attackerHpAfterCounterMin:Int = 0;
	public var attackerHpAfterCounterMax:Int = 0;
	public var willTriggerRetaliation:Bool = false;

	public function new() {}

	public static function preview(action:BattleAction, scene:BattleScene):DamageForecast {
		var f = new DamageForecast();
		switch (action) {
			case MoveAndAttack(unit, path, target):
				var attackDistance = distanceAfterPath(unit, path, target);
				var defenderTerrain = scene.grid.terrainAt(target.x, target.y);
				var attackerLanding = landingTile(scene, unit, path);
				computePair(f, unit, target, defenderTerrain, scene);
				var attackWasDirect = !TacticalUnitDefs.get(unit.unitType).indirect;
				if (TacticalDamageModel.canCounter(unit.unitType, target.unitType, attackDistance, attackWasDirect, f.defenderHpAfterMid, target.ammo)) {
					f.willTriggerRetaliation = true;
					var c = new DamageForecast();
					computePair(c, target, unit, attackerLanding, scene);
					f.counterMinDamage = c.minDamage;
					f.counterMaxDamage = c.maxDamage;
					f.counterMidDamage = c.midDamage;
					f.attackerHpAfterCounterMin = clampHp(unit.internalHp - f.counterMinDamage);
					f.attackerHpAfterCounterMax = clampHp(unit.internalHp - f.counterMaxDamage);
				}
			case Shoot(unit, target):
				computePair(f, unit, target, scene.grid.terrainAt(target.x, target.y), scene);
			default:
		}
		return f;
	}

	static function computePair(out:DamageForecast, atk:BattleUnit, def:BattleUnit, terrain:TerrainProfile, scene:BattleScene):Void {
		out.minDamage = damage(atk, def, terrain, 0, scene);
		out.maxDamage = damage(atk, def, terrain, 9, scene);
		out.midDamage = damage(atk, def, terrain, 4, scene);
		out.defenderHpAfterMin = clampHp(def.internalHp - out.minDamage);
		out.defenderHpAfterMax = clampHp(def.internalHp - out.maxDamage);
		out.defenderHpAfterMid = clampHp(def.internalHp - out.midDamage);
	}

	static function clampHp(value:Int):Int {
		return value < 0 ? 0 : value;
	}

	static function damage(atk:BattleUnit, def:BattleUnit, terrain:TerrainProfile, luck:Int, scene:BattleScene):Int {
		return TacticalDamageModel.calculateDamage({
			attackerType: atk.unitType,
			attackerHp: atk.internalHp,
			attackerAmmo: atk.ammo,
			defenderType: def.unitType,
			defenderHp: def.internalHp,
			terrain: terrain,
			luck: luck,
			defenderDefending: def.defending,
			attackerAtkMod: scene.heroAtkMod(atk.side, atk.unitType),
			defenderDefMod: scene.heroDefMod(def.side, def.unitType)
		});
	}

	static function landingTile(scene:BattleScene, unit:BattleUnit, path:Array<Cell>):TerrainProfile {
		if (path != null && path.length > 0) {
			var dest = path[path.length - 1];
			return scene.grid.terrainAt(dest.x, dest.y);
		}
		return scene.grid.terrainAt(unit.x, unit.y);
	}

	static function distanceAfterPath(unit:BattleUnit, path:Array<Cell>, target:BattleUnit):Int {
		var sx = unit.x;
		var sy = unit.y;
		if (path != null && path.length > 0) {
			var dest = path[path.length - 1];
			sx = dest.x;
			sy = dest.y;
		}
		return Std.int(Math.abs(target.x - sx) + Math.abs(target.y - sy));
	}
}
