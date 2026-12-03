--!strict
-- Audio registry. Asset IDs are intentionally EMPTY: we do not ship audio we have not verified
-- ownership/licensing for. Fill in "rbxassetid://<id>" for assets you own or that are
-- licensed for your experience (e.g. from your own Creator Store uploads). Empty = silently skipped.
-- See docs/ASSET_REGISTRY.md for the list of sounds still needed.

export type SoundDef = { id: string, volume: number, pitchJitter: number?, looped: boolean? }

return {
	Music = {
		cafe_lofi = { id = "", volume = 0.35, looped = true },
		village_acoustic = { id = "", volume = 0.35, looped = true },
	} :: { [string]: SoundDef },
	Ambience = {
		cafe_murmur = { id = "", volume = 0.25, looped = true },
		birds_wind = { id = "", volume = 0.2, looped = true },
	} :: { [string]: SoundDef },
	Sfx = {
		ui_click = { id = "", volume = 0.5, pitchJitter = 0.05 },
		ui_open = { id = "", volume = 0.4 },
		cup_place = { id = "", volume = 0.6, pitchJitter = 0.08 },
		pour = { id = "", volume = 0.6, pitchJitter = 0.05 },
		kettle_bubble = { id = "", volume = 0.5 },
		pearls_drop = { id = "", volume = 0.6, pitchJitter = 0.1 },
		ice_rattle = { id = "", volume = 0.6, pitchJitter = 0.1 },
		shake = { id = "", volume = 0.6, pitchJitter = 0.1 },
		seal_click = { id = "", volume = 0.7 },
		straw_pop = { id = "", volume = 0.7, pitchJitter = 0.05 },
		coins = { id = "", volume = 0.6, pitchJitter = 0.05 },
		happy_customer = { id = "", volume = 0.5 },
		recipe_discovered = { id = "", volume = 0.7 },
		upgrade = { id = "", volume = 0.6 },
		perfect = { id = "", volume = 0.6 },
		gentle_oops = { id = "", volume = 0.4 },
	} :: { [string]: SoundDef },
}
