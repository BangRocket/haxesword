package game.campaign;

class SideDef {
	public var id:String;
	public var displayName:String;
	public var isAi:Bool;
	public var units:Array<UnitPlacement>;
	public var startingFunds:Int;
	public var ownedTiles:Array<{x:Int, y:Int}>;

	public function new(id:String, displayName:String, isAi:Bool,
	                    units:Array<UnitPlacement>,
	                    startingFunds:Int = 0,
	                    ?ownedTiles:Array<{x:Int, y:Int}>) {
		this.id = id;
		this.displayName = displayName;
		this.isAi = isAi;
		this.units = units;
		this.startingFunds = startingFunds;
		this.ownedTiles = (ownedTiles == null) ? [] : ownedTiles;
	}
}
