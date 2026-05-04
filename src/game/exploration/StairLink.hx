package game.exploration;

typedef MapPos = { map:Int, x:Int, y:Int };

class StairLink {
	public var a:MapPos;
	public var b:MapPos;
	public var oneWay:Bool;
	public var traversalCostExtra:Int;
	public var requirement:Null<TraversalRequirement>;

	public function new(a:MapPos, b:MapPos, oneWay:Bool = false, costExtra:Int = 0, requirement:Null<TraversalRequirement> = null) {
		this.a = a;
		this.b = b;
		this.oneWay = oneWay;
		this.traversalCostExtra = costExtra;
		this.requirement = requirement;
	}
}

// Hero-aware Custom variant deferred until Phase 7 introduces Hero.
enum TraversalRequirement {
	NeedArtifact(id:Int);
	NeedHeroLevel(level:Int);
	NeedSpell(id:Int);
}
