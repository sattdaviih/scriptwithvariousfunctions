--[[
	Saved Teleport Mini
	Versão compacta do menu "Saved Teleport" (original: CHEESE_BOY / Scriptblox).

	- Janela pequena, arrastável e semitransparente (224x190)
	- Botão "-" recolhe a janela até sobrar só a barra com as coordenadas
	- Usa o mesmo arquivo do original (MyWaypoints_Data.txt),
	  então os waypoints que você já salvou continuam aparecendo
	- Se o menu antigo estiver aberto, ele é removido para não ficar um por cima do outro

	Como usar:
	  SET  -> salva a posição e a direção do olhar (nome digitado, ou "WP 1", "WP 2"...)
	  TP   -> teleporta e olha para a mesma direção que você estava ao salvar
	  C    -> copia as coordenadas
	  X    -> apaga o waypoint
	  Toque no nome -> renomeia
	  M    -> move o waypoint para outro grupo (toque em M e depois na aba de destino)
	  ★    -> escolhe este waypoint como teleporte fixo do botão separado (toque de novo para tirar)

	Abas (barra embaixo da lista): cada aba é um grupo de waypoints
	  toque na aba   -> troca de grupo (o SET salva no grupo aberto)
	  toque de novo  -> renomeia a aba aberta
	  Waypoints antigos ficam na primeira aba ("Geral")

	Barra do topo (da esquerda para a direita): coordenadas, ⚙, +, ×, -
	  ⚙  -> abre as configurações
	  +  -> cria uma aba nova
	  ×  -> apaga a aba aberta (toque 2x; os waypoints vão para outra aba)
	  -  -> recolhe a janela

	Configurações (⚙): três páginas (GERAL, AIM, ESP). A janela cresce enquanto ela está aberta.
	  GERAL
	    Ativar botão separado -> botão na tela que teleporta para o waypoint com ★ (um por jogo).
	      Se não houver nenhum ★ salvo, o botão não aparece.
	    Travar posição do botão -> impede de arrastar o botão (arraste pelos pontinhos de cima).
	      A posição fica salva.
	    Ativar noclip -> atravessa paredes. Com ele ligado o ⚙ da barra do topo fica vermelho.
	    Booster de FPS extremo -> tira sombras, efeitos, partículas e texturas do mapa para ganhar
	      FPS. Ao desligar, tudo volta ao normal (não mexe em materiais nem em lanternas).
	  AIM
	    Aimbot: vira a câmera para o jogador mais perto do centro da tela.
	    Limitar ao FOV, mostrar o círculo, tamanho do FOV, força da mira (quanto maior, mais
	    rápido trava), parte do corpo (cabeça, peito ou centro), ignorar mesmo time, ignorar
	    quem está atrás de parede, distância máxima e cor do círculo.
	    Travar no alvo (lock-on): ao entrar no FOV, trava no jogador mais perto do centro e fica
	      nele (força da trava e soltar ao sair do FOV são ajustáveis).
	    Também tem o FOV da câmera (zoom), com valor ajustável.
	  ESP
	    Mostra nome e/ou caixa (box) dos jogadores, com distância opcional, ignorar mesmo time,
	    distância máxima e cor. O topo da página mostra quantos jogadores o ESP está vendo.
	    "Ignorar mesmo time" só vale quando o jogo tem times diferentes.
	  Aimbot, ESP e FOV da câmera sempre começam desligados ao abrir o script. Os ajustes
	  (tamanhos, cores, etc.) ficam salvos.
]]

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
-- função global settings() do Roblox, guardada antes de a tabela "settings" abaixo escondê-la
local robloxSettings = settings

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local FILE = "MyWaypoints_Data.txt"
local GROUPS_FILE = "MyWaypoints_Groups.txt"
local SETTINGS_FILE = "MyWaypoints_Settings.txt"
local DEFAULT_GROUP = "Geral"
local MAX_GROUP_NAME = 12
local PLACE_ID = game.PlaceId

local WIDTH = 224
local HEADER_H = 22
local FULL_H = 190
local SETTINGS_H = 244 -- altura da janela quando as configurações estão abertas

local COLOR = {
	bg = Color3.fromRGB(15, 15, 25),
	panel = Color3.fromRGB(30, 30, 48),
	accent = Color3.fromRGB(0, 255, 230),
	accent2 = Color3.fromRGB(235, 35, 35),
	text = Color3.fromRGB(240, 240, 255),
	muted = Color3.fromRGB(150, 150, 170),
	del = Color3.fromRGB(255, 70, 90),
	gold = Color3.fromRGB(255, 200, 40),
}

-- Remove menus anteriores (este e o original)
for _, oldName in ipairs({ "SavedTeleportMini", "NeonWaypointsCheese", "SavedTeleportMiniOverlay" }) do
	local old = playerGui:FindFirstChild(oldName)
	if old then
		old:Destroy()
	end
end

---------------------------------------------------------------------
-- Dados
---------------------------------------------------------------------
local waypoints = {}

local function loadWaypoints()
	if isfile and readfile and isfile(FILE) then
		local ok, data = pcall(function()
			return HttpService:JSONDecode(readfile(FILE))
		end)
		if ok and type(data) == "table" then
			waypoints = data
		end
	end
end

local function saveWaypoints()
	if writefile then
		pcall(function()
			writefile(FILE, HttpService:JSONEncode(waypoints))
		end)
	end
end

loadWaypoints()

-- Grupos (abas): a lista de grupos de cada jogo fica em outro arquivo, para não
-- mexer no formato do arquivo de waypoints. Waypoints sem grupo (os antigos)
-- caem no primeiro grupo.
local groups = { DEFAULT_GROUP }
local activeGroup = DEFAULT_GROUP
local moveTarget = nil -- waypoint esperando você escolher a aba de destino
local hintText, hintUntil = "", 0

local function setHint(text, seconds)
	hintText = text
	hintUntil = os.clock() + (seconds or 3)
end

local function readGroupsFile()
	if isfile and readfile and isfile(GROUPS_FILE) then
		local ok, data = pcall(function()
			return HttpService:JSONDecode(readfile(GROUPS_FILE))
		end)
		if ok and type(data) == "table" then
			return data
		end
	end
	return {}
end

local function saveGroups()
	if not writefile then
		return
	end
	local all = readGroupsFile()
	all[tostring(PLACE_ID)] = groups
	pcall(function()
		writefile(GROUPS_FILE, HttpService:JSONEncode(all))
	end)
end

do
	local saved = readGroupsFile()[tostring(PLACE_ID)]
	if type(saved) == "table" and #saved > 0 then
		groups = saved
	end
	activeGroup = groups[1]
end

-- Grupo de um waypoint (sem grupo, ou de um grupo que não existe mais -> primeiro grupo)
local function groupOf(wp)
	if wp.GROUP then
		for _, g in ipairs(groups) do
			if g == wp.GROUP then
				return g
			end
		end
	end
	return groups[1]
end

---------------------------------------------------------------------
-- Utilidades
---------------------------------------------------------------------
local function getRoot()
	local char = player.Character
	return char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Torso"))
end

local function round1(n)
	return math.floor(n * 10 + 0.5) / 10
end

local function round3(n)
	return math.floor(n * 1000 + 0.5) / 1000
end

-- Cortam por caracteres (não por bytes), para não quebrar letras com acento
local function cut(text, max)
	text = tostring(text)
	local len = utf8.len(text)
	if len and len > max then
		return text:sub(1, utf8.offset(text, max + 1) - 1)
	end
	return text
end

local function shorten(text, max)
	text = tostring(text)
	local len = utf8.len(text)
	if len and len > max then
		return cut(text, max - 1) .. "…"
	end
	return text
end

-- Teleporta para o waypoint e restaura para onde você estava olhando.
-- Waypoints antigos (sem direção salva) só teleportam, sem mexer na rotação.
local function teleportTo(wp)
	local root = getRoot()
	if not root then
		return
	end

	local cam = workspace.CurrentCamera
	local camDist = cam and (cam.CFrame.Position - root.Position).Magnitude or 12

	local pos = Vector3.new(wp.COORD[1], wp.COORD[2], wp.COORD[3])
	local cf = CFrame.new(pos)

	-- Direção do personagem (só no plano horizontal)
	if wp.LOOK and (wp.LOOK[1] ~= 0 or wp.LOOK[3] ~= 0) then
		cf = CFrame.lookAt(pos, pos + Vector3.new(wp.LOOK[1], 0, wp.LOOK[3]))
	end

	root.CFrame = cf
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero

	-- Direção da câmera (inclui inclinação para cima/baixo)
	if cam and wp.CAM then
		local look = Vector3.new(wp.CAM[1], wp.CAM[2], wp.CAM[3])
		if look.Magnitude > 0.001 then
			look = look.Unit
			local camPos = pos + Vector3.new(0, 1.5, 0) - look * camDist
			cam.CFrame = CFrame.lookAt(camPos, camPos + look)
		end
	end
end

local function create(class, props, parent)
	local obj = Instance.new(class)
	for key, value in pairs(props) do
		obj[key] = value
	end
	obj.Parent = parent
	return obj
end

local function addCorner(obj, radius)
	create("UICorner", { CornerRadius = UDim.new(0, radius) }, obj)
end

-- opts (opcional): locked() -> true bloqueia o arrastar; onEnd() roda ao soltar depois de mover
local function makeDraggable(frame, handle, opts)
	local dragging = false
	local moved = false
	local startPos
	local startFramePos

	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			if opts and opts.locked and opts.locked() then
				return
			end
			dragging = true
			moved = false
			startPos = input.Position
			startFramePos = frame.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					local wasDragging = dragging
					dragging = false
					if wasDragging and moved and opts and opts.onEnd then
						opts.onEnd()
					end
				end
			end)
		end
	end)

	local moveConn = UIS.InputChanged:Connect(function(input)
		if dragging
			and (input.UserInputType == Enum.UserInputType.MouseMovement
				or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - startPos
			moved = true
			frame.Position = UDim2.new(
				startFramePos.X.Scale,
				startFramePos.X.Offset + delta.X,
				startFramePos.Y.Scale,
				startFramePos.Y.Offset + delta.Y
			)
		end
	end)

	frame.Destroying:Connect(function()
		moveConn:Disconnect()
	end)
end

---------------------------------------------------------------------
-- Interface
---------------------------------------------------------------------
local gui = create("ScreenGui", { Name = "SavedTeleportMini", ResetOnSpawn = false, DisplayOrder = 200 }, playerGui)

local main = create("Frame", {
	Size = UDim2.new(0, WIDTH, 0, FULL_H),
	Position = UDim2.new(1, -(WIDTH + 12), 0.25, 0),
	BackgroundColor3 = COLOR.bg,
	BackgroundTransparency = 0.15,
	BorderSizePixel = 0,
	ClipsDescendants = true,
}, gui)
addCorner(main, 8)
create("UIStroke", { Color = COLOR.accent, Thickness = 1, Transparency = 0.4 }, main)

-- Barra do topo: coordenadas + botão de recolher (também serve para arrastar)
local header = create("Frame", {
	Size = UDim2.new(1, 0, 0, HEADER_H),
	BackgroundTransparency = 1,
	Active = true,
}, main)

local coordsLabel = create("TextLabel", {
	Size = UDim2.new(1, -113, 1, 0),
	Position = UDim2.new(0, 8, 0, 0),
	BackgroundTransparency = 1,
	Text = "0, 0, 0",
	TextTruncate = Enum.TextTruncate.AtEnd,
	TextColor3 = COLOR.accent,
	Font = Enum.Font.Code,
	TextSize = 12,
	TextXAlignment = Enum.TextXAlignment.Left,
}, header)

local minBtn = create("TextButton", {
	Size = UDim2.new(0, 22, 0, 18),
	Position = UDim2.new(1, -26, 0, 2),
	BackgroundColor3 = COLOR.panel,
	Text = "-",
	TextColor3 = COLOR.accent,
	Font = Enum.Font.GothamBold,
	TextSize = 14,
}, header)
addCorner(minBtn, 5)

-- Botões do topo, da esquerda para a direita: ⚙  +  ×  -
local function headerButton(text, xOffset, bg, fg, size)
	local btn = create("TextButton", {
		Size = UDim2.new(0, 22, 0, 18),
		Position = UDim2.new(1, xOffset, 0, 2),
		BackgroundColor3 = bg,
		Text = text,
		TextColor3 = fg,
		Font = Enum.Font.GothamBold,
		TextSize = size,
	}, header)
	addCorner(btn, 5)
	return btn
end

local delGroupBtn = headerButton("×", -51, COLOR.panel, COLOR.del, 14)
local addGroupBtn = headerButton("+", -76, COLOR.accent, COLOR.bg, 14)
local settingsBtn = headerButton("⚙", -101, COLOR.panel, COLOR.accent, 13)

makeDraggable(main, header)

-- Corpo: campo de nome + SET + lista
local body = create("Frame", {
	Size = UDim2.new(1, 0, 1, -HEADER_H),
	Position = UDim2.new(0, 0, 0, HEADER_H),
	BackgroundTransparency = 1,
}, main)

local nameBox = create("TextBox", {
	Size = UDim2.new(1, -50, 0, 22),
	Position = UDim2.new(0, 4, 0, 2),
	BackgroundColor3 = COLOR.panel,
	PlaceholderText = "Nome...",
	PlaceholderColor3 = COLOR.muted,
	Text = "",
	TextColor3 = COLOR.text,
	Font = Enum.Font.Gotham,
	TextSize = 12,
	ClearTextOnFocus = false,
}, body)
addCorner(nameBox, 5)

local setBtn = create("TextButton", {
	Size = UDim2.new(0, 38, 0, 22),
	Position = UDim2.new(1, -42, 0, 2),
	BackgroundColor3 = COLOR.accent,
	Text = "SET",
	TextColor3 = COLOR.bg,
	Font = Enum.Font.GothamBold,
	TextSize = 11,
}, body)
addCorner(setBtn, 5)

local list = create("ScrollingFrame", {
	Size = UDim2.new(1, -8, 1, -56),
	Position = UDim2.new(0, 4, 0, 28),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 2,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, body)
create("UIListLayout", {
	Padding = UDim.new(0, 3),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, list)

-- Barra de abas (grupos) embaixo da lista
local tabBar = create("Frame", {
	Size = UDim2.new(1, -8, 0, 22),
	Position = UDim2.new(0, 4, 1, -24),
	BackgroundTransparency = 1,
}, body)

local tabScroll = create("ScrollingFrame", {
	Size = UDim2.new(1, 0, 1, 0),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 0,
	ScrollingDirection = Enum.ScrollingDirection.X,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.X,
}, tabBar)
create("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	Padding = UDim.new(0, 3),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, tabScroll)

-- Declaradas aqui e definidas mais abaixo (uma chama a outra)
local renderTabs, refreshList

---------------------------------------------------------------------
-- Configurações e botão separado
---------------------------------------------------------------------
local settings = {
	floatButton = false,
	floatLocked = false,
	floatPos = nil,
	aim = {
		enabled = false,
		useFov = true,
		showFov = true,
		fovSize = 120,
		strength = 35,
		lockOn = false,
		lockStrength = 70,
		lockRelease = true,
		part = 1,
		teamCheck = true,
		wallCheck = false,
		maxDist = 500,
		color = 1,
	},
	esp = {
		enabled = false,
		name = true,
		box = true,
		distance = false,
		teamCheck = true,
		maxDist = 1000,
		color = 1,
	},
	camFov = { enabled = false, value = 90 },
}

-- Copia os valores salvos para a tabela, só os que existem e têm o mesmo tipo
local function mergeSaved(target, saved)
	if type(saved) ~= "table" then
		return
	end
	for key, default in pairs(target) do
		local value = saved[key]
		if type(value) == type(default) then
			target[key] = value
		end
	end
end

local function loadSettings()
	if isfile and readfile and isfile(SETTINGS_FILE) then
		local ok, data = pcall(function()
			return HttpService:JSONDecode(readfile(SETTINGS_FILE))
		end)
		if ok and type(data) == "table" then
			settings.floatButton = (data.floatButton == true)
			settings.floatLocked = (data.floatLocked == true)
			if type(data.floatPos) == "table" then
				settings.floatPos = data.floatPos
			end
			mergeSaved(settings.aim, data.aim)
			mergeSaved(settings.esp, data.esp)
			mergeSaved(settings.camFov, data.camFov)
		end
	end
	-- recursos de combate sempre começam desligados
	settings.aim.enabled = false
	settings.esp.enabled = false
	settings.camFov.enabled = false
end

local function saveSettings()
	if writefile then
		pcall(function()
			writefile(SETTINGS_FILE, HttpService:JSONEncode(settings))
		end)
	end
end

loadSettings()

-- Tela de configurações (ocupa o lugar do corpo da janela). Tem 3 páginas: GERAL, AIM e ESP.
local settingsPanel = create("Frame", {
	Size = UDim2.new(1, 0, 1, -HEADER_H),
	Position = UDim2.new(0, 0, 0, HEADER_H),
	BackgroundTransparency = 1,
	Visible = false,
}, main)

-- Salva as configurações pouco depois da última mudança (evita gravar o arquivo a cada toque)
local saveToken = 0
local function scheduleSave()
	saveToken = saveToken + 1
	local mine = saveToken
	task.delay(0.6, function()
		if mine == saveToken then
			saveSettings()
		end
	end)
end

local settingsTabs, settingsPages = {}, {}

local function showSettingsPage(index)
	for i, page in ipairs(settingsPages) do
		local active = (i == index)
		page.Visible = active
		settingsTabs[i].BackgroundColor3 = active and COLOR.accent or COLOR.panel
		settingsTabs[i].TextColor3 = active and COLOR.bg or COLOR.text
	end
end

local tabStrip = create("Frame", {
	Size = UDim2.new(1, -8, 0, 20),
	Position = UDim2.new(0, 4, 0, 3),
	BackgroundTransparency = 1,
}, settingsPanel)

for i, title in ipairs({ "GERAL", "AIM", "ESP" }) do
	local tabBtn = create("TextButton", {
		Size = UDim2.new(1 / 3, -4, 1, 0),
		Position = UDim2.new((i - 1) / 3, 2, 0, 0),
		BackgroundColor3 = COLOR.panel,
		Text = title,
		TextColor3 = COLOR.text,
		Font = Enum.Font.GothamBold,
		TextSize = 11,
	}, tabStrip)
	addCorner(tabBtn, 5)
	settingsTabs[i] = tabBtn

	local page = create("ScrollingFrame", {
		Size = UDim2.new(1, -8, 1, -58),
		Position = UDim2.new(0, 4, 0, 27),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 2,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Visible = false,
	}, settingsPanel)
	create("UIListLayout", {
		Padding = UDim.new(0, 3),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, page)
	settingsPages[i] = page

	tabBtn.MouseButton1Click:Connect(function()
		showSettingsPage(i)
	end)
end

-- Construtores de linhas para as páginas
local pageOrder = {}
local toggleRenderers = {}

local function nextOrder(page)
	pageOrder[page] = (pageOrder[page] or 0) + 1
	return pageOrder[page]
end

local function renderSettingsSwitch()
	for _, render in ipairs(toggleRenderers) do
		render()
	end
end

local function rowFrame(page, className)
	local props = {
		Size = UDim2.new(1, -4, 0, 26),
		BackgroundColor3 = COLOR.panel,
		BorderSizePixel = 0,
		LayoutOrder = nextOrder(page),
	}
	if className == "TextButton" then
		props.Text = ""
	end
	local row = create(className, props, page)
	addCorner(row, 6)
	return row
end

local function rowLabel(row, text, reserved)
	return create("TextLabel", {
		Size = UDim2.new(1, -reserved, 1, 0),
		Position = UDim2.new(0, 8, 0, 0),
		BackgroundTransparency = 1,
		Text = text,
		TextColor3 = COLOR.text,
		Font = Enum.Font.Gotham,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, row)
end

local function makeHeader(page, text)
	local label = create("TextLabel", {
		Size = UDim2.new(1, -4, 0, 16),
		BackgroundTransparency = 1,
		Text = text,
		TextColor3 = COLOR.accent,
		Font = Enum.Font.GothamBold,
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = nextOrder(page),
	}, page)
	create("UIPadding", { PaddingLeft = UDim.new(0, 4) }, label)
end

local function makeNote(page, text, height)
	local label = create("TextLabel", {
		Size = UDim2.new(1, -4, 0, height),
		BackgroundTransparency = 1,
		Text = text,
		TextColor3 = COLOR.muted,
		Font = Enum.Font.Gotham,
		TextSize = 10,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		LayoutOrder = nextOrder(page),
	}, page)
	create("UIPadding", { PaddingLeft = UDim.new(0, 4) }, label)
	return label
end

-- Linha com interruptor (liga/desliga). get() lê o valor, set(novo) aplica.
local function makeToggleRow(page, text, get, set)
	local row = rowFrame(page, "TextButton")
	rowLabel(row, text, 56)

	local track = create("Frame", {
		Size = UDim2.new(0, 34, 0, 16),
		Position = UDim2.new(1, -42, 0.5, -8),
		BackgroundColor3 = COLOR.bg,
		BorderSizePixel = 0,
	}, row)
	addCorner(track, 8)

	local knob = create("Frame", {
		Size = UDim2.new(0, 12, 0, 12),
		Position = UDim2.new(0, 2, 0.5, -6),
		BackgroundColor3 = COLOR.muted,
		BorderSizePixel = 0,
	}, track)
	addCorner(knob, 6)

	local function render()
		local on = get()
		track.BackgroundColor3 = on and CO
