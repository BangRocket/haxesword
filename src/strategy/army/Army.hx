package strategy.army;

class Army {
	public var stacks:Array<CreatureStack>;

	public function new(?stacks:Array<CreatureStack>) {
		this.stacks = stacks == null ? [] : stacks;
	}
}
