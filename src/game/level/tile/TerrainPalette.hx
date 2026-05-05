package game.level.tile;

class TerrainPalette {
	public var base:Int;
	public var transition:Int;
	public var water:Int;
	public var sandTransition:Int;
	public var terrainTransition:Int;

	public function new(base:Int = 0, transition:Int = 0, water:Int = 0,
	                    sandTransition:Int = 0, terrainTransition:Int = 0) {
		this.base = base;
		this.transition = transition;
		this.water = water;
		this.sandTransition = sandTransition;
		this.terrainTransition = terrainTransition;
	}

	public function color(slot:String):Int {
		return switch (slot) {
			case "transition": transition;
			case "water": water;
			case "sandTransition": sandTransition;
			case "terrainTransition": terrainTransition;
			default: base;
		}
	}
}
