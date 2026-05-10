package game.scenes;

import engine.gfx.Color;
import engine.gfx.Font;
import engine.gfx.Screen;
import game.InputHandler;
import game.Layout;
import game.Scene;
import game.SceneTransition;
import game.campaign.MissionResult;

class ResultScreen implements Scene {
	var result:MissionResult;
	var pendingTransition:SceneTransition = SceneTransition.None;
	var armed:Bool = false;

	public function new(result:MissionResult) {
		this.result = result;
	}

	public function tick(input:InputHandler):Void {
		if (pendingTransition != SceneTransition.None) return;

		if (!armed) {
			// Wait for a tick where no tracked key is held.
			var anyDown = false;
			for (k in input.keys) if (k.down) { anyDown = true; break; }
			if (!anyDown) armed = true;
			return;
		}

		for (k in input.keys) {
			if (k.clicked) {
				pendingTransition = SceneTransition.Quit;
				return;
			}
		}
	}

	public function render(screen:Screen, input:InputHandler):Void {
		screen.fillRect(0, 0, Layout.SCREEN_W, Layout.SCREEN_H, 0xFF000000);
		var title = result.won ? "VICTORY" : "DEFEAT";
		var titleColor = result.won ? 0xFFD0FF80 : 0xFFFF8080;
		var titleX = Std.int(Layout.SCREEN_W / 2 - title.length * 4);
		Font.draw(title, screen, titleX, 80, titleColor);
		drawCentered('Mission: ${result.missionId}', screen, 120, 0xFFFFFFFF);
		drawCentered('Turns: ${result.turnsTaken}',     screen, 140, 0xFFFFFFFF);
		drawCentered('Units lost: ${result.unitsLost}', screen, 160, 0xFFFFFFFF);
		drawCentered("Press any key to quit", screen, Layout.SCREEN_H - 40, 0xFF888888);
	}

	function drawCentered(msg:String, screen:Screen, y:Int, col:Int):Void {
		Font.draw(msg, screen, Std.int(Layout.SCREEN_W / 2 - msg.length * 4), y, col);
	}

	public function getTransition():SceneTransition {
		return pendingTransition;
	}

	public function dispose():Void {}
}
