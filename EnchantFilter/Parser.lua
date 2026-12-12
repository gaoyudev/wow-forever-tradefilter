local ADDON_NAME, ns = ...

ns.Parser = {}
local Parser = ns.Parser
local Data = ns.Data

-- 清理魔兽世界聊天的颜色码、超链接壳、团队标记
function Parser.CleanMessage(raw)
    if not raw or type(raw) ~= "string" then
        return ""
    end
    local s = raw
    -- 提取超链接显示文本 |H...|h[名称]|h -> [名称]
    s = s:gsub("|H.-|h(.-)|h", "%1")
    -- 移除颜色代码
    s = s:gsub("|c%x%x%x%x%x%x%x%x", "")
    s = s:gsub("|r", "")
    -- 移除团队标记 {rt1} {star} {星星} 等
    s = s:gsub("{.-}", " ")
    -- 规范化连写如 "3/4属性" -> "3属性/4属性"
    s = s:gsub("3/4属性", "3属性/4属性")
    return s
end

-- 普通子串查找（若关键词为纯ASCII字母缩写，如 szj/zr/fs/zl/ys/fm，则检查左右非英文字母边界）
local function FindKeyword(haystackLower, needleLower, init)
    if not needleLower or needleLower == "" then
        return nil
    end
    local isAsciiWord = needleLower:match("^[a-z]+$") ~= nil
    local pos = init or 1
    while true do
        local s, e = haystackLower:find(needleLower, pos, true)
        if not s then
            return nil
        end
        if not isAsciiWord then
            return s, e
        end
        local prevChar = s > 1 and haystackLower:sub(s - 1, s - 1) or ""
        local nextChar = e < #haystackLower and haystackLower:sub(e + 1, e + 1) or ""
        local prevIsAlpha = prevChar:match("^[a-z]$") ~= nil
        local nextIsAlpha = nextChar:match("^[a-z]$") ~= nil
        if not prevIsAlpha and not nextIsAlpha then
            return s, e
        end
        pos = e + 1
    end
end

-- 紧跟数字后若出现这些属性词，则该数字是下一个附魔的属性数值而非金币报价
local STAT_SUFFIXES = {
    "敏", "力", "耐", "智", "精", "防", "抗",
    "法", "伤", "治", "奶", "血", "蓝", "属",
    "移", "攻", "冰", "火", "暗", "自", "甲",
    "%", "级", "点", "秒", "人", "fs", "zl", "ys",
}

local function StartsWithStatSuffix(str)
    for _, suf in ipairs(STAT_SUFFIXES) do
        if str:sub(1, #suf) == suf then
            return true
        end
    end
    return false
end

-- 在关键词前后提取单项报价：
--   支持后置带单位：十字军120G / 十字军100-120G / 65法伤:180金 / 灼热=35g
--   支持前置带单位：120G十字军 / 100-120G附十字军 / 80金出65法伤
--   支持后置无单位：十字军120 / 灼热 35（严格排除紧跟属性词的数字如“十字军55法伤”）
local function ExtractPriceNear(textLower, startPos, endPos)
    -- 1. 后置范围价或单价（带 g / 金 / 银）
    local after = textLower:sub(endPos + 1, endPos + 24)
    local r1, r2, unit = after:match("^[%s=:：%-]*(%d+%.?%d*)%s*[%-%~至到]%s*(%d+%.?%d*)%s*([g金])")
    if r1 and r2 and unit then
        return r1 .. "-" .. r2 .. "G"
    end
    local num, u = after:match("^[%s=:：%-]*(%d+%.?%d*)%s*([g金])")
    if num and u then
        return num .. "G"
    end
    local silver = after:match("^[%s=:：%-]*(%d+%.?%d*)%s*银")
    if silver then
        return silver .. "银"
    end

    -- 2. 前置范围价或单价（如 "120G十字军"、"100-120G附十字军"、"80金出65法伤"）
    local beforeStart = math.max(1, startPos - 22)
    local before = textLower:sub(beforeStart, startPos - 1)
    local pr1, pr2, pu = before:match("(%d+%.?%d*)%s*[%-%~至到]%s*(%d+%.?%d*)%s*([g金])%s*[附出卖=:：%-]*%s*$")
    if pr1 and pr2 and pu then
        return pr1 .. "-" .. pr2 .. "G"
    end
    local pnum, pu2 = before:match("(%d+%.?%d*)%s*([g金])%s*[附出卖=:：%-]*%s*$")
    if pnum and pu2 then
        return pnum .. "G"
    end

    -- 3. 后置无单位纯数字报价（例如 "十字军120 / 灼热35"）
    local bareNum, restStart = after:match("^[%s=:：%-]*(%d+)()")
    if bareNum then
        local val = tonumber(bareNum)
        if val and val >= 5 and val <= 9999 then
            local rest = after:sub(restStart):gsub("^%s+", "")
            if rest == "" or not StartsWithStatSuffix(rest) then
                -- 确保数字后面紧跟分隔符或结尾，避免截断小数或复合词
                local ch = after:sub(restStart, restStart)
                if ch == "" or ch:match("^[%s/,;%)%]%}%|]") or after:sub(restStart, restStart + 2) == "，"
                    or after:sub(restStart, restStart + 2) == "。"
                    or after:sub(restStart, restStart + 2) == "）"
                    or after:sub(restStart, restStart + 2) == "】"
                    or after:sub(restStart, restStart + 2) == "、" then
                    return bareNum .. "G"
                end
            end
        end
    end

    return nil
end

-- 提取整条喊话中的通用价格/服务标签
local function ExtractGeneralTags(textLower)
    local tags = {}
    local seen = {}
    local function addTag(t)
        if t and t ~= "" and not seen[t] then
            seen[t] = true
            table.insert(tags, t)
        end
    end

    -- 手工费 / 代工费
    local feeNum = textLower:match("手工费?[%s=:：]*(%d+%.?%d*)%s*[g金]?")
    if feeNum then
        addTag("手工" .. feeNum .. "G")
    end
    local craftNum = textLower:match("代工费?[%s=:：]*(%d+%.?%d*)%s*[g金]?")
    if craftNum then
        addTag("代工" .. craftNum .. "G")
    end

    local serviceKeywords = {
        { kw = "包材料",     label = "包材料" },
        { kw = "自备材料",   label = "自备材料" },
        { kw = "免费送吃喝", label = "送吃喝" },
        { kw = "送吃喝",     label = "送吃喝" },
        { kw = "免费",       label = "免费" },
        { kw = "良心价",     label = "良心价" },
        { kw = "白菜价",     label = "白菜价" },
        { kw = "秒回",       label = "人在秒回" },
        { kw = "全配方",     label = "全配方" },
        { kw = "附魔齐全",   label = "附魔齐全" },
        { kw = "全系列",     label = "全系列" },
    }
    for _, item in ipairs(serviceKeywords) do
        if FindKeyword(textLower, item.kw) then
            addTag(item.label)
            if #tags >= 3 then
                break
            end
        end
    end

    return table.concat(tags, " · ")
end

-- 将所有部位标题按最长优先扫描出来，避免短词误匹配
local function FindSlotHeaders(textLower)
    local flat = {}
    for _, entry in ipairs(Data.SlotHeaders) do
        for _, pat in ipairs(entry.patterns) do
            table.insert(flat, { slot = entry.slot, pat = pat:lower(), len = #pat })
        end
    end
    table.sort(flat, function(a, b)
        return a.len > b.len
    end)

    local occupied = {}
    local matches = {}

    local function isOccupied(s, e)
        for i = s, e do
            if occupied[i] then
                return true
            end
        end
        return false
    end

    local function markOccupied(s, e)
        for i = s, e do
            occupied[i] = true
        end
    end

    local excludedContext = {
        ["手"] = { "手工", "顺手", "出手", "上手", "新手", "老手", "高手", "打手" },
        ["脚"] = { "脚步" },
        ["背"] = { "背包", "背景" },
    }

    for _, item in ipairs(flat) do
        local pos = 1
        while true do
            local s, e = FindKeyword(textLower, item.pat, pos)
            if not s then
                break
            end
            local skip = false
            if isOccupied(s, e) then
                skip = true
            elseif excludedContext[item.pat] then
                local ctx = textLower:sub(math.max(1, s - 6), math.min(#textLower, e + 6))
                for _, bad in ipairs(excludedContext[item.pat]) do
                    if ctx:find(bad, 1, true) then
                        skip = true
                        break
                    end
                end
            end
            if not skip then
                markOccupied(s, e)
                table.insert(matches, {
                    slot = item.slot,
                    pat = item.pat,
                    startPos = s,
                    endPos = e,
                })
            end
            pos = e + 1
        end
    end

    table.sort(matches, function(a, b)
        return a.startPos < b.startPos
    end)

    return matches
end

-- 截断部位段落末尾的宣传语
local function TrimSegmentTail(segLower)
    local cutPhrases = {
        "想附魔", "直接私聊", "保证良心", "附魔免费", "人在秒回",
        "人在", "秒回", "需要", "私聊", "密我", "mmm",
        "银行门口", "暴风银行", "奥格银行", "铁炉堡银行",
    }
    local bestCut = #segLower
    for _, phrase in ipairs(cutPhrases) do
        local s = FindKeyword(segLower, phrase)
        if s and s - 1 < bestCut then
            bestCut = s - 1
        end
    end
    segLower = segLower:sub(1, bestCut)

    -- 如果段首是成对括号，优先提取括号内部内容
    local openPairs = {
        { "（", "）" },
        { "%(", "%)" },
        { "【", "】" },
        { "%[", "%]" },
    }
    local trimmed = segLower:gsub("^%s+", "")
    for _, pair in ipairs(openPairs) do
        local inner = trimmed:match("^" .. pair[1] .. "(.-)" .. pair[2])
        if inner then
            return inner
        end
    end

    -- 句末标点截断
    local sEnd = segLower:find("。", 1, true) or segLower:find("！", 1, true) or segLower:find("!", 1, true)
    if sEnd then
        segLower = segLower:sub(1, sEnd - 1)
    end
    return segLower
end

-- 构建部位段落列表
local function BuildSlotSegments(textLower, headers)
    local segments = {}
    for i, h in ipairs(headers) do
        local nextStart = headers[i + 1] and (headers[i + 1].startPos - 1) or #textLower
        local rawSeg = textLower:sub(h.endPos + 1, nextStart)
        local cleanSeg = TrimSegmentTail(rawSeg)
        table.insert(segments, {
            slot = h.slot,
            header = h.pat,
            startPos = h.startPos,
            endPos = nextStart,
            contentStart = h.endPos + 1,
            rawContent = rawSeg,
            content = cleanSeg,
        })
    end
    return segments
end

local function GetSegmentAt(segments, pos)
    for _, seg in ipairs(segments) do
        if pos >= seg.startPos and pos <= seg.endPos then
            return seg
        end
    end
    return nil
end

-- 合并两个逗号/点分隔标签字符串并去重
function Parser.MergeTags(tagsA, tagsB)
    if not tagsA or tagsA == "" then
        return tagsB or ""
    end
    if not tagsB or tagsB == "" then
        return tagsA
    end
    local seen = {}
    local out = {}
    local function addFrom(str)
        for part in str:gmatch("[^·]+") do
            local trimmed = part:gsub("^%s+", ""):gsub("%s+$", "")
            if trimmed ~= "" and not seen[trimmed] then
                seen[trimmed] = true
                table.insert(out, trimmed)
            end
        end
    end
    addFrom(tagsA)
    addFrom(tagsB)
    return table.concat(out, " · ")
end

-- 主解析函数：判断是否为附魔广告，并返回匹配的附魔表与报价信息
-- 返回 nil 表示不是附魔广告
function Parser.Parse(rawMessage)
    local clean = Parser.CleanMessage(rawMessage)
    if clean == "" or #clean < 6 then
        return nil
    end

    local cleanLower = clean:lower()
    local headers = FindSlotHeaders(cleanLower)
    local segments = BuildSlotSegments(cleanLower, headers)

    local matched = {}       -- [enchantId] = { id, keyword, price }
    local matchedCount = 0
    local specificCount = 0

    local function recordMatch(ench, keywordDisplay, price)
        if not matched[ench.id] then
            matched[ench.id] = {
                id = ench.id,
                keyword = keywordDisplay or ench.name,
                price = price,
            }
            matchedCount = matchedCount + 1
            if not ench.isGeneral then
                specificCount = specificCount + 1
            end
        elseif price and not matched[ench.id].price then
            matched[ench.id].price = price
        end
    end

    -- 1. 部位段落精准匹配
    for _, seg in ipairs(segments) do
        local slotEnchants = Data.EnchantsBySlot[seg.slot]
        if slotEnchants then
            local foundSpecificInSeg = false
            for _, ench in ipairs(slotEnchants) do
                if not ench.isGeneral and ench.slotKeywords then
                    for _, kw in ipairs(ench.slotKeywords) do
                        local s, e = FindKeyword(seg.content, kw)
                        if s then
                            local price = ExtractPriceNear(seg.content, s, e)
                            -- 尽量还原原文大小写关键词用于高亮
                            local origS, origE = FindKeyword(cleanLower, kw, seg.startPos)
                            local displayKw = (origS and origE and origS <= seg.endPos)
                                and clean:sub(origS, origE)
                                or kw
                            recordMatch(ench, displayKw, price)
                            foundSpecificInSeg = true
                            break
                        end
                    end
                end
            end

            -- 若该部位只提及部位名（如“胸甲，护腕，披风，项链，盾牌”）或带“全系列/全套”，归入通用项
            if not foundSpecificInSeg
                or FindKeyword(seg.header, "全系列")
                or FindKeyword(seg.header, "全套")
                or FindKeyword(seg.content, "全系列")
                or FindKeyword(seg.content, "全套")
            then
                for _, ench in ipairs(slotEnchants) do
                    if ench.isGeneral then
                        local origHeader = clean:sub(seg.startPos, seg.startPos + #seg.header - 1)
                        recordMatch(ench, origHeader, nil)
                        break
                    end
                end
            end
        end
    end

    -- 2. 全局独特关键词匹配
    for _, ench in ipairs(Data.Enchants) do
        if ench.globalKeywords and #ench.globalKeywords > 0 then
            for _, kw in ipairs(ench.globalKeywords) do
                local s, e = FindKeyword(cleanLower, kw)
                if s then
                    local seg = GetSegmentAt(segments, s)
                    local conflict = false
                    if kw == "15敏" and seg and seg.slot == "GLOVES" and ench.slot == "WEAPON" then
                        conflict = true
                    end
                    if not conflict then
                        local price = ExtractPriceNear(cleanLower, s, e)
                        local displayKw = clean:sub(s, e)
                        recordMatch(ench, displayKw, price)
                        break
                    end
                end
            end
        end
    end

    -- 3. 判定是否为附魔广告（含泛附魔广告识别 + 求购保护）
    local hasAdKeyword = false
    for _, kw in ipairs(Data.AdKeywords) do
        if FindKeyword(cleanLower, kw) then
            hasAdKeyword = true
            break
        end
    end

    local hasPanAdKeyword = false
    for _, kw in ipairs(Data.PanAdKeywords) do
        if FindKeyword(cleanLower, kw) then
            hasPanAdKeyword = true
            break
        end
    end

    local hasEnchantWord = FindKeyword(cleanLower, "附魔") ~= nil
        or FindKeyword(cleanLower, "代附") ~= nil
        or FindKeyword(cleanLower, "fm") ~= nil

    local hasServiceWord = FindKeyword(cleanLower, "手工") ~= nil
        or FindKeyword(cleanLower, "代工") ~= nil
        or FindKeyword(cleanLower, "包材料") ~= nil
        or FindKeyword(cleanLower, "自备材料") ~= nil
        or FindKeyword(cleanLower, "秒回") ~= nil
        or FindKeyword(cleanLower, "良心价") ~= nil
        or FindKeyword(cleanLower, "送吃喝") ~= nil

    local hasBuyerKeyword = false
    for _, kw in ipairs(Data.BuyerKeywords) do
        if FindKeyword(cleanLower, kw) then
            hasBuyerKeyword = true
            break
        end
    end

    local isAd = false
    if specificCount >= 2 or matchedCount >= 3 then
        isAd = true
    elseif hasPanAdKeyword and not hasBuyerKeyword then
        isAd = true
    elseif hasEnchantWord and (matchedCount >= 1 or hasServiceWord) and not hasBuyerKeyword then
        isAd = true
    elseif specificCount >= 1 and hasAdKeyword and not hasBuyerKeyword then
        isAd = true
    end

    if not isAd then
        return nil
    end

    -- 如果是泛附魔广告且尚未归入 general_all，自动归入“综合 - 全配方/满级附魔师”
    if matchedCount == 0 or hasPanAdKeyword then
        local generalEnch = Data.EnchantById["general_all"]
        if generalEnch and not matched["general_all"] then
            recordMatch(generalEnch, "附魔", nil)
        end
    end

    local generalTags = ExtractGeneralTags(cleanLower)
    return {
        cleanMessage = clean,
        matches = matched,
        matchCount = matchedCount,
        generalTags = generalTags,
    }
end
