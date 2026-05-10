package game.campaign;

import game.combat.Creature;
import game.combat.Creatures;
import game.combat.TacticalUnitType;

class TacticalUnitInverse {
	public static function toCreature(type:TacticalUnitType):Creature {
		Creatures.init();
		return switch (type) {
			case LightInfantry: Creatures.PIKEMAN;
			case Catapult:      Creatures.ARCHER;
			case Scout:         Creatures.WOLF;
			case Cavalry:       Creatures.SWORDSMAN;
			case HeavyCavalry:  Creatures.CAVALIER;
			default:            Creatures.PIKEMAN;
		}
	}

	public static function defaultCount(type:TacticalUnitType):Int {
		return switch (type) {
			case LightInfantry: 30;
			case Catapult:      20;
			case Scout:         15;
			case Cavalry:       20;
			case HeavyCavalry:  8;
			default:            30;
		}
	}
}
