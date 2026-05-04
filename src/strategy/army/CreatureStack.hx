package strategy.army;

class CreatureStack {
	public var creature:Creature;
	public var count:Int;

	public function new(creature:Creature, count:Int) {
		this.creature = creature;
		this.count = count;
	}
}
