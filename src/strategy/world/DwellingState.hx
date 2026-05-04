package strategy.world;

class DwellingState {
	public var built:Bool;
	public var upgraded:Bool;
	public var available:Int;

	public function new(?available:Int = 0) {
		this.built = false;
		this.upgraded = false;
		this.available = available;
	}
}
