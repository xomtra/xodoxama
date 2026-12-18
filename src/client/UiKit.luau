--!strict
-- Tiny helpers for building the prototype UI in code (no image assets, nothing to upload).
local UiKit = {}

UiKit.FONT = Enum.Font.FredokaOne
UiKit.BG = Color3.fromRGB(32, 36, 52)
UiKit.CARD = Color3.fromRGB(50, 56, 78)
UiKit.TEXT = Color3.fromRGB(245, 245, 250)
UiKit.MUTED = Color3.fromRGB(175, 180, 200)
UiKit.ACCENT = Color3.fromRGB(255, 196, 60)
UiKit.GOOD = Color3.fromRGB(90, 200, 120)
UiKit.BLUE = Color3.fromRGB(90, 160, 255)
UiKit.RED = Color3.fromRGB(255, 110, 100)

type Props = { [string]: any }

function UiKit.new(className: string, props: Props, children: { Instance }?): any
	local inst = Instance.new(className)
	for key, value in props do
		if key ~= "Parent" then
			(inst :: any)[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = inst
	end
	if props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

function UiKit.corner(radius: number?): UICorner
	return UiKit.new("UICorner", { CornerRadius = UDim.new(0, radius or 12) })
end

function UiKit.padding(px: number): UIPadding
	return UiKit.new("UIPadding", {
		PaddingTop = UDim.new(0, px),
		PaddingBottom = UDim.new(0, px),
		PaddingLeft = UDim.new(0, px),
		PaddingRight = UDim.new(0, px),
	})
end

function UiKit.list(direction: Enum.FillDirection, gap: number): UIListLayout
	return UiKit.new("UIListLayout", {
		FillDirection = direction,
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	})
end

function UiKit.label(props: Props): TextLabel
	local defaults: Props = {
		BackgroundTransparency = 1,
		Font = UiKit.FONT,
		TextColor3 = UiKit.TEXT,
		TextScaled = true,
		TextWrapped = true,
	}
	for k, v in props do
		defaults[k] = v
	end
	return UiKit.new("TextLabel", defaults)
end

function UiKit.button(props: Props, onClick: () -> ()): TextButton
	local defaults: Props = {
		BackgroundColor3 = UiKit.ACCENT,
		Font = UiKit.FONT,
		TextColor3 = Color3.fromRGB(40, 30, 10),
		TextScaled = true,
		AutoButtonColor = true,
	}
	for k, v in props do
		defaults[k] = v
	end
	local button = UiKit.new("TextButton", defaults, { UiKit.corner(10), UiKit.padding(6) })
	button.Activated:Connect(onClick)
	return button
end

function UiKit.panel(props: Props): Frame
	local defaults: Props =
		{ BackgroundColor3 = UiKit.BG, BackgroundTransparency = 0.05, BorderSizePixel = 0 }
	for k, v in props do
		defaults[k] = v
	end
	return UiKit.new("Frame", defaults, { UiKit.corner(16) })
end

-- A spinning 3D preview of a model (used for the hatch reveal and the shop).
function UiKit.viewport(model: Model, props: Props): ViewportFrame
	local defaults: Props = { BackgroundTransparency = 1, Ambient = Color3.fromRGB(200, 200, 200) }
	for k, v in props do
		defaults[k] = v
	end
	local frame = UiKit.new("ViewportFrame", defaults)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 40
	camera.Parent = frame
	frame.CurrentCamera = camera
	model:PivotTo(CFrame.new())
	model.Parent = frame
	local _, size = model:GetBoundingBox()
	local distance = size.Magnitude * 1.3
	local angle = 0
	local function place()
		local eye = CFrame.Angles(0, angle, 0) * CFrame.new(0, size.Y * 0.35, -distance)
		camera.CFrame = CFrame.lookAt(eye.Position, Vector3.zero)
	end
	place()
	task.defer(function() -- deferred: the caller parents the frame first
		while frame.Parent do
			angle += 0.03
			place()
			task.wait(1 / 30)
		end
	end)
	return frame
end

return UiKit
