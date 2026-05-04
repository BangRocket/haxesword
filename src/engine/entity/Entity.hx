package engine.entity;

import engine.gfx.Screen;
import engine.level.Level;

class Entity {
	public var random = new engine.utils.Random();
	public var x:Int;
	public var y:Int;
	public var removed:Bool;
	public var level:Level;

	public function new() {}

	public function render(screen:Screen) {}

	public function tick() {}

	public function remove() {
		removed = true;
	}

	public function onRemovedFromLevel() {}

	public final function init(level:Level) {
		this.level = level;
	}

	public function getLightRadius():Int {
		return 0;
	}
}
