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
		track.BackgroundColor3 = on and COLOR.accent or COLOR.bg
		knob.BackgroundColor3 = on and COLOR.bg or COLOR.muted
		knob.Position = on and UDim2.new(1, -14, 0.5, -6) or UDim2.new(0, 2, 0.5, -6)
	end
	toggleRenderers[#toggleRenderers + 1] = render
	render()

	row.MouseButton1Click:Connect(function()
		set(not get())
		render()
	end)
end

-- Segurar o botão repete o passo (útil para valores grandes)
local function attachHold(btn, fn)
	local holdId = 0
	btn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			holdId = holdId + 1
			local mine = holdId
			fn()
			task.spawn(function()
				task.wait(0.45)
				while holdId == mine do
					fn()
					task.wait(0.07)
				end
			end)
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End and holdId == mine then
					holdId = holdId + 1
				end
			end)
		end
	end)
end

-- Linha com valor numérico: [-] valor [+]
local function makeStepperRow(page, text, get, set, min, max, step, suffix)
	local row = rowFrame(page, "Frame")
	rowLabel(row, text, 100)

	local valueLabel = create("TextLabel", {
		Size = UDim2.new(0, 44, 1, 0),
		Position = UDim2.new(1, -70, 0, 0),
		BackgroundTransparency = 1,
		TextColor3 = COLOR.accent,
		Font = Enum.Font.GothamBold,
		TextSize = 11,
	}, row)

	local function render()
		valueLabel.Text = tostring(get()) .. (suffix or "")
	end
	render()

	local function stepBy(delta)
		local new = math.clamp(get() + delta, min, max)
		if new ~= get() then
			set(new)
			render()
		end
	end

	local function stepButton(label, xOffset, delta)
		local btn = create("TextButton", {
			Size = UDim2.new(0, 22, 0, 20),
			Position = UDim2.new(1, xOffset, 0.5, -10),
			BackgroundColor3 = COLOR.bg,
			Text = label,
			TextColor3 = COLOR.accent,
			Font = Enum.Font.GothamBold,
			TextSize = 14,
		}, row)
		addCorner(btn, 5)
		attachHold(btn, function()
			stepBy(delta)
		end)
	end

	stepButton("-", -94, -step)
	stepButton("+", -26, step)
end

-- Linha de escolha: tocar no botão passa para a próxima opção
local function makeChoiceRow(page, text, labels, get, set, tints)
	local row = rowFrame(page, "Frame")
	rowLabel(row, text, 96)

	local btn = create("TextButton", {
		Size = UDim2.new(0, 84, 0, 20),
		Position = UDim2.new(1, -90, 0.5, -10),
		BackgroundColor3 = COLOR.bg,
		Text = "",
		TextColor3 = COLOR.accent,
		Font = Enum.Font.GothamBold,
		TextSize = 11,
	}, row)
	addCorner(btn, 5)

	local function render()
		local index = get()
		btn.Text = labels[index] or "?"
		btn.TextColor3 = (tints and tints[index]) or COLOR.accent
	end
	render()

	btn.MouseButton1Click:Connect(function()
		set(get() % #labels + 1)
		render()
	end)
end

local backBtn = create("TextButton", {
	Size = UDim2.new(1, -16, 0, 22),
	Position = UDim2.new(0, 8, 1, -28),
	BackgroundColor3 = COLOR.panel,
	Text = "VOLTAR",
	TextColor3 = COLOR.accent,
	Font = Enum.Font.GothamBold,
	TextSize = 11,
}, settingsPanel)
addCorner(backBtn, 5)

-- Botão separado: janelinha própria, arrastável pelos pontinhos de cima
-- (a posição fica salva e pode ser travada nas configurações)
local FLOAT_W, FLOAT_H, GRIP_H = 104, 46, 10

local function initialFloatPosition()
	local fp = settings.floatPos
	local size = gui.AbsoluteSize
	if type(fp) == "table" and type(fp.x) == "number" and type(fp.y) == "number"
		and size.X > 0 and size.Y > 0 then
		local x = math.clamp(fp.x, 0, math.max(0, 1 - FLOAT_W / size.X))
		local y = math.clamp(fp.y, 0, math.max(0, 1 - FLOAT_H / size.Y))
		return UDim2.new(x, 0, y, 0)
	end
	return UDim2.new(1, -(FLOAT_W + 12), 0.25, FULL_H + 8)
end

local floatFrame = create("Frame", {
	Size = UDim2.new(0, FLOAT_W, 0, FLOAT_H),
	Position = initialFloatPosition(),
	BackgroundColor3 = COLOR.bg,
	BackgroundTransparency = 0.15,
	BorderSizePixel = 0,
	Visible = false, -- aparece só com o botão ativado e um ★ salvo (veja refreshFloat)
}, gui)
addCorner(floatFrame, 8)
create("UIStroke", { Color = COLOR.accent, Thickness = 1, Transparency = 0.4 }, floatFrame)

local floatGrip = create("TextLabel", {
	Size = UDim2.new(1, 0, 0, GRIP_H),
	BackgroundTransparency = 1,
	Active = true,
	Text = "· · ·",
	TextColor3 = COLOR.muted,
	Font = Enum.Font.GothamBold,
	TextSize = 10,
}, floatFrame)

local floatBtn = create("TextButton", {
	Size = UDim2.new(1, -8, 1, -(GRIP_H + 4)),
	Position = UDim2.new(0, 4, 0, GRIP_H),
	BackgroundColor3 = COLOR.accent,
	Text = "",
	TextColor3 = COLOR.bg,
	Font = Enum.Font.GothamBold,
	TextSize = 11,
	TextWrapped = true,
}, floatFrame)
addCorner(floatBtn, 6)

local function renderGrip()
	floatGrip.Text = settings.floatLocked and "travado" or "· · ·"
end
renderGrip()

local function saveFloatPosition()
	local size = gui.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		return
	end
	local pos = floatFrame.Position
	local absX = pos.X.Scale * size.X + pos.X.Offset
	local absY = pos.Y.Scale * size.Y + pos.Y.Offset
	settings.floatPos = { x = absX / size.X, y = absY / size.Y }
	saveSettings()
end

makeDraggable(floatFrame, floatGrip, {
	locked = function()
		return settings.floatLocked
	end,
	onEnd = saveFloatPosition,
})

-- Teleporte fixo: o waypoint marcado com ★ (um por jogo). A marca fica no próprio
-- waypoint (campo FIXED), então acompanha renomear e mover de grupo.
local starButtons = {} -- waypoint -> botão ★ da linha

local function findFixed()
	for _, wp in ipairs(waypoints) do
		if wp.GAME == PLACE_ID and wp.FIXED == true then
			return wp
		end
	end
	return nil
end

local function styleStar(btn, on)
	btn.BackgroundColor3 = on and COLOR.gold or COLOR.bg
	btn.TextColor3 = on and COLOR.bg or COLOR.gold
end

local function refreshStars()
	for wp, btn in pairs(starButtons) do
		styleStar(btn, wp.FIXED == true)
	end
end

local function refreshFloat()
	local fixed = findFixed()
	-- sem nenhum ★ salvo, o botão separado não aparece
	floatFrame.Visible = settings.floatButton and fixed ~= nil
	if not fixed then
		return
	end

	floatBtn.BackgroundColor3 = COLOR.accent
	floatBtn.TextColor3 = COLOR.bg
	floatBtn.Text = "TP ★\n" .. shorten(fixed.NAME, 13)
end

local function toggleFixed(wp)
	if wp.FIXED == true then
		wp.FIXED = nil
	else
		for _, other in ipairs(waypoints) do
			if other.GAME == PLACE_ID then
				other.FIXED = nil
			end
		end
		wp.FIXED = true
	end
	saveWaypoints()
	refreshStars()
	refreshFloat()
end

floatBtn.MouseButton1Click:Connect(function()
	local fixed = findFixed()
	if fixed and getRoot() then
		teleportTo(fixed)
	end
end)

-- Estado da janela: recolhida, configurações abertas ou lista normal
local collapsed = false
local settingsOpen = false

local noclipEnabled = false -- sempre começa desligado

local function applyView()
	body.Visible = (not collapsed) and (not settingsOpen)
	settingsPanel.Visible = (not collapsed) and settingsOpen
	local height = FULL_H
	if collapsed then
		height = HEADER_H
	elseif settingsOpen then
		height = SETTINGS_H
	end
	main.Size = UDim2.new(0, WIDTH, 0, height)
	settingsBtn.BackgroundColor3 = settingsOpen and COLOR.accent or COLOR.panel
	settingsBtn.TextColor3 = settingsOpen and COLOR.bg or (noclipEnabled and COLOR.accent2 or COLOR.accent)
end

local function setCollapsed(state)
	collapsed = state
	minBtn.Text = collapsed and "+" or "-"
	applyView()
end

-- Volta para a lista normal (usado ao criar ou apagar aba)
local function showMain()
	settingsOpen = false
	setCollapsed(false)
end

minBtn.MouseButton1Click:Connect(function()
	setCollapsed(not collapsed)
end)

settingsBtn.MouseButton1Click:Connect(function()
	if collapsed then
		setCollapsed(false)
		settingsOpen = true
		applyView()
	else
		settingsOpen = not settingsOpen
		applyView()
	end
end)

backBtn.MouseButton1Click:Connect(function()
	settingsOpen = false
	applyView()
end)

-- Noclip: tira a colisão das partes do seu personagem enquanto estiver ligado.
-- Guarda o valor original de cada parte e devolve ao desligar (acessórios, por exemplo,
-- não colidem por padrão e não devem passar a colidir).
local noclipConn = nil
local noclipOriginal = setmetatable({}, { __mode = "k" }) -- parte -> CanCollide original

local function noclipStep()
	local char = player.Character
	if not char then
		return
	end
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") then
			if noclipOriginal[part] == nil then
				noclipOriginal[part] = part.CanCollide
			end
			part.CanCollide = false
		end
	end
end

local function setNoclip(on)
	if on == noclipEnabled then
		return
	end
	noclipEnabled = on

	if on then
		noclipConn = RunService.Stepped:Connect(noclipStep)
	else
		if noclipConn then
			noclipConn:Disconnect()
			noclipConn = nil
		end
		for part, original in pairs(noclipOriginal) do
			if part.Parent then
				part.CanCollide = original
			end
			noclipOriginal[part] = nil
		end
	end

	renderSettingsSwitch()
	applyView()
end

---------------------------------------------------------------------
-- Booster de FPS (extremo): desliga sombras, efeitos, partículas, texturas e detalhes do mapa.
-- Guarda o valor original de tudo que muda e devolve ao desligar.
-- Não troca o material das peças (isso muda a física, como o atrito) e não desliga luzes
-- (lanternas continuam funcionando; só as sombras delas somem).
---------------------------------------------------------------------
local boosterEnabled = false
local setBooster -- definida dentro do bloco abaixo (mantém poucas variáveis no nível superior)

do
	local boosterToken = 0 -- muda a cada liga/desliga e cancela trabalhos em andamento
	local boosterConns = {}

	local weakKeys = { __mode = "k" }
	local touchedParts = setmetatable({}, weakKeys) -- peça -> true (já guardamos o original)
	local oRef = setmetatable({}, weakKeys) -- peça -> Reflectance original (só se era maior que 0)
	local oNoShadow = setmetatable({}, weakKeys) -- peça -> true se já não projetava sombra
	local oFidelity = setmetatable({}, weakKeys) -- MeshPart -> RenderFidelity original
	local oTexture = setmetatable({}, weakKeys) -- MeshPart -> TextureID original
	local oEnabled = setmetatable({}, weakKeys) -- efeito/partícula -> true (estava ligado)
	local oLightShadow = setmetatable({}, weakKeys) -- luz -> true (tinha sombra)
	local oDecal = setmetatable({}, weakKeys) -- decal/textura -> Transparency original
	local oAtmosphere = setmetatable({}, weakKeys) -- atmosfera -> { Density, Haze, Glare }
	local hiddenAppearance = {} -- lista de { SurfaceAppearance, Parent original }
	local oGlobals = nil -- originais de iluminação, qualidade e terreno

	local PART_CLASSES = {
		Part = true,
		MeshPart = true,
		WedgePart = true,
		CornerWedgePart = true,
		TrussPart = true,
		SpawnLocation = true,
		Seat = true,
		VehicleSeat = true,
		UnionOperation = true,
		NegateOperation = true,
	}
	local ENABLED_CLASSES = {
		ParticleEmitter = true,
		Trail = true,
		Beam = true,
		Fire = true,
		Smoke = true,
		Sparkles = true,
		BloomEffect = true,
		BlurEffect = true,
		ColorCorrectionEffect = true,
		DepthOfFieldEffect = true,
		SunRaysEffect = true,
		Clouds = true,
	}
	local LIGHT_CLASSES = { PointLight = true, SpotLight = true, SurfaceLight = true }
	local DECAL_CLASSES = { Decal = true, Texture = true }

	local LIGHTING_PROPS = {
		GlobalShadows = false,
		ShadowSoftness = 0,
		EnvironmentDiffuseScale = 0,
		EnvironmentSpecularScale = 0,
	}
	local WATER_PROPS = { WaterWaveSize = 0, WaterWaveSpeed = 0, WaterReflectance = 0 }

	local function optimizeInstance(inst)
		local class = inst.ClassName

		if PART_CLASSES[class] then
			if not touchedParts[inst] then
				touchedParts[inst] = true
				if inst.Reflectance > 0 then
					oRef[inst] = inst.Reflectance
				end
				if not inst.CastShadow then
					oNoShadow[inst] = true
				end
				if class == "MeshPart" then
					if inst.RenderFidelity ~= Enum.RenderFidelity.Performance then
						oFidelity[inst] = inst.RenderFidelity
					end
					if inst.TextureID ~= "" then
						oTexture[inst] = inst.TextureID
					end
				end
			end
			inst.Reflectance = 0
			inst.CastShadow = false
			if class == "MeshPart" then
				inst.RenderFidelity = Enum.RenderFidelity.Performance
				inst.TextureID = ""
			end
		elseif ENABLED_CLASSES[class] then
			if inst.Enabled then
				oEnabled[inst] = true
				inst.Enabled = false
			end
		elseif DECAL_CLASSES[class] then
			if inst.Transparency < 1 then
				oDecal[inst] = inst.Transparency
				inst.Transparency = 1
			end
		elseif LIGHT_CLASSES[class] then
			if inst.Shadows then
				oLightShadow[inst] = true
				inst.Shadows = false
			end
		elseif class == "Atmosphere" then
			if not oAtmosphere[inst] then
				oAtmosphere[inst] = { inst.Density, inst.Haze, inst.Glare }
			end
			inst.Density = 0
			inst.Haze = 0
			inst.Glare = 0
		elseif class == "SurfaceAppearance" then
			hiddenAppearance[#hiddenAppearance + 1] = { inst, inst.Parent }
			inst.Parent = nil
		end
	end

	-- Ajustes globais: iluminação, qualidade gráfica, detalhe das malhas e terreno
	local function applyBoosterGlobals()
		local g = { lighting = {}, water = {} }
		oGlobals = g

		for name, value in pairs(LIGHTING_PROPS) do
			local ok, old = pcall(function()
				return Lighting[name]
			end)
			if ok then
				g.lighting[name] = old
				pcall(function()
					Lighting[name] = value
				end)
			end
		end

		if gethiddenproperty and sethiddenproperty then
			local ok, tech = pcall(gethiddenproperty, Lighting, "Technology")
			if ok and tech ~= nil then
				g.technology = tech
				pcall(sethiddenproperty, Lighting, "Technology", Enum.Technology.Compatibility)
			end
		end

		local terrain = workspace:FindFirstChildOfClass("Terrain")
		if terrain then
			g.terrain = terrain
			for name, value in pairs(WATER_PROPS) do
				local ok, old = pcall(function()
					return terrain[name]
				end)
				if ok then
					g.water[name] = old
					pcall(function()
						terrain[name] = value
					end)
				end
			end
			local okDeco, deco = pcall(function()
				return terrain.Decoration
			end)
			if okDeco and type(deco) == "boolean" then
				g.decoration = deco
				pcall(function()
					terrain.Decoration = false
				end)
			end
		end

		local okR, rendering = pcall(function()
			return robloxSettings().Rendering
		end)
		if okR and rendering then
			g.rendering = rendering
			local okQ, quality = pcall(function()
				return rendering.QualityLevel
			end)
			if okQ then
				g.quality = quality
				pcall(function()
					rendering.QualityLevel = Enum.QualityLevel.Level01
				end)
			end
			local okM, meshLevel = pcall(function()
				return rendering.MeshPartDetailLevel
			end)
			if okM then
				g.meshLevel = meshLevel
				pcall(function()
					rendering.MeshPartDetailLevel = Enum.MeshPartDetailLevel.Level04
				end)
			end
		end
	end

	local function restoreBoosterGlobals()
		local g = oGlobals
		oGlobals = nil
		if not g then
			return
		end

		for name, old in pairs(g.lighting) do
			pcall(function()
				Lighting[name] = old
			end)
		end
		if g.technology ~= nil and sethiddenproperty then
			pcall(sethiddenproperty, Lighting, "Technology", g.technology)
		end
		if g.terrain then
			for name, old in pairs(g.water) do
				pcall(function()
					g.terrain[name] = old
				end)
			end
			if g.decoration ~= nil then
				pcall(function()
					g.terrain.Decoration = g.decoration
				end)
			end
		end
		if g.rendering then
			if g.quality ~= nil then
				pcall(function()
					g.rendering.QualityLevel = g.quality
				end)
			end
			if g.meshLevel ~= nil then
				pcall(function()
					g.rendering.MeshPartDetailLevel = g.meshLevel
				end)
			end
		end
	end

	-- Percorre tudo aos poucos (400 por quadro) para não travar o jogo
	local function boosterSweep(token)
		local function process(list)
			for i = 1, #list do
				if token ~= boosterToken then
					return false
				end
				pcall(optimizeInstance, list[i])
				if i % 400 == 0 then
					RunService.Heartbeat:Wait()
				end
			end
			return true
		end

		if process(Lighting:GetDescendants()) then
			process(workspace:GetDescendants())
		end
	end

	local function snapshot(set)
		local list = {}
		for item in pairs(set) do
			list[#list + 1] = item
		end
		return list
	end

	-- Devolve os valores originais (também aos poucos)
	local function boosterRestore(token)
		local count = 0
		local function alive()
			count = count + 1
			if count % 400 == 0 then
				RunService.Heartbeat:Wait()
			end
			return token == boosterToken
		end

		for _, part in ipairs(snapshot(touchedParts)) do
			if not alive() then
				return
			end
			pcall(function()
				part.CastShadow = not oNoShadow[part]
				part.Reflectance = oRef[part] or 0
				if oFidelity[part] then
					part.RenderFidelity = oFidelity[part]
				end
				if oTexture[part] then
					part.TextureID = oTexture[part]
				end
			end)
			touchedParts[part] = nil
			oNoShadow[part] = nil
			oRef[part] = nil
			oFidelity[part] = nil
			oTexture[part] = nil
		end

		for _, inst in ipairs(snapshot(oEnabled)) do
			if not alive() then
				return
			end
			pcall(function()
				inst.Enabled = true
			end)
			oEnabled[inst] = nil
		end

		for _, light in ipairs(snapshot(oLightShadow)) do
			if not alive() then
				return
			end
			pcall(function()
				light.Shadows = true
			end)
			oLightShadow[light] = nil
		end

		for _, decal in ipairs(snapshot(oDecal)) do
			if not alive() then
				return
			end
			local old = oDecal[decal]
			pcall(function()
				decal.Transparency = old
			end)
			oDecal[decal] = nil
		end

		for _, atmo in ipairs(snapshot(oAtmosphere)) do
			if not alive() then
				return
			end
			local old = oAtmosphere[atmo]
			pcall(function()
				atmo.Density, atmo.Haze, atmo.Glare = old[1], old[2], old[3]
			end)
			oAtmosphere[atmo] = nil
		end

		while #hiddenAppearance > 0 do
			if not alive() then
				return
			end
			local entry = table.remove(hiddenAppearance)
			pcall(function()
				entry[1].Parent = entry[2]
			end)
		end
	end

	function setBooster(on)
		if on == boosterEnabled then
			return
		end
		boosterEnabled = on
		boosterToken = boosterToken + 1
		local token = boosterToken

		if on then
			applyBoosterGlobals()
			local function onAdded(inst)
				pcall(optimizeInstance, inst)
			end
			boosterConns[#boosterConns + 1] = workspace.DescendantAdded:Connect(onAdded)
			boosterConns[#boosterConns + 1] = Lighting.DescendantAdded:Connect(onAdded)
			task.spawn(boosterSweep, token)
		else
			for _, conn in ipairs(boosterConns) do
				conn:Disconnect()
			end
			boosterConns = {}
			restoreBoosterGlobals()
			task.spawn(boosterRestore, token)
		end

		renderSettingsSwitch()
	end
end -- booster

---------------------------------------------------------------------
-- Combate: aimbot, FOV e ESP (só no seu cliente)
---------------------------------------------------------------------
local AIM_PARTS = { "Cabeça", "Peito", "Centro" }
local AIM_PART_NAMES = { { "Head" }, { "UpperTorso", "Torso" }, { "HumanoidRootPart" } }

local PALETTE_NAMES = { "Vermelho", "Verde", "Azul", "Branco", "Amarelo", "Ciano", "Rosa" }
local PALETTE_COLORS = {
	Color3.fromRGB(235, 35, 35),
	Color3.fromRGB(60, 220, 90),
	Color3.fromRGB(70, 130, 255),
	Color3.fromRGB(245, 245, 245),
	Color3.fromRGB(255, 220, 50),
	Color3.fromRGB(0, 255, 230),
	Color3.fromRGB(255, 90, 190),
}

-- Camada própria para o círculo do FOV e o ESP (IgnoreGuiInset: mesmas coordenadas da câmera)
local overlay = create("ScreenGui", {
	Name = "SavedTeleportMiniOverlay",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 100, -- acima da interface do jogo, abaixo do menu
}, playerGui)

local fovCircle = create("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	Size = UDim2.fromOffset(240, 240),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Visible = false,
}, overlay)
create("UICorner", { CornerRadius = UDim.new(1, 0) }, fovCircle)
local fovStroke = create("UIStroke", { Color = PALETTE_COLORS[1], Thickness = 1.5 }, fovCircle)

local function updateFovCircle()
	local cfg = settings.aim
	fovCircle.Visible = cfg.enabled and cfg.useFov and cfg.showFov
	fovCircle.Size = UDim2.fromOffset(cfg.fovSize * 2, cfg.fovSize * 2)
	fovStroke.Color = PALETTE_COLORS[cfg.color] or PALETTE_COLORS[1]
end

-- Em jogos cooperativos todo mundo está no mesmo time (ou sem time): aí "ignorar mesmo time"
-- esconderia todos os jogadores. Por isso só vale quando existem times diferentes na partida.
local teamsMixed = false

local function updateTeamsMixed()
	teamsMixed = false
	local seen, firstTeam = false, nil
	for _, plr in ipairs(Players:GetPlayers()) do
		if not seen then
			seen, firstTeam = true, plr.Team
		elseif plr.Team ~= firstTeam then
			teamsMixed = true
			return
		end
	end
end

local function sameTeam(plr)
	return teamsMixed and player.Team ~= nil and plr.Team == player.Team
end

---------------------------------------------------------------------
-- Aimbot
---------------------------------------------------------------------
local aimRayParams = RaycastParams.new()
aimRayParams.FilterType = Enum.RaycastFilterType.Exclude

local function aimPartOf(char, cfg)
	for _, name in ipairs(AIM_PART_NAMES[cfg.part] or AIM_PART_NAMES[1]) do
		local part = char:FindFirstChild(name)
		if part then
			return part
		end
	end
	return char:FindFirstChild("HumanoidRootPart")
end

-- true se não há nada entre a câmera e a parte (ignora você e o próprio alvo)
local function isVisible(cam, part, char)
	aimRayParams.FilterDescendantsInstances = { player.Character, char }
	local origin = cam.CFrame.Position
	return workspace:Raycast(origin, part.Position - origin, aimRayParams) == nil
end

-- Parte do corpo do jogador se ele for um alvo válido agora (senão nil), e a distância dela
-- ao centro da tela. checkFov: respeitar o círculo do FOV (se estiver limitado).
local function targetPart(cam, cfg, plr, checkFov)
	if plr == player or (cfg.teamCheck and sameTeam(plr)) then
		return nil
	end
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return nil
	end
	local part = aimPartOf(char, cfg)
	if not part then
		return nil
	end

	local pos, onScreen = cam:WorldToViewportPoint(part.Position)
	if not onScreen or pos.Z <= 0 then
		return nil
	end
	local fromCenter = (Vector2.new(pos.X, pos.Y) - cam.ViewportSize / 2).Magnitude
	if (part.Position - cam.CFrame.Position).Magnitude > cfg.maxDist then
		return nil
	end
	if checkFov and cfg.useFov and fromCenter > cfg.fovSize then
		return nil
	end
	if cfg.wallCheck and not isVisible(cam, part, char) then
		return nil
	end
	return part, fromCenter
end

-- Jogador vivo mais perto do centro da tela (dentro do círculo, se o FOV estiver limitado)
local function findAimTarget(cam, cfg)
	local bestPlayer, bestPart, bestScore = nil, nil, nil

	for _, plr in ipairs(Players:GetPlayers()) do
		local part, fromCenter = targetPart(cam, cfg, plr, true)
		if part and (not bestScore or fromCenter < bestScore) then
			bestPlayer, bestPart, bestScore = plr, part, fromCenter
		end
	end

	return bestPlayer, bestPart
end

---------------------------------------------------------------------
-- ESP (nome e/ou caixa)
---------------------------------------------------------------------
local espObjs = {}
local espStatusLabel = nil -- criado na página do ESP

local function makeEsp()
	local box = create("Frame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
	}, overlay)
	local stroke = create("UIStroke", { Thickness = 1.5 }, box)
	local label = create("TextLabel", {
		Size = UDim2.fromOffset(180, 14),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextStrokeTransparency = 0.4,
		Visible = false,
	}, overlay)
	return { box = box, stroke = stroke, label = label }
end

local function hideEsp(obj)
	obj.box.Visible = false
	obj.label.Visible = false
end

local function hideAllEsp()
	for _, obj in pairs(espObjs) do
		hideEsp(obj)
	end
end

Players.PlayerRemoving:Connect(function(plr)
	local obj = espObjs[plr]
	if obj then
		obj.box:Destroy()
		obj.label:Destroy()
		espObjs[plr] = nil
	end
end)

local function updateEsp(cam, cfg)
	local color = PALETTE_COLORS[cfg.color] or PALETTE_COLORS[1]
	local camPos = cam.CFrame.Position
	local total, visible = 0, 0

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= player then
			total = total + 1
			local obj = espObjs[plr]
			if not obj then
				obj = makeEsp()
				espObjs[plr] = obj
			end

			local char = plr.Character
			local root = char and (char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart)
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local shown = false

			if root and (not hum or hum.Health > 0) and not (cfg.teamCheck and sameTeam(plr)) then
				local distance = (root.Position - camPos).Magnitude
				if distance <= cfg.maxDist then
					local pos, onScreen = cam:WorldToViewportPoint(root.Position)
					if onScreen and pos.Z > 0 then
						local top = cam:WorldToViewportPoint(root.Position + Vector3.new(0, 2.8, 0))
						local bottom = cam:WorldToViewportPoint(root.Position - Vector3.new(0, 3.1, 0))
						local height = math.max(8, math.abs(bottom.Y - top.Y))
						local width = height * 0.55
						shown = true
						visible = visible + 1

						obj.box.Visible = cfg.box
						obj.box.Position = UDim2.fromOffset(pos.X - width / 2, top.Y)
						obj.box.Size = UDim2.fromOffset(width, height)
						obj.stroke.Color = color

						local text = ""
						if cfg.name then
							local shownName = (plr.DisplayName ~= "") and plr.DisplayName or plr.Name
							text = shorten(shownName, 16)
						end
						if cfg.distance then
							text = (text ~= "" and (text .. " ") or "") .. "[" .. math.floor(distance) .. "]"
						end
						obj.label.Visible = (text ~= "")
						obj.label.Text = text
						obj.label.TextColor3 = color
						obj.label.Position = UDim2.fromOffset(pos.X, top.Y - 2)
					end
				end
			end

			if not shown then
				hideEsp(obj)
			end
		end
	end

	return total, visible
end

---------------------------------------------------------------------
-- Passo único (depois do script de câmera do jogo): FOV da câmera, aimbot e ESP
---------------------------------------------------------------------
local originalFov = nil
local lockedPlayer = nil -- alvo travado pelo lock-on
local lockShown = false
local lastStatus = 0
local warned = {}

local function fovStep(cam)
	local fovCfg = settings.camFov
	if fovCfg.enabled then
		if originalFov == nil then
			originalFov = cam.FieldOfView
		end
		cam.FieldOfView = fovCfg.value
	elseif originalFov ~= nil then
		cam.FieldOfView = originalFov
		originalFov = nil
	end
end

local function aimStep(cam)
	local aim = settings.aim
	local locked = false

	if aim.enabled then
		if not aim.lockOn then
			lockedPlayer = nil
		end

		-- lock-on: continua no mesmo jogador enquanto ele for um alvo válido
		local part = nil
		if lockedPlayer then
			part = targetPart(cam, aim, lockedPlayer, aim.lockRelease)
			if not part then
				lockedPlayer = nil
			end
		end

		if not part then
			local plr
			plr, part = findAimTarget(cam, aim)
			if aim.lockOn then
				lockedPlayer = plr
			end
		end

		if part then
			locked = aim.lockOn and lockedPlayer ~= nil
			local strength = aim.lockOn and aim.lockStrength or aim.strength
			local goal = CFrame.lookAt(cam.CFrame.Position, part.Position)
			cam.CFrame = cam.CFrame:Lerp(goal, math.clamp(strength / 100, 0.02, 1))
		end
	else
		lockedPlayer = nil
	end

	-- círculo mais grosso enquanto o alvo está travado
	if locked ~= lockShown then
		lockShown = locked
		fovStroke.Thickness = locked and 3.5 or 1.5
	end
end

local function espStep(cam)
	local cfg = settings.esp
	if not cfg.enabled then
		return
	end
	local total, visible = updateEsp(cam, cfg)

	if espStatusLabel and settingsOpen and (os.clock() - lastStatus) > 0.4 then
		lastStatus = os.clock()
		if total == 0 then
			espStatusLabel.Text = "Nenhum outro jogador na partida."
		else
			espStatusLabel.Text = string.format("Outros jogadores: %d | na tela: %d", total, visible)
		end
	end
end

-- Cada parte roda isolada: um erro em uma não derruba as outras (e é avisado uma vez no console)
local function safe(name, fn, cam)
	local ok, err = pcall(fn, cam)
	if not ok and not warned[name] then
		warned[name] = true
		warn("[SavedTeleportMini] erro em " .. name .. ": " .. tostring(err))
	end
end

local function combatStep()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end

	if settings.aim.enabled or settings.esp.enabled then
		safe("times", updateTeamsMixed, cam)
	end
	safe("fov", fovStep, cam)
	safe("aimbot", aimStep, cam)
	safe("esp", espStep, cam)
end

local COMBAT_BIND = "SavedTeleportMiniCombat"
pcall(function()
	RunService:UnbindFromRenderStep(COMBAT_BIND)
end)
RunService:BindToRenderStep(COMBAT_BIND, Enum.RenderPriority.Camera.Value + 1, combatStep)

---------------------------------------------------------------------
-- Conteúdo das páginas de configurações
---------------------------------------------------------------------
local generalPage, aimPage, espPage = settingsPages[1], settingsPages[2], settingsPages[3]

-- GERAL
makeToggleRow(generalPage, "Ativar botão separado", function()
	return settings.floatButton
end, function(value)
	settings.floatButton = value
	refreshFloat()
	saveSettings()
end)

makeToggleRow(generalPage, "Travar posição do botão", function()
	return settings.floatLocked
end, function(value)
	settings.floatLocked = value
	renderGrip()
	saveSettings()
end)

makeToggleRow(generalPage, "Ativar noclip", function()
	return noclipEnabled
end, function(value)
	setNoclip(value)
end)

makeToggleRow(generalPage, "Booster de FPS extremo", function()
	return boosterEnabled
end, function(value)
	setBooster(value)
end)

makeNote(generalPage, "★ na lista: teleporte fixo do botão separado. Ele só aparece se houver um ★ salvo.", 34)

-- AIM
local function aimToggle(text, key)
	makeToggleRow(aimPage, text, function()
		return settings.aim[key]
	end, function(value)
		settings.aim[key] = value
		updateFovCircle()
		scheduleSave()
	end)
end

local function aimStepper(text, key, min, max, step, suffix)
	makeStepperRow(aimPage, text, function()
		return settings.aim[key]
	end, function(value)
		settings.aim[key] = value
		updateFovCircle()
		scheduleSave()
	end, min, max, step, suffix)
end

makeHeader(aimPage, "AIMBOT")
aimToggle("Ativar aimbot", "enabled")
aimToggle("Travar no alvo (lock-on)", "lockOn")
aimToggle("Limitar ao FOV (aim fov)", "useFov")
aimToggle("Mostrar círculo do FOV", "showFov")
aimStepper("Tamanho do FOV", "fovSize", 40, 400, 10, "px")
aimStepper("Força da mira", "strength", 5, 100, 5, "%")
aimStepper("Força da trava", "lockStrength", 10, 100, 5, "%")
aimToggle("Soltar ao sair do FOV", "lockRelease")
makeChoiceRow(aimPage, "Mirar em", AIM_PARTS, function()
	return settings.aim.part
end, function(value)
	settings.aim.part = value
	scheduleSave()
end)
aimToggle("Ignorar mesmo time", "teamCheck")
aimToggle("Ignorar atrás de parede", "wallCheck")
aimStepper("Distância máx.", "maxDist", 50, 2000, 50, "")
makeChoiceRow(aimPage, "Cor do círculo", PALETTE_NAMES, function()
	return settings.aim.color
end, function(value)
	settings.aim.color = value
	updateFovCircle()
	scheduleSave()
end, PALETTE_COLORS)

makeHeader(aimPage, "CÂMERA")
makeToggleRow(aimPage, "Mudar FOV da câmera", function()
	return settings.camFov.enabled
end, function(value)
	settings.camFov.enabled = value
	scheduleSave()
end)
makeStepperRow(aimPage, "FOV da câmera", function()
	return settings.camFov.value
end, function(value)
	settings.camFov.value = value
	scheduleSave()
end, 30, 120, 5, "°")

-- ESP
local function espToggle(text, key)
	makeToggleRow(espPage, text, function()
		return settings.esp[key]
	end, function(value)
		settings.esp[key] = value
		if key == "enabled" and not value then
			hideAllEsp()
			if espStatusLabel then
				espStatusLabel.Text = "ESP desligado."
			end
		end
		scheduleSave()
	end)
end

makeHeader(espPage, "ESP DE JOGADORES")
espStatusLabel = makeNote(espPage, "ESP desligado.", 14)
espToggle("Ativar ESP", "enabled")
espToggle("Mostrar nome", "name")
espToggle("Mostrar box (caixa)", "box")
espToggle("Mostrar distância", "distance")
espToggle("Ignorar mesmo time", "teamCheck")
makeStepperRow(espPage, "Distância máx.", function()
	return settings.esp.maxDist
end, function(value)
	settings.esp.maxDist = value
	scheduleSave()
end, 50, 5000, 50, "")
makeChoiceRow(espPage, "Cor", PALETTE_NAMES, function()
	return settings.esp.color
end, function(value)
	settings.esp.color = value
	scheduleSave()
end, PALETTE_COLORS)

showSettingsPage(1)
updateFovCircle()

---------------------------------------------------------------------
-- Linhas da lista
---------------------------------------------------------------------
local function addRow(wp)
	local row = create("Frame", {
		Size = UDim2.new(1, -4, 0, 24),
		BackgroundColor3 = COLOR.panel,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
	}, list)
	addCorner(row, 5)

	local nameBtn = create("TextButton", {
		Size = UDim2.new(1, -136, 1, 0),
		Position = UDim2.new(0, 6, 0, 0),
		BackgroundTransparency = 1,
		Text = tostring(wp.NAME),
		TextColor3 = COLOR.text,
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, row)

	local function smallButton(text, xOffset, width, bg)
		local btn = create("TextButton", {
			Size = UDim2.new(0, width, 1, -6),
			Position = UDim2.new(1, xOffset, 0, 3),
			BackgroundColor3 = bg,
			Text = text,
			TextColor3 = COLOR.bg,
			Font = Enum.Font.GothamBold,
			TextSize = 11,
		}, row)
		addCorner(btn, 4)
		return btn
	end

	local tpBtn = smallButton("TP", -130, 32, COLOR.accent)
	local starBtn = smallButton("★", -96, 22, COLOR.gold)
	local copyBtn = smallButton("C", -72, 22, COLOR.accent2)
	local moveBtn = smallButton("M", -48, 22, COLOR.muted)
	local delBtn = smallButton("X", -24, 22, COLOR.del)
	starButtons[wp] = starBtn
	styleStar(starBtn, wp.FIXED == true)

	-- Teleportar
	tpBtn.MouseButton1Click:Connect(function()
		teleportTo(wp)
	end)

	-- Teleporte fixo (★): o botão separado sempre vai para este waypoint
	starBtn.MouseButton1Click:Connect(function()
		toggleFixed(wp)
	end)

	-- Copiar coordenadas
	copyBtn.MouseButton1Click:Connect(function()
		if setclipboard then
			setclipboard(string.format("%.1f, %.1f, %.1f", wp.COORD[1], wp.COORD[2], wp.COORD[3]))
			copyBtn.Text = "OK"
			task.delay(1, function()
				copyBtn.Text = "C"
			end)
		end
	end)

	-- Mover para outro grupo: toque em M e depois na aba de destino
	moveBtn.MouseButton1Click:Connect(function()
		if #groups < 2 then
			setHint("crie outra aba", 3)
			return
		end
		if moveTarget == wp then
			moveTarget = nil
		else
			moveTarget = wp
		end
		renderTabs()
	end)

	-- Apagar
	delBtn.MouseButton1Click:Connect(function()
		for i, v in ipairs(waypoints) do
			if v == wp then
				table.remove(waypoints, i)
				break
			end
		end
		saveWaypoints()
		row:Destroy()
		starButtons[wp] = nil
		refreshFloat()
		if moveTarget == wp then
			moveTarget = nil
			renderTabs()
		end
	end)

	-- Renomear (toque no nome)
	nameBtn.MouseButton1Click:Connect(function()
		nameBtn.Visible = false
		local box = create("TextBox", {
			Size = nameBtn.Size,
			Position = nameBtn.Position,
			BackgroundColor3 = COLOR.bg,
			Text = tostring(wp.NAME),
			TextColor3 = COLOR.accent,
			Font = Enum.Font.Gotham,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			ClearTextOnFocus = false,
		}, row)
		box.FocusLost:Connect(function()
			if box.Text ~= "" then
				wp.NAME = box.Text
				nameBtn.Text = wp.NAME
				saveWaypoints()
				refreshFloat()
			end
			nameBtn.Visible = true
			box:Destroy()
		end)
		box:CaptureFocus()
	end)
end

---------------------------------------------------------------------
-- Grupos (abas)
---------------------------------------------------------------------
-- Mostra só os waypoints do grupo aberto
refreshList = function()
	table.clear(starButtons)
	for _, child in ipairs(list:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for _, wp in ipairs(waypoints) do
		if wp.GAME == PLACE_ID and groupOf(wp) == activeGroup then
			addRow(wp)
		end
	end
	refreshFloat()
end

-- Nome limpo, curto e que não repete o de outro grupo (nil se ficou vazio)
local function uniqueGroupName(typed, ignore)
	local name = cut((typed:gsub("^%s*(.-)%s*$", "%1")), MAX_GROUP_NAME)
	if name == "" then
		return nil
	end

	local function taken(candidate)
		for _, g in ipairs(groups) do
			if g ~= ignore and string.lower(g) == string.lower(candidate) then
				return true
			end
		end
		return false
	end

	local candidate, n = name, 1
	while taken(candidate) do
		n = n + 1
		candidate = cut(name, MAX_GROUP_NAME - 2) .. " " .. n
	end
	return candidate
end

-- Caixa de texto por cima das abas (para criar ou renomear)
local asking = false
local function askGroupName(initial, placeholder, onDone)
	if asking then
		return
	end
	asking = true

	local box = create("TextBox", {
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = COLOR.panel,
		Text = initial,
		PlaceholderText = placeholder,
		PlaceholderColor3 = COLOR.muted,
		TextColor3 = COLOR.accent,
		Font = Enum.Font.Gotham,
		TextSize = 12,
		ClearTextOnFocus = false,
	}, tabBar)
	addCorner(box, 5)

	box.FocusLost:Connect(function()
		local text = box.Text
		box:Destroy()
		asking = false
		onDone(text)
	end)
	box:CaptureFocus()
end

local function renameGroup(old, typed)
	local new = uniqueGroupName(typed, old)
	if not new or new == old then
		return
	end

	for i, g in ipairs(groups) do
		if g == old then
			groups[i] = new
			break
		end
	end
	for _, wp in ipairs(waypoints) do
		if wp.GAME == PLACE_ID and wp.GROUP == old then
			wp.GROUP = new
		end
	end
	if activeGroup == old then
		activeGroup = new
	end

	saveGroups()
	saveWaypoints()
	renderTabs()
end

local function addGroup(typed)
	local name = uniqueGroupName(typed, nil)
	if not name then
		return
	end

	table.insert(groups, name)
	activeGroup = name
	moveTarget = nil
	saveGroups()
	refreshList()
	renderTabs()
end

-- Apagar a aba aberta: os waypoints dela vão para outra aba (nada é perdido)
local function deleteActiveGroup()
	local removed = activeGroup
	local index = table.find(groups, removed)
	if not index or #groups < 2 then
		return
	end

	local fallback = (index == 1) and groups[2] or groups[1]
	local moved = 0
	for _, wp in ipairs(waypoints) do
		if wp.GAME == PLACE_ID and groupOf(wp) == removed then
			wp.GROUP = fallback
			moved = moved + 1
		end
	end

	table.remove(groups, index)
	activeGroup = fallback
	moveTarget = nil
	saveGroups()
	saveWaypoints()
	refreshList()
	renderTabs()
	if moved > 0 then
		setHint(moved .. " p/ " .. fallback, 3)
	end
end

local function onTabClick(name)
	-- modo "mover": a aba tocada é o destino (tocar na aba de origem cancela)
	if moveTarget then
		local wp = moveTarget
		moveTarget = nil
		if name ~= groupOf(wp) then
			wp.GROUP = name
			saveWaypoints()
			refreshList()
		end
		renderTabs()
		return
	end

	if name == activeGroup then
		-- tocar de novo na aba aberta: renomear
		askGroupName(name, "Nome da aba", function(typed)
			renameGroup(name, typed)
		end)
	else
		activeGroup = name
		refreshList()
		renderTabs()
	end
end

renderTabs = function()
	for _, child in ipairs(tabScroll:GetChildren()) do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end

	for index, name in ipairs(groups) do
		local active = (name == activeGroup)
		local bg, fg = COLOR.panel, COLOR.text
		if active then
			bg, fg = COLOR.accent, COLOR.bg
		elseif moveTarget then
			bg, fg = COLOR.accent2, COLOR.bg -- destinos possíveis do "mover"
		end

		local btn = create("TextButton", {
			LayoutOrder = index,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0, 0, 1, 0),
			BackgroundColor3 = bg,
			Text = name,
			TextColor3 = fg,
			Font = Enum.Font.GothamBold,
			TextSize = 11,
		}, tabScroll)
		addCorner(btn, 5)
		create("UIPadding", {
			PaddingLeft = UDim.new(0, 8),
			PaddingRight = UDim.new(0, 8),
		}, btn)

		btn.MouseButton1Click:Connect(function()
			onTabClick(name)
		end)
	end
end

addGroupBtn.MouseButton1Click:Connect(function()
	showMain()
	askGroupName("", "Nome da nova aba", addGroup)
end)

-- Apagar aba pede confirmação (toque 2x em ×)
local deleteArmed = false
local armToken = 0

local function resetDeleteButton()
	deleteArmed = false
	delGroupBtn.Text = "×"
	delGroupBtn.BackgroundColor3 = COLOR.panel
	delGroupBtn.TextColor3 = COLOR.del
end

delGroupBtn.MouseButton1Click:Connect(function()
	showMain()
	if #groups < 2 then
		setHint("ao menos 1 aba", 3)
		return
	end

	if not deleteArmed then
		deleteArmed = true
		delGroupBtn.Text = "?"
		delGroupBtn.BackgroundColor3 = COLOR.del
		delGroupBtn.TextColor3 = COLOR.bg
		setHint("apagar? 2x", 3)

		armToken = armToken + 1
		local mine = armToken
		task.delay(3, function()
			if deleteArmed and armToken == mine then
				resetDeleteButton()
			end
		end)
		return
	end

	resetDeleteButton()
	deleteActiveGroup()
end)

---------------------------------------------------------------------
-- Ações dos botões
---------------------------------------------------------------------
setBtn.MouseButton1Click:Connect(function()
	local root = getRoot()
	if not root then
		return
	end

	local name = nameBox.Text
	if name == "" then
		local count = 0
		for _, wp in ipairs(waypoints) do
			if wp.GAME == PLACE_ID then
				count = count + 1
			end
		end
		name = "WP " .. (count + 1)
	end

	local pos = root.Position
	local look = root.CFrame.LookVector
	local cam = workspace.CurrentCamera
	local camLook = cam and cam.CFrame.LookVector

	local wp = {
		NAME = name,
		COORD = { round1(pos.X), round1(pos.Y), round1(pos.Z) },
		LOOK = { round3(look.X), round3(look.Y), round3(look.Z) },
		CAM = camLook and { round3(camLook.X), round3(camLook.Y), round3(camLook.Z) } or nil,
		GAME = PLACE_ID,
		GROUP = activeGroup,
	}
	table.insert(waypoints, wp)
	saveWaypoints()
	addRow(wp)
	refreshFloat()

	nameBox.Text = ""
	nameBox:ReleaseFocus()
end)

---------------------------------------------------------------------
-- Início
---------------------------------------------------------------------
renderSettingsSwitch()
applyView()
renderTabs()
refreshList()

-- Atualiza as coordenadas 4x por segundo (bem mais leve que a cada frame)
task.spawn(function()
	while gui.Parent do
		local root = getRoot()
		if moveTarget then
			coordsLabel.Text = "mover p/ aba?"
		elseif os.clock() < hintUntil then
			coordsLabel.Text = hintText
		elseif root then
			local p = root.Position
			coordsLabel.Text = string.format("%.0f, %.0f, %.0f", p.X, p.Y, p.Z)
		end
		task.wait(0.25)
	end
end)
