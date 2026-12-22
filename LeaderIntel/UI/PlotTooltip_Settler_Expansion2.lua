-- ===========================================================================
--	PlotTooltip_Settler_Expansion2.lua
--	PlotToolTip 上下文替换脚本（风云变幻 / Gathering Storm）
--	在原生地块提示之后追加“坐城评估”信息
-- ===========================================================================
include("PlotTooltip_Expansion2");
include("PlotTooltip_LeaderIntel_Common");

-- ===========================================================================
--	保留 Sukritact's Simple UI Adjustments 的多河流名称显示（含泛滥平原河流标记）
-- ===========================================================================
local function HasRiverApi()
	return RiverManager ~= nil
		and RiverManager.GetRiverTypes ~= nil
		and RiverManager.GetRiverNameByType ~= nil
		and RiverManager.GetRiverForFloodplain ~= nil;
end

local BASE_RIVER_FetchData = FetchData;

function FetchData(pPlot)
	local data = BASE_RIVER_FetchData(pPlot);

	if data ~= nil and pPlot ~= nil and HasRiverApi() then
		local kRivers = RiverManager.GetRiverTypes(pPlot);
		if kRivers ~= nil and table.count(kRivers) > 0 then
			local iFloodplainRiver = RiverManager.GetRiverForFloodplain(pPlot:GetX(), pPlot:GetY());
			local names = {};
			for _, iRiver in pairs(kRivers) do
				local sRiverName = RiverManager.GetRiverNameByType(iRiver);
				if sRiverName ~= nil and sRiverName ~= "" then
					if iFloodplainRiver == iRiver then
						sRiverName = sRiverName .. "[ICON_You]";
					end
					table.insert(names, sRiverName);
				end
			end
			if #names > 0 then
				data.RiverNames = "[NEWLINE][ICON_Bullet]" .. table.concat(names, "[NEWLINE][ICON_Bullet]");
			end
		end
	end

	return data;
end

-- ===========================================================================
LeaderIntel_HookPlotTooltip();
