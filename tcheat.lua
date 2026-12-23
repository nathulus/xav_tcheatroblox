-- LocalScript à placer dans StarterPlayer > StarterPlayerScripts
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local localPlayer = Players.LocalPlayer

-- Connexions gardées pour pouvoir tout couper à la suppression
local connexions = {}
local function suivre(signal, fonction)
	table.insert(connexions, signal:Connect(fonction))
end

local NOM = "EnemyHighlight"
local TAG_PNJ = "Enemy" -- tag à mettre sur vos PNJ ennemis

-- Réglages
local PORTEE = 300
local VERIFIER_MURS = false -- false : la visée verrouille à travers les murs
local DELAI_TIR = 0.15
local VITESSE_VOL = 60
local RAYON_MIN, RAYON_MAX = 0, 500
local RAYON = 200

local actif, viseeActive, triggerActif = true, true, false
local noclipActif = false
local volActif = false
local dernierTir = 0

-- Thème
local FOND = Color3.fromRGB(17, 17, 20)
local PANNEAU = Color3.fromRGB(25, 25, 30)
local BORD = Color3.fromRGB(52, 52, 62)
local TEXTE = Color3.fromRGB(225, 225, 232)
local DISCRET = Color3.fromRGB(125, 125, 140)
local ACCENT = Color3.fromRGB(150, 110, 255)

local function creer(classe, proprietes, parent)
	local element = Instance.new(classe)
	for nom, valeur in proprietes do
		element[nom] = valeur
	end
	element.Parent = parent
	return element
end

local function cadre(parent, x, y, largeur, hauteur, couleur)
	return creer("Frame", {
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(largeur, hauteur),
		BackgroundColor3 = couleur, BorderSizePixel = 0,
	}, parent)
end

local function contour(element, couleur)
	return creer("UIStroke", { Color = couleur, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, element)
end

local function texte(parent, contenu, x, y, largeur, hauteur, couleur)
	return creer("TextLabel", {
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(largeur, hauteur),
		BackgroundTransparency = 1, Text = contenu, TextSize = 14, TextColor3 = couleur,
		Font = Enum.Font.Code, TextXAlignment = Enum.TextXAlignment.Left,
	}, parent)
end

local gui = creer("ScreenGui", {
	Name = "MenuSurbrillance", ResetOnSpawn = false, DisplayOrder = 100, IgnoreGuiInset = true,
}, localPlayer:WaitForChild("PlayerGui"))

local fenetre = cadre(gui, 0, 0, 360, 230, FOND)
fenetre.Position = UDim2.new(0, 16, 0.5, -115)
fenetre.Active = true
local contourFenetre = contour(fenetre, BORD)

local entete = creer("TextButton", {
	Position = UDim2.fromOffset(0, 2), Size = UDim2.fromOffset(360, 30),
	BackgroundTransparency = 1, Text = "",
}, fenetre)
texte(entete, "anarchie.lua", 36, 0, 130, 30, TEXTE)
local aideMenu = texte(entete, "[Maj droite] masquer", 168, 0, 158, 30, DISCRET)
aideMenu.TextXAlignment = Enum.TextXAlignment.Right

-- Onglets à gauche, contenu à droite
local onglets = {}

-- Icônes et logo dessinés avec des Frames (aucune image à importer)
local function rond(element)
	creer("UICorner", { CornerRadius = UDim.new(1, 0) }, element)
	return element
end

local function anneau(parent, x, y, largeur, hauteur)
	local forme = rond(cadre(parent, x, y, largeur, hauteur, FOND))
	forme.BackgroundTransparency = 1
	return forme, contour(forme, ACCENT)
end

local function dessinerIcone(nom, parent)
	local pleins, traits = {}, {}
	local function plein(x, y, largeur, hauteur, angle)
		local forme = cadre(parent, x, y, largeur, hauteur, DISCRET)
		forme.Rotation = angle or 0
		table.insert(pleins, forme)
		return forme
	end

	if nom == "Visuel" then -- œil
		local _, trait = anneau(parent, 10, 11, 16, 10)
		table.insert(traits, trait)
		rond(plein(16, 14, 4, 4))
	elseif nom == "Visée" then -- viseur
		local _, trait = anneau(parent, 12, 10, 12, 12)
		table.insert(traits, trait)
		plein(17, 6, 2, 20)
		plein(8, 15, 20, 2)
	elseif nom == "Joueur" then -- bonhomme
		rond(plein(15, 6, 7, 7))
		plein(13, 15, 11, 10)
	elseif nom == "Touches" then -- clavier
		for colonne = 0, 2 do
			plein(9 + colonne * 7, 9, 5, 5)
			plein(9 + colonne * 7, 16, 5, 5)
		end
		plein(12, 23, 13, 3)
	else -- éclair
		plein(18, 7, 4, 11, 30)
		plein(12, 14, 12, 4)
		plein(14, 15, 4, 11, 30)
	end

	return function(couleur)
		for _, forme in pleins do
			forme.BackgroundColor3 = couleur
		end
		for _, trait in traits do
			trait.Color = couleur
		end
	end
end

local logo = anneau(entete, 10, 5, 20, 20)
texte(logo, "A", 0, 0, 20, 20, TEXTE).TextXAlignment = Enum.TextXAlignment.Center

local function choisirOnglet(nom)
	for autre, onglet in onglets do
		local choisi = autre == nom
		onglet.page.Visible = choisi
		onglet.marque.Visible = choisi
		onglet.libelle.TextColor3 = choisi and TEXTE or DISCRET
		onglet.colorer(choisi and ACCENT or DISCRET)
	end
end

local function creerOnglet(nom, y)
	local bouton = creer("TextButton", {
		Position = UDim2.fromOffset(8, y), Size = UDim2.fromOffset(84, 32),
		BackgroundColor3 = PANNEAU, BorderSizePixel = 0, AutoButtonColor = false,
		Text = "",
	}, fenetre)
	local marque = cadre(bouton, 0, 0, 2, 32, ACCENT)
	local page = cadre(fenetre, 100, 36, 252, 186, PANNEAU)
	contour(page, BORD)
	local libelle = texte(bouton, nom, 32, 0, 52, 32, DISCRET)
	onglets[nom] = { libelle = libelle, marque = marque, page = page, colorer = dessinerIcone(nom, bouton) }
	bouton.Activated:Connect(function()
		choisirOnglet(nom)
	end)
	return page
end

local pageVue = creerOnglet("Visuel", 36)
local pageVisee = creerOnglet("Visée", 72)
local pageTir = creerOnglet("Tir", 108)
local pageJoueur = creerOnglet("Joueur", 144)
local pageTouches = creerOnglet("Touches", 180)

-- Nom affiché d'une touche (tient compte du clavier AZERTY)
local function nomTouche(touche)
	if touche == Enum.KeyCode.RightShift then
		return "Maj droite"
	end
	local lettre = UserInputService:GetStringForKeyCode(touche)
	return lettre:match("%S") and lettre or touche.Name
end

local function caseACocher(page, y, nom, touche)
	local ligne = creer("TextButton", {
		Position = UDim2.fromOffset(10, y), Size = UDim2.fromOffset(232, 28),
		BackgroundTransparency = 1, Text = "",
	}, page)
	local case = cadre(ligne, 2, 7, 14, 14, FOND)
	contour(case, BORD)
	local libelle = texte(ligne, nom, 26, 0, 160, 28, DISCRET)
	local etiquette = texte(ligne, "[" .. nomTouche(touche) .. "]", 126, 0, 104, 28, DISCRET)
	etiquette.TextXAlignment = Enum.TextXAlignment.Right
	local function afficher(etat)
		case.BackgroundColor3 = etat and ACCENT or FOND
		libelle.TextColor3 = etat and TEXTE or DISCRET
	end
	return ligne, afficher, etiquette
end

local ligneVue, afficherVue, etiquetteVue = caseACocher(pageVue, 10, "Surbrillance", Enum.KeyCode.H)
local ligneVisee, afficherVisee, etiquetteVisee = caseACocher(pageVisee, 10, "Visée auto", Enum.KeyCode.J)
local ligneTrigger, afficherTrigger, etiquetteTrigger = caseACocher(pageTir, 10, "Trigger bot", Enum.KeyCode.K)
local ligneNoclip, afficherNoclip, etiquetteNoclip = caseACocher(pageJoueur, 10, "No clip", Enum.KeyCode.N)
local ligneVol, afficherVol, etiquetteVol = caseACocher(pageJoueur, 44, "Fly", Enum.KeyCode.F)

texte(pageVisee, "FOV", 12, 48, 100, 20, TEXTE)
local valeurFov = texte(pageVisee, "", 180, 48, 60, 20, ACCENT)
valeurFov.TextXAlignment = Enum.TextXAlignment.Right

local zone = creer("TextButton", {
	Position = UDim2.fromOffset(12, 70), Size = UDim2.fromOffset(228, 22),
	BackgroundTransparency = 1, Text = "",
}, pageVisee)
local barre = cadre(zone, 0, 7, 228, 8, FOND)
contour(barre, BORD)
local remplissage = cadre(barre, 0, 0, 0, 8, ACCENT)
local curseur = cadre(barre, 0, 0, 4, 14, TEXTE)
curseur.AnchorPoint = Vector2.new(0.5, 0.5)

local cercle = creer("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	BackgroundTransparency = 1,
}, gui)
creer("UICorner", { CornerRadius = UDim.new(1, 0) }, cercle)
creer("UIStroke", { Color = ACCENT, Thickness = 1.5 }, cercle)

choisirOnglet("Visuel")

-- Filigrane en haut à droite
local filigrane = cadre(gui, 0, 0, 190, 26, FOND)
filigrane.AnchorPoint = Vector2.new(1, 0)
filigrane.Position = UDim2.new(1, -12, 0, 64)
contour(filigrane, BORD)
cadre(filigrane, 0, 0, 2, 26, ACCENT)
local infos = texte(filigrane, "anarchie.lua", 10, 0, 180, 26, TEXTE)

local images, depuis = 0, os.clock()
suivre(RunService.RenderStepped, function()
	images += 1
	local duree = os.clock() - depuis
	if duree >= 0.5 then
		infos.Text = "anarchie.lua | " .. math.floor(images / duree) .. " fps"
		images, depuis = 0, os.clock()
	end
end)

-- Notifications en bas à droite
local pile = creer("Frame", {
	AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -90),
	Size = UDim2.fromOffset(210, 200), BackgroundTransparency = 1,
}, gui)
creer("UIListLayout", {
	VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 6),
}, pile)

local function notifier(nom, etat)
	local carte = cadre(pile, 0, 0, 210, 30, FOND)
	contour(carte, BORD)
	cadre(carte, 0, 0, 2, 30, etat and ACCENT or DISCRET)
	texte(carte, nom .. (etat and " : activé" or " : désactivé"), 10, 0, 200, 30, TEXTE)
	task.delay(2, function()
		carte:Destroy()
	end)
end

local function estEnnemi(player)
	if player == localPlayer then
		return false
	end
	-- Sans équipes, tous les autres joueurs sont des ennemis
	if localPlayer.Neutral or player.Neutral then
		return true
	end
	return player.Team ~= localPlayer.Team
end

local function actualiser(model, visible)
	local highlight = model:FindFirstChild(NOM)
	local humanoid = model:FindFirstChildOfClass("Humanoid")

	if visible and humanoid and humanoid.Health > 0 then
		if not highlight then
			highlight = Instance.new("Highlight")
			highlight.Name = NOM
			highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop -- visible à travers les objets
			highlight.FillColor = Color3.fromRGB(255, 40, 40)
			highlight.FillTransparency = 0.6
			highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
			highlight.Parent = model
		end
	elseif highlight then
		highlight:Destroy()
	end
end

local function toutActualiser()
	for _, player in Players:GetPlayers() do
		if player.Character then
			actualiser(player.Character, actif and estEnnemi(player))
		end
	end

	for _, pnj in CollectionService:GetTagged(TAG_PNJ) do
		actualiser(pnj, actif)
	end
end

local function trouverCible(camera)
	local modeles = CollectionService:GetTagged(TAG_PNJ)
	for _, player in Players:GetPlayers() do
		if player.Character and estEnnemi(player) then
			table.insert(modeles, player.Character)
		end
	end

	local centre = camera.ViewportSize / 2
	local meilleure, meilleurScore = nil, math.huge

	for _, model in modeles do
		local tete = model:FindFirstChild("Head")
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if tete and humanoid and humanoid.Health > 0 then
			local point, visible = camera:WorldToViewportPoint(tete.Position)
			local ecart = (Vector2.new(point.X, point.Y) - centre).Magnitude
			local direction = tete.Position - camera.CFrame.Position
			if visible and ecart < RAYON and direction.Magnitude <= PORTEE then
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = { localPlayer.Character }
				local touche = workspace:Raycast(camera.CFrame.Position, direction, params)
				local cachee = touche ~= nil and not touche.Instance:IsDescendantOf(model)
				-- Les cibles visibles passent avant celles derrière un mur
				local score = ecart + (cachee and 100000 or 0)
				if score < meilleurScore and not (VERIFIER_MURS and cachee) then
					meilleure, meilleurScore = tete, score
				end
			end
		end
	end
	return meilleure
end

local cibleVerrouillee = nil -- gardée tant que le clic droit est maintenu

RunService:BindToRenderStep("ViseeAuto", Enum.RenderPriority.Camera.Value + 1, function()
	if fenetre.Visible or not viseeActive or not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
		cibleVerrouillee = nil
		return
	end
	local camera = workspace.CurrentCamera
	local model = cibleVerrouillee and cibleVerrouillee.Parent
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		cibleVerrouillee = trouverCible(camera)
	end
	if cibleVerrouillee then
		camera.CFrame = CFrame.lookAt(camera.CFrame.Position, cibleVerrouillee.Position)
	end
end)

local function ennemiAuCentre()
	local camera = workspace.CurrentCamera
	-- Souris libre : on suit le curseur. Souris verrouillée : le centre
	local point = camera.ViewportSize / 2
	if UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
		point = UserInputService:GetMouseLocation()
	end
	local rayon = camera:ViewportPointToRay(point.X, point.Y)

	local ignores = { localPlayer.Character }
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude

	-- Traverse les pièces totalement invisibles
	local touche
	for _ = 1, 10 do
		params.FilterDescendantsInstances = ignores
		touche = workspace:Raycast(rayon.Origin, rayon.Direction * PORTEE, params)
		if not touche or touche.Instance.Transparency < 1 then
			break
		end
		table.insert(ignores, touche.Instance)
		touche = nil
	end
	if not touche then
		return false
	end

	-- Remonte jusqu'au personnage
	local model = touche.Instance:FindFirstAncestorOfClass("Model")
	while model and not model:FindFirstChildOfClass("Humanoid") do
		model = model:FindFirstAncestorOfClass("Model")
	end
	if not model or model:FindFirstChildOfClass("Humanoid").Health <= 0 then
		return false
	end

	local player = Players:GetPlayerFromCharacter(model)
	if player then
		return estEnnemi(player)
	end
	return CollectionService:HasTag(model, TAG_PNJ)
end

suivre(RunService.Heartbeat, function()
	-- Pas de tir pendant que le menu est ouvert
	if fenetre.Visible or not triggerActif or os.clock() - dernierTir < DELAI_TIR then
		return
	end
	local personnage = localPlayer.Character
	local arme = personnage and personnage:FindFirstChildOfClass("Tool")
	if arme and ennemiAuCentre() then
		dernierTir = os.clock()
		arme:Activate()
		task.delay(0.05, function()
			arme:Deactivate() -- relâche la gâchette après chaque tir
		end)
	end
end)

-- No clip : Stepped passe avant la physique, qui sinon réactive les collisions
local partiesModifiees = {}

suivre(RunService.Stepped, function()
	local personnage = localPlayer.Character
	if not noclipActif or not personnage then
		return
	end
	for _, partie in personnage:GetDescendants() do
		if partie:IsA("BasePart") and partie.CanCollide then
			partiesModifiees[partie] = true
			partie.CanCollide = false
		end
	end
end)

local function dessinerFov()
	local ratio = (RAYON - RAYON_MIN) / (RAYON_MAX - RAYON_MIN)
	cercle.Size = UDim2.fromOffset(RAYON * 2, RAYON * 2)
	cercle.Visible = viseeActive and RAYON > 0
	valeurFov.Text = tostring(RAYON)
	remplissage.Size = UDim2.fromScale(ratio, 1)
	curseur.Position = UDim2.new(ratio, 0, 0.5, 0)
end

local function basculerVue()
	actif = not actif
	afficherVue(actif)
	notifier("Surbrillance", actif)
	toutActualiser()
end

local function basculerVisee()
	viseeActive = not viseeActive
	afficherVisee(viseeActive)
	notifier("Visée auto", viseeActive)
	dessinerFov()
end

local function basculerTrigger()
	triggerActif = not triggerActif
	afficherTrigger(triggerActif)
	notifier("Trigger bot", triggerActif)
end

local function basculerNoclip()
	noclipActif = not noclipActif
	if not noclipActif then
		-- Rend les collisions aux parties qui les avaient
		for partie in partiesModifiees do
			partie.CanCollide = true
		end
		table.clear(partiesModifiees)
	end
	afficherNoclip(noclipActif)
	notifier("No clip", noclipActif)
end

ligneVue.Activated:Connect(basculerVue)
ligneVisee.Activated:Connect(basculerVisee)
ligneTrigger.Activated:Connect(basculerTrigger)
ligneNoclip.Activated:Connect(basculerNoclip)

-- Barre FOV et déplacement de la fenêtre
local glisseFov, departSouris, departFenetre = false, nil, nil

local function estClic(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
end

local function reglerFov(x)
	local ratio = math.clamp((x - barre.AbsolutePosition.X) / barre.AbsoluteSize.X, 0, 1)
	RAYON = math.floor(RAYON_MIN + ratio * (RAYON_MAX - RAYON_MIN) + 0.5)
	dessinerFov()
end

zone.InputBegan:Connect(function(input)
	if estClic(input) then
		glisseFov = true
		reglerFov(input.Position.X)
	end
end)

entete.InputBegan:Connect(function(input)
	if estClic(input) then
		departSouris, departFenetre = input.Position, fenetre.Position
	end
end)

suivre(UserInputService.InputChanged, function(input)
	if input.UserInputType ~= Enum.UserInputType.MouseMovement
		and input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	if glisseFov then
		reglerFov(input.Position.X)
	elseif departSouris then
		local ecart = input.Position - departSouris
		fenetre.Position = departFenetre + UDim2.fromOffset(ecart.X, ecart.Y)
	end
end)

suivre(UserInputService.InputEnded, function(input)
	if estClic(input) then
		glisseFov, departSouris = false, nil
	end
end)

-- Fly : ZQSD pour avancer, Espace pour monter, Ctrl gauche pour descendre
local vitesseVol, gyroVol = nil, nil

local function arreterVol()
	if vitesseVol then
		vitesseVol:Destroy()
		gyroVol:Destroy()
		vitesseVol, gyroVol = nil, nil
	end
	local humanoid = localPlayer.Character and localPlayer.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.PlatformStand = false
	end
end

suivre(RunService.Heartbeat, function()
	if not volActif then
		return
	end
	local personnage = localPlayer.Character
	local racine = personnage and personnage:FindFirstChild("HumanoidRootPart")
	local humanoid = personnage and personnage:FindFirstChildOfClass("Humanoid")
	if not racine or not humanoid or humanoid.Health <= 0 then
		return
	end
	-- Recrée les forces au premier vol et après une réapparition
	if not vitesseVol or vitesseVol.Parent ~= racine then
		arreterVol()
		vitesseVol = creer("BodyVelocity", { MaxForce = Vector3.one * 1e6 }, racine)
		gyroVol = creer("BodyGyro", { MaxTorque = Vector3.one * 1e6, P = 1e4, D = 500 }, racine)
	end
	humanoid.PlatformStand = true

	local direction = humanoid.MoveDirection
	if not UserInputService:GetFocusedTextBox() then
		if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
			direction += Vector3.yAxis
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
			direction -= Vector3.yAxis
		end
	end
	vitesseVol.Velocity = direction.Magnitude > 0 and direction.Unit * VITESSE_VOL or Vector3.zero

	local regard = workspace.CurrentCamera.CFrame.LookVector
	local aPlat = Vector3.new(regard.X, 0, regard.Z)
	if aPlat.Magnitude > 0.01 then
		gyroVol.CFrame = CFrame.lookAt(Vector3.zero, aPlat)
	end
end)

local function basculerVol()
	volActif = not volActif
	if not volActif then
		arreterVol()
	end
	afficherVol(volActif)
	notifier("Fly", volActif)
end

ligneVol.Activated:Connect(basculerVol)

-- Configuration des touches
local actions = {
	{ nom = "Surbrillance", touche = Enum.KeyCode.H, lancer = basculerVue, etiquette = etiquetteVue },
	{ nom = "Visée auto", touche = Enum.KeyCode.J, lancer = basculerVisee, etiquette = etiquetteVisee },
	{ nom = "Trigger bot", touche = Enum.KeyCode.K, lancer = basculerTrigger, etiquette = etiquetteTrigger },
	{ nom = "No clip", touche = Enum.KeyCode.N, lancer = basculerNoclip, etiquette = etiquetteNoclip },
	{ nom = "Fly", touche = Enum.KeyCode.F, lancer = basculerVol, etiquette = etiquetteVol },
	{ nom = "Menu", touche = Enum.KeyCode.RightShift, lancer = function()
		fenetre.Visible = not fenetre.Visible
	end },
}
local enAttente = nil -- action dont on change la touche

local function rafraichirTouches()
	for _, action in actions do
		local nom = nomTouche(action.touche)
		action.bouton.Text = action == enAttente and "..." or nom
		if action.etiquette then
			action.etiquette.Text = "[" .. nom .. "]"
		else
			aideMenu.Text = "[" .. nom .. "] masquer"
		end
	end
end

for i, action in actions do
	local y = 6 + (i - 1) * 26
	texte(pageTouches, action.nom, 12, y, 110, 24, TEXTE)
	action.bouton = creer("TextButton", {
		Position = UDim2.fromOffset(130, y), Size = UDim2.fromOffset(110, 24),
		BackgroundColor3 = FOND, BorderSizePixel = 0, Text = "",
		TextColor3 = ACCENT, TextSize = 13, Font = Enum.Font.Code,
	}, pageTouches)
	contour(action.bouton, BORD)
	action.bouton.Activated:Connect(function()
		enAttente = action
		rafraichirTouches()
	end)
end
texte(pageTouches, "Retour arrière : annuler", 12, 160, 228, 20, DISCRET)
rafraichirTouches()

-- Supprime complètement le menu et annule ses effets
local function supprimerMenu()
	for _, connexion in connexions do
		connexion:Disconnect()
	end
	table.clear(connexions)
	RunService:UnbindFromRenderStep("ViseeAuto")
	RunService:UnbindFromRenderStep("SourisMenu")

	actif, viseeActive, triggerActif = false, false, false
	toutActualiser() -- retire les surbrillances
	volActif = false
	arreterVol()
	noclipActif = false
	for partie in partiesModifiees do
		partie.CanCollide = true
	end

	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = true
	gui:Destroy()
	print("Menu supprimé")
end

local boutonSupprimer = creer("TextButton", {
	Position = UDim2.fromOffset(332, 4), Size = UDim2.fromOffset(22, 22),
	BackgroundTransparency = 1, Text = "X", TextColor3 = TEXTE,
}, entete)
boutonSupprimer.Activated:Connect(supprimerMenu)

suivre(UserInputService.InputBegan, function(input, dejaTraite)
	if input.UserInputType ~= Enum.UserInputType.Keyboard or UserInputService:GetFocusedTextBox() then
		return
	end
	if enAttente then
		if input.KeyCode ~= Enum.KeyCode.Backspace then
			-- Si la touche est déjà prise, les deux actions échangent
			for _, autre in actions do
				if autre.touche == input.KeyCode then
					autre.touche = enAttente.touche
				end
			end
			enAttente.touche = input.KeyCode
		end
		enAttente = nil
		rafraichirTouches()
		return
	end
	if dejaTraite then
		return
	end
	if input.KeyCode == Enum.KeyCode.Delete then -- touche Suppr
		supprimerMenu()
		return
	end
	for _, action in actions do
		if action.touche == input.KeyCode then
			action.lancer()
			break
		end
	end
end)

-- Style graphique
do
	local function arrondir(element, rayon)
		if not element:FindFirstChildOfClass("UICorner") then
			creer("UICorner", { CornerRadius = UDim.new(0, rayon) }, element)
		end
	end

	local function habiller(element)
		if element:IsA("TextLabel") or element:IsA("TextButton") then
			element.Font = Enum.Font.GothamMedium
			element.TextSize = 13
		end
		if element:IsA("Frame") or element:IsA("TextButton") then
			local taille = element.Size
			if element.BackgroundTransparency < 1 and taille.Y.Offset >= 8
				and (taille.X.Offset >= 14 or taille.X.Scale > 0) then
				arrondir(element, taille.Y.Offset <= 14 and 4 or 8)
			end
		end
	end

	-- Fenêtre : coins ronds et fond dégradé (avant habiller, pour le rayon)
	arrondir(fenetre, 14)
	fenetre.BackgroundColor3 = Color3.new(1, 1, 1)
	creer("UIGradient", {
		Color = ColorSequence.new(Color3.fromRGB(34, 26, 54), Color3.fromRGB(14, 14, 20)),
		Rotation = 60,
	}, fenetre)

	for _, element in gui:GetDescendants() do
		habiller(element)
	end
	gui.DescendantAdded:Connect(function(element)
		task.defer(habiller, element) -- notifications
	end)

	-- Contour lumineux qui tourne
	contourFenetre.Color = Color3.new(1, 1, 1)
	contourFenetre.Thickness = 2
	local arcEnCiel = creer("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(60, 200, 255)),
			ColorSequenceKeypoint.new(0.5, ACCENT),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 80, 170)),
		}),
	}, contourFenetre)
	suivre(RunService.RenderStepped, function(dt)
		arcEnCiel.Rotation = (arcEnCiel.Rotation + dt * 60) % 360
	end)
end

-- Souris libre et animation quand le menu est affiché
do
	local echelle = creer("UIScale", {}, fenetre)
	-- Un bouton "Modal" débloque la vue à la première personne
	creer("TextButton", {
		Size = UDim2.fromOffset(1, 1), BackgroundTransparency = 1, Text = "", Modal = true,
	}, fenetre)

	local ancienIcone, ancienComportement

	local function quandVisibiliteChange()
		if fenetre.Visible then
			ancienIcone = UserInputService.MouseIconEnabled
			ancienComportement = UserInputService.MouseBehavior
			echelle.Scale = 0.85
			TweenService:Create(echelle, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		else
			UserInputService.MouseIconEnabled = ancienIcone
			UserInputService.MouseBehavior = ancienComportement
		end
	end
	fenetre:GetPropertyChangedSignal("Visible"):Connect(quandVisibiliteChange)
	quandVisibiliteChange()

	-- Passe après la caméra, qui sinon rebloque la souris à chaque image
	RunService:BindToRenderStep("SourisMenu", Enum.RenderPriority.Last.Value, function()
		if fenetre.Visible then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			UserInputService.MouseIconEnabled = true
		end
	end)
end

afficherVue(actif)
afficherVisee(viseeActive)
afficherTrigger(triggerActif)
afficherNoclip(noclipActif)
afficherVol(volActif)
dessinerFov()
print("Menu de surbrillance chargé")

-- La boucle gère les réapparitions, les changements d'équipe et les nouveaux venus
while gui.Parent do
	toutActualiser()
	task.wait(0.5)
end
