-- ===========================================================================
--	LeaderIntelLaunchButton.lua
--	在顶部 LaunchBar 上加一个“领袖情报”入口按钮
--	重开一局 / 重载界面后按钮可能被清掉，所以每次时机都做一次存在性检查
-- ===========================================================================

local m_LaunchInstance = nil;
local m_PinInstance = nil;

-- ===========================================================================
--	按钮是否还真的挂在 LaunchBar 上（用子控件列表判断，最可靠）
-- ===========================================================================
local function IsLaunchButtonAttached()
	if m_LaunchInstance == nil or m_LaunchInstance.LaunchItemButton == nil then
		return false;
	end

	local buttonStack = ContextPtr:LookUpControl("/InGame/LaunchBar/ButtonStack");
	if buttonStack == nil then
		return false;
	end

	local bOK, children = pcall(function()
		return buttonStack:GetChildren();
	end);
	if not bOK or children == nil then
		return false;
	end

	for _, child in ipairs(children) do
		if child == m_LaunchInstance.LaunchItemButton then
			return true;
		end
	end
	return false;
end

-- ===========================================================================
function AttachLaunchButton()
	if IsLaunchButtonAttached() then
		return;
	end

	local buttonStack = ContextPtr:LookUpControl("/InGame/LaunchBar/ButtonStack");
	if buttonStack == nil then
		return;	-- LaunchBar 还没准备好，等下一个时机
	end

	m_LaunchInstance = {};
	ContextPtr:BuildInstanceForControl("LaunchBarItem", m_LaunchInstance, buttonStack);
	m_LaunchInstance.LaunchItemButton:RegisterCallback(Mouse.eLClick, function()
		LuaEvents.LeaderIntel_Toggle();
	end);

	-- 按钮图标：使用游戏原本的问号头像图标
	local iU, iV, sSheet = IconManager:FindIconAtlas("ICON_LEADER_DEFAULT", 32);
	if sSheet ~= nil and m_LaunchInstance.LaunchItemIcon ~= nil then
		m_LaunchInstance.LaunchItemIcon:SetTexture(iU, iV, sSheet);
	end

	m_PinInstance = {};
	ContextPtr:BuildInstanceForControl("LaunchBarPinInstance", m_PinInstance, buttonStack);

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

-- 本地玩家回合开始时再确认一次（重开一局后 LoadGameViewStateDone 可能来不及）
function OnLocalPlayerTurnBegin()
	AttachLaunchButton();
end

-- ===========================================================================
function LeaderIntelLaunchButton_Initialize()
	Events.LoadGameViewStateDone.Add(OnLoadGameViewStateDone);
	Events.LocalPlayerTurnBegin.Add(OnLocalPlayerTurnBegin);
end

LeaderIntelLaunchButton_Initialize();
