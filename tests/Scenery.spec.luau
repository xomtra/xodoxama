local T = require("./TestKit")
local Scenery = require("../src/shared/Logic/Scenery")

local houses = Scenery.houses(7)
local trees = Scenery.trees(11, houses)

T.describe("Scenery", function()
	T.it("keeps every hill out of the play area and away from the river", function()
		for _, hill in Scenery.HILLS do
			local reach = Scenery.footprint(hill)
			T.expect(math.sqrt(hill.x * hill.x + hill.z * hill.z) - reach > Scenery.PLAY_RADIUS).toBe(true)
			for _, p in Scenery.riverPath(10) do
				local dx, dz = p.x - hill.x, p.z - hill.z
				T.expect(math.sqrt(dx * dx + dz * dz) - reach > Scenery.RIVER_WIDTH / 2).toBe(true)
			end
		end
	end)
	T.it("keeps the river north of the play area", function()
		for _, p in Scenery.riverPath(5) do
			T.expect(math.sqrt(p.x * p.x + p.z * p.z) > Scenery.PLAY_RADIUS + Scenery.RIVER_WIDTH / 2)
				.toBe(true)
		end
	end)
	T.it("makes Čerčanský chlum the highest hill", function()
		local best, top = "", -math.huge
		for _, hill in Scenery.HILLS do
			local y = Scenery.heightAt(hill.x, hill.z)
			if y > top then
				best, top = hill.name, y
			end
		end
		T.expect(best).toBe("Chlum")
	end)
	T.it("is flat ground in the play area and rises on the hills", function()
		T.expect(Scenery.heightAt(0, 0)).toBe(Scenery.GROUND_Y)
		T.expect(Scenery.heightAt(250, 250)).toBe(Scenery.GROUND_Y)
		local chlum = Scenery.HILLS[1]
		T.expect(Scenery.heightAt(chlum.x, chlum.z)).toBeNear(Scenery.GROUND_Y + chlum.height, 1e-6)
	end)
	T.it("puts no tree or house in the play area, in the river or on the railway", function()
		T.expect(#trees > 200).toBe(true)
		for _, t in trees do
			T.expect(math.sqrt(t.x * t.x + t.z * t.z) > Scenery.PLAY_RADIUS).toBe(true)
			T.expect(Scenery.nearRiver(t.x, t.z, 0)).toBe(false)
			T.expect(Scenery.nearRail(t.x, 10)).toBe(false)
		end
		T.expect(#houses >= 8).toBe(true)
		for _, h in houses do
			T.expect(Scenery.nearRiver(h.x, h.z, h.depth)).toBe(false)
			T.expect(Scenery.nearRail(h.x, 30)).toBe(false)
			T.expect(math.sqrt(h.x * h.x + h.z * h.z) > Scenery.PLAY_RADIUS).toBe(true)
		end
	end)
	T.it("runs the railway through Čerčanský chlum in a tunnel, not through the play area", function()
		local tunnels = Scenery.tunnels()
		T.expect(#tunnels >= 1).toBe(true)
		local chlum = Scenery.HILLS[1]
		local throughChlum = false
		for _, t in tunnels do
			T.expect(t.zTo > t.zFrom).toBe(true)
			if t.zFrom < chlum.z and t.zTo > chlum.z then
				throughChlum = true
			end
		end
		T.expect(throughChlum).toBe(true)
		T.expect(Scenery.RAIL_X > Scenery.PLAY_RADIUS + Scenery.TUNNEL_WIDTH).toBe(true)
	end)
	T.it("gives the same layout for the same seed", function()
		local again = Scenery.trees(11, Scenery.houses(7))
		T.expect(#again).toBe(#trees)
		T.expect(again[#again].x).toBe(trees[#trees].x)
	end)
	T.it("runs the train end to end, waits, then comes back the other way", function()
		local z0, d0 = Scenery.trainZ(0)
		T.expect(z0).toBe(-Scenery.EXTENT)
		T.expect(d0).toBe(1)
		local trip = Scenery.EXTENT * 2 / Scenery.TRAIN_SPEED
		T.expect(Scenery.trainZ(trip / 2) :: number).toBeNear(0, 1e-6)
		T.expect(Scenery.trainZ(trip + 1)).toBe(nil)
		local z2, d2 = Scenery.trainZ(trip + Scenery.TRAIN_PAUSE)
		T.expect(z2).toBe(Scenery.EXTENT)
		T.expect(d2).toBe(-1)
	end)
end)
