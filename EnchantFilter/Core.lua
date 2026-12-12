local ADDON_NAME, ns = ...

ns.Core = {}
local Core = ns.Core

local DEFAULT_DB = {
    enabled = true,
    filterChannel = true,
    filterYell = true,
    filterSay = false,
    ignoreSelf = true,
    expireMinutes = 30,
    onlyWithOffers = false,
    minimapAngle = 215,
}

-- 内存态数据仓库
ns.Store = {
    adsByAuthor = {},   -- [author] = record
    history = {},       -- 按时间倒序的完整过滤喊话流水（最多保留 100 条）
    filteredCount = 0,
    seenLines = {},     -- [lineID] = boolean (防止多聊天窗口重复解析)
    seenOrder = {},
}

local Store = ns.Store

-- 去掉同服后缀用于展示
function Core.ShortName(author)
    if not author then
        return ""
    end
    local name = author:match("^([^%-]+)")
    return name or author
end

-- 获取玩家职业颜色（若 GUID 可查）
function Core.GetClassColorHex(classFile)
    if classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile] then
        local c = RAID_CLASS_COLORS[classFile]
        return string.format("|cff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255)
    end
    return "|cff66ccff"
end

-- 格式化相对时间
function Core.FormatTimeAgo(ts)
    local diff = math.max(0, time() - (ts or time()))
    if diff < 60 then
        return "刚刚"
    elseif diff < 3600 then
        return math.floor(diff / 60) .. "分钟前"
    else
        return math.floor(diff / 3600) .. "小时前"
    end
end

-- 清理过期喊话
function Store.PruneExpired()
    local db = EnchantFilterDB or DEFAULT_DB
    local ttl = (db.expireMinutes or 30) * 60
    local now = time()
    local changed = false
    for author, rec in pairs(Store.adsByAuthor) do
        if (now - rec.timestamp) > ttl then
            Store.adsByAuthor[author] = nil
            changed = true
        end
    end
    return changed
end

-- 统计每个附魔当前的有效喊话人数
function Store.GetCountsByEnchant()
    Store.PruneExpired()
    local counts = {}
    for _, rec in pairs(Store.adsByAuthor) do
        for enchantId in pairs(rec.matches) do
            counts[enchantId] = (counts[enchantId] or 0) + 1
        end
    end
    return counts
end

-- 获取某个附魔下的所有报价/喊话列表（按最新时间排序）
function Store.GetOffersForEnchant(enchantId)
    Store.PruneExpired()
    local list = {}
    if not enchantId then
        return list
    end
    for _, rec in pairs(Store.adsByAuthor) do
        local m = rec.matches[enchantId]
        if m then
            table.insert(list, {
                author = rec.author,
                shortName = rec.shortName,
                classFile = rec.classFile,
                guid = rec.guid,
                channelName = rec.channelName,
                rawMessage = rec.rawMessage,
                cleanMessage = rec.cleanMessage,
                generalTags = rec.generalTags,
                keyword = m.keyword,
                price = m.price,
                timestamp = rec.timestamp,
                lineID = rec.lineID,
            })
        end
    end
    table.sort(list, function(a, b)
        if a.timestamp ~= b.timestamp then
            return a.timestamp > b.timestamp
        end
        return a.shortName < b.shortName
    end)
    return list
end

-- 获取当前所有活跃附魔师数量
function Store.GetActiveEnchanterCount()
    Store.PruneExpired()
    local n = 0
    for _ in pairs(Store.adsByAuthor) do
        n = n + 1
    end
    return n
end

function Store.GetAllHistory()
    return Store.history
end

function Store.RemoveAuthor(author)
    if not author then
        return
    end
    local changed = false
    if Store.adsByAuthor[author] then
        Store.adsByAuthor[author] = nil
        changed = true
    end
    for i = #Store.history, 1, -1 do
        if Store.history[i].author == author then
            table.remove(Store.history, i)
            changed = true
        end
    end
    if changed and ns.UI and ns.UI.Refresh then
        ns.UI.Refresh()
    end
end

function Store.ClearAll()
    wipe(Store.adsByAuthor)
    wipe(Store.history)
    if ns.UI and ns.UI.Refresh then
        ns.UI.Refresh()
    end
end

-- 缓存 lineID，避免同一个消息在多个 ChatFrame 中重复触发解析与计数
local function RememberLine(lineID, isAd)
    if not lineID or lineID == 0 then
        return
    end
    Store.seenLines[lineID] = isAd
    table.insert(Store.seenOrder, lineID)
    if #Store.seenOrder > 200 then
        local old = table.remove(Store.seenOrder, 1)
        Store.seenLines[old] = nil
    end
end

-- 处理一条聊天消息，返回 true 表示命中附魔广告
function Core.ProcessChatMessage(event, msg, author, channelDisplayName, guid, lineID)
    -- 兼容 WoW 12.x / Forever 的 Secret Value 保护
    if issecretvalue and (issecretvalue(msg) or issecretvalue(author)) then
        return false
    end
    if type(msg) ~= "string" or type(author) ~= "string" then
        return false
    end

    local db = EnchantFilterDB or DEFAULT_DB

    -- 检查该频道是否启用过滤
    if event == "CHAT_MSG_CHANNEL" and not db.filterChannel then
        return false
    elseif event == "CHAT_MSG_YELL" and not db.filterYell then
        return false
    elseif event == "CHAT_MSG_SAY" and not db.filterSay then
        return false
    end

    -- 是否忽略自己发的消息
    if db.ignoreSelf then
        local playerName = UnitName("player")
        if playerName and Core.ShortName(author) == playerName then
            return false
        end
    end

    -- 已经处理过同一条 lineID，直接返回结果
    if lineID and lineID ~= 0 and Store.seenLines[lineID] ~= nil then
        return db.enabled and Store.seenLines[lineID]
    end

    local parsed = ns.Parser.Parse(msg)
    if not parsed then
        RememberLine(lineID, false)
        return false
    end

    -- 尝试获取职业信息用于名称着色
    local classFile = nil
    if guid and guid ~= "" and GetPlayerInfoByGUID then
        local ok, _, engClass = pcall(GetPlayerInfoByGUID, guid)
        if ok and engClass then
            classFile = engClass
        end
    end

    -- 简洁频道标签
    local chLabel = "频道"
    if event == "CHAT_MSG_YELL" then
        chLabel = "大喊"
    elseif event == "CHAT_MSG_SAY" then
        chLabel = "说话"
    elseif channelDisplayName and channelDisplayName ~= "" then
        if channelDisplayName:find("交易", 1, true) then
            chLabel = "交易"
        elseif channelDisplayName:find("综合", 1, true) then
            chLabel = "综合"
        elseif channelDisplayName:find("世界", 1, true) then
            chLabel = "世界"
        else
            chLabel = channelDisplayName:gsub("^%d+%.%s*", "")
        end
    end

    local now = time()
    local existing = Store.adsByAuthor[author]
    local MERGE_WINDOW_SECONDS = 8

    -- 同一附魔师在 8 秒内连发多条不同内容的广告（如第一条武器、第二条防具），自动合并而非互相覆盖
    if existing and (now - existing.timestamp) <= MERGE_WINDOW_SECONDS then
        if not existing.cleanMessage:find(parsed.cleanMessage, 1, true) then
            local lineCount = 1
            for _ in existing.cleanMessage:gmatch("\n") do
                lineCount = lineCount + 1
            end
            if lineCount < 3 then
                existing.cleanMessage = existing.cleanMessage .. "\n" .. parsed.cleanMessage
                existing.rawMessage = existing.rawMessage .. "\n" .. msg
            else
                existing.cleanMessage = parsed.cleanMessage
                existing.rawMessage = msg
            end
        end
        for enchId, m in pairs(parsed.matches) do
            if not existing.matches[enchId] then
                existing.matches[enchId] = m
            elseif m.price and not existing.matches[enchId].price then
                existing.matches[enchId].price = m.price
            end
        end
        existing.generalTags = ns.Parser.MergeTags(existing.generalTags, parsed.generalTags)
        existing.timestamp = now
        existing.lineID = lineID
        if classFile then
            existing.classFile = classFile
        end
    else
        Store.adsByAuthor[author] = {
            author = author,
            shortName = Core.ShortName(author),
            classFile = classFile,
            guid = guid,
            channelName = chLabel,
            rawMessage = msg,
            cleanMessage = parsed.cleanMessage,
            generalTags = parsed.generalTags,
            matches = parsed.matches,
            timestamp = now,
            lineID = lineID,
        }
    end

    -- 记录到“全部喊话记录”流水（按最新在前，最多保留 100 条）
    local matchedNames = {}
    for enchId in pairs(parsed.matches) do
        local ench = ns.Data.EnchantById[enchId]
        if ench then
            table.insert(matchedNames, ench.name)
        end
    end
    table.insert(Store.history, 1, {
        author = author,
        shortName = Core.ShortName(author),
        classFile = classFile,
        guid = guid,
        channelName = chLabel,
        rawMessage = msg,
        cleanMessage = parsed.cleanMessage,
        generalTags = parsed.generalTags,
        matchCount = parsed.matchCount,
        matchedNames = matchedNames,
        timestamp = now,
        timeStr = date("%H:%M:%S", now),
        lineID = lineID,
    })
    if #Store.history > 100 then
        table.remove(Store.history)
    end

    Store.filteredCount = Store.filteredCount + 1
    RememberLine(lineID, true)

    if ns.UI and ns.UI.Refresh then
        ns.UI.Refresh()
    end
    if Core.UpdateMinimapBadge then
        Core.UpdateMinimapBadge()
    end

    -- 仅当开启“过滤频道附魔广告”时隐藏原聊天消息
    return db.enabled and true or false
end

-- 聊天过滤器回调
local function ChatMessageFilter(self, event, msg, author, languageName, channelName, playerName2, specialFlags, zoneChannelID, channelIndex, channelBaseName, unused, lineID, guid, ...)
    local displayChannel = channelBaseName
    if not displayChannel or displayChannel == "" then
        displayChannel = channelName
    end
    local shouldHide = Core.ProcessChatMessage(event, msg, author, displayChannel, guid, lineID)
    if shouldHide then
        return true
    end
    return false
end

-- 注册聊天过滤器（兼容正式服 12.x / Forever 与怀旧服 API）
local function RegisterChatFilters()
    local addFilter = ChatFrame_AddMessageEventFilter
    if not addFilter and ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter then
        addFilter = ChatFrameUtil.AddMessageEventFilter
    end
    if not addFilter then
        return
    end
    addFilter("CHAT_MSG_CHANNEL", ChatMessageFilter)
    addFilter("CHAT_MSG_YELL", ChatMessageFilter)
    addFilter("CHAT_MSG_SAY", ChatMessageFilter)
end

-- 创建小地图按钮（无外部依赖，支持拖动）
local function CreateMinimapButton()
    if Core.minimapBtn then
        return
    end

    local btn = CreateFrame("Button", "EnchantFilterMinimapButton", Minimap)
    btn:SetSize(32, 32)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(20, 20)
    bg:SetPoint("CENTER", 0, 1)
    bg:SetTexture("Interface\\Icons\\Trade_Engraving")
    bg:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    btn.icon = bg

    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetSize(52, 52)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    local badge = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    badge:SetPoint("BOTTOMRIGHT", -2, 2)
    badge:SetTextColor(0.2, 1, 0.4)
    btn.badge = badge

    local function UpdatePos()
        local angle = math.rad((EnchantFilterDB and EnchantFilterDB.minimapAngle) or 215)
        local radius = (Minimap:GetWidth() / 2) + 6
        btn:ClearAllPoints()
        btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
    end

    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")

    btn:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            cx, cy = cx / scale, cy / scale
            local angle = math.deg(math.atan2(cy - my, cx - mx))
            EnchantFilterDB.minimapAngle = angle
            UpdatePos()
        end)
    end)

    btn:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)

    btn:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            EnchantFilterDB.enabled = not EnchantFilterDB.enabled
            local state = EnchantFilterDB.enabled and "|cff33ff66已开启|r" or "|cffff5555已暂停|r"
            print("|cff66ccff[附魔频道助手]|r 频道附魔广告过滤：" .. state)
            if ns.UI and ns.UI.Refresh then
                ns.UI.Refresh()
            end
        else
            if ns.UI and ns.UI.Toggle then
                ns.UI.Toggle()
            end
        end
    end)

    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("附魔频道助手 (EnchantFilter)", 0.4, 0.85, 1)
        local status = (EnchantFilterDB and EnchantFilterDB.enabled) and "|cff33ff66开启|r" or "|cffff5555关闭|r"
        GameTooltip:AddDoubleLine("频道过滤状态:", status, 0.9, 0.9, 0.9)
        GameTooltip:AddDoubleLine("已过滤广告:", tostring(Store.filteredCount) .. " 条", 0.9, 0.9, 0.9, 1, 0.82, 0)
        GameTooltip:AddDoubleLine("活跃附魔师:", tostring(Store.GetActiveEnchanterCount()) .. " 人", 0.9, 0.9, 0.9, 0.3, 1, 0.5)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("左键: 打开/关闭附魔报价窗口", 0.7, 0.7, 0.7)
        GameTooltip:AddLine("右键: 快捷开关频道过滤", 0.7, 0.7, 0.7)
        GameTooltip:AddLine("拖动: 移动小地图图标", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)

    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    Core.minimapBtn = btn
    Core.UpdateMinimapBadge = function()
        local count = Store.GetActiveEnchanterCount()
        btn.badge:SetText(count > 0 and tostring(count) or "")
    end

    UpdatePos()
    Core.UpdateMinimapBadge()
end

-- 注入测试样例（来自用户截图中的真实喊话 + 报价示例）
function Core.InjectTestSamples()
    local samples = {
        {
            author = "星星附魔",
            channel = "交易 - 中文（简体）",
            msg = "星星附魔{rt1}最良心附魔师~武器【十字军/65法伤/15敏/25敏/+5伤害/烈焰/启示/恢复/洞察/发光】胸甲，护腕，披风，项链，手，靴子，盾牌，想附魔什么直接私聊哈~保证良心价~附魔免费送吃喝~",
        },
        {
            author = "曦和",
            channel = "交易 - 中文（简体）",
            msg = "【附魔齐全】头腿8属性/150血/，十字军/灼热/65法伤/启示/恢复/洞察/100治疗/15敏/25敏/冰寒/吸血/伤害，项链全系列，胸4属性，手套15力10敏，护腕16法伤9敏9力，鞋8%移速，披风5敏/盾牌/副手",
        },
        {
            author = "誓言效率附魔",
            channel = "综合 - 暴风城",
            msg = "{rt1}誓言附魔{rt1}武器：十字军/灼热/启示/恢复/洞察，护腕：敏捷/耐力/精神/智力，手套：力量/敏捷，衣服，项链，盾牌，披风。人在秒回！",
        },
        {
            author = "米饭一碗",
            channel = "交易 - 中文（简体）",
            msg = "武器（十字军55法伤100治疗灼热启示恢复洞察）项链（5防力敏6法伤11治疗）披风（5敏抗）胸（3/4属性10耐智）护腕（9力智耐防16法伤）手套（10敏15力乘骑）鞋子（7敏耐移速）",
        },
        {
            author = "老王附魔",
            channel = "交易 - 中文（简体）",
            msg = "【专业附魔】120G十字军，65法伤180-200G，启示60 / 洞察50 / 灼热35，护腕16法伤80G，鞋8%移速20G，包材料！自备材料手工费10G，秒回！",
        },
        {
            author = "阿强全配方",
            channel = "综合 - 暴风城",
            msg = "300满级FM，全配方齐全，手工5G，暴风银行门口秒回！",
        },
        {
            author = "连发附魔师",
            channel = "交易 - 中文（简体）",
            msg = "[附魔武器 - 十字军] SZJ/ZR/启示/复苏/洞悉/寒冬之力，专业代附",
        },
        {
            author = "连发附魔师",
            channel = "交易 - 中文（简体）",
            msg = "副手（6智5精/法伤）戒指附魔/魔杖代工，披风60甲，包材料",
        },
    }

    for _, s in ipairs(samples) do
        Core.ProcessChatMessage("CHAT_MSG_CHANNEL", s.msg, s.author, s.channel, nil, 0)
    end
    print("|cff66ccff[附魔频道助手]|r 已导入 " .. #samples .. " 条测试喊话，正在打开窗口...")
    if ns.UI and ns.UI.Show then
        ns.UI.Show()
    end
end

-- 斜杠命令
local function RegisterSlashCommands()
    SLASH_ENCHANTFILTER1 = "/ef"
    SLASH_ENCHANTFILTER2 = "/enchantfilter"
    SLASH_ENCHANTFILTER3 = "/fm"
    SlashCmdList["ENCHANTFILTER"] = function(msg)
        local cmd = (msg or ""):lower():match("^%s*(%S*)")
        if cmd == "toggle" then
            EnchantFilterDB.enabled = not EnchantFilterDB.enabled
            local state = EnchantFilterDB.enabled and "|cff33ff66已开启|r" or "|cffff5555已暂停|r"
            print("|cff66ccff[附魔频道助手]|r 频道附魔广告过滤：" .. state)
            if ns.UI and ns.UI.Refresh then
                ns.UI.Refresh()
            end
        elseif cmd == "clear" then
            Store.ClearAll()
            print("|cff66ccff[附魔频道助手]|r 已清空所有收集的附魔喊话。")
        elseif cmd == "test" then
            Core.InjectTestSamples()
        else
            if ns.UI and ns.UI.Toggle then
                ns.UI.Toggle()
            end
        end
    end
end

-- 初始化事件监听
local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("ADDON_LOADED")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
        EnchantFilterDB = EnchantFilterDB or {}
        for k, v in pairs(DEFAULT_DB) do
            if EnchantFilterDB[k] == nil then
                EnchantFilterDB[k] = v
            end
        end
        RegisterChatFilters()
        RegisterSlashCommands()
    elseif event == "PLAYER_LOGIN" then
        CreateMinimapButton()
        if ns.UI and ns.UI.Init then
            ns.UI.Init()
        end
        print("|cff66ccff[附魔频道助手]|r 已加载！输入 |cffffd100/ef|r 或点击小地图图标打开窗口（|cffffd100/ef test|r 可测试样例）。")
    end
end)
