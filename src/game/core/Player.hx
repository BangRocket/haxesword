package game.core;

import game.exploration.Fog;
import game.exploration.Hero;
import game.exploration.Mine;
import game.exploration.Town;
import game.exploration.World;

class Player {
	public var id:Int;
	public var name:String;
	public var isHuman:Bool;
	public var resources:Resources;
	public var heroes:Array<Hero>;
	public var dailyIncome:Resources;
	public var ownedMines:Array<Mine>;
	public var ownedTowns:Array<Town>;
	public var fogByMap:Array<Fog>;

	public function new(id:Int, name:String, isHuman:Bool, ?starter:Resources) {
		this.id = id;
		this.name = name;
		this.isHuman = isHuman;
		this.resources = starter == null ? new Resources() : starter;
		this.heroes = [];
		this.dailyIncome = new Resources();
		this.ownedMines = [];
		this.ownedTowns = [];
		this.fogByMap = [];
	}

	public function initFog(world:World):Void {
		fogByMap = [for (m in world.maps) new Fog(m.w, m.h)];
	}

	/**
	 * Phase 14: refresh per-map fog from owned heroes / towns / mines.
	 * Call at the start of this player's turn.
	 */
	public function applyVision():Void {
		for (f in fogByMap) f.endTurnFade();
		for (h in heroes) {
			if (fogByMap[h.mapIdx] != null) fogByMap[h.mapIdx].reveal(h.x, h.y, h.scoutingRadius);
		}
		for (t in ownedTowns) {
			if (fogByMap[t.mapIdx] != null) fogByMap[t.mapIdx].reveal(t.x, t.y, 6);
		}
		for (m in ownedMines) {
			if (fogByMap[m.mapIdx] != null) fogByMap[m.mapIdx].reveal(m.x, m.y, 2);
		}
	}

	public function recomputeDailyIncome():Void {
		dailyIncome = new Resources();
		for (m in ownedMines) dailyIncome.addAmount(m.kind, m.dailyYield);
	}

	public function onDayStart(calendar:Calendar):Void {
		// Refill hero movement points + small mana regen.
		for (h in heroes) {
			h.movementRemaining = h.maxMovement;
			if (h.mana < h.knowledge * 10) h.mana++;
		}
		// Daily income from owned mines / dwellings / town treasury.
		resources.add(dailyIncome);
		for (t in ownedTowns) t.onDayStart();
	}

	public function onWeekStart(calendar:Calendar):Void {
		// Creature growth in built dwellings.
		for (t in ownedTowns) t.onWeekStart();
	}

	public function onMonthStart(calendar:Calendar):Void {
		// Phase 17+ monthly events.
	}
}
