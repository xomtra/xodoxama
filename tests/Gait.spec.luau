local T = require("./TestKit")
local Gait = require("../src/shared/Logic/Gait")

T.describe("Gait", function()
	T.it("standing still keeps the legs straight", function()
		local pose = Gait.pose(1.2, 0, 3)
		for _, name in { "upperLegL", "upperLegR", "lowerLegL", "lowerLegR" } do
			T.expect(pose[name].swing).toBe(0)
		end
	end)
	T.it("arms still sway a little when standing", function()
		local moved = false
		for t = 0, 3, 0.25 do
			moved = moved or math.abs(Gait.pose(0, 0, t).upperArmL.swing) > 0.02
		end
		T.expect(moved).toBe(true)
	end)
	T.it("legs swing opposite each other and the arm goes against its leg", function()
		local pose = Gait.pose(math.pi / 2, 1, 0)
		T.expect(pose.upperLegL.swing > 0).toBe(true)
		T.expect(pose.upperLegR.swing < 0).toBe(true)
		T.expect(pose.upperLegL.swing).toBeNear(-pose.upperLegR.swing, 1e-9)
		T.expect(pose.upperArmL.swing < 0).toBe(true)
	end)
	T.it("knees only bend backward and elbows only forward", function()
		for phase = 0, 2 * math.pi, 0.1 do
			local pose = Gait.pose(phase, 1.3, phase)
			T.expect(pose.lowerLegL.swing <= 0 and pose.lowerLegR.swing <= 0).toBe(true)
			T.expect(pose.lowerArmL.swing > 0 and pose.lowerArmR.swing > 0).toBe(true)
		end
	end)
	T.it("never swings a limb past a right angle", function()
		local worst = 0
		for phase = 0, 2 * math.pi, 0.05 do
			for _, joint in Gait.pose(phase, 1.3, phase * 3) do
				worst = math.max(worst, math.abs(joint.swing), math.abs(joint.flail))
			end
		end
		T.expect(worst < math.pi / 2).toBe(true)
	end)
	T.it("walk amount follows speed and is capped", function()
		T.expect(Gait.walkAmount(0, 5)).toBe(0)
		T.expect(Gait.walkAmount(5, 5)).toBe(1)
		T.expect(Gait.walkAmount(50, 5)).toBe(1.3)
	end)
	T.it("phase stays within one cycle", function()
		local phase = Gait.advance(6, 100, 8)
		T.expect(phase >= 0 and phase < 2 * math.pi).toBe(true)
	end)
	T.it("in flight both wings beat up and down together and never stop", function()
		local up, down, beat = false, false, 0
		for t = 0, 3, 0.05 do
			beat = Gait.flyBeat(beat, 0.05, 0)
			local pose = Gait.fly(beat, t, 0)
			T.expect(pose.wingL.flail).toBeNear(pose.wingR.flail, 1e-9)
			up = up or pose.wingL.flail > 0.2
			down = down or pose.wingL.flail < -0.2
		end
		T.expect(up and down).toBe(true)
	end)
	T.it("in flight the wings stay within a sane range, also when swooping", function()
		for t = 0, 5, 0.1 do
			local pose = Gait.fly(t * 5, t, 1.3)
			for _, joint in pose do
				T.expect(math.abs(joint.swing) < 0.6 and math.abs(joint.flail) < 0.7).toBe(true)
			end
		end
	end)
	T.it("in flight a change of speed doesn't make the wings jump", function()
		-- Long after the start, the effort changes between two frames: the beat moves on only a little.
		local beat = Gait.flyBeat(0, 500, 0.2)
		local nextBeat = Gait.flyBeat(beat, 1 / 60, 1)
		local step = (nextBeat - beat) % (2 * math.pi)
		T.expect(step > 0 and step < 0.1).toBe(true)
	end)
	T.it("the tail wags both ways and never stops", function()
		local left, right = false, false
		for t = 0, 2, 0.05 do
			local wag = Gait.pose(0, 0, t).tail.wag or 0
			left = left or wag > 0.2
			right = right or wag < -0.2
			T.expect(math.abs(wag) <= Gait.TAIL_WAG + 1e-9).toBe(true)
		end
		T.expect(left and right).toBe(true)
	end)
	T.it("the tongue goes out, pants and comes back in", function()
		T.expect(Gait.tongue(0)).toBe(0)
		T.expect(Gait.tongue(Gait.TONGUE_MOVE + 0.5) > 0.75).toBe(true)
		T.expect(Gait.tongue(Gait.TONGUE_CYCLE - 0.1)).toBe(0)
		for t = 0, 8, 0.01 do
			local out = Gait.tongue(t, 0.3)
			T.expect(out >= 0 and out <= 1).toBe(true)
		end
	end)
end)
