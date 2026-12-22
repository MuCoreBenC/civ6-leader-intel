-- ===========================================================================
--	LeaderIntelLaunchButton.lua
--	在顶部 LaunchBar 上加一个“领袖情报”入口按钮
-- ===========================================================================

local m_LaunchInstance = nil;

-- ===========================================================================
--	按钮是否真的还在（重开一局 / UI 重建后需要重新挂）
-- ===========================================================================
local function IsLaunchButtonAlive()
	if m_LaunchInstance == nil or m_LaunchInstance.LaunchItemButton == nil then
		return false;
	end
	local bOK = pcall(function()
		m_LaunchInstance.LaunchItemButton:SetHide(false);
	end);
	return bOK;
end

-- ===========================================================================
function AttachLaunchButton()
	if IsLaunchButtonAlive() then
		return;
	end

	local buttonStack = ContextPtr:LookUpControl("/InGame/LaunchBar/ButtonStack");
	if buttonStack == nil then
		return;	-- LaunchBar 还没准备好，等下一个时机再试
	end

	m_LaunchInstance = {};
	ContextPtr:BuildInstanceForControl("LaunchBarItem", m_LaunchInstance, buttonStack);
	m_LaunchInstance.LaunchItemButton:RegisterCallback(Mouse.eLClick, function()
		LuaEvents.LeaderIntel_Toggle();
	end);

	local iU, iV, sSheet = IconManager:FindIconAtlas("ICON_CIVILOPEDIA_LEADERS", 38);
	if sSheet == nil then
		iU, iV, sSheet = IconManager:FindIconAtlas("ICON_CIVILOPEDIA_LEADERS", 32);
	end
	if sSheet ~= nil and m_LaunchInstance.LaunchItemIcon ~= nil then
		m_LaunchInstance.LaunchItemIcon:SetTexture(iU, iV, sSheet);
	end

	ContextPtr:BuildInstanceForControl("LaunchBarPinInstance", {}, buttonStack);

	-- 重排按钮条
	buttonStack:CalculateSize();

	local backing = ContextPtr:LookUpControl("/InGame/LaunchBar/LaunchBacking");
	if backing ~= nil then
		backing:SetSizeX(buttonStack:GetSizeX() + 116);
	end

	local backingTile = ContextPtr:LookUpControl("/InGame/LaunchBar/LaunchBackingTile");
	if backingTile ~= nil then
		backingTile:SetSizeX(buttonStack:GetSizeX() - 20);
	end

	LuaEvents.LaunchBar_Resize(buttonStack:GetSizeX());
end

-- ===========================================================================
function OnLoadGameViewStateDone()
	AttachLaunchButton();
end

-- 重开一局时 LoadGameViewStateDone 可能早于 LaunchBar 准备好，
-- 所以在自己第一个回合开始时再补一次（已挂过则直接返回）。
function OnPlayerTurnActivated(playerID, isFirstTimeThisTurn)
	if isFirstTimeThisTurn and playerID == Game.GetLocalPlayer() then
		AttachLaunchButton();
	end
end

-- ===========================================================================
function LeaderIntelLaunchButton_Initialize()
	Events.LoadGameViewStateDone.Add(OnLoadGameViewStateDone);
	Events.PlayerTurnActivated.Add(OnPlayerTurnActivated);
end

LeaderIntelLaunchButton_Initialize();
