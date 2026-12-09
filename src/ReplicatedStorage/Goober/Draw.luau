-- Draw: tiny helpers for building cartoon shapes out of UI frames.
-- Used by the head definitions, the renderer and the collection UI.
local Style = require(script.Parent.Style)

local Draw = {}

function Draw.new(class, props, parent)
	local i = Instance.new(class)
	for k, v in props do
		i[k] = v
	end
	if parent then
		i.Parent = parent
	end
	return i
end

function Draw.box(parent, props)
	props.BorderSizePixel = 0
	return Draw.new("Frame", props, parent)
end

function Draw.corner(p, r)
	return Draw.new("UICorner", { CornerRadius = r or UDim.new(0.2, 0) }, p)
end

function Draw.round(p)
	return Draw.corner(p, UDim.new(1, 0))
end

function Draw.stroke(p, th, col)
	return Draw.new("UIStroke", {
		Thickness = th or 3,
		Color = col or Style.INK,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Round,
	}, p)
end

-- chunky outlined label
function Draw.text(parent, props, outline)
	props.BackgroundTransparency = 1
	props.Font = props.Font or Style.Fonts.title
	props.TextScaled = true
	props.TextColor3 = props.TextColor3 or Style.WHITE
	local l = Draw.new("TextLabel", props, parent)
	if outline ~= false then
		Draw.new("UIStroke", { Thickness = outline or 2.5, Color = Style.INK }, l)
	end
	return l
end

function Draw.darker(c, a)
	return c:Lerp(Style.INK, a or 0.4)
end

function Draw.lighter(c, a)
	return c:Lerp(Style.WHITE, a or 0.35)
end

-- one merged silhouette from several rounded pieces: outlined copies underneath,
-- plain fills on top, so the pieces join with no inner lines.
-- piece = { x, y, w, h (scale of parent), r = corner (0..0.5), rot = degrees, color = Color3 }
function Draw.blob(parent, pieces, color, th, z)
	z = z or 1
	local fills = {}
	for pass = 1, 2 do
		for _, p in pieces do
			local f = Draw.box(parent, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(p[1], p[2]),
				Size = UDim2.fromScale(p[3], p[4]),
				Rotation = p.rot or 0,
				BackgroundColor3 = p.color or color,
				ZIndex = z + pass - 1,
			})
			Draw.corner(f, UDim.new(p.r or 0.5, 0))
			if pass == 1 then
				Draw.stroke(f, th)
			else
				table.insert(fills, f)
			end
		end
	end
	return fills
end

return Draw
