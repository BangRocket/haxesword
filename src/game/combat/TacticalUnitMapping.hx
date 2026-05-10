package game.combat;

class TacticalUnitMapping {
	public static function fromCreature(creature:Creature):TacticalUnitType {
		return switch (creature.id) {
			case 1: LightInfantry;   // Pikeman
			case 2: Catapult;        // Archer
			case 3: LightInfantry;   // Goblin
			case 4: Scout;           // Wolf
			case 5: Cavalry;         // Swordsman
			case 6: HeavyCavalry;    // Cavalier
			default: LightInfantry;
		}
	}
}
