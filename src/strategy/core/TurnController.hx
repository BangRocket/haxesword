package strategy.core;

class TurnController {
	public var phase:Phase;
	public var calendar:Calendar;
	public var players:Array<Player>;
	public var humanPlayerId:Int;

	// AI turns auto-end after a short hold so the player can see the
	// transition. Phase 15 replaces this with real AI think time.
	public static inline var AI_TURN_HOLD_TICKS = 30;
	var aiHold:Int = 0;

	public function new(players:Array<Player>, humanPlayerId:Int) {
		this.players = players;
		this.humanPlayerId = humanPlayerId;
		this.calendar = new Calendar();
		this.phase = PlayerTurn(humanPlayerId);
		// Day 1 onDayStart for everyone (refill hero MP, etc).
		for (p in players) p.onDayStart(calendar);
	}

	public function tick():Void {
		switch (phase) {
			case PlayerTurn(id) if (id != humanPlayerId):
				if (aiHold > 0) {
					aiHold--;
					if (aiHold == 0) endTurn();
				} else {
					aiHold = AI_TURN_HOLD_TICKS;
				}
			case _:
		}
	}

	public function endTurn():Void {
		switch (phase) {
			case PlayerTurn(id):
				var nextId = nextActivePlayer(id);
				if (nextId == humanPlayerId) {
					phase = NewDay;
					advanceDay();
				} else {
					phase = PlayerTurn(nextId);
				}
			case _:
		}
	}

	function nextActivePlayer(currentId:Int):Int {
		var idx = -1;
		for (i in 0...players.length) if (players[i].id == currentId) { idx = i; break; }
		var n = players.length;
		// Walk forward; for now every player is "active" — no defeat tracking yet.
		return players[(idx + 1) % n].id;
	}

	function advanceDay():Void {
		calendar.advance();
		for (p in players) p.onDayStart(calendar);
		if (calendar.isFirstOfWeek())  for (p in players) p.onWeekStart(calendar);
		if (calendar.isFirstOfMonth()) for (p in players) p.onMonthStart(calendar);
		trace('[day ${calendar.day}] week ${calendar.week()} month ${calendar.month()}'
			+ (calendar.isFirstOfWeek()  ? "  WEEK_START"  : "")
			+ (calendar.isFirstOfMonth() ? "  MONTH_START" : ""));
		phase = PlayerTurn(humanPlayerId);
	}

	public inline function currentPlayer():Player {
		return switch (phase) {
			case PlayerTurn(id): findPlayer(id);
			case NewDay:         findPlayer(humanPlayerId);
		}
	}

	function findPlayer(id:Int):Player {
		for (p in players) if (p.id == id) return p;
		return null;
	}
}
