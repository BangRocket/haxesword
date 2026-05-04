package strategy.combat;

class Spell {
	public var id:Int;
	public var name:String;
	public var manaCost:Int;
	public var basePower:Int; // damage per spell-power point

	public function new(id:Int, name:String, manaCost:Int, basePower:Int) {
		this.id = id;
		this.name = name;
		this.manaCost = manaCost;
		this.basePower = basePower;
	}
}

