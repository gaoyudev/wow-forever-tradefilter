local ADDON_NAME, ns = ...

ns.UI = {}
local UI = ns.UI
local Data = ns.Data
local Store = ns.Store
local Core = ns.Core

local BACKDROP_TEMPLATE = BackdropTemplateMixin and "BackdropTemplate" or nil

-- 与 ForeverLog 一致的经典暴雪暗石金边风格
local BACKDROP_BLIZZ_MAIN = {
    bgFile = "Interface\\FrameGeneral\\UI-Background-Rock",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
    tile = true,
    tileSize = 256,
    edgeSize = 24,
    insets = { left = 6, right = 6, top = 6, bottom = 6 },
}

local BACKDROP_BLIZZ_CARD = {
    bgFile = "Interface\\FrameGeneral\\UI-Background-Marble",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true,
    tileSize = 128,
    edgeSize = 14,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

local BACKDROP_BLIZZ_TILE = {
    bgFile = "Interface\\Buttons\\WHITE8x8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false,
    edgeSize = 8,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
}

-- UI 状态
UI.selectedSlot = "ALL"
UI.selectedEnchantId = "weapon_crusader"
UI.viewMode = "ENCHANT" -- "ENCHANT" | "HISTORY"
UI.searchText = ""
UI.enchantRows = {}
UI.offerCards = {}
UI.slotButtons = {}

-- 安全调用好友/组队/私聊 API（兼容 12.x / Forever / Classic）
local function WhisperPlayer(author)
    if not author or author == "" then
        return
    end
    if ChatFrame_SendTell then
        ChatFrame_SendTell(author)
    elseif ChatFrame_OpenChat then
        ChatFrame_OpenChat("/w " .. author .. " ")
    end
end

local function InvitePlayer(author)
    if not author or author == "" then
        return
    end
    if C_PartyInfo and C_PartyInfo.InviteUnit then
        C_PartyInfo.InviteUnit(author)
    elseif InviteUnit then
        InviteUnit(author)
    end
end

local function AddFriendPlayer(author)
    if not author or author == "" then
        return
    end
    if C_FriendList and C_FriendList.AddFriend then
        C_FriendList.AddFriend(author)
    elseif AddFriend then
        AddFriend(author)
    end
end

local function IgnorePlayer(author)
    if not author or author == "" then
        return
    end
    if C_FriendList and C_FriendList.AddIgnore then
        C_FriendList.AddIgnore(author)
    elseif AddIgnore then
        AddIgnore(author)
    end
end

local function WhoPlayer(shortName)
    if not shortName or shortName == "" then
        return
    end
    local query = 'n-"' .. shortName .. '"'
    if C_FriendList and C_FriendList.SendWho then
        C_FriendList.SendWho(query)
    elseif SendWho then
        SendWho(query)
    end
end

-- 复用的暴雪大理石金边卡片容器
local function CreateBlizzCard(parent, width, height)
    local card = CreateFrame("Frame", nil, parent, BACKDROP_TEMPLATE)
    if width and height then
        card:SetSize(width, height)
    end
    card:SetBackdrop(BACKDROP_BLIZZ_CARD)
    card:SetBackdropColor(0.13, 0.11, 0.09, 0.92)
    card:SetBackdropBorderColor(0.68, 0.56, 0.32, 0.82)
    return card
end

-- 复用的暴雪按钮
local function CreateBlizzButton(parent, width, height, text, onClick)
    local btn = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    btn:SetSize(width, height)
    btn:SetText(text)
    btn:SetScript("OnClick", onClick)
    return btn
end

-- 复制弹窗（暴雪暗石金边风格）
local function ShowCopyDialog(title, text)
    if not UI.copyFrame then
        local f = CreateFrame("Frame", "EnchantFilterCopyFrame", UIParent, BACKDROP_TEMPLATE)
        f:SetSize(440, 122)
        f:SetPoint("CENTER")
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:SetToplevel(true)
        f:SetBackdrop(BACKDROP_BLIZZ_MAIN)
        f:SetBackdropColor(0.20, 0.18, 0.16, 0.98)
        f:EnableMouse(true)
        f:SetMovable(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)

        local t = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        t:SetPoint("TOPLEFT", 18, -16)
        t:SetTextColor(1.0, 0.82, 0.0, 1)
        f.title = t

        local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -5, -5)

        local eb = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
        eb:SetSize(396, 28)
        eb:SetPoint("TOPLEFT", 22, -46)
        eb:SetAutoFocus(true)
        eb:SetScript("OnEscapePressed", function()
            f:Hide()
        end)
        f.editBox = eb

        local hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        hint:SetPoint("BOTTOMLEFT", 20, 16)
        hint:SetTextColor(0.75, 0.70, 0.60, 1)
        hint:SetText("按 Ctrl+C (Mac: Cmd+C) 复制，按 ESC 关闭")

        UI.copyFrame = f
    end

    UI.copyFrame.title:SetText(title or "复制内容")
    UI.copyFrame.editBox:SetText(text or "")
    UI.copyFrame:Show()
    UI.copyFrame.editBox:SetFocus()
    UI.copyFrame.editBox:HighlightText()
end

-- 右键点击玩家名：弹出交互菜单
local function ShowPlayerContextMenu(owner, offer)
    if not offer then
        return
    end
    local colorHex = Core.GetClassColorHex(offer.classFile)

    if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(owner, function(ownerRegion, rootDescription)
            rootDescription:CreateTitle(colorHex .. offer.shortName .. "|r")
            rootDescription:CreateButton("私聊 (密语)", function()
                WhisperPlayer(offer.author)
            end)
            rootDescription:CreateButton("邀请组队", function()
                InvitePlayer(offer.author)
            end)
            rootDescription:CreateButton("查询玩家 (/who)", function()
                WhoPlayer(offer.shortName)
            end)
            rootDescription:CreateButton("添加好友", function()
                AddFriendPlayer(offer.author)
            end)
            rootDescription:CreateDivider()
            rootDescription:CreateButton("复制玩家名", function()
                ShowCopyDialog("复制玩家名", offer.author)
            end)
            rootDescription:CreateButton("复制完整喊话", function()
                ShowCopyDialog("复制喊话内容 - " .. offer.shortName, offer.cleanMessage or offer.rawMessage)
            end)
            rootDescription:CreateDivider()
            rootDescription:CreateButton("|cffff6666屏蔽此玩家 (拉黑)|r", function()
                IgnorePlayer(offer.author)
                Store.RemoveAuthor(offer.author)
            end)
            rootDescription:CreateButton("|cffaaaaaa从列表移除此条|r", function()
                Store.RemoveAuthor(offer.author)
            end)
        end)
    elseif FriendsFrame_ShowDropdown then
        FriendsFrame_ShowDropdown(offer.author, 1, offer.lineID)
    else
        WhisperPlayer(offer.author)
    end
end

-- 高亮喊话中命中的附魔关键词（暖金色高亮）
local function HighlightKeyword(text, keyword)
    if not text then
        return ""
    end
    if not keyword or keyword == "" then
        return text
    end
    local s, e = text:find(keyword, 1, true)
    if not s then
        return text
    end
    return text:sub(1, s - 1) .. "|cffffd100" .. text:sub(s, e) .. "|r" .. text:sub(e + 1)
end

-- 创建单个左侧附魔列表行（ForeverLog 侧边导航砖块风格）
local function AcquireEnchantRow(index)
    local row = UI.enchantRows[index]
    if row then
        return row
    end

    row = CreateFrame("Button", nil, UI.leftContent, BACKDROP_TEMPLATE)
    row:SetHeight(28)
    row:SetBackdrop(BACKDROP_BLIZZ_TILE)

    local nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    nameText:SetPoint("LEFT", 8, 0)
    nameText:SetPoint("RIGHT", -44, 0)
    nameText:SetJustifyH("LEFT")
    nameText:SetWordWrap(false)
    row.nameText = nameText

    local countText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    countText:SetPoint("RIGHT", -8, 0)
    countText:SetJustifyH("RIGHT")
    row.countText = countText

    row:SetScript("OnEnter", function(self)
        local isAct = (UI.viewMode == "ENCHANT" and self.enchantId == UI.selectedEnchantId)
        if not isAct then
            self:SetBackdropBorderColor(1.0, 0.82, 0.25, 0.9)
            self:SetBackdropColor(0.20, 0.15, 0.09, 0.85)
        end
        if self.enchantDesc and self.enchantDesc ~= "" then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(self.enchantName or "", 1.0, 0.84, 0.28)
            GameTooltip:AddLine(self.enchantDesc, 0.92, 0.88, 0.80, true)
            GameTooltip:Show()
        end
    end)

    row:SetScript("OnLeave", function(self)
        local isAct = (UI.viewMode == "ENCHANT" and self.enchantId == UI.selectedEnchantId)
        if not isAct then
            self:SetBackdropColor(0.11, 0.09, 0.08, 0.65)
            self:SetBackdropBorderColor(0.45, 0.38, 0.24, 0.45)
        end
        GameTooltip:Hide()
    end)

    row:SetScript("OnClick", function(self)
        UI.viewMode = "ENCHANT"
        UI.selectedEnchantId = self.enchantId
        UI.Refresh()
    end)

    UI.enchantRows[index] = row
    return row
end

-- 创建单个右侧报价/喊话卡片（ForeverLog 暗金大理石砖块风格）
local function AcquireOfferCard(index)
    local card = UI.offerCards[index]
    if card then
        return card
    end

    card = CreateFrame("Button", nil, UI.rightContent, BACKDROP_TEMPLATE)
    card:SetBackdrop(BACKDROP_BLIZZ_TILE)
    card:SetBackdropColor(0.11, 0.09, 0.08, 0.85)
    card:SetBackdropBorderColor(0.55, 0.45, 0.25, 0.65)
    card:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    -- 底部 2px 彩色装饰条（与 ForeverLog KPI 卡片一致）
    local strip = card:CreateTexture(nil, "OVERLAY")
    strip:SetHeight(2)
    strip:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 3, 2)
    strip:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -3, 2)
    strip:SetColorTexture(1.0, 0.82, 0.16, 0.65)
    card.strip = strip

    -- 玩家名可点击区域
    local nameBtn = CreateFrame("Button", nil, card)
    nameBtn:SetHeight(20)
    nameBtn:SetPoint("TOPLEFT", 10, -8)
    nameBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    local nameText = nameBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    nameText:SetPoint("LEFT", 0, 0)
    nameBtn.text = nameText
    card.nameBtn = nameBtn

    -- 频道与时间
    local metaText = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    metaText:SetPoint("LEFT", nameBtn, "RIGHT", 8, 0)
    metaText:SetTextColor(0.74, 0.69, 0.60, 1)
    card.metaText = metaText

    -- 右上角报价/标签
    local priceText = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    priceText:SetPoint("TOPRIGHT", -10, -10)
    priceText:SetJustifyH("RIGHT")
    card.priceText = priceText

    -- 头部细分隔线
    local div = card:CreateTexture(nil, "ARTWORK")
    div:SetHeight(1)
    div:SetPoint("TOPLEFT", 10, -29)
    div:SetPoint("TOPRIGHT", -10, -29)
    div:SetColorTexture(0.75, 0.60, 0.28, 0.22)

    -- 完整喊话内容（暖象牙白）
    local msgText = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    msgText:SetPoint("TOPLEFT", 10, -35)
    msgText:SetPoint("TOPRIGHT", -10, -35)
    msgText:SetJustifyH("LEFT")
    msgText:SetWordWrap(true)
    msgText:SetSpacing(3)
    msgText:SetTextColor(0.95, 0.91, 0.82, 1)
    card.msgText = msgText

    -- 底部提示
    local hintText = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hintText:SetPoint("BOTTOMRIGHT", -10, 7)
    hintText:SetTextColor(0.56, 0.51, 0.43, 1)
    hintText:SetText("左键私聊 · 右键交互")
    card.hintText = hintText

    -- 点击人名：左键私聊，右键菜单
    nameBtn:SetScript("OnClick", function(self, button)
        local offer = card.offer
        if not offer then
            return
        end
        if button == "RightButton" then
            ShowPlayerContextMenu(self, offer)
        else
            WhisperPlayer(offer.author)
        end
    end)

    nameBtn:SetScript("OnEnter", function(self)
        card:SetBackdropBorderColor(1.0, 0.82, 0.25, 0.98)
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
        if card.offer then
            GameTooltip:AddLine(card.offer.author, 1.0, 0.84, 0.28)
            GameTooltip:AddLine("左键点击: 直接私聊该附魔师", 0.95, 0.91, 0.82)
            GameTooltip:AddLine("右键点击: 打开交互菜单（组队/查询/好友/复制/拉黑）", 0.85, 0.80, 0.70)
        end
        GameTooltip:Show()
    end)

    nameBtn:SetScript("OnLeave", function()
        card:SetBackdropBorderColor(0.55, 0.45, 0.25, 0.65)
        GameTooltip:Hide()
    end)

    -- 右键点击整张卡片也弹出交互菜单
    card:SetScript("OnClick", function(self, button)
        if not self.offer then
            return
        end
        if button == "RightButton" then
            ShowPlayerContextMenu(self, self.offer)
        end
    end)

    card:SetScript("OnEnter", function(self)
        self:SetBackdropColor(0.17, 0.13, 0.09, 0.94)
        self:SetBackdropBorderColor(0.90, 0.74, 0.30, 0.90)
    end)

    card:SetScript("OnLeave", function(self)
        self:SetBackdropColor(0.11, 0.09, 0.08, 0.85)
        self:SetBackdropBorderColor(0.55, 0.45, 0.25, 0.65)
    end)

    UI.offerCards[index] = card
    return card
end

-- 刷新左侧附魔目录
local function RefreshLeftList(counts)
    local search = (UI.searchText or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    local onlyOffers = EnchantFilterDB and EnchantFilterDB.onlyWithOffers

    local filtered = {}
    for _, ench in ipairs(Data.Enchants) do
        local slotOk = (UI.selectedSlot == "ALL") or (ench.slot == UI.selectedSlot)
        local count = counts[ench.id] or 0
        local offerOk = (not onlyOffers) or (count > 0)
        local searchOk = true
        if search ~= "" then
            local inName = ench.name:lower():find(search, 1, true)
            local inDesc = (ench.desc or ""):lower():find(search, 1, true)
            searchOk = (inName ~= nil) or (inDesc ~= nil)
        end
        if slotOk and offerOk and searchOk then
            table.insert(filtered, { ench = ench, count = count })
        end
    end

    local yOffset = 0
    local contentWidth = UI.leftScroll:GetWidth() - 22
    if contentWidth < 180 then
        contentWidth = 200
    end

    for i, item in ipairs(filtered) do
        local row = AcquireEnchantRow(i)
        local ench = item.ench
        local count = item.count

        row.enchantId = ench.id
        row.enchantName = ench.name
        row.enchantDesc = ench.desc

        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", UI.leftContent, "TOPLEFT", 0, -yOffset)
        row:SetWidth(contentWidth)

        if UI.viewMode == "ENCHANT" and ench.id == UI.selectedEnchantId then
            row:SetBackdropColor(0.32, 0.22, 0.08, 0.95)
            row:SetBackdropBorderColor(1.0, 0.82, 0.22, 1.0)
            row.nameText:SetTextColor(1.0, 0.92, 0.55, 1)
        else
            row:SetBackdropColor(0.11, 0.09, 0.08, 0.65)
            row:SetBackdropBorderColor(0.45, 0.38, 0.24, 0.45)
            if count > 0 then
                row.nameText:SetTextColor(0.95, 0.91, 0.82, 1)
            else
                row.nameText:SetTextColor(0.62, 0.58, 0.50, 1)
            end
        end

        row.nameText:SetText(ench.name)
        if count > 0 then
            row.countText:SetText("|cff47e076" .. count .. "人|r")
        else
            row.countText:SetText("|cff6e65560|r")
        end

        row:Show()
        yOffset = yOffset + 31
    end

    for i = #filtered + 1, #UI.enchantRows do
        UI.enchantRows[i]:Hide()
    end

    UI.leftContent:SetSize(contentWidth, math.max(yOffset, 1))
end

-- 刷新右侧“全部喊话记录”流水视图
local function RefreshRightHistory()
    local history = Store.GetAllHistory()
    UI.pageTitle:SetText("全部喊话记录")
    UI.detailHeaderText:SetText("频道过滤流水  |cff47e076(" .. #history .. "条)|r")
    UI.detailDesc:SetText("按时间倒序展示所有被拦截/收录的附魔频道喊话（最多保留最近 100 条）")

    local contentWidth = UI.rightScroll:GetWidth() - 24
    if contentWidth < 300 then
        contentWidth = 510
    end

    if #history == 0 then
        UI.emptyText:SetText("暂无被过滤的附魔喊话记录。\n\n频道中出现附魔广告时会自动记录到这里，方便随时查看与核对；\n也可以输入 |cffffd100/ef test|r 导入示例喊话立即体验。")
        UI.emptyText:Show()
        for i = 1, #UI.offerCards do
            UI.offerCards[i]:Hide()
        end
        UI.rightContent:SetSize(contentWidth, 100)
        return
    end

    UI.emptyText:Hide()

    local yOffset = 0
    for i, entry in ipairs(history) do
        local card = AcquireOfferCard(i)
        card.offer = entry

        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", UI.rightContent, "TOPLEFT", 0, -yOffset)
        card:SetWidth(contentWidth)

        local colorHex = Core.GetClassColorHex(entry.classFile)
        card.nameBtn.text:SetText(colorHex .. "[" .. entry.shortName .. "]|r")
        local nameWidth = math.max(60, card.nameBtn.text:GetStringWidth() + 4)
        card.nameBtn:SetWidth(nameWidth)

        local timeLabel = (entry.timeStr and (entry.timeStr .. " · ") or "") .. Core.FormatTimeAgo(entry.timestamp)
        card.metaText:SetText("[" .. (entry.channelName or "频道") .. "]  " .. timeLabel)

        local summary = "匹配 " .. tostring(entry.matchCount or 0) .. " 项附魔"
        if entry.generalTags and entry.generalTags ~= "" then
            summary = entry.generalTags .. "  |cffb8ae9c(" .. summary .. ")|r"
        end
        card.priceText:SetText("|cff40c7ff" .. summary .. "|r")
        card.strip:SetColorTexture(0.25, 0.78, 1.00, 0.75)

        card.msgText:SetWidth(contentWidth - 20)
        card.msgText:SetText(entry.cleanMessage or entry.rawMessage or "")

        local textHeight = card.msgText:GetStringHeight() or 20
        local cardHeight = math.max(80, 40 + textHeight + 24)
        card:SetHeight(cardHeight)
        card:Show()

        yOffset = yOffset + cardHeight + 8
    end

    for i = #history + 1, #UI.offerCards do
        UI.offerCards[i]:Hide()
    end

    UI.rightContent:SetSize(contentWidth, math.max(yOffset, 1))
end

-- 刷新右侧报价详情
local function RefreshRightOffers()
    if UI.viewMode == "HISTORY" then
        RefreshRightHistory()
        return
    end

    local ench = Data.EnchantById[UI.selectedEnchantId]
    if not ench then
        UI.pageTitle:SetText("附魔报价详情")
        UI.detailHeaderText:SetText("请选择左侧附魔")
        UI.detailDesc:SetText("")
        UI.emptyText:SetText("点击左侧任意附魔，查看频道中对应附魔师的喊话与报价。")
        UI.emptyText:Show()
        for i = 1, #UI.offerCards do
            UI.offerCards[i]:Hide()
        end
        return
    end

    local offers = Store.GetOffersForEnchant(ench.id)
    UI.pageTitle:SetText(ench.name)
    UI.detailHeaderText:SetText("频道附魔报价  |cff47e076(" .. #offers .. "条喊话)|r")
    UI.detailDesc:SetText(ench.desc or "")

    local contentWidth = UI.rightScroll:GetWidth() - 24
    if contentWidth < 300 then
        contentWidth = 510
    end

    if #offers == 0 then
        UI.emptyText:SetText("暂未在频道中收到【" .. ench.name .. "】的附魔喊话。\n\n频道中出现相关附魔广告时会自动过滤并收录到这里；\n也可以输入 |cffffd100/ef test|r 导入示例喊话立即体验。")
        UI.emptyText:Show()
        for i = 1, #UI.offerCards do
            UI.offerCards[i]:Hide()
        end
        UI.rightContent:SetSize(contentWidth, 100)
        return
    end

    UI.emptyText:Hide()

    local yOffset = 0
    for i, offer in ipairs(offers) do
        local card = AcquireOfferCard(i)
        card.offer = offer

        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", UI.rightContent, "TOPLEFT", 0, -yOffset)
        card:SetWidth(contentWidth)

        local colorHex = Core.GetClassColorHex(offer.classFile)
        card.nameBtn.text:SetText(colorHex .. "[" .. offer.shortName .. "]|r")
        local nameWidth = math.max(60, card.nameBtn.text:GetStringWidth() + 4)
        card.nameBtn:SetWidth(nameWidth)

        card.metaText:SetText("[" .. (offer.channelName or "频道") .. "]  " .. Core.FormatTimeAgo(offer.timestamp))

        -- 报价展示优先级：单项明确报价（金条） > 通用标签（青条） > 私聊询价（绿条）
        if offer.price and offer.price ~= "" then
            card.priceText:SetText("|cffffd100报价: " .. offer.price .. "|r")
            card.strip:SetColorTexture(1.00, 0.82, 0.16, 0.88)
        elseif offer.generalTags and offer.generalTags ~= "" then
            card.priceText:SetText("|cff40c7ff" .. offer.generalTags .. "|r")
            card.strip:SetColorTexture(0.25, 0.78, 1.00, 0.78)
        else
            card.priceText:SetText("|cff9e9585私聊询价|r")
            card.strip:SetColorTexture(0.28, 0.88, 0.46, 0.65)
        end

        card.msgText:SetWidth(contentWidth - 20)
        card.msgText:SetText(HighlightKeyword(offer.cleanMessage or offer.rawMessage, offer.keyword))

        local textHeight = card.msgText:GetStringHeight() or 20
        local cardHeight = math.max(80, 40 + textHeight + 24)
        card:SetHeight(cardHeight)
        card:Show()

        yOffset = yOffset + cardHeight + 8
    end

    for i = #offers + 1, #UI.offerCards do
        UI.offerCards[i]:Hide()
    end

    UI.rightContent:SetSize(contentWidth, math.max(yOffset, 1))
end

-- 刷新整个窗口
function UI.Refresh()
    if not UI.frame then
        return
    end

    if UI.filterCheckbox then
        UI.filterCheckbox:SetChecked(EnchantFilterDB and EnchantFilterDB.enabled)
    end
    if UI.onlyOffersCheckbox then
        UI.onlyOffersCheckbox:SetChecked(EnchantFilterDB and EnchantFilterDB.onlyWithOffers)
    end

    if UI.sideStatsText then
        UI.sideStatsText:SetText(string.format(
            "已过滤: |cffffd100%d|r 条\n活跃附魔师: |cff47e076%d|r 人",
            Store.filteredCount,
            Store.GetActiveEnchanterCount()
        ))
    end

    if UI.historyBtn then
        local hCount = #Store.GetAllHistory()
        UI.historyBtn.label:SetText("全部喊话记录 (" .. hCount .. ")")
        UI.historyBtn.isActive = (UI.viewMode == "HISTORY")
        if UI.viewMode == "HISTORY" then
            UI.historyBtn:SetBackdropColor(0.32, 0.22, 0.08, 0.98)
            UI.historyBtn:SetBackdropBorderColor(1.0, 0.82, 0.22, 1.0)
            UI.historyBtn.label:SetTextColor(1.0, 0.92, 0.55, 1)
        else
            UI.historyBtn:SetBackdropColor(0.14, 0.11, 0.09, 0.92)
            UI.historyBtn:SetBackdropBorderColor(0.55, 0.45, 0.25, 0.75)
            UI.historyBtn.label:SetTextColor(0.88, 0.82, 0.70, 1)
        end
    end

    -- 更新部位筛选胶囊样式（与 ForeverLog FilterPill 一致）
    for _, btn in ipairs(UI.slotButtons) do
        local isAct = (btn.slotId == UI.selectedSlot)
        btn.isActive = isAct
        if isAct then
            btn:SetBackdropColor(0.32, 0.22, 0.08, 0.98)
            btn:SetBackdropBorderColor(1.0, 0.82, 0.22, 1.0)
            btn.text:SetTextColor(1.0, 0.92, 0.55, 1)
        else
            btn:SetBackdropColor(0.14, 0.11, 0.09, 0.92)
            btn:SetBackdropBorderColor(0.55, 0.45, 0.25, 0.65)
            btn.text:SetTextColor(0.80, 0.74, 0.62, 1)
        end
    end

    if not UI.frame:IsShown() then
        return
    end

    local counts = Store.GetCountsByEnchant()
    RefreshLeftList(counts)
    RefreshRightOffers()
end

-- 构建主窗口（852 x 588，与 ForeverLog Dashboard 一致的暗石金边 + 左侧导览栏架构）
function UI.Init()
    if UI.frame then
        return
    end

    local f = CreateFrame("Frame", "EnchantFilterMainFrame", UIParent, BACKDROP_TEMPLATE)
    f:SetSize(852, 588)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 12)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetBackdrop(BACKDROP_BLIZZ_MAIN)
    f:SetBackdropColor(0.20, 0.18, 0.16, 0.98)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()

    tinsert(UISpecialFrames, "EnchantFilterMainFrame")

    -- 定时刷新相对时间与过期清理
    local elapsedAcc = 0
    f:SetScript("OnUpdate", function(self, elapsed)
        elapsedAcc = elapsedAcc + elapsed
        if elapsedAcc >= 15 then
            elapsedAcc = 0
            UI.Refresh()
        end
    end)

    -- 顶部暴雪雕花标题饰带（与 ForeverLog 完全一致）
    local headerRibbon = f:CreateTexture(nil, "OVERLAY")
    headerRibbon:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Header")
    headerRibbon:SetSize(360, 64)
    headerRibbon:SetPoint("TOP", f, "TOP", 0, 16)

    local ribbonTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    ribbonTitle:SetPoint("TOP", headerRibbon, "TOP", 0, -14)
    ribbonTitle:SetTextColor(1.0, 0.82, 0.0, 1)
    ribbonTitle:SetText("附魔频道助手")

    local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -5, -5)

    -- ================= 左侧导览与附魔目录栏 (244 x 536) =================
    local sidebar = CreateBlizzCard(f, 244, 536)
    sidebar:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -32)

    -- 左侧顶部品牌图标与统计
    local emblem = sidebar:CreateTexture(nil, "ARTWORK")
    emblem:SetSize(38, 38)
    emblem:SetPoint("TOPLEFT", sidebar, "TOPLEFT", 12, -12)
    emblem:SetTexture("Interface\\Icons\\Trade_Engraving")
    emblem:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local sideStats = sidebar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sideStats:SetPoint("TOPLEFT", emblem, "TOPRIGHT", 10, -2)
    sideStats:SetPoint("RIGHT", sidebar, "RIGHT", -10, 0)
    sideStats:SetJustifyH("LEFT")
    sideStats:SetSpacing(4)
    sideStats:SetTextColor(0.86, 0.80, 0.68, 1)
    UI.sideStatsText = sideStats

    local sideDiv1 = sidebar:CreateTexture(nil, "ARTWORK")
    sideDiv1:SetHeight(1)
    sideDiv1:SetPoint("TOPLEFT", sidebar, "TOPLEFT", 10, -58)
    sideDiv1:SetPoint("TOPRIGHT", sidebar, "TOPRIGHT", -10, -58)
    sideDiv1:SetColorTexture(0.75, 0.60, 0.28, 0.35)

    -- 搜索框 + 仅有报价
    local searchBox = CreateFrame("EditBox", nil, sidebar, "InputBoxTemplate")
    searchBox:SetSize(134, 22)
    searchBox:SetPoint("TOPLEFT", sidebar, "TOPLEFT", 16, -66)
    searchBox:SetAutoFocus(false)
    searchBox:SetScript("OnTextChanged", function(self)
        UI.searchText = self:GetText() or ""
        if self.placeholder then
            self.placeholder:SetShown(UI.searchText == "")
        end
        UI.Refresh()
    end)
    searchBox:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)

    local ph = searchBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ph:SetPoint("LEFT", 4, 0)
    ph:SetTextColor(0.55, 0.50, 0.42, 1)
    ph:SetText("搜索附魔...")
    searchBox.placeholder = ph

    local onlyCB = CreateFrame("CheckButton", nil, sidebar, "UICheckButtonTemplate")
    onlyCB:SetSize(22, 22)
    onlyCB:SetPoint("LEFT", searchBox, "RIGHT", 4, 0)
    onlyCB:SetScript("OnClick", function(self)
        EnchantFilterDB.onlyWithOffers = self:GetChecked() and true or false
        UI.Refresh()
    end)
    local onlyLabel = onlyCB:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    onlyLabel:SetPoint("LEFT", onlyCB, "RIGHT", 0, 0)
    onlyLabel:SetTextColor(0.88, 0.82, 0.70, 1)
    onlyLabel:SetText("有报价")
    UI.onlyOffersCheckbox = onlyCB

    -- 左侧滚动附魔目录
    local leftScroll = CreateFrame("ScrollFrame", "EnchantFilterLeftScroll", sidebar, "UIPanelScrollFrameTemplate")
    leftScroll:SetPoint("TOPLEFT", sidebar, "TOPLEFT", 10, -96)
    leftScroll:SetPoint("BOTTOMRIGHT", sidebar, "BOTTOMRIGHT", -28, 78)

    local leftContent = CreateFrame("Frame", nil, leftScroll)
    leftContent:SetSize(200, 1)
    leftScroll:SetScrollChild(leftContent)

    UI.leftScroll = leftScroll
    UI.leftContent = leftContent

    -- 左侧底部控制区（与 ForeverLog 侧边栏底部风格一致）
    local sideDiv2 = sidebar:CreateTexture(nil, "ARTWORK")
    sideDiv2:SetHeight(1)
    sideDiv2:SetPoint("BOTTOMLEFT", sidebar, "BOTTOMLEFT", 10, 72)
    sideDiv2:SetPoint("BOTTOMRIGHT", sidebar, "BOTTOMRIGHT", -10, 72)
    sideDiv2:SetColorTexture(0.75, 0.60, 0.28, 0.30)

    local filterCB = CreateFrame("CheckButton", nil, sidebar, "UICheckButtonTemplate")
    filterCB:SetSize(22, 22)
    filterCB:SetPoint("BOTTOMLEFT", sidebar, "BOTTOMLEFT", 10, 44)
    filterCB:SetScript("OnClick", function(self)
        EnchantFilterDB.enabled = self:GetChecked() and true or false
        UI.Refresh()
    end)
    local filterLabel = filterCB:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    filterLabel:SetPoint("LEFT", filterCB, "RIGHT", 2, 0)
    filterLabel:SetTextColor(0.88, 0.82, 0.70, 1)
    filterLabel:SetText("隐藏频道附魔广告")
    UI.filterCheckbox = filterCB

    local clearBtn = CreateBlizzButton(sidebar, 106, 24, "清空记录", function()
        Store.ClearAll()
    end)
    clearBtn:SetPoint("BOTTOMLEFT", sidebar, "BOTTOMLEFT", 12, 14)

    local testBtn = CreateBlizzButton(sidebar, 106, 24, "导入示例", function()
        Core.InjectTestSamples()
    end)
    testBtn:SetPoint("BOTTOMRIGHT", sidebar, "BOTTOMRIGHT", -12, 14)

    -- ================= 右侧主内容区 (560px 宽) =================
    local contentTop = CreateFrame("Frame", nil, f)
    contentTop:SetSize(560, 32)
    contentTop:SetPoint("TOPLEFT", sidebar, "TOPRIGHT", 12, 0)

    local pageTitle = contentTop:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    pageTitle:SetPoint("LEFT", contentTop, "LEFT", 2, 0)
    pageTitle:SetTextColor(1.0, 0.86, 0.32, 1)
    pageTitle:SetText("附魔报价详情")
    UI.pageTitle = pageTitle

    -- 右上角“全部喊话记录”切换胶囊
    local historyBtn = CreateFrame("Button", nil, contentTop, BACKDROP_TEMPLATE)
    historyBtn:SetSize(134, 24)
    historyBtn:SetPoint("RIGHT", contentTop, "RIGHT", -20, 0)
    historyBtn:SetBackdrop(BACKDROP_BLIZZ_TILE)
    local historyLabel = historyBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    historyLabel:SetPoint("CENTER")
    historyBtn.label = historyLabel
    historyBtn:SetScript("OnEnter", function(self)
        if not self.isActive then
            self:SetBackdropBorderColor(1.0, 0.82, 0.25, 0.95)
        end
    end)
    historyBtn:SetScript("OnLeave", function(self)
        if not self.isActive then
            self:SetBackdropBorderColor(0.55, 0.45, 0.25, 0.75)
        end
    end)
    historyBtn:SetScript("OnClick", function()
        if UI.viewMode == "HISTORY" then
            UI.viewMode = "ENCHANT"
        else
            UI.viewMode = "HISTORY"
        end
        UI.Refresh()
    end)
    UI.historyBtn = historyBtn

    -- 部位筛选卡片栏（两行或紧凑单行胶囊，这里 12 个短胶囊放进 560px，每行 6 个或单行 43px 宽）
    local slotCard = CreateBlizzCard(f, 560, 40)
    slotCard:SetPoint("TOPLEFT", contentTop, "BOTTOMLEFT", 0, -6)

    local xPos = 10
    for _, slot in ipairs(Data.Slots) do
        local btn = CreateFrame("Button", nil, slotCard, BACKDROP_TEMPLATE)
        btn:SetHeight(22)
        btn:SetBackdrop(BACKDROP_BLIZZ_TILE)
        btn.slotId = slot.id

        local txt = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        txt:SetPoint("CENTER")
        txt:SetText(slot.short)
        btn.text = txt

        local w = 41
        btn:SetWidth(w)
        btn:SetPoint("LEFT", slotCard, "LEFT", xPos, 0)
        xPos = xPos + w + 4

        btn:SetScript("OnEnter", function(self)
            if not self.isActive then
                self:SetBackdropBorderColor(1.0, 0.82, 0.25, 0.95)
            end
        end)
        btn:SetScript("OnLeave", function(self)
            if not self.isActive then
                self:SetBackdropBorderColor(0.55, 0.45, 0.25, 0.65)
            end
        end)
        btn:SetScript("OnClick", function()
            UI.selectedSlot = slot.id
            UI.Refresh()
        end)

        table.insert(UI.slotButtons, btn)
    end

    -- 右侧主报价卡片容器 (560 x 448)
    local rightPanel = CreateBlizzCard(f, 560, 448)
    rightPanel:SetPoint("TOPLEFT", slotCard, "BOTTOMLEFT", 0, -10)

    local detailIcon = rightPanel:CreateTexture(nil, "ARTWORK")
    detailIcon:SetSize(16, 16)
    detailIcon:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", 12, -10)
    detailIcon:SetTexture("Interface\\Icons\\INV_Scroll_03")
    detailIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local detailHeader = rightPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    detailHeader:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", 34, -11)
    detailHeader:SetTextColor(1.0, 0.82, 0.0, 1)
    UI.detailHeaderText = detailHeader

    local detailDesc = rightPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    detailDesc:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", 12, -31)
    detailDesc:SetPoint("TOPRIGHT", rightPanel, "TOPRIGHT", -12, -31)
    detailDesc:SetJustifyH("LEFT")
    detailDesc:SetTextColor(0.74, 0.69, 0.60, 1)
    UI.detailDesc = detailDesc

    local sep2 = rightPanel:CreateTexture(nil, "ARTWORK")
    sep2:SetHeight(1)
    sep2:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", 10, -49)
    sep2:SetPoint("TOPRIGHT", rightPanel, "TOPRIGHT", -10, -49)
    sep2:SetColorTexture(0.75, 0.60, 0.28, 0.32)

    local rightScroll = CreateFrame("ScrollFrame", "EnchantFilterRightScroll", rightPanel, "UIPanelScrollFrameTemplate")
    rightScroll:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", 10, -56)
    rightScroll:SetPoint("BOTTOMRIGHT", rightPanel, "BOTTOMRIGHT", -28, 10)

    local rightContent = CreateFrame("Frame", nil, rightScroll)
    rightContent:SetSize(510, 1)
    rightScroll:SetScrollChild(rightContent)

    local emptyText = rightPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    emptyText:SetPoint("CENTER", rightScroll, "CENTER", 0, 16)
    emptyText:SetWidth(420)
    emptyText:SetJustifyH("CENTER")
    emptyText:SetTextColor(0.68, 0.63, 0.54, 1)
    UI.emptyText = emptyText

    UI.rightScroll = rightScroll
    UI.rightContent = rightContent
    UI.frame = f
end

function UI.Show()
    if not UI.frame then
        UI.Init()
    end
    UI.frame:Show()
    UI.frame:Raise()
    UI.Refresh()
end

function UI.Toggle()
    if not UI.frame then
        UI.Init()
    end
    if UI.frame:IsShown() then
        UI.frame:Hide()
    else
        UI.Show()
    end
end
