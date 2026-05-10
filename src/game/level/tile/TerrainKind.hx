package game.level.tile;

/**
 * Rendering-time terrain category. Distinct from `game.campaign.TerrainKind`
 * which describes authored mission terrain (Plain, Forest, Mountain, etc.).
 * `BattleRenderer` maps `TerrainProfile` (mechanical) to this enum.
 */
enum TerrainKind {
	Grass;
	Cliff;
	WaterDeep;
	Bridge;
	Bush;
}
