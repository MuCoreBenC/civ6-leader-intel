-- ===========================================================================
--	LeaderIntelPanel.lua
--	领袖情报面板：随时查看所有领袖的文明能力 / 领袖能力 / 独特内容 / 议程
-- ===========================================================================
include("InstanceManager");
include("SupportFunctions");

-- ===========================================================================
--	MEMBERS
-- ===========================================================================
local m_PortraitIM	= nil;
local m_SectionIM	= nil;
local m_AbilityIM	= nil;
local m_BodyIM		= nil;
local m_UniqueIM	= nil;
local m_DividerIM	= nil;

local m_Buttons			= {};
local m_SelectedID		= -1;
local m_TraitUniques	= nil;

-- ===========================================================================
--	UTILS
-- ===========================================================================
local function IsTrue(v)
	return v == true or v == 1;
end

-- 安全取名字（游戏内文本已在 GameInfo 中本地化，Lookup 对普通字符串无副作用）
local function SafeText(sText)
	if sText == nil then
		return "";
	end
	return Locale.Lookup(sText);
end

-- 是否已经认识该玩家（自己永远算认识）
local function IsKnown(iPlayerID, iLocalPlayer)
	if iLocalPlayer == -1 or iLocalPlayer == nil then
		return true;	-- 观战 / 异常状态时不隐藏信息
	end
	if iPlayerID == iLocalPlayer then
		return true;
	end
	local pLocalPlayer = Players[iLocalPlayer];
	if pLocalPlayer == nil then
		return true;
	end
	return pLocalPlayer:GetDiplomacy():HasMet(iPlayerID);
end

-- ===========================================================================
--	建立 "特性 -> 独特单位/建筑/区域/改良" 的索引（只建一次）
--	判定方式与百科 CivilopediaPage_Leader.lua 保持一致
-- ===========================================================================
local function GetTraitUniqueIndex()
	if m_TraitUniques ~= nil then
		return m_TraitUniques;
	end

	local index = {};

	local function AddRow(sTrait, sKind, kInfo)
		if sTrait == nil or sTrait == "" then
			return;
		end
		local list = index[sTrait];
		if list == nil then
			list = {};
			index[sTrait] = list;
		end
		table.insert(list, { Kind = sKind, Info = kInfo });
	end

	for row in GameInfo.Units() do
		AddRow(row.TraitType, "UNIT", row);
	end
	for row in GameInfo.Buildings() do
		AddRow(row.TraitType, "BUILDING", row);
	end
	for row in GameInfo.Districts() do
		AddRow(row.TraitType, "DISTRICT", row);
	end
	for row in GameInfo.Improvements() do
		AddRow(row.TraitType, "IMPROVEMENT", row);
	end

	m_TraitUniques = index;
	return m_TraitUniques;
end

-- ===========================================================================
--	收集某个领袖的全部资料
--	返回：文明能力, 领袖能力, 独特单位, 独特建筑/区域/改良, 议程
-- ===========================================================================
local function GetLeaderContent(sLeaderType, sCivType)
	local uniqueIndex = GetTraitUniqueIndex();

	-- 领袖继承链（同一领袖的不同人格通过 InheritFrom 关联）
	local leaderChain = {};
	local function AddChain(sType)
		if sType == nil or leaderChain[sType] == true then
			return;
		end
		local kLeader = GameInfo.Leaders[sType];
		if kLeader == nil then
			return;
		end
		leaderChain[sType] = true;
		if kLeader.InheritFrom ~= nil and kLeader.InheritFrom ~= "" then
			AddChain(kLeader.InheritFrom);
		end
	end
	AddChain(sLeaderType);

	-- 收集特性
	local traitList		= {};
	local traitSeen		= {};
	local isCivTrait	= {};

	local function Collect(sTrait, bCiv)
		if sTrait == nil or sTrait == "" then
			return;
		end
		if traitSeen[sTrait] ~= true then
			local kTrait = GameInfo.Traits[sTrait];
			if kTrait == nil then
				return;
			end
			traitSeen[sTrait] = true;
			table.insert(traitList, kTrait);
		end
		if bCiv then
			isCivTrait[sTrait] = true;
		end
	end

	for row in GameInfo.CivilizationTraits() do
		if row.CivilizationType == sCivType then
			Collect(row.TraitType, true);
		end
	end
	for row in GameInfo.LeaderTraits() do
		if leaderChain[row.LeaderType] == true then
			Collect(row.TraitType, false);
		end
	end

	-- 分类：能力 与 独特内容
	local civAbilities		= {};
	local leaderAbilities	= {};
	local uniqueUnits		= {};
	local uniqueInfra		= {};

	for _, kTrait in ipairs(traitList) do
		local sTrait = kTrait.TraitType;
		local uniques = uniqueIndex[sTrait];
		if uniques ~= nil then
			for _, kEntry in ipairs(uniques) do
				if kEntry.Kind == "UNIT" then
					table.insert(uniqueUnits, kEntry);
				else
					table.insert(uniqueInfra, kEntry);
				end
			end
		elseif not IsTrue(kTrait.InternalOnly) and kTrait.Name ~= nil and kTrait.Name ~= ""
			and kTrait.Description ~= nil and kTrait.Description ~= "" then
			if isCivTrait[sTrait] == true then
				table.insert(civAbilities, kTrait);
			else
				table.insert(leaderAbilities, kTrait);
			end
		end
	end

	-- 议程
	local agendas		= {};
	local agendaSeen	= {};
	for row in GameInfo.HistoricalAgendas() do
		if leaderChain[row.LeaderType] == true and agendaSeen[row.AgendaType] ~= true then
			local kAgenda = GameInfo.Agendas[row.AgendaType];
			if kAgenda ~= nil then
				agendaSeen[row.AgendaType] = true;
				table.insert(agendas, kAgenda);
			end
		end
	end

	return civAbilities, leaderAbilities, uniqueUnits, uniqueInfra, agendas;
end

-- ===========================================================================
--	详情面板：追加控件
-- ===========================================================================
local function AddSection(sLocKey)
	local kInstance = m_SectionIM:GetInstance();
	kInstance.Text:LocalizeAndSetText(sLocKey);
end

local function AddBody(sLocKey)
	local kInstance = m_BodyIM:GetInstance();
	kInstance.Text:LocalizeAndSetText(sLocKey);
end

local function AddEntry(sName, sDescription)
	local kNameInstance = m_AbilityIM:GetInstance();
	kNameInstance.Text:SetText(sName);
	if sDescription ~= nil and sDescription ~= "" then
		local kBodyInstance = m_BodyIM:GetInstance();
		kBodyInstance.Text:SetText(sDescription);
	end
end

-- 带图标的独特项（单位 / 建筑 / 区域 / 改良）
local function AddUniqueEntry(sIconName, sName, sDescription)
	local kInstance = m_UniqueIM:GetInstance();

	if sIconName ~= nil and sIconName ~= "" and kInstance.Icon:TrySetIcon("ICON_" .. sIconName) then
		kInstance.Icon:SetHide(false);
	else
		kInstance.Icon:SetHide(true);
	end

	kInstance.Name:SetText(sName);
	if sDescription ~= nil and sDescription ~= "" then
		kInstance.Description:SetText(sDescription);
		kInstance.Description:SetHide(false);
	else
		kInstance.Description:SetHide(true);
	end
end

local function AddDivider()
	m_DividerIM:GetInstance();
end

local function ResetDetails()
	m_SectionIM:ResetInstances();
	m_AbilityIM:ResetInstances();
	m_BodyIM:ResetInstances();
	m_UniqueIM:ResetInstances();
	m_DividerIM:ResetInstances();
end

-- 重新计算滚动区内容高度
local function RealizeDetails()
	Controls.DetailStack:CalculateSize();
	Controls.DetailStack:ReprocessAnchoring();
end

-- ===========================================================================
--	生成某个玩家的详情
-- ===========================================================================
local function BuildDetails(iPlayerID)
	ResetDetails();

	if iPlayerID == nil or iPlayerID < 0 then
		Controls.DetailName:SetText("");
		Controls.DetailCiv:SetText("");
		RealizeDetails();
		return;
	end

	local pConfig = PlayerConfigurations[iPlayerID];
	if pConfig == nil then
		Controls.DetailName:SetText("");
		Controls.DetailCiv:SetText("");
		RealizeDetails();
		return;
	end

	local sLeaderType	= pConfig:GetLeaderTypeName();
	local sCivType		= pConfig:GetCivilizationTypeName();

	-- 未相遇的文明：只显示问号，不泄露任何特征
	local iLocalPlayer = Game.GetLocalPlayer();
	if not IsKnown(iPlayerID, iLocalPlayer) then
		Controls.DetailName:LocalizeAndSetText("LOC_LEADERINTEL_UNMET_LEADER");
		Controls.DetailCiv:LocalizeAndSetText("LOC_LEADERINTEL_UNMET_CIV");
		AddBody("LOC_LEADERINTEL_UNMET_BODY");
		RealizeDetails();
		return;
	end

	Controls.DetailName:SetText(SafeText(pConfig:GetLeaderName()));
	Controls.DetailCiv:SetText(SafeText(pConfig:GetCivilizationDescription()));

	local civAbilities, leaderAbilities, uniqueUnits, uniqueInfra, agendas = GetLeaderContent(sLeaderType, sCivType);

	-- 文明能力
	AddSection("LOC_LEADERINTEL_SECTION_CIV_ABILITY");
	if #civAbilities == 0 then
		AddEntry(Locale.Lookup("LOC_LEADERINTEL_NO_ABILITY"), nil);
	else
		for _, kTrait in ipairs(civAbilities) do
			AddEntry(SafeText(kTrait.Name), SafeText(kTrait.Description));
		end
	end
	AddDivider();

	-- 领袖能力
	AddSection("LOC_LEADERINTEL_SECTION_LEADER_ABILITY");
	if #leaderAbilities == 0 then
		AddEntry(Locale.Lookup("LOC_LEADERINTEL_NO_ABILITY"), nil);
	else
		for _, kTrait in ipairs(leaderAbilities) do
			AddEntry(SafeText(kTrait.Name), SafeText(kTrait.Description));
		end
	end
	AddDivider();

	-- 独特单位
	if #uniqueUnits > 0 then
		AddSection("LOC_LEADERINTEL_SECTION_UNIQUE_UNIT");
		for _, kEntry in ipairs(uniqueUnits) do
			local kInfo = kEntry.Info;
			AddUniqueEntry(kInfo.UnitType, SafeText(kInfo.Name), SafeText(kInfo.Description));
		end
		AddDivider();
	end

	-- 独特建筑 / 区域 / 改良
	if #uniqueInfra > 0 then
		AddSection("LOC_LEADERINTEL_SECTION_UNIQUE_INFRA");
		for _, kEntry in ipairs(uniqueInfra) do
			local kInfo = kEntry.Info;
			local sIconName = nil;
			if kEntry.Kind == "BUILDING" then
				sIconName = kInfo.BuildingType;
			elseif kEntry.Kind == "DISTRICT" then
				sIconName = kInfo.DistrictType;
			else
				sIconName = kInfo.ImprovementType;
			end
			AddUniqueEntry(sIconName, SafeText(kInfo.Name), SafeText(kInfo.Description));
		end
		AddDivider();
	end

	-- 议程
	if #agendas > 0 then
		AddSection("LOC_LEADERINTEL_SECTION_AGENDA");
		for _, kAgenda in ipairs(agendas) do
			AddEntry(SafeText(kAgenda.Name), SafeText(kAgenda.Description));
		end
	end

	RealizeDetails();
end

-- ===========================================================================
--	选中某个领袖
-- ===========================================================================
function SelectLeader(iPlayerID)
	m_SelectedID = iPlayerID;
	for iPlayer, kInstance in pairs(m_Buttons) do
		kInstance.SelectRing:SetHide(iPlayer ~= iPlayerID);
	end
	BuildDetails(iPlayerID);
end

-- ===========================================================================
--	刷新头像列表（自己 > 已相遇 > 未相遇）
-- ===========================================================================
local function PopulateLeaders()
	m_PortraitIM:ResetInstances();
	m_Buttons = {};

	local iLocalPlayer = Game.GetLocalPlayer();
	local ids = {};

	for _, pPlayer in ipairs(PlayerManager.GetAliveMajors()) do
		table.insert(ids, pPlayer:GetID());
	end

	local function GetSortKey(iPlayer)
		if iPlayer == iLocalPlayer then
			return 0;
		end
		if IsKnown(iPlayer, iLocalPlayer) then
			return 1;
		end
		return 2;
	end

	table.sort(ids, function(a, b)
		local iKeyA = GetSortKey(a);
		local iKeyB = GetSortKey(b);
		if iKeyA ~= iKeyB then
			return iKeyA < iKeyB;
		end
		return a < b;
	end);

	for _, iPlayer in ipairs(ids) do
		local pConfig = PlayerConfigurations[iPlayer];
		if pConfig ~= nil then
			local kInstance = m_PortraitIM:GetInstance();
			kInstance.SelectRing:SetHide(true);
			if IsKnown(iPlayer, iLocalPlayer) then
				if not kInstance.Portrait:TrySetIcon("ICON_" .. pConfig:GetLeaderTypeName()) then
					kInstance.Portrait:TrySetIcon("ICON_LEADER_DEFAULT");
				end
				kInstance.Portrait:SetHide(false);
				kInstance.UnknownMark:SetHide(true);
				kInstance.Button:SetToolTipString(
					SafeText(pConfig:GetLeaderName()) .. "[NEWLINE]" ..
					SafeText(pConfig:GetCivilizationDescription()));
			else
				-- 未相遇：头像换成问号，不泄露领袖/文明
				kInstance.Portrait:SetHide(true);
				kInstance.UnknownMark:SetHide(false);
				kInstance.Button:LocalizeAndSetToolTip("LOC_LEADERINTEL_UNMET_CIV");
			end
			kInstance.Button:RegisterCallback(Mouse.eLClick, function()
				SelectLeader(iPlayer);
			end);
			m_Buttons[iPlayer] = kInstance;
		end
	end

	if #ids > 0 then
		-- 尽量恢复上次选中的领袖
		local iSelect = ids[1];
		if m_Buttons[m_SelectedID] ~= nil then
			iSelect = m_SelectedID;
		end
		SelectLeader(iSelect);
	else
		ResetDetails();
	end
end

-- ===========================================================================
--	打开 / 关闭 / 切换
-- ===========================================================================
function Open()
	if Game.GetLocalPlayer() == -1 then
		return;
	end

	PopulateLeaders();

	if not UIManager:IsInPopupQueue(ContextPtr) then
		local kParameters = {};
		kParameters.RenderAtCurrentParent = true;
		kParameters.InputAtCurrentParent = true;
		kParameters.AlwaysVisibleInQueue = true;
		UIManager:QueuePopup(ContextPtr, PopupPriority.Low, kParameters);
		ContextPtr:ChangeParent(ContextPtr:LookUpControl("/InGame/Screens"));
		UI.PlaySound("UI_Screen_Open");
	end

	Controls.ScreenAnimIn:SetToBeginning();
	Controls.ScreenAnimIn:Play();
end

function Close()
	if UIManager:DequeuePopup(ContextPtr) then
		UI.PlaySound("UI_Screen_Close");
	end
end

function Toggle()
	if ContextPtr:IsHidden() then
		Open();
	else
		Close();
	end
end

-- ===========================================================================
--	事件
-- ===========================================================================
function OnInputHandler(pInputStruct)
	if ContextPtr:IsHidden() then
		return false;
	end
	if pInputStruct:GetMessageType() == KeyEvents.KeyUp and pInputStruct:GetKey() == Keys.VK_ESCAPE then
		Close();
		return true;
	end
	return true;	-- 面板打开时拦截按键，避免操作透到地图
end

function OnInit(isReload)
	m_PortraitIM	= InstanceManager:new("LeaderPortraitButton", "Button", Controls.LeaderIconStack);
	m_SectionIM		= InstanceManager:new("SectionHeader", "Text", Controls.DetailStack);
	m_AbilityIM		= InstanceManager:new("AbilityName", "Text", Controls.DetailStack);
	m_BodyIM		= InstanceManager:new("BodyText", "Text", Controls.DetailStack);
	m_UniqueIM		= InstanceManager:new("UniqueEntry", "Root", Controls.DetailStack);
	m_DividerIM		= InstanceManager:new("Divider", "Line", Controls.DetailStack);

	Controls.ModalScreenTitle:LocalizeAndSetText("LOC_LEADERINTEL_TITLE");
	Controls.ModalScreenClose:RegisterCallback(Mouse.eLClick, Close);

	ContextPtr:SetInputHandler(OnInputHandler, true);
	LuaEvents.LeaderIntel_Toggle.Add(Toggle);

	if isReload and not ContextPtr:IsHidden() then
		Open();
	end
end

function OnShutdown()
	m_PortraitIM:ResetInstances();
	m_SectionIM:ResetInstances();
	m_AbilityIM:ResetInstances();
	m_BodyIM:ResetInstances();
	m_UniqueIM:ResetInstances();
	m_DividerIM:ResetInstances();

	LuaEvents.LeaderIntel_Toggle.Remove(Toggle);
end

-- ===========================================================================
--	Context CTOR
-- ===========================================================================
function LeaderIntel_Initialize()
	ContextPtr:SetInitHandler(OnInit);
	ContextPtr:SetShutdown(OnShutdown);
end

LeaderIntel_Initialize();
