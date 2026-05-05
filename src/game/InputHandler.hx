package game;

import engine.Engine;
import hxd.Key as HxdKey;

class InputHandler {
	public var keys:Array<InputKey> = [];

	// Movement / confirm / cancel — kept across phases.
	public var up:InputKey;
	public var down:InputKey;
	public var left:InputKey;
	public var right:InputKey;
	public var attack:InputKey;       // confirm / select
	public var menu:InputKey;         // cancel / open menu

	// Mouse buttons.
	public var leftClick:InputKey;
	public var rightClick:InputKey;
	public var middleClick:InputKey;

	// Mouse position in 320x240 logical screen space.
	public var mouseX:Int = 0;
	public var mouseY:Int = 0;
	public var mouseDX:Int = 0;
	public var mouseDY:Int = 0;
	public var wheelDelta:Int = 0;     // wired up later when we need zoom/scroll

	// Modifiers — pure boolean state, no Key wrapper.
	public var shift:Bool = false;
	public var ctrl:Bool = false;
	public var alt:Bool = false;

	// Strategy hotkeys.
	public var endTurn:InputKey;       // Enter
	public var nextHero:InputKey;      // H
	public var sleepHero:InputKey;     // Z
	public var kingdomOverview:InputKey; // K
	public var townScreen:InputKey;    // T
	public var save:InputKey;          // F5
	public var load:InputKey;          // F9

	// Debug.
	public var debugMap:InputKey;      // Tab — cycle visible map
	public var debugInfo:InputKey;     // F1 — toggle debug overlay
	public var debugFog:InputKey;      // F3 — toggle fog rendering
	public var debugMenu:InputKey;     // F10 — toggle HaxeUI debug panel

	// Combat helpers (one-shot edges so keys can't auto-repeat).
	public var combatWait:InputKey;       // W
	public var combatDefend:InputKey;     // X / Space
	public var combatSpell:InputKey;      // M
	public var combatEndTurn:InputKey;    // E — end the active unit's turn

	// Hover state, set externally each tick by the active mode.
	public var hover:Hoverable;

	public function new() {
		up = new InputKey(this);
		down = new InputKey(this);
		left = new InputKey(this);
		right = new InputKey(this);
		attack = new InputKey(this);
		menu = new InputKey(this);
		leftClick = new InputKey(this);
		rightClick = new InputKey(this);
		middleClick = new InputKey(this);
		endTurn = new InputKey(this);
		nextHero = new InputKey(this);
		sleepHero = new InputKey(this);
		kingdomOverview = new InputKey(this);
		townScreen = new InputKey(this);
		save = new InputKey(this);
		load = new InputKey(this);
		debugMap = new InputKey(this);
		debugInfo = new InputKey(this);
		debugFog = new InputKey(this);
		debugMenu = new InputKey(this);
		combatWait = new InputKey(this);
		combatDefend = new InputKey(this);
		combatSpell = new InputKey(this);
		combatEndTurn = new InputKey(this);
	}

	public function releaseAll() {
		for (i in 0...keys.length) keys[i].releaseForFocusLoss();
		wheelDelta = 0;
		mouseDX = 0;
		mouseDY = 0;
	}

	public function tick() {
		for (i in 0...keys.length) keys[i].tick();
		// Wheel resets every tick — accumulates between ticks if/when wired.
		wheelDelta = 0;
	}

	public function updateKeys() {
		var window = hxd.Window.getInstance();

		// Mouse position in 320x240 logical space.
		var newMx = Std.int(window.mouseX * Engine.WIDTH / window.width);
		var newMy = Std.int(window.mouseY * Engine.HEIGHT / window.height);
		mouseDX = newMx - mouseX;
		mouseDY = newMy - mouseY;
		mouseX = newMx;
		mouseY = newMy;

		// Modifiers.
		shift = HxdKey.isDown(HxdKey.SHIFT);
		ctrl  = HxdKey.isDown(HxdKey.CTRL);
		alt   = HxdKey.isDown(HxdKey.ALT);

		// Movement / confirm / cancel.
		up.toggle(HxdKey.isDown(HxdKey.W) || HxdKey.isDown(HxdKey.UP) || HxdKey.isDown(HxdKey.NUMPAD_8));
		down.toggle(HxdKey.isDown(HxdKey.S) || HxdKey.isDown(HxdKey.DOWN) || HxdKey.isDown(HxdKey.NUMPAD_2));
		left.toggle(HxdKey.isDown(HxdKey.A) || HxdKey.isDown(HxdKey.LEFT) || HxdKey.isDown(HxdKey.NUMPAD_4));
		right.toggle(HxdKey.isDown(HxdKey.D) || HxdKey.isDown(HxdKey.RIGHT) || HxdKey.isDown(HxdKey.NUMPAD_6));
		attack.toggle(HxdKey.isDown(HxdKey.X) || HxdKey.isDown(HxdKey.SPACE));
		menu.toggle(HxdKey.isDown(HxdKey.ESCAPE) || HxdKey.isDown(HxdKey.C));

		// Mouse buttons.
		leftClick.toggle(HxdKey.isDown(HxdKey.MOUSE_LEFT));
		rightClick.toggle(HxdKey.isDown(HxdKey.MOUSE_RIGHT));
		middleClick.toggle(HxdKey.isDown(HxdKey.MOUSE_MIDDLE));

		// Strategy hotkeys.
		endTurn.toggle(HxdKey.isDown(HxdKey.ENTER));
		nextHero.toggle(HxdKey.isDown(HxdKey.H));
		sleepHero.toggle(HxdKey.isDown(HxdKey.Z));
		kingdomOverview.toggle(HxdKey.isDown(HxdKey.K));
		townScreen.toggle(HxdKey.isDown(HxdKey.T));
		save.toggle(HxdKey.isDown(HxdKey.F5));
		load.toggle(HxdKey.isDown(HxdKey.F9));

		// Debug.
		debugMap.toggle(HxdKey.isDown(HxdKey.TAB));
		debugInfo.toggle(HxdKey.isDown(HxdKey.F1));
		debugFog.toggle(HxdKey.isDown(HxdKey.F3));
		debugMenu.toggle(HxdKey.isDown(HxdKey.F10));
		combatWait.toggle(HxdKey.isDown(HxdKey.W));
		combatDefend.toggle(HxdKey.isDown(HxdKey.X) || HxdKey.isDown(HxdKey.SPACE));
		combatSpell.toggle(HxdKey.isDown(HxdKey.M));
		combatEndTurn.toggle(HxdKey.isDown(HxdKey.E));
	}

	/**
	 * Convert the current mouseX/mouseY into a (tx, ty) tile coordinate given
	 * the active camera offset and tile size in logical pixels. Caller is
	 * responsible for bounds-checking against its current map.
	 */
	public function screenToTile(camX:Int, camY:Int, tileSize:Int = 16):{tx:Int, ty:Int} {
		var tx = Math.floor((mouseX + camX) / tileSize);
		var ty = Math.floor((mouseY + camY) / tileSize);
		return { tx: tx, ty: ty };
	}
}

class InputKey {
	public var presses:Int = 0;
	public var absorbs:Int = 0;
	public var down:Bool = false;
	public var clicked:Bool = false;

	var handler:InputHandler;
	var ignoreUntilRelease:Bool = false;

	public function new(handler:InputHandler) {
		this.handler = handler;
		handler.keys.push(this);
	}

	public function toggle(pressed:Bool) {
		if (ignoreUntilRelease) {
			if (!pressed) ignoreUntilRelease = false;
			return;
		}
		if (pressed != down) {
			down = pressed;
			if (pressed) presses++;
		}
	}

	public function releaseForFocusLoss() {
		if (down) {
			down = false;
			ignoreUntilRelease = true;
		}
	}

	public function tick() {
		if (absorbs < presses) {
			absorbs++;
			clicked = true;
		} else {
			clicked = false;
		}
	}
}
