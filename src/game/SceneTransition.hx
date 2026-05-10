package game;

import game.campaign.MissionResult;

enum SceneTransition {
	None;
	ToResult(result:MissionResult);
	Quit;
}
