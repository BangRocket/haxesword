package strategy.core;

import strategy.world.Hero;
import strategy.world.Mine;

class Player {
	public var id:Int;
	public var name:String;
	public var isHuman:Bool;
	public var resources:Resources;
	public var heroes:Array<Hero>;
	public var dailyIncome:Resources;
	public var ownedMines:Array<Mine>;

	public function new(id:Int, name:String, isHuman:Bool, ?starter:Resources) {
		this.id = id;
		this.name = name;
		this.isHuman = isHuman;
		this.resources = starter == null ? new Resources() : starter;
		this.heroes = [];
		this.dailyIncome = new Resources();
		this.ownedMines = [];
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
	}

	public function onWeekStart(calendar:Calendar):Void {
		// Phase 12+ wires up creature growth, weekly events.
	}

	public function onMonthStart(calendar:Calendar):Void {
		// Phase 12+ wires up monthly events.
	}
}
