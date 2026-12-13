--!nocheck
-- Roblox simulado, para rodar o script do cliente fora do Roblox (com o interpretador `luau`).
-- Não desenha nada: imita o bastante da API (Vector3, CFrame, instâncias, serviços, eventos e o
-- agendador de tarefas) para o jogo carregar e rodar quadros. Um erro de Lua de verdade (chamar
-- uma função que não existe, somar nil...) aparece aqui antes de chegar ao Roblox.
-- Uso: tools/testar.py monta um arquivo com este simulado e os scripts, e o executa.

local SIM = {erros = {}, avisos = 0, clock = 0, shared = {}}

-------------------------------------------------------------------------------- Vector3 / Vector2
local Vector3 = {}
local V3 = {}
V3.__index = function(v, k)
	if k == "X" then return rawget(v, 1) elseif k == "Y" then return rawget(v, 2) elseif k == "Z" then return rawget(v, 3)
	elseif k == "Magnitude" then return math.sqrt(v[1] * v[1] + v[2] * v[2] + v[3] * v[3])
	elseif k == "Unit" then local m = math.sqrt(v[1] * v[1] + v[2] * v[2] + v[3] * v[3]) if m < 1e-12 then return Vector3.new(0 / 0, 0 / 0, 0 / 0) end return Vector3.new(v[1] / m, v[2] / m, v[3] / m)
	end
	return V3[k]
end
local function isV3(v) return type(v) == "table" and getmetatable(v) == V3 end
function Vector3.new(x, y, z) return setmetatable({x or 0, y or 0, z or 0}, V3) end
V3.__add = function(a, b) return Vector3.new(a[1] + b[1], a[2] + b[2], a[3] + b[3]) end
V3.__sub = function(a, b) return Vector3.new(a[1] - b[1], a[2] - b[2], a[3] - b[3]) end
V3.__unm = function(a) return Vector3.new(-a[1], -a[2], -a[3]) end
V3.__mul = function(a, b)
	if type(a) == "number" then return Vector3.new(b[1] * a, b[2] * a, b[3] * a) end
	if type(b) == "number" then return Vector3.new(a[1] * b, a[2] * b, a[3] * b) end
	assert(isV3(a) and isV3(b), "Vector3 * tipo inválido")
	return Vector3.new(a[1] * b[1], a[2] * b[2], a[3] * b[3])
end
V3.__div = function(a, b)
	if type(b) == "number" then return Vector3.new(a[1] / b, a[2] / b, a[3] / b) end
	if type(a) == "number" then return Vector3.new(a / b[1], a / b[2], a / b[3]) end
	return Vector3.new(a[1] / b[1], a[2] / b[2], a[3] / b[3])
end
V3.__eq = function(a, b) return a[1] == b[1] and a[2] == b[2] and a[3] == b[3] end
V3.__tostring = function(a) return string.format("%g, %g, %g", a[1], a[2], a[3]) end
function V3.Dot(a, b) return a[1] * b[1] + a[2] * b[2] + a[3] * b[3] end
function V3.Cross(a, b) return Vector3.new(a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1]) end
function V3.Lerp(a, b, t) return a + (b - a) * t end
function V3.Min(a, b) return Vector3.new(math.min(a[1], b[1]), math.min(a[2], b[2]), math.min(a[3], b[3])) end
function V3.Max(a, b) return Vector3.new(math.max(a[1], b[1]), math.max(a[2], b[2]), math.max(a[3], b[3])) end
function V3.Abs(a) return Vector3.new(math.abs(a[1]), math.abs(a[2]), math.abs(a[3])) end
function V3.FuzzyEq(a, b, e) return (a - b).Magnitude <= (e or 1e-5) end
Vector3.zero = Vector3.new(0, 0, 0)
Vector3.one = Vector3.new(1, 1, 1)
Vector3.xAxis, Vector3.yAxis, Vector3.zAxis = Vector3.new(1, 0, 0), Vector3.new(0, 1, 0), Vector3.new(0, 0, 1)

local Vector2 = {}
local V2 = {}
V2.__index = function(v, k)
	if k == "X" then return rawget(v, 1) elseif k == "Y" then return rawget(v, 2)
	elseif k == "Magnitude" then return math.sqrt(v[1] * v[1] + v[2] * v[2])
	elseif k == "Unit" then local m = math.sqrt(v[1] * v[1] + v[2] * v[2]) return Vector2.new(v[1] / m, v[2] / m) end
	return V2[k]
end
function Vector2.new(x, y) return setmetatable({x or 0, y or 0}, V2) end
V2.__add = function(a, b) return Vector2.new(a[1] + b[1], a[2] + b[2]) end
V2.__sub = function(a, b) return Vector2.new(a[1] - b[1], a[2] - b[2]) end
V2.__unm = function(a) return Vector2.new(-a[1], -a[2]) end
V2.__mul = function(a, b)
	if type(a) == "number" then return Vector2.new(b[1] * a, b[2] * a) end
	if type(b) == "number" then return Vector2.new(a[1] * b, a[2] * b) end
	return Vector2.new(a[1] * b[1], a[2] * b[2])
end
V2.__div = function(a, b) if type(b) == "number" then return Vector2.new(a[1] / b, a[2] / b) end return Vector2.new(a[1] / b[1], a[2] / b[2]) end
function V2.Dot(a, b) return a[1] * b[1] + a[2] * b[2] end
function V2.Lerp(a, b, t) return a + (b - a) * t end
Vector2.zero = Vector2.new(0, 0)

-------------------------------------------------------------------------------- CFrame (matriz 3x4 de verdade)
local CFrame = {}
local CF = {}
local function cfnew(x, y, z, r) -- r: {r00,r01,r02,r10,r11,r12,r20,r21,r22}
	return setmetatable({p = {x, y, z}, r = r or {1, 0, 0, 0, 1, 0, 0, 0, 1}}, CF)
end
local function isCF(c) return type(c) == "table" and getmetatable(c) == CF end
local function rotv(r, x, y, z) return r[1] * x + r[2] * y + r[3] * z, r[4] * x + r[5] * y + r[6] * z, r[7] * x + r[8] * y + r[9] * z end
local function rmul(a, b)
	local o = {}
	for i = 0, 2 do
		for j = 0, 2 do
			o[i * 3 + j + 1] = a[i * 3 + 1] * b[j + 1] + a[i * 3 + 2] * b[3 + j + 1] + a[i * 3 + 3] * b[6 + j + 1]
		end
	end
	return o
end
local function rT(r) return {r[1], r[4], r[7], r[2], r[5], r[8], r[3], r[6], r[9]} end
CF.__index = function(c, k)
	if k == "Position" or k == "p" then return Vector3.new(c.p[1], c.p[2], c.p[3])
	elseif k == "X" then return c.p[1] elseif k == "Y" then return c.p[2] elseif k == "Z" then return c.p[3]
	elseif k == "Rotation" then return cfnew(0, 0, 0, c.r)
	elseif k == "XVector" or k == "RightVector" then return Vector3.new(c.r[1], c.r[4], c.r[7])
	elseif k == "YVector" or k == "UpVector" then return Vector3.new(c.r[2], c.r[5], c.r[8])
	elseif k == "ZVector" then return Vector3.new(c.r[3], c.r[6], c.r[9])
	elseif k == "LookVector" then return Vector3.new(-c.r[3], -c.r[6], -c.r[9])
	end
	return CF[k]
end
CF.__mul = function(a, b)
	if isV3(b) then
		local x, y, z = rotv(a.r, b[1], b[2], b[3])
		return Vector3.new(x + a.p[1], y + a.p[2], z + a.p[3])
	end
	assert(isCF(a) and isCF(b), "CFrame * tipo inválido")
	local x, y, z = rotv(a.r, b.p[1], b.p[2], b.p[3])
	return cfnew(x + a.p[1], y + a.p[2], z + a.p[3], rmul(a.r, b.r))
end
CF.__add = function(a, v) assert(isV3(v), "CFrame + precisa de Vector3") return cfnew(a.p[1] + v[1], a.p[2] + v[2], a.p[3] + v[3], a.r) end
CF.__sub = function(a, v) assert(isV3(v), "CFrame - precisa de Vector3") return cfnew(a.p[1] - v[1], a.p[2] - v[2], a.p[3] - v[3], a.r) end
CF.__eq = function(a, b) for i = 1, 9 do if a.r[i] ~= b.r[i] then return false end end return a.p[1] == b.p[1] and a.p[2] == b.p[2] and a.p[3] == b.p[3] end
CF.__tostring = function(c) return string.format("CFrame(%g, %g, %g)", c.p[1], c.p[2], c.p[3]) end
function CF.Inverse(c)
	local t = rT(c.r)
	local x, y, z = rotv(t, c.p[1], c.p[2], c.p[3])
	return cfnew(-x, -y, -z, t)
end
function CF.ToObjectSpace(a, b) return a:Inverse() * b end
function CF.ToWorldSpace(a, b) return a * b end
function CF.PointToObjectSpace(a, v) return a:Inverse() * v end
function CF.PointToWorldSpace(a, v) return a * v end
function CF.VectorToObjectSpace(a, v) local x, y, z = rotv(rT(a.r), v[1], v[2], v[3]) return Vector3.new(x, y, z) end
function CF.VectorToWorldSpace(a, v) local x, y, z = rotv(a.r, v[1], v[2], v[3]) return Vector3.new(x, y, z) end
function CF.Lerp(a, b, t)
	local r = (t < 0.5) and a.r or b.r
	return cfnew(a.p[1] + (b.p[1] - a.p[1]) * t, a.p[2] + (b.p[2] - a.p[2]) * t, a.p[3] + (b.p[3] - a.p[3]) * t, r)
end
function CF.GetComponents(c) return c.p[1], c.p[2], c.p[3], table.unpack(c.r) end
CF.components = CF.GetComponents
function CF.ToEulerAnglesXYZ(c)
	local r = c.r
	local y = math.asin(math.clamp(r[3], -1, 1))
	return math.atan2(-r[6], r[9]), y, math.atan2(-r[2], r[1])
end
function CF.ToOrientation(c) return c:ToEulerAnglesXYZ() end
local function rx(a) local c, s = math.cos(a), math.sin(a) return {1, 0, 0, 0, c, -s, 0, s, c} end
local function ry(a) local c, s = math.cos(a), math.sin(a) return {c, 0, s, 0, 1, 0, -s, 0, c} end
local function rz(a) local c, s = math.cos(a), math.sin(a) return {c, -s, 0, s, c, 0, 0, 0, 1} end
function CFrame.new(a, b, c, ...)
	if a == nil then return cfnew(0, 0, 0) end
	if isV3(a) then
		if isV3(b) then return CFrame.lookAt(a, b) end
		return cfnew(a[1], a[2], a[3])
	end
	local extra = {...}
	if #extra == 9 then return cfnew(a, b, c, extra) end
	assert(type(a) == "number" and type(b) == "number" and type(c) == "number", "CFrame.new: argumentos inválidos")
	return cfnew(a, b, c)
end
function CFrame.Angles(x, y, z)
	assert(type(x) == "number" and type(y) == "number" and type(z) == "number", "CFrame.Angles: argumentos inválidos")
	return cfnew(0, 0, 0, rmul(rmul(rx(x), ry(y)), rz(z)))
end
CFrame.fromEulerAnglesXYZ = CFrame.Angles
function CFrame.fromOrientation(x, y, z) return cfnew(0, 0, 0, rmul(rmul(ry(y), rx(x)), rz(z))) end
function CFrame.fromAxisAngle(axis, a)
	local u = axis.Unit
	local x, y, z = u[1], u[2], u[3]
	local c, s = math.cos(a), math.sin(a)
	local t = 1 - c
	return cfnew(0, 0, 0, {t * x * x + c, t * x * y - s * z, t * x * z + s * y, t * x * y + s * z, t * y * y + c, t * y * z - s * x, t * x * z - s * y, t * y * z + s * x, t * z * z + c})
end
function CFrame.fromMatrix(p, vx, vy, vz)
	vz = vz or vx:Cross(vy)
	return cfnew(p[1], p[2], p[3], {vx[1], vy[1], vz[1], vx[2], vy[2], vz[2], vx[3], vy[3], vz[3]})
end
function CFrame.lookAt(eye, target, up)
	up = up or Vector3.new(0, 1, 0)
	local look = (target - eye)
	if look.Magnitude < 1e-9 then return cfnew(eye[1], eye[2], eye[3]) end
	look = look.Unit
	local right = look:Cross(up)
	if right.Magnitude < 1e-6 then right = Vector3.new(1, 0, 0) end
	right = right.Unit
	local upv = right:Cross(look)
	return CFrame.fromMatrix(eye, right, upv, -look)
end
CFrame.identity = cfnew(0, 0, 0)

-------------------------------------------------------------------------------- tipos simples
local function registro(nome, campos)
	local mt = {__index = function(t, k) return rawget(t, "_" .. k) end, __tostring = function() return nome end}
	return function(...)
		local args = {...}
		local o = {_tipo = nome}
		for i, c in ipairs(campos) do o["_" .. c] = args[i] end
		return setmetatable(o, mt)
	end
end
local Color3 = {}
local C3 = {}
C3.__index = function(c, k)
	if k == "R" then return rawget(c, 1) elseif k == "G" then return rawget(c, 2) elseif k == "B" then return rawget(c, 3) end
	return C3[k]
end
function Color3.new(r, g, b) return setmetatable({r or 0, g or 0, b or 0}, C3) end
function Color3.fromRGB(r, g, b) return Color3.new((r or 0) / 255, (g or 0) / 255, (b or 0) / 255) end
function Color3.fromHSV(h, s, v) return Color3.new(v, v, v) end
function Color3.fromHex(h) return Color3.new(0.5, 0.5, 0.5) end
function C3.Lerp(a, b, t) return Color3.new(a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t) end
function C3.ToHSV(c) return 0, 0, math.max(c[1], c[2], c[3]) end
C3.__eq = function(a, b) return a[1] == b[1] and a[2] == b[2] and a[3] == b[3] end

local UDim = {new = registro("UDim", {"Scale", "Offset"})}
local UDimMT = {}
local UDim2 = {}
local U2 = {}
U2.__index = function(u, k)
	if k == "X" then return UDim.new(u[1], u[2]) elseif k == "Y" then return UDim.new(u[3], u[4])
	elseif k == "Width" then return UDim.new(u[1], u[2]) elseif k == "Height" then return UDim.new(u[3], u[4]) end
	return U2[k]
end
function UDim2.new(a, b, c, d) return setmetatable({a or 0, b or 0, c or 0, d or 0}, U2) end
function UDim2.fromScale(a, b) return UDim2.new(a, 0, b, 0) end
function UDim2.fromOffset(a, b) return UDim2.new(0, a, 0, b) end
U2.__add = function(a, b) return UDim2.new(a[1] + b[1], a[2] + b[2], a[3] + b[3], a[4] + b[4]) end
U2.__sub = function(a, b) return UDim2.new(a[1] - b[1], a[2] - b[2], a[3] - b[3], a[4] - b[4]) end
function U2.Lerp(a, b, t) return UDim2.new(a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, a[4] + (b[4] - a[4]) * t) end
local function seq(nome) return {new = function(...) return {_tipo = nome, args = {...}} end} end
local NumberSequence, ColorSequence, NumberRange = seq("NumberSequence"), seq("ColorSequence"), seq("NumberRange")
local NumberSequenceKeypoint, ColorSequenceKeypoint = seq("NumberSequenceKeypoint"), seq("ColorSequenceKeypoint")
local TweenInfo, Rect, PhysicalProperties, BrickColor, Font = seq("TweenInfo"), seq("Rect"), seq("PhysicalProperties"), seq("BrickColor"), seq("Font")
local Random = {new = function(s)
	local r = {}
	function r:NextNumber(a, b) a, b = a or 0, b or 1 return a + (b - a) * math.random() end
	function r:NextInteger(a, b) return math.random(a, b) end
	return r
end}
local RaycastParams = {new = function() return {FilterDescendantsInstances = {}} end}
local OverlapParams = RaycastParams

-- Enum: Enum.X.Y devolve sempre o mesmo objeto, para comparar com ==
local function enumProxy(nome)
	local cache = {}
	return setmetatable({}, {
		__index = function(_, k)
			if k == "Name" then return nome end
			if k == "GetEnumItems" then return function() return {} end end
			if not cache[k] then cache[k] = enumProxy(nome .. "." .. k) end
			return cache[k]
		end,
		__tostring = function() return "Enum." .. nome end,
	})
end
local Enum = enumProxy("")

-------------------------------------------------------------------------------- eventos e agendador
local filas = {} -- {co, acorda, args}
local function agenda(co, quando, ...) table.insert(filas, {co = co, t = quando, args = {...}}) end
local function retoma(co, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then table.insert(SIM.erros, "tarefa: " .. tostring(err) .. "\n" .. debug.traceback(co)) end
end
local function chamaSeguro(onde, fn, ...)
	local co = coroutine.create(fn)
	retoma(co, ...)
end
local function Evento(nome)
	local e = {_tipo = "RBXScriptSignal", nome = nome, cons = {}}
	function e:Connect(fn)
		local c = {Connected = true}
		function c:Disconnect() c.Connected = false end
		table.insert(e.cons, {fn = fn, c = c})
		return c
	end
	e.connect = e.Connect
	e.Once = e.Connect
	function e:Wait()
		local co = coroutine.running()
		agenda(co, SIM.clock + 1 / 30)
		return coroutine.yield()
	end
	function e:Fire(...)
		for _, k in ipairs(e.cons) do if k.c.Connected then chamaSeguro(nome, k.fn, ...) end end
	end
	return e
end
local task = {}
function task.wait(t)
	t = t or 0
	local co = coroutine.running()
	agenda(co, SIM.clock + math.max(t, 1 / 60))
	coroutine.yield()
	return t
end
function task.spawn(fn, ...)
	if type(fn) == "thread" then retoma(fn, ...) return fn end
	local co = coroutine.create(fn)
	retoma(co, ...)
	return co
end
function task.defer(fn, ...) local co = coroutine.create(fn) agenda(co, SIM.clock, ...) return co end
function task.delay(t, fn, ...) local co = coroutine.create(fn) agenda(co, SIM.clock + (t or 0), ...) return co end
function task.cancel(co) for i = #filas, 1, -1 do if filas[i].co == co then table.remove(filas, i) end end end

-------------------------------------------------------------------------------- instâncias
local HERANCA = {
	Part = {"BasePart", "PVInstance"}, MeshPart = {"BasePart", "PVInstance"}, WedgePart = {"BasePart", "PVInstance"},
	UnionOperation = {"BasePart", "PVInstance"}, TrussPart = {"BasePart", "PVInstance"}, Terrain = {"BasePart", "PVInstance"},
	Model = {"PVInstance"}, Workspace = {"Model", "PVInstance"},
	TextLabel = {"GuiObject", "GuiBase2d"}, TextButton = {"GuiObject", "GuiButton", "GuiBase2d"}, ImageLabel = {"GuiObject", "GuiBase2d"},
	ImageButton = {"GuiObject", "GuiButton", "GuiBase2d"}, Frame = {"GuiObject", "GuiBase2d"}, ScrollingFrame = {"GuiObject", "GuiBase2d"},
	TextBox = {"GuiObject", "GuiBase2d"}, ViewportFrame = {"GuiObject", "GuiBase2d"}, ScreenGui = {"LayerCollector", "GuiBase2d"},
	SpecialMesh = {"DataModelMesh"}, Decal = {"FaceInstance"}, Texture = {"Decal", "FaceInstance"},
	Script = {"BaseScript", "LuaSourceContainer"}, LocalScript = {"Script", "BaseScript", "LuaSourceContainer"}, ModuleScript = {"LuaSourceContainer"},
	PointLight = {"Light"}, SpotLight = {"Light"}, SurfaceLight = {"Light"}, Bone = {"Attachment"},
}
local EVENTOS = {MouseButton1Click = 1, MouseButton1Down = 1, MouseButton1Up = 1, Activated = 1, InputBegan = 1, InputChanged = 1, InputEnded = 1,
	Changed = 1, ChildAdded = 1, ChildRemoved = 1, DescendantAdded = 1, DescendantRemoving = 1, Touched = 1, TouchEnded = 1, Ended = 1,
	Completed = 1, Destroying = 1, AncestryChanged = 1, MouseEnter = 1, MouseLeave = 1, FocusLost = 1, Focused = 1, Heartbeat = 1,
	RenderStepped = 1, Stepped = 1, PreRender = 1, PostSimulation = 1, PreSimulation = 1, CharacterAdded = 1, CharacterRemoving = 1,
	PlayerAdded = 1, PlayerRemoving = 1, OnClientEvent = 1, OnServerEvent = 1, Event = 1, TouchStarted = 1, TouchMoved = 1,
	TouchTap = 1, TouchPinch = 1, TouchPan = 1, TouchSwipe = 1, LastInputTypeChanged = 1, WindowFocused = 1, Played = 1, Loaded = 1}
local PADRAO = {
	BasePart = function() return {Size = Vector3.new(4, 1, 2), CFrame = CFrame.new(), Transparency = 0, Anchored = false, CanCollide = true,
		CanQuery = true, CanTouch = true, CastShadow = true, Color = Color3.new(0.6, 0.6, 0.6), Reflectance = 0, LocalTransparencyModifier = 0} end,
	GuiObject = function() return {Visible = true, Size = UDim2.new(), Position = UDim2.new(), AnchorPoint = Vector2.new(), BackgroundTransparency = 0,
		AbsoluteSize = Vector2.new(100, 40), AbsolutePosition = Vector2.new(0, 0), Text = "", TextTransparency = 0, ZIndex = 1, LayoutOrder = 0,
		Rotation = 0, ImageTransparency = 0, BackgroundColor3 = Color3.new(), TextColor3 = Color3.new(), CanvasPosition = Vector2.new(),
		CanvasSize = UDim2.new(), AbsoluteCanvasSize = Vector2.new(0, 0), TextBounds = Vector2.new(50, 14)} end,
	ScreenGui = function() return {Enabled = true, AbsoluteSize = Vector2.new(1000, 600)} end,
	Camera = function() return {CFrame = CFrame.new(0, 20, 0), FieldOfView = 70, ViewportSize = Vector2.new(1000, 600), Focus = CFrame.new()} end,
	Sound = function() return {Volume = 0.5, Playing = false, TimePosition = 0, IsLoaded = true, TimeLength = 1, PlaybackSpeed = 1} end,
	Model = function() return {} end,
}
local Inst = {}
local ehInst = {}
local function classes(c)
	local l = {c, "Instance"}
	for _, h in ipairs(HERANCA[c] or {}) do l[#l + 1] = h end
	return l
end
local metodos = {}
local function novaInst(classe, nome)
	local o = {_classe = classe, _props = {Name = nome or classe}, _filhos = {}, _attr = {}, _ev = {}}
	for _, c in ipairs(classes(classe)) do
		if PADRAO[c] then for k, v in pairs(PADRAO[c]()) do o._props[k] = v end end
	end
	ehInst[o] = true
	return setmetatable(o, Inst)
end
Inst.__index = function(o, k)
	if k == "ClassName" then return o._classe end
	if k == "Parent" then return o._pai end
	if k == "Position" and o._props.CFrame then return o._props.CFrame.Position end
	if k == "Orientation" then return Vector3.new() end
	local v = o._props[k]
	if v ~= nil then return v end
	if metodos[k] then return metodos[k] end
	if EVENTOS[k] then o._ev[k] = o._ev[k] or Evento(k) return o._ev[k] end
	for _, f in ipairs(o._filhos) do if f._props.Name == k then return f end end
	local fb = rawget(o, "_fallback")
	if fb then return fb(o, k) end
	return nil
end
Inst.__newindex = function(o, k, v)
	if k == "Parent" then
		if o._destruido and v ~= nil then error("The Parent property of " .. tostring(o._props.Name) .. " is locked") end
		if o._pai then
			local l = o._pai._filhos
			for i = #l, 1, -1 do if l[i] == o then table.remove(l, i) end end
		end
		o._pai = v
		if v then table.insert(v._filhos, o) end
		return
	end
	if k == "Position" and o._props.CFrame then
		assert(isV3(v), "Position precisa de Vector3")
		o._props.CFrame = CFrame.new(v) * o._props.CFrame.Rotation
		return
	end
	if k == "CFrame" then assert(isCF(v), "CFrame precisa de CFrame, veio " .. typeof(v)) end
	if k == "Size" and o._props.Size ~= nil and isV3(o._props.Size) then assert(isV3(v), "Size precisa de Vector3") end
	if k == "Text" then v = tostring(v) end
	o._props[k] = v
end
Inst.__tostring = function(o) return o._props.Name end
function metodos.IsA(o, c) for _, x in ipairs(classes(o._classe)) do if x == c then return true end end return false end
function metodos.GetChildren(o) local l = {} for i, f in ipairs(o._filhos) do l[i] = f end return l end
function metodos.GetDescendants(o)
	local l = {}
	local function rec(x) for _, f in ipairs(x._filhos) do l[#l + 1] = f rec(f) end end
	rec(o)
	return l
end
function metodos.FindFirstChild(o, nome, rec)
	for _, f in ipairs(o._filhos) do if f._props.Name == nome then return f end end
	if rec then for _, f in ipairs(o._filhos) do local r = metodos.FindFirstChild(f, nome, true) if r then return r end end end
	return nil
end
function metodos.FindFirstChildWhichIsA(o, c, rec)
	for _, f in ipairs(o._filhos) do if f:IsA(c) then return f end end
	if rec then for _, f in ipairs(o._filhos) do local r = metodos.FindFirstChildWhichIsA(f, c, true) if r then return r end end end
	return nil
end
function metodos.FindFirstChildOfClass(o, c) for _, f in ipairs(o._filhos) do if f._classe == c then return f end end return nil end
function metodos.FindFirstAncestor(o, nome) local p = o._pai while p do if p._props.Name == nome then return p end p = p._pai end return nil end
function metodos.FindFirstAncestorWhichIsA(o, c) local p = o._pai while p do if p:IsA(c) then return p end p = p._pai end return nil end
function metodos.IsDescendantOf(o, a) local p = o._pai while p do if p == a then return true end p = p._pai end return false end
function metodos.WaitForChild(o, nome, tempo)
	local f = metodos.FindFirstChild(o, nome)
	if f then return f end
	if tempo then return nil end
	error("WaitForChild esperaria para sempre por " .. tostring(nome) .. " em " .. tostring(o._props.Name))
end
function metodos.ClearAllChildren(o) for _, f in ipairs(metodos.GetChildren(o)) do f:Destroy() end end
function metodos.Destroy(o)
	o.Parent = nil
	rawset(o, "_destruido", true)
	for _, f in ipairs(metodos.GetChildren(o)) do f:Destroy() end
end
function metodos.Remove(o) o.Parent = nil end
function metodos.Clone(o)
	local c = novaInst(o._classe)
	for k, v in pairs(o._props) do c._props[k] = v end
	for k, v in pairs(o._attr) do c._attr[k] = v end
	rawset(c, "_fallback", rawget(o, "_fallback"))
	for _, f in ipairs(o._filhos) do metodos.Clone(f).Parent = c end
	return c
end
function metodos.SetAttribute(o, k, v) o._attr[k] = v end
function metodos.GetAttribute(o, k) return o._attr[k] end
function metodos.GetAttributes(o) return o._attr end
function metodos.GetAttributeChangedSignal(o, k) o._ev["attr" .. k] = o._ev["attr" .. k] or Evento("attr" .. k) return o._ev["attr" .. k] end
function metodos.GetPropertyChangedSignal(o, k) o._ev["prop" .. k] = o._ev["prop" .. k] or Evento("prop" .. k) return o._ev["prop" .. k] end
function metodos.GetFullName(o) return o._props.Name end
-- modelos: caixa, pivô, escala
local function partesDe(o)
	local l = {}
	if o:IsA("BasePart") then l[1] = o end
	for _, d in ipairs(metodos.GetDescendants(o)) do if d:IsA("BasePart") then l[#l + 1] = d end end
	return l
end
function metodos.GetBoundingBox(o)
	local ps = partesDe(o)
	if #ps == 0 then return CFrame.new(), Vector3.new() end
	local mn, mx = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, p in ipairs(ps) do
		local cf, s = p._props.CFrame, p._props.Size / 2
		for _, sx in ipairs({-1, 1}) do for _, sy in ipairs({-1, 1}) do for _, sz in ipairs({-1, 1}) do
			local q = cf * Vector3.new(s.X * sx, s.Y * sy, s.Z * sz)
			mn, mx = mn:Min(q), mx:Max(q)
		end end end
	end
	return CFrame.new((mn + mx) / 2), mx - mn
end
function metodos.GetExtentsSize(o) local _, s = metodos.GetBoundingBox(o) return s end
function metodos.GetPivot(o)
	if o:IsA("BasePart") then return o._props.CFrame end
	if o._props.WorldPivot then return o._props.WorldPivot end
	if o._props.PrimaryPart then return o._props.PrimaryPart._props.CFrame end
	return (metodos.GetBoundingBox(o))
end
function metodos.PivotTo(o, cf)
	assert(isCF(cf), "PivotTo precisa de CFrame")
	local d = cf * metodos.GetPivot(o):Inverse()
	for _, p in ipairs(partesDe(o)) do p._props.CFrame = d * p._props.CFrame end
	if not o:IsA("BasePart") then o._props.WorldPivot = cf end
end
function metodos.SetPrimaryPartCFrame(o, cf) metodos.PivotTo(o, cf) end
function metodos.GetScale(o) return o._props._escala or 1 end
function metodos.ScaleTo(o, s)
	assert(type(s) == "number" and s > 0 and s == s, "ScaleTo: escala inválida " .. tostring(s))
	local k = s / (o._props._escala or 1)
	local piv = metodos.GetPivot(o)
	for _, p in ipairs(partesDe(o)) do
		local rel = piv:Inverse() * p._props.CFrame
		p._props.CFrame = piv * (CFrame.new(rel.Position * k) * rel.Rotation)
		p._props.Size = p._props.Size * k
	end
	o._props._escala = s
end
function metodos.MoveTo(o, v) metodos.PivotTo(o, CFrame.new(v)) end
function metodos.TranslateBy(o, v) metodos.PivotTo(o, metodos.GetPivot(o) + v) end
-- interface e câmera
function metodos.WorldToViewportPoint(o, v) return Vector3.new(500, 300, 10), true end
function metodos.WorldToScreenPoint(o, v) return Vector3.new(500, 300, 10), true end
function metodos.ScreenPointToRay(o, x, y) return {Origin = Vector3.new(), Direction = Vector3.new(0, 0, -1)} end
function metodos.ViewportPointToRay(o, x, y) return {Origin = Vector3.new(), Direction = Vector3.new(0, 0, -1)} end
function metodos.TweenPosition() return true end
function metodos.TweenSize() return true end
function metodos.TweenSizeAndPosition() return true end
function metodos.CaptureFocus() end
function metodos.ReleaseFocus() end
-- som e animação
function metodos.Play(o) o._props.Playing = true end
function metodos.Stop(o) o._props.Playing = false end
function metodos.Pause(o) o._props.Playing = false end
function metodos.Resume(o) o._props.Playing = true end
function metodos.LoadAnimation(o) return novaInst("AnimationTrack") end
-- remotos
function metodos.FireServer() end
function metodos.InvokeServer(o) return {} end
function metodos.FireClient() end
function metodos.FireAllClients() end
-- física (o cliente não usa, mas não deve quebrar)
function metodos.SetNetworkOwner() end
function metodos.GetMass() return 1 end
function metodos.ApplyImpulse() end
function metodos.BreakJoints() end
function metodos.GetTouchingParts() return {} end
function metodos.Raycast(o) return nil end
function metodos.BulkMoveTo(o, partes, cfs)
	for i, p in ipairs(partes) do assert(isCF(cfs[i]), "BulkMoveTo: CFrame inválido") p._props.CFrame = cfs[i] end
end
function metodos.GetPartBoundsInBox() return {} end
function metodos.GetPartBoundsInRadius() return {} end
function metodos.GetPartsInPart() return {} end
function metodos.ReadVoxels() return {}, {} end
function metodos.FillBlock() end
function metodos.FillBall() end
function metodos.FillCylinder() end
function metodos.FillRegion() end
function metodos.FillWedge() end
function metodos.Clear() end
function metodos.GetChildrenOfClass() return {} end
-- jogador
function metodos.GetMouse(o) return novaInst("Mouse") end
function metodos.GetPlayers(o) return {o._props.LocalPlayer} end
function metodos.GetPlayerFromCharacter() return nil end
function metodos.Kick() end
function metodos.LoadCharacter() end
function metodos.GetUserIdFromNameAsync() return 1 end

-------------------------------------------------------------------------------- serviços e o jogo
local game = novaInst("DataModel", "Game")
local servicos = {}
local function servico(nome, classe)
	local s = novaInst(classe or nome, nome)
	s.Parent = game
	servicos[nome] = s
	return s
end
local workspace = servico("Workspace")
workspace.Terrain = nil
local terrain = novaInst("Terrain", "Terrain")
terrain.Parent = workspace
local camera = novaInst("Camera", "Camera")
camera.Parent = workspace
workspace.CurrentCamera = camera
workspace.Gravity = 196.2
local Players = servico("Players")
local plr = novaInst("Player", "Jogador")
plr.Parent = Players
plr.UserId = 1
plr.DisplayName = "Jogador"
Players.LocalPlayer = plr
local pgui = novaInst("PlayerGui", "PlayerGui")
pgui.Parent = plr
local pscripts = novaInst("PlayerScripts", "PlayerScripts")
pscripts.Parent = plr
local RunService = servico("RunService")
function metodos.BindToRenderStep(o, nome, prio, fn) RunService.RenderStepped:Connect(function(dt) fn(dt) end) end
function metodos.UnbindFromRenderStep() end
function metodos.IsClient() return true end
function metodos.IsServer() return false end
function metodos.IsStudio() return false end
local UIS = servico("UserInputService")
UIS.TouchEnabled = true
UIS.KeyboardEnabled = false
UIS.MouseEnabled = false
UIS.GamepadEnabled = false
UIS.MouseBehavior = Enum.MouseBehavior.Default
function metodos.IsKeyDown() return false end
function metodos.GetKeysPressed() return {} end
function metodos.GetMouseLocation() return Vector2.new(500, 300) end
function metodos.GetLastInputType() return Enum.UserInputType.Touch end
servico("Lighting")
local RS = servico("ReplicatedStorage")
servico("ServerScriptService")
servico("ServerStorage")
servico("StarterGui")
servico("StarterPlayer")
servico("SoundService")
servico("Debris")
servico("ContentProvider")
servico("GuiService")
servico("HttpService")
servico("TextService")
servico("InsertService")
servico("CollectionService")
servico("ContextActionService")
local TweenService = servico("TweenService")
function metodos.Create(o, inst, info, props)
	local tw = novaInst("Tween")
	function tw:Play() if type(props) == "table" then for k, v in pairs(props) do inst[k] = v end end tw.Completed:Fire(Enum.PlaybackState.Completed) end
	function tw:Cancel() end
	return tw
end
function metodos.SetCore() end
function metodos.GetCore() return nil end
function metodos.SetCoreGuiEnabled() end
function metodos.AddItem() end
function metodos.PreloadAsync() end
function metodos.JSONEncode(o, t) return "{}" end
function metodos.JSONDecode(o, s) return {} end
function metodos.GenerateGUID() return "guid" end
function metodos.GetTextSize() return Vector2.new(50, 14) end
function metodos.GetTagged() return {} end
function metodos.AddTag() end
function metodos.HasTag() return false end
function metodos.BindAction() end
function metodos.UnbindAction() end
function metodos.GetService(o, nome)
	if not servicos[nome] then servico(nome) end
	return servicos[nome]
end
rawset(game, "_fallback", function(o, k) return servicos[k] end)
function metodos.IsLoaded() return true end
game.PlaceId = 1
game.JobId = "sim"

local Instance = {new = function(classe, pai)
	local o = novaInst(classe)
	if classe == "RemoteEvent" or classe == "BindableEvent" or classe == "UnreliableRemoteEvent" then
		function o:Fire(...) o.Event:Fire(...) end
	end
	if pai then o.Parent = pai end
	return o
end}

local function typeof_(v)
	if type(v) ~= "table" then return typeof(v) end
	local mt = getmetatable(v)
	if mt == V3 then return "Vector3" elseif mt == V2 then return "Vector2" elseif mt == CF then return "CFrame"
	elseif mt == C3 then return "Color3" elseif mt == U2 then return "UDim2" elseif mt == Inst then return "Instance" end
	if rawget(v, "_tipo") then return rawget(v, "_tipo") end
	return "table"
end

-------------------------------------------------------------------------------- ambiente dos scripts
local function ambiente(scriptInst)
	local env = setmetatable({}, {__index = getfenv(0)})
	env.game, env.Game, env.workspace, env.Workspace = game, game, workspace, workspace
	env.script = scriptInst
	env.Instance, env.Vector3, env.Vector2, env.CFrame, env.Color3 = Instance, Vector3, Vector2, CFrame, Color3
	env.UDim, env.UDim2, env.Enum, env.task = UDim, UDim2, Enum, task
	env.NumberSequence, env.ColorSequence, env.NumberRange = NumberSequence, ColorSequence, NumberRange
	env.NumberSequenceKeypoint, env.ColorSequenceKeypoint = NumberSequenceKeypoint, ColorSequenceKeypoint
	env.TweenInfo, env.Rect, env.PhysicalProperties, env.BrickColor, env.Font = TweenInfo, Rect, PhysicalProperties, BrickColor, Font
	env.Random, env.RaycastParams, env.OverlapParams = Random, RaycastParams, OverlapParams
	env.typeof = typeof_
	env.shared = SIM.shared
	env.wait, env.spawn, env.delay = task.wait, task.spawn, task.delay
	env.tick = function() return SIM.clock end
	env.time = function() return SIM.clock end
	env.elapsedTime = env.time
	env.os = setmetatable({clock = function() return SIM.clock end, time = function() return 1700000000 + math.floor(SIM.clock) end}, {__index = os})
	env.warn = function(...) SIM.avisos = SIM.avisos + 1 end
	env.print = function(...) end
	env.require = function(m)
		assert(type(m) == "table" and ehInst[m] and m._classe == "ModuleScript", "require: precisa de um ModuleScript")
		if m._resultado == nil then
			local f, err = loadstring(m._props.Source, "=" .. m._props.Name)
			assert(f, err)
			setfenv(f, ambiente(m))
			rawset(m, "_resultado", f())
		end
		return m._resultado
	end
	return env
end

-- monta um script (com módulos filhos) e o executa como o Roblox faria
function SIM.script(classe, nome, fonte, modulos, pai)
	local s = novaInst(classe, nome)
	s.Source = fonte
	for _, md in ipairs(modulos or {}) do
		local m = novaInst("ModuleScript", md[1])
		m.Source = md[2]
		m.Parent = s
	end
	s.Parent = pai
	local f, err = loadstring(fonte, "=" .. nome)
	if not f then table.insert(SIM.erros, "compilação de " .. nome .. ": " .. tostring(err)) return s end
	setfenv(f, ambiente(s))
	chamaSeguro(nome, f)
	return s
end

-- avança o relógio: tarefas que acordam, e os eventos de quadro
function SIM.rodar(segundos, dt)
	dt = dt or 1 / 30
	local fim = SIM.clock + segundos
	while SIM.clock < fim do
		SIM.clock = SIM.clock + dt
		local prontas = {}
		for i = #filas, 1, -1 do
			if filas[i].t <= SIM.clock then table.insert(prontas, 1, filas[i]) table.remove(filas, i) end
		end
		for _, q in ipairs(prontas) do
			if coroutine.status(q.co) == "suspended" then retoma(q.co, table.unpack(q.args)) end
		end
		RunService.Stepped:Fire(SIM.clock, dt)
		RunService.Heartbeat:Fire(dt)
		RunService.RenderStepped:Fire(dt)
		RunService.PreRender:Fire(dt)
		if #SIM.erros > 0 then return end
	end
end

-- procura um botão pelo texto e "clica"
function SIM.clicar(texto)
	for _, d in ipairs(metodos.GetDescendants(game)) do
		if d:IsA("GuiButton") and d._props.Text == texto then
			if d._ev.MouseButton1Click then d._ev.MouseButton1Click:Fire() end
			if d._ev.Activated then d._ev.Activated:Fire() end
			return true
		end
	end
	return false
end

-- texto visível na tela do diagnóstico do jogo (o painel vermelho de erro)
function SIM.textosVisiveis(nomeGui)
	local l = {}
	local g = metodos.FindFirstChild(pgui, nomeGui)
	if not g then return l end
	for _, d in ipairs(metodos.GetDescendants(g)) do
		if d:IsA("TextLabel") and d._props.Visible and d._props.Text ~= "" then l[#l + 1] = d._props.Text end
	end
	return l
end

SIM.game, SIM.workspace, SIM.Instance, SIM.Vector3, SIM.CFrame, SIM.metodos = game, workspace, Instance, Vector3, CFrame, metodos
SIM.ReplicatedStorage, SIM.pscripts, SIM.Players = RS, pscripts, Players
return SIM
