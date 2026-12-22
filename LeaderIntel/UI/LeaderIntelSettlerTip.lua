-- ===========================================================================
--	LeaderIntelSettlerTip.lua
--	坐城评估悬浮卡（独立 HUD，不替换任何游戏原生上下文）
--	触发：选中开拓者，或开启开拓者滤镜，且鼠标在地图地块上
-- ===========================================================================

local PADDING_X			= 22;
local PADDING_Y			= 18;
local MOUSE_OFFSET_X	= 36;	-- 卡片放在鼠标左侧，避开游戏原生的地块提示
local MOUSE_OFFSET_Y	= 24;
local TEXT_WIDTH		= 340;

local m_screenWidth		= 1920;
local m_screenHeight	= 1080;
local m_lastPlotId		= -1;
local m_visible			= false;

-- ===========================================================================
--	数据索引 / 工具
-- ===========================================================================
local m_ResourceByIndex	= nil;
local m_FeatureByIndex	= nil;

local function GetResourceByIndex()
	if m_ResourceByIndex == nil then
		m_ResourceByIndex = {};
		for row in GameInfo.Resources() do
			m_ResourceByIndex[row.Index] = row;
		end
	end
	return m_ResourceByIndex;
end

local function GetFeatureByIndex()
	if m_FeatureByIndex == nil then
		m_FeatureByIndex = {};
		for row in GameInfo.Features() do
			m_FeatureByIndex[row.Index] = row;
		end
	end
	return m_FeatureByIndex;
end

local function SafeText(sText)
	if sText == nil then
		return "";
	end
	return Locale.Lookup(sText);
end

local function IsTrue(v)
	return v == true or v == 1;
end

local function GetResourceClassName(kResource)
	if kResource == nil then
		return "";
	end
	local sClass = kResource.ResourceClassType;
	if sClass == "RESOURCECLASS_LUXURY" then
		return Locale.Lookup("LOC_LEADERINTEL_RES_CLASS_LUXURY");
	elseif sClass == "RESOURCECLASS_STRATEGIC" then
		return Locale.Lookup("LOC_LEADERINTEL_RES_CLASS_STRATEGIC");
	elseif sClass == "RESOURCECLASS_BONUS" then
		return Locale.Lookup("LOC_LEADERINTEL_RES_CLASS_BONUS");
	end
	return "";
end

local function GetResourceClassPriority(kResource)
	if kResource == nil then
		return 9;
	end
	if kResource.ResourceClassType == "RESOURCECLASS_STRATEGIC" then
		return 0;
	elseif kResource.ResourceClassType == "RESOURCECLASS_LUXURY" then
		return 1;
	elseif kResource.ResourceClassType == "RESOURCECLASS_BONUS" then
		return 2;
	end
	return 3;
end

local function GetPlotYield(pPlot, sYieldType)
	local kYield = GameInfo.Yields[sYieldType];
	if kYield == nil then
		return 0;
	end
	return math.floor(pPlot:GetYield(kYield.Index) + 0.5);
end

local function YieldString(sYieldType, iAmount)
	if iAmount == nil or iAmount <= 0 then
		return "";
	end
	local kYield = GameInfo.Yields[sYieldType];
	if kYield == nil then
		return "";
	end
	return tostring(iAmount) .. (kYield.IconString or "");
end

-- ===========================================================================
--	淡水判定（河流 / 湖泊 / 提供淡水的特征 / 相邻湖泊）
-- ===========================================================================
local function IsFreshWaterPlot(pPlot)
	local bOK, bResult = pcall(function()
		return pPlot:IsFreshWater();
	end);
	if bOK and bResult ~= nil then
		return bResult == true;
	end

	if pPlot:IsRiver() or pPlot:IsLake() then
		return true;
	end

	local kFeature = GetFeatureByIndex()[pPlot:GetFeatureType()];
	if kFeature ~= nil and IsTrue(kFeature.AddsFreshWater) then
		return true;
	end

	local x, y = pPlot:GetX(), pPlot:GetY();
	for i = 0, 5 do
		local pAdjacent = Map.GetAdjacentPlot(x, y, i);
		if pAdjacent ~= nil and pAdjacent:IsLake() then
			return true;
		end
	end
	return false;
end

-- ===========================================================================
--	指定范围内（含本格）的资源统计
-- ===========================================================================
local function GetNearbyResourceString(pPlot, iRange, iPlayerID)
	local x, y = pPlot:GetX(), pPlot:GetY();
	local resourceMap = GetResourceByIndex();
	local pResources = nil;
	local pPlayer = Players[iPlayerID];
	if pPlayer ~= nil then
		pResources = pPlayer:GetResources();
	end

	local counts = {};
	local entries = {};

	for dx = -iRange, iRange do
		for dy = -iRange, iRange do
			local pOther = Map.GetPlot(x + dx, y + dy);
			if pOther ~= nil and Map.GetPlotDistance(x, y, pOther:GetX(), pOther:GetY()) <= iRange then
				local kResource = resourceMap[pOther:GetResourceType()];
				if kResource ~= nil then
					local bVisible = true;
					if pResources ~= nil and kResource.Hash ~= nil then
						bVisible = pResources:IsResourceVisible(kResource.Hash);
					end
					if bVisible then
						local sType = kResource.ResourceType;
						if counts[sType] == nil then
							counts[sType] = 0;
							table.insert(entries, kResource);
						end
						counts[sType] = counts[sType] + 1;
					end
				end
			end
		end
	end

	if #entries == 0 then
		return nil;
	end

	table.sort(entries, function(a, b)
		local iA = GetResourceClassPriority(a);
		local iB = GetResourceClassPriority(b);
		if iA ~= iB then
			return iA < iB;
		end
		return SafeText(a.Name) < SafeText(b.Name);
	end);

	local parts = {};
	local iMax = math.min(#entries, 6);
	for i = 1, iMax do
		local kResource = entries[i];
		table.insert(parts, SafeText(kResource.Name) .. "×" .. tostring(counts[kResource.ResourceType]));
	end
	if #entries > iMax then
		table.insert(parts, "...");
	end
	return table.concat(parts, "、");
end

-- ===========================================================================
--	指定范围内（含本格）的产出合计
-- ===========================================================================
local function GetAreaYieldString(pPlot, iRange)
	local x, y = pPlot:GetX(), pPlot:GetY();
	local iFood, iProd, iGold, iScience, iCulture, iFaith = 0, 0, 0, 0, 0, 0;

	for dx = -iRange, iRange do
		for dy = -iRange, iRange do
			local pOther = Map.GetPlot(x + dx, y + dy);
			if pOther ~= nil and Map.GetPlotDistance(x, y, pOther:GetX(), pOther:GetY()) <= iRange then
				iFood		= iFood + GetPlotYield(pOther, "YIELD_FOOD");
				iProd		= iProd + GetPlotYield(pOther, "YIELD_PRODUCTION");
				iGold		= iGold + GetPlotYield(pOther, "YIELD_GOLD");
				iScience	= iScience + GetPlotYield(pOther, "YIELD_SCIENCE");
				iCulture	= iCulture + GetPlotYield(pOther, "YIELD_CULTURE");
				iFaith		= iFaith + GetPlotYield(pOther, "YIELD_FAITH");
			end
		end
	end

	local sResult = YieldString("YIELD_FOOD", iFood) .. " " .. YieldString("YIELD_PRODUCTION", iProd);
	local sOther = YieldString("YIELD_GOLD", iGold)
		.. YieldString("YIELD_SCIENCE", iScience)
		.. YieldString("YIELD_CULTURE", iCulture)
		.. YieldString("YIELD_FAITH", iFaith);
	if sOther ~= "" then
		sResult = sResult .. " " .. sOther;
	end
	return sResult;
end

-- ===========================================================================
--	离最近城市的距离
-- ===========================================================================
local function GetNearestCityDistance(pPlot)
	local x, y = pPlot:GetX(), pPlot:GetY();
	local iBest = -1;

	for i = 0, GameDefines.MAX_PLAYERS - 1 do
		local pPlayer = Players[i];
		if pPlayer ~= nil then
			local pCities = pPlayer:GetCities();
			if pCities ~= nil then
				for _, pCity in pCities:Members() do
					local iDistance = Map.GetPlotDistance(x, y, pCity:GetX(), pCity:GetY());
					if iBest == -1 or iDistance < iBest then
						iBest = iDistance;
					end
				end
			end
		end
	end

	return iBest;
end

-- ===========================================================================
--	触发条件
-- ===========================================================================
local function IsSettlerSelected()
	local pUnit = UI.GetHeadSelectedUnit();
	if pUnit == nil then
		return false;
	end
	local kUnitInfo = GameInfo.Units[pUnit:GetUnitType()];
	return kUnitInfo ~= nil and kUnitInfo.FoundCity == true;
end

local m_SettlerLensLayer = nil;
local function IsSettlerLensOn()
	if m_SettlerLensLayer == nil then
		m_SettlerLensLayer = UILens.CreateLensLayerHash("Hex_Coloring_Water_Availablity");
	end
	if m_SettlerLensLayer == nil then
		return false;
	end
	return UILens.IsLayerOn(m_SettlerLensLayer);
end

-- ===========================================================================
--	生成文本
-- ===========================================================================
local function BuildSettleText(pPlot, iLocalPlayer)
	local lines = {};

	table.insert(lines, "------------------");
	table.insert(lines, Locale.Lookup("LOC_LEADERINTEL_SETTLE_TITLE"));

	local iOwner = pPlot:GetOwner();
	if pPlot:IsCity() then
		table.insert(lines, Locale.Lookup("LOC_LEADERINTEL_SETTLE_VERDICT_CITY"));
	elseif pPlot:IsWater() then
		table.insert(lines, Locale.Lookup("LOC_LEADERINTEL_SETTLE_VERDICT_WATER"));
	elseif pPlot:IsImpassable() then
		table.insert(lines, Locale.Lookup("LOC_LEADERINTEL_SETTLE_VERDICT_IMPASSABLE"));
	elseif iOwner ~= -1 and iOwner ~= iLocalPlayer then
		table.insert(lines, Locale.Lookup("LOC_LEADERINTEL_SETTLE_VERDICT_FOREIGN"));
	else
		table.insert(lines, Locale.Lookup("LOC_LEADERINTEL_SETTLE_VERDICT_OK"));
	end

	-- 建城后市中心（保底 2 粮 / 1 生产力）
	local iFood = math.max(GetPlotYield(pPlot, "YIELD_FOOD"), 2);
	local iProd = math.max(GetPlotYield(pPlot, "YIELD_PRODUCTION"), 1);
	local sCenter = YieldString("YIELD_FOOD", iFood) .. " " .. YieldString("YIELD_PRODUCTION", iProd);
	local sOther = YieldString("YIELD_GOLD", GetPlotYield(pPlot, "YIELD_GOLD"))
		.. YieldString("YIELD_SCIENCE", GetPlotYield(pPlot, "YIELD_SCIENCE"))
		.. YieldString("YIELD_CULTURE", GetPlotYield(pPlot, "YIELD_CULTURE"))
		.. YieldString("YIELD_FAITH", GetPlotYield(pPlot, "YIELD_FAITH"));
	if sOther ~= "" then
		sCenter = sCenter .. " " .. sOther;
	end
	table.insert(lines, Locale.Lookup("LOC_LEADERINTEL_SETTLE_CENTER", sCenter));

	-- 水源
	if pPlot:IsWater() then
		table.insert(lines, Locale.Lookup("LOC_LEADERINTEL_SETTLE_WATER_COAST"));
	elseif IsFreshWaterPlot(pPlot) then
		table.insert(lines, Locale.Lookup("LOC_LEADERINTEL_SETTLE_WATER_FRESH"));
	else
		table.insert(lines, Locale.Lookup("LOC_LEADERINTEL_SETTLE_WATER_NONE"));
	end

	-- 地块资源
	local kResource = GetResourceByIndex()[pPlot:GetResourceType()];
	if kResource ~= nil then
		local sName = SafeText(kResource.Name);
		local sClass = GetResourceClassName(kResource);
		if sClass ~= "" then
			table.insert(lines, Locale.Lookup("LOC_LEADERINTEL_SETTLE_RESOURCE", sName, sClass));
		else
			table.insert(lines, sName);
		end
	else
		table.insert(lines, Locale.Lookup("LOC_LEADERINTEL_SETTLE_NO_RESOURCE"));
	end

	-- 地貌
	local kFeature = GetFeatureByIndex()[pPlot:GetFeatureType()];
	if kFeature ~= nil then
		table.insert(lines, Locale.Lookup("LOC_LEADERINTEL_SETTLE_FEATURE", SafeText(kFeature.Name)));
	end

	-- 领土
	if iOwner == -1 then
		table.insert(lines, Locale.Lookup("LOC_LEADERINTEL_SETTLE_TERRITORY_NONE"));
	elseif iOwner == iLocalPlayer then
		table.insert(lines, Locale.Lookup("LOC_LEADERINTEL_SETTLE_TERRITORY_MINE"));
	else
		local pOwnerConfig = PlayerConfigurations[iOwner];
		local sCivName = "";
		if pOwnerConfig ~= nil then
			sCivName = SafeText(pOwnerConfig:GetCivilizationShortDescription());
		end
		table.insert(lines, Locale.Lookup("LOC_LEADERINTEL_SETTLE_TERRITORY_OTHER", sCivName));
	end

	-- 本格 + 周围 6 格资源 / 产出
	local sNearby = GetNearbyResourceString(pPlot, 1, iLocalPlayer);
	if sNearby ~= nil then
		table.insert(lines, Locale.Lookup("LOC_LEADERINTEL_SETTLE_NEARBY", sNearby));
	end

	local sArea = GetAreaYieldString(pPlot, 1);
	if sArea ~= "" then
		table.insert(lines, Locale.Lookup("LOC_LEADERINTEL_SETTLE_AREA_YIELDS", sArea));
	end

	-- 3 格内资源
	local sNearbyWide = GetNearbyResourceString(pPlot, 3, iLocalPlayer);
	if sNearbyWide ~= nil then
		table.insert(lines, Locale.Lookup("LOC_LEADERINTEL_SETTLE_NEARBY_WIDE", sNearbyWide));
	end

	-- 离最近城市
	local iNearest = GetNearestCityDistance(pPlot);
	if iNearest ~= -1 then
		table.insert(lines, Locale.Lookup("LOC_LEADERINTEL_SETTLE_NEAREST_CITY", iNearest));
	end

	return table.concat(lines, "[NEWLINE]");
end

-- ===========================================================================
--	显示 / 隐藏 / 定位
-- ===========================================================================
local function HideTip()
	if m_visible then
		m_visible = false;
		Controls.SettleTipAnim:SetHide(true);
	end
	m_lastPlotId = -1;
end

local function PositionTip()
	local x, y = UIManager:GetMousePos();
	local w, h = Controls.SettleTipBG:GetSizeVal();

	local offsetX = x - w - MOUSE_OFFSET_X;
	if offsetX < 10 then
		offsetX = x + MOUSE_OFFSET_X;
	end

	local offsetY = m_screenHeight - y - h - MOUSE_OFFSET_Y;
	if offsetY < 20 then
		offsetY = 20;
	end

	Controls.SettleTipAnim:SetOffsetVal(offsetX, offsetY);
end

local m_lastReason = nil;
local function TipLog(sMsg)
	if m_lastReason ~= sMsg then
		m_lastReason = sMsg;
		print("[LeaderIntel] " .. sMsg);
	end
end

local function UpdateTip()
	if Game.GetLocalPlayer() == -1 or UI.IsGameCoreBusy() then
		TipLog("HIDE coreBusy/localPlayer=" .. tostring(Game.GetLocalPlayer()));
		HideTip();
		return;
	end

	if not (IsSettlerSelected() or IsSettlerLensOn()) then
		TipLog("HIDE notSettler sel=" .. tostring(IsSettlerSelected()) .. " lens=" .. tostring(IsSettlerLensOn()));
		HideTip();
		return;
	end

	if not UIManager:GetMouseOverWorld() then
		TipLog("HIDE mouseNotOverWorld");
		HideTip();
		return;
	end

	local iPlotId = UI.GetCursorPlotID();
	if iPlotId == nil or iPlotId < 0 then
		TipLog("HIDE badPlotId=" .. tostring(iPlotId));
		HideTip();
		return;
	end

	if m_visible and iPlotId == m_lastPlotId then
		PositionTip();
		return;
	end

	local pPlot = Map.GetPlotByIndex(iPlotId);
	if pPlot == nil then
		TipLog("HIDE plotNil");
		HideTip();
		return;
	end

	local iLocalPlayer = Game.GetLocalPlayer();
	local bOK, sText = pcall(BuildSettleText, pPlot, iLocalPlayer);
	if not bOK then
		TipLog("HIDE BuildTextError: " .. tostring(sText));
		HideTip();
		return;
	end
	if sText == nil or sText == "" then
		TipLog("HIDE emptyText");
		HideTip();
		return;
	end

	m_lastPlotId = iPlotId;
	m_visible = true;

	Controls.SettleTipText:SetWrapWidth(TEXT_WIDTH);
	Controls.SettleTipText:SetText(sText);

	local w, h = Controls.SettleTipText:GetSizeVal();
	Controls.SettleTipBG:SetSizeVal(w + PADDING_X, h + PADDING_Y);
	Controls.SettleTipAnim:SetHide(false);
	Controls.SettleTipAnim:SetToBeginning();
	Controls.SettleTipAnim:Play();

	PositionTip();
	TipLog("SHOW plot=" .. tostring(iPlotId) .. " w=" .. tostring(w) .. " h=" .. tostring(h));
end

-- ===========================================================================
--	事件
-- ===========================================================================
local function OnInputHandler(pInputStruct)
	if pInputStruct:GetMessageType() == MouseEvents.MouseMove then
		local iP = UI.GetCursorPlotID();
		if iP ~= m_lastPlotId then
			TipLog("MouseMove input, plot=" .. tostring(iP));
		end
		UpdateTip();
	end
	return false;	-- 不拦截输入
end

local function OnResize()
	m_screenWidth, m_screenHeight = UIManager:GetScreenSizeVal();
end
local function OnSystemUpdateUI(type, tag, iData1, iData2, strData1)
	if type == SystemUpdateUI.ScreenResize then
		OnResize();
	end
end

local function OnAnythingChanged()
	m_lastPlotId = -1;	-- 强制刷新
	UpdateTip();
end

-- ===========================================================================
--	Init
-- ===========================================================================
function OnInit(isReload)
	OnResize();

	Controls.SettleTipText:SetWrapWidth(TEXT_WIDTH);
	Controls.SettleTipAnim:SetHide(true);

	ContextPtr:SetInputHandler(OnInputHandler, true);

	local bUpdOK = pcall(function()
		return ContextPtr.SetUpdateHandler ~= nil;
	end);
	if bUpdOK then
		pcall(function()
			ContextPtr:SetUpdateHandler(function()
				UpdateTip();
			end);
		end);
		print("[LeaderIntel] SetUpdateHandler registered");
	end

	Events.SystemUpdateUI.Add(OnSystemUpdateUI);
	Events.UnitSelectionChanged.Add(OnAnythingChanged);
	Events.UnitMoveComplete.Add(OnAnythingChanged);
	Events.LocalPlayerTurnBegin.Add(OnAnythingChanged);
	Events.LensLayerOn.Add(OnAnythingChanged);
	Events.LensLayerOff.Add(OnAnythingChanged);

	print("[LeaderIntel] SettlerTip OnInit OK, controls=" .. tostring(Controls.SettleTipText ~= nil));
end

function OnShutdown()
	Events.SystemUpdateUI.Remove(OnSystemUpdateUI);
	Events.UnitSelectionChanged.Remove(OnAnythingChanged);
	Events.UnitMoveComplete.Remove(OnAnythingChanged);
	Events.LocalPlayerTurnBegin.Remove(OnAnythingChanged);
	Events.LensLayerOn.Remove(OnAnythingChanged);
	Events.LensLayerOff.Remove(OnAnythingChanged);
end

-- ===========================================================================
function LeaderIntelSettlerTip_Initialize()
	ContextPtr:SetInitHandler(OnInit);
	ContextPtr:SetShutdown(OnShutdown);
end

LeaderIntelSettlerTip_Initialize();
