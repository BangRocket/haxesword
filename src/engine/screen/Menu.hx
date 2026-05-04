package engine.screen;

import engine.Engine;
import game.InputHandler;
import engine.gfx.Screen;

class Menu {
	var engine:Engine;
	var input:InputHandler;

	public function new() {}

	public function init(engine:Engine, input:InputHandler) {
		this.input = input;
		this.engine = engine;
	}

	public function tick() {}

	public function render(screen:Screen) {}
}
