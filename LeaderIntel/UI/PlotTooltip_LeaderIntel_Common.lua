-- ===========================================================================
--	PlotTooltip_LeaderIntel_Common.lua
--	坐城助手：选中开拓者时，在地块提示中追加建城评估信息
--	（被 PlotTooltip_Settler.lua / PlotTooltip_Settler_Expansion2.lua 引用）
-- ===========================================================================

-- ===========================================================================
--	数据索引（按 plot 返回的 Index 建表，避免 hash/index 混用）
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

-- ===========================================================================
--	工具
-- ===========================================================================
local function SafeText(sText)
	if sText == nil then
		return "";
	end
	return Locale.Lookup(sText);
end

local function IsTrue(v)
	return v == true or v == 1;
end

-- 淡水判定：优先用引擎接口，取不到时退回到河流 / 湖泊 / 提供淡水的特征
local function IsFreshWaterPlot(pPlot)
	local bOk, bResult = pcall(function()
		return pPlot:IsFreshWater();
	end);
	if bOk and bResult ~= nil then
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
--	3 格内的资源统计（只统计玩家已可见的资源）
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
				local iResourceIndex = pOther:GetResourceType();
				local kResource = resourceMap[iResourceIndex];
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
--	是否是开拓者（与 UnitPanel 相同的判定）
-- ===========================================================================
local function GetSelectedSettler()
	local pUnit = UI.GetHeadSelectedUnit();
	if pUnit == nil then
		return nil;
	end
	local kUnitInfo = GameInfo.Units[pUnit:GetUnitType()];
	if kUnitInfo == nil or kUnitInfo.FoundCity ~= true then
		return nil;
	end
	return pUnit;
end

-- ===========================================================================
--	开拓者滤镜是否开启（开着滤镜时即使没选中单位也显示评估）
-- ===========================================================================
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
--	3 格内所有地块的产出合计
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
--	离最近城市的距离（用于判断是否满足城市最小间距）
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
--	主入口：往 details 里追加“坐城评估”区块
-- ===========================================================================
function LeaderIntel_AppendSettleInfo(details, data)
	if details == nil or data == nil then
		return details;
	end

	if GetSelectedSettler() == nil and not IsSettlerLensOn() then
		return details;
	end

	local pPlot = Map.GetPlotByIndex(data.Index);
	if pPlot == nil then
		return details;
	end

	local iLocalPlayer = Game.GetLocalPlayer();

	table.insert(details, "------------------");
	table.insert(details, Locale.Lookup("LOC_LEADERINTEL_SETTLE_TITLE"));

	-- 建城判定
	local iOwner = pPlot:GetOwner();
	local sVerdict = nil;
	if pPlot:IsCity() then
		sVerdict = Locale.Lookup("LOC_LEADERINTEL_SETTLE_VERDICT_CITY");
	elseif pPlot:IsWater() then
		sVerdict = Locale.Lookup("LOC_LEADERINTEL_SETTLE_VERDICT_WATER");
	elseif pPlot:IsImpassable() then
		sVerdict = Locale.Lookup("LOC_LEADERINTEL_SETTLE_VERDICT_IMPASSABLE");
	elseif iOwner ~= -1 and iOwner ~= iLocalPlayer then
		sVerdict = Locale.Lookup("LOC_LEADERINTEL_SETTLE_VERDICT_FOREIGN");
	else
		sVerdict = Locale.Lookup("LOC_LEADERINTEL_SETTLE_VERDICT_OK");
	end
	table.insert(details, sVerdict);

	-- 建城后的市中心产出（市中心保底 2 粮食 / 1 生产力）
	local iFood	= math.max(GetPlotYield(pPlot, "YIELD_FOOD"), 2);
	local iProd	= math.max(GetPlotYield(pPlot, "YIELD_PRODUCTION"), 1);
	local sCenter = YieldString("YIELD_FOOD", iFood) .. " " .. YieldString("YIELD_PRODUCTION", iProd);
	local sOther = YieldString("YIELD_GOLD", GetPlotYield(pPlot, "YIELD_GOLD"))
		.. YieldString("YIELD_SCIENCE", GetPlotYield(pPlot, "YIELD_SCIENCE"))
		.. YieldString("YIELD_CULTURE", GetPlotYield(pPlot, "YIELD_CULTURE"))
		.. YieldString("YIELD_FAITH", GetPlotYield(pPlot, "YIELD_FAITH"));
	if sOther ~= "" then
		sCenter = sCenter .. " " .. sOther;
	end
	table.insert(details, Locale.Lookup("LOC_LEADERINTEL_SETTLE_CENTER", sCenter));

	-- 水源 / 住房
	if pPlot:IsWater() then
		table.insert(details, Locale.Lookup("LOC_LEADERINTEL_SETTLE_WATER_COAST"));
	elseif IsFreshWaterPlot(pPlot) then
		table.insert(details, Locale.Lookup("LOC_LEADERINTEL_SETTLE_WATER_FRESH"));
	else
		table.insert(details, Locale.Lookup("LOC_LEADERINTEL_SETTLE_WATER_NONE"));
	end

	-- 地块资源
	local resourceMap = GetResourceByIndex();
	local kResource = resourceMap[pPlot:GetResourceType()];
	if kResource ~= nil then
		local sName = SafeText(kResource.Name);
		local sClass = GetResourceClassName(kResource);
		if sClass ~= "" then
			table.insert(details, Locale.Lookup("LOC_LEADERINTEL_SETTLE_RESOURCE", sName, sClass));
		else
			table.insert(details, sName);
		end
	else
		table.insert(details, Locale.Lookup("LOC_LEADERINTEL_SETTLE_NO_RESOURCE"));
	end

	-- 地貌
	local featureMap = GetFeatureByIndex();
	local kFeature = featureMap[pPlot:GetFeatureType()];
	if kFeature ~= nil then
		table.insert(details, Locale.Lookup("LOC_LEADERINTEL_SETTLE_FEATURE", SafeText(kFeature.Name)));
	end

	-- 领土
	if iOwner == -1 then
		table.insert(details, Locale.Lookup("LOC_LEADERINTEL_SETTLE_TERRITORY_NONE"));
	elseif iOwner == iLocalPlayer then
		table.insert(details, Locale.Lookup("LOC_LEADERINTEL_SETTLE_TERRITORY_MINE"));
	else
		local pOwnerConfig = PlayerConfigurations[iOwner];
		local sCivName = "";
		if pOwnerConfig ~= nil then
			sCivName = SafeText(pOwnerConfig:GetCivilizationShortDescription());
		end
		table.insert(details, Locale.Lookup("LOC_LEADERINTEL_SETTLE_TERRITORY_OTHER", sCivName));
	end

	-- 本格 + 周围 6 格（共 7 格）的资源
	local sNearby = GetNearbyResourceString(pPlot, 1, iLocalPlayer);
	if sNearby ~= nil then
		table.insert(details, Locale.Lookup("LOC_LEADERINTEL_SETTLE_NEARBY", sNearby));
	end

	-- 本格 + 周围 6 格（共 7 格）的产出合计
	local sArea = GetAreaYieldString(pPlot, 1);
	if sArea ~= "" then
		table.insert(details, Locale.Lookup("LOC_LEADERINTEL_SETTLE_AREA_YIELDS", sArea));
	end

	-- 3 格内资源（补充信息）
	local sNearbyWide = GetNearbyResourceString(pPlot, 3, iLocalPlayer);
	if sNearbyWide ~= nil then
		table.insert(details, Locale.Lookup("LOC_LEADERINTEL_SETTLE_NEARBY_WIDE", sNearbyWide));
	end

	-- 离最近城市的距离（城市之间需要保持最小间距）
	local iNearest = GetNearestCityDistance(pPlot);
	if iNearest ~= -1 then
		table.insert(details, Locale.Lookup("LOC_LEADERINTEL_SETTLE_NEAREST_CITY", iNearest));
	end

	return details;
end

-- ===========================================================================
--	挂接：把坐城信息接在原有地块提示之后
-- ===========================================================================
function LeaderIntel_HookPlotTooltip()
	if LeaderIntel_BASE_GetDetails ~= nil then
		return;	-- 已经挂接过（热重载保护）
	end

	-- 加宽地块提示，避免中文长句被折到下一行
	if Controls ~= nil then
		pcall(function()
			if Controls.PlotDetails ~= nil then
				Controls.PlotDetails:SetWrapWidth(460);
			end
			if Controls.PlotName ~= nil then
				Controls.PlotName:SetWrapWidth(460);
			end
		end);
	end

	LeaderIntel_BASE_GetDetails = GetDetails;

	function GetDetails(data)
		local details = LeaderIntel_BASE_GetDetails(data);
		return LeaderIntel_AppendSettleInfo(details, data);
	end

	-- 重开一局 / 重载视图后再确认一次挂接（已挂接时函数内部会直接返回）
	Events.LoadGameViewStateDone.Add(LeaderIntel_HookPlotTooltip);
end
