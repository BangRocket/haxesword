package game.campaign;

class EconomyConfig {
	public var startingFunds:Int;
	public var fundsPerCity:Int;

	public function new(startingFunds:Int = 0, fundsPerCity:Int = 1000) {
		this.startingFunds = startingFunds;
		this.fundsPerCity = fundsPerCity;
	}
}
