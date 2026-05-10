package game;

import engine.gfx.Screen;

interface Scene {
	function tick(input:InputHandler):Void;
	function render(screen:Screen, input:InputHandler):Void;
	function getTransition():SceneTransition;
	function dispose():Void;
}
