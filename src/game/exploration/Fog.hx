package game.exploration;

class Fog {
	public static inline var UNSEEN   = 0;
	public static inline var EXPLORED = 1;
	public static inline var VISIBLE  = 2;

	public var w:Int;
	public var h:Int;
	public var states:Array<Int>;

	public function new(w:Int, h:Int) {
		this.w = w;
		this.h = h;
		this.states = [for (_ in 0...w * h) UNSEEN];
	}

	public inline function get(x:Int, y:Int):Int
		return (x < 0 || y < 0 || x >= w || y >= h) ? UNSEEN : states[x + y * w];

	public function reveal(cx:Int, cy:Int, r:Int):Void {
		var rsq = r * r;
		for (y in (cy - r)...(cy + r + 1)) {
			if (y < 0 || y >= h) continue;
			for (x in (cx - r)...(cx + r + 1)) {
				if (x < 0 || x >= w) continue;
				var dx = x - cx, dy = y - cy;
				if (dx * dx + dy * dy <= rsq) states[x + y * w] = VISIBLE;
			}
		}
	}

	/** At end-of-turn fade visible cells back to explored. */
	public function endTurnFade():Void {
		for (i in 0...states.length) if (states[i] == VISIBLE) states[i] = EXPLORED;
	}
}
