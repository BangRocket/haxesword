package engine.entity.particle;

import engine.entity.Entity;
import engine.gfx.Color;
import engine.gfx.Screen;
import engine.gfx.SpriteId;
import engine.sound.Sound;

class SmashParticle extends Entity {
	public static var spriteId:SpriteId = SpriteId.NONE;

	static var pool:Array<SmashParticle> = [];

	private var time:Int = 0;

	public function new() {
		super();
	}

	public static function create(x:Int, y:Int):SmashParticle {
		var p = pool.length > 0 ? pool.pop() : new SmashParticle();
		p.removed = false;
		p.x = x;
		p.y = y;
		p.time = 0;
		Sound.monsterHurt.play();
		return p;
	}

	override public function onRemovedFromLevel() {
		pool.push(this);
	}

	override public function tick() {
		time++;
		if (time > 10) {
			remove();
		}
	}

	override public function render(screen:Screen) {
		var col = Color.get(-1, 555, 555, 555);
		screen.renderSpriteColored(x - 8, y - 8, spriteId, col, 2);
		screen.renderSpriteColored(x - 0, y - 8, spriteId, col, 3);
		screen.renderSpriteColored(x - 8, y - 0, spriteId, col, 0);
		screen.renderSpriteColored(x - 0, y - 0, spriteId, col, 1);
	}
}
