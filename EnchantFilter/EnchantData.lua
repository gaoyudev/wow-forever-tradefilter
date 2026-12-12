local ADDON_NAME, ns = ...

ns.Data = {}

-- 部位分类顺序与展示名
ns.Data.Slots = {
    { id = "ALL",       name = "全部",        short = "全部" },
    { id = "GENERAL",   name = "综合/全配方", short = "综合" },
    { id = "WEAPON",    name = "武器",        short = "武器" },
    { id = "NECK",      name = "项链",        short = "项链" },
    { id = "BRACER",    name = "护腕",        short = "护腕" },
    { id = "GLOVES",    name = "手套",        short = "手套" },
    { id = "CHEST",     name = "胸甲",        short = "胸甲" },
    { id = "CLOAK",     name = "披风",        short = "披风" },
    { id = "BOOTS",     name = "鞋子",        short = "鞋子" },
    { id = "SHIELD",    name = "盾牌/副手",   short = "盾副" },
    { id = "HEAD_LEGS", name = "头腿",        short = "头腿" },
    { id = "OTHER",     name = "戒指/代工",   short = "其他" },
}

ns.Data.SlotMap = {}
for _, slot in ipairs(ns.Data.Slots) do
    ns.Data.SlotMap[slot.id] = slot
end

-- 部位识别关键词（用于分段解析：例如“护腕（9力智耐防16法伤）”或“[附魔武器 - 十字军]”）
ns.Data.SlotHeaders = {
    { slot = "HEAD_LEGS", patterns = { "附魔头腿", "头腿", "头部", "腿部" } },
    { slot = "WEAPON",    patterns = { "附魔双手武器", "附魔单手武器", "附魔武器", "双手武器", "单手武器", "武器", "双手", "单手" } },
    { slot = "NECK",      patterns = { "附魔项链", "项链全系列", "项链全套", "项链" } },
    { slot = "BRACER",    patterns = { "附魔护腕", "护腕", "手腕" } },
    { slot = "GLOVES",    patterns = { "附魔手套", "手套", "手部", "手" } },
    { slot = "CHEST",     patterns = { "附魔胸甲", "胸甲", "衣服", "胸" } },
    { slot = "CLOAK",     patterns = { "附魔披风", "披风", "背部", "背" } },
    { slot = "BOOTS",     patterns = { "附魔靴子", "附魔鞋子", "靴子", "鞋子", "脚部", "鞋", "脚" } },
    { slot = "SHIELD",    patterns = { "附魔盾牌", "附魔副手", "盾牌", "副手", "盾" } },
    { slot = "OTHER",     patterns = { "附魔戒指", "戒指", "魔杖", "圣物" } },
}

-- 完整附魔目录（适配《魔兽世界：无限》WoW Forever 与经典全配方）
-- 字段说明：
--   id: 唯一ID
--   slot: 所属部位
--   name: 列表展示名称
--   desc: 效果简述
--   globalKeywords: 整条喊话任意位置出现即可匹配的无歧义关键词（支持小写英文/拼音缩写）
--   slotKeywords: 对应部位段落内出现即可匹配的关键词
--   isGeneral: 是否为该部位的“通用/全系列”兜底项
ns.Data.Enchants = {
    -- ================= 综合 / 全配方 =================
    {
        id = "general_all",
        slot = "GENERAL",
        name = "综合 - 全配方/满级附魔师",
        desc = "喊话声明“附魔齐全 / 全配方 / 300满级附魔”等综合服务",
        globalKeywords = { "附魔齐全", "全配方", "全附魔", "满级附魔", "300附魔", "300fm", "全fm", "全系附魔", "专业附魔" },
        slotKeywords = {},
        isGeneral = true,
    },

    -- ================= 武器 =================
    {
        id = "weapon_crusader",
        slot = "WEAPON",
        name = "武器 - 十字军",
        desc = "近战攻击几率恢复生命并+100力量",
        globalKeywords = { "十字军", "szj" },
        slotKeywords = { "十字军", "szj" },
    },
    {
        id = "weapon_sp65",
        slot = "WEAPON",
        name = "武器 - 65法伤",
        desc = "无限服高阶法术伤害武器附魔 (+65法伤)",
        globalKeywords = { "65法伤", "65法强", "65伤", "65fs" },
        slotKeywords = { "65法伤", "65法强", "65伤", "65fs", "65" },
    },
    {
        id = "weapon_sp55",
        slot = "WEAPON",
        name = "武器 - 55/30法伤 (法术能量)",
        desc = "法术伤害武器附魔 (+55/+30法伤 / 法术能量)",
        globalKeywords = { "55法伤", "55法强", "55fs", "30法伤", "30法强", "30fs", "法术能量" },
        slotKeywords = { "55法伤", "55法强", "55fs", "30法伤", "30法强", "30fs", "法术能量", "法伤", "法强", "fs" },
    },
    {
        id = "weapon_heal100",
        slot = "WEAPON",
        name = "武器 - 100/55治疗 (治疗能量)",
        desc = "治疗强度武器附魔 (+100/+55治疗)",
        globalKeywords = { "100治疗", "100奶", "100zl", "55治疗", "55zl", "治疗能量" },
        slotKeywords = { "100治疗", "100zl", "55治疗", "55zl", "治疗能量", "治疗", "zl" },
    },
    {
        id = "weapon_revelation",
        slot = "WEAPON",
        name = "武器 - 启示",
        desc = "无限服专属：非周期法术未暴击有几率使下次100%暴击",
        globalKeywords = { "启示" },
        slotKeywords = { "启示" },
    },
    {
        id = "weapon_restoration",
        slot = "WEAPON",
        name = "武器 - 恢复 (复苏)",
        desc = "无限服专属：攻击被招架/躲闪有几率回复5%最大生命",
        globalKeywords = { "恢复", "复苏" },
        slotKeywords = { "恢复", "复苏" },
    },
    {
        id = "weapon_insight",
        slot = "WEAPON",
        name = "武器 - 洞察 (洞悉)",
        desc = "无限服专属：施法有几率使精神提高100%，持续10秒",
        globalKeywords = { "洞察", "洞悉" },
        slotKeywords = { "洞察", "洞悉" },
    },
    {
        id = "weapon_fiery",
        slot = "WEAPON",
        name = "武器 - 灼热/烈焰",
        desc = "近战攻击几率附加40点火焰伤害",
        globalKeywords = { "灼热武器", "灼热", "烈焰", "zr" },
        slotKeywords = { "灼热武器", "灼热", "烈焰", "火焰", "zr" },
    },
    {
        id = "weapon_agi15",
        slot = "WEAPON",
        name = "武器 - 15敏捷",
        desc = "单手武器 +15敏捷",
        globalKeywords = { "单手15敏", "15敏" },
        slotKeywords = { "15敏", "15敏捷" },
    },
    {
        id = "weapon_agi25",
        slot = "WEAPON",
        name = "武器 - 25敏捷",
        desc = "双手武器 +25敏捷",
        globalKeywords = { "双手25敏", "25敏" },
        slotKeywords = { "25敏", "25敏捷" },
    },
    {
        id = "weapon_icy",
        slot = "WEAPON",
        name = "武器 - 冰寒",
        desc = "近战攻击几率减速目标并降低攻速",
        globalKeywords = { "冰寒" },
        slotKeywords = { "冰寒" },
    },
    {
        id = "weapon_winter",
        slot = "WEAPON",
        name = "武器 - 寒冬之力 (+7冰伤)",
        desc = "武器提高冰霜法术伤害 (+7冰伤)",
        globalKeywords = { "寒冬之力", "寒冬", "7冰伤" },
        slotKeywords = { "寒冬之力", "寒冬", "冰伤" },
    },
    {
        id = "weapon_lifesteal",
        slot = "WEAPON",
        name = "武器 - 吸血 (生命偷取)",
        desc = "近战攻击几率吸取目标生命值",
        globalKeywords = { "吸血", "生命偷取" },
        slotKeywords = { "吸血", "生命偷取", "偷取" },
    },
    {
        id = "weapon_dmg",
        slot = "WEAPON",
        name = "武器 - +5/+9伤害 (打击/猛击)",
        desc = "提高武器物理伤害 (+5单手 / +9双手)",
        globalKeywords = { "+5伤害", "5伤害", "+9伤害", "9伤害", "强效打击", "超强打击", "强效冲击", "超强冲击" },
        slotKeywords = { "+5伤害", "5伤害", "+9伤害", "9伤害", "伤害", "打击", "冲击", "猛击" },
    },
    {
        id = "weapon_int22",
        slot = "WEAPON",
        name = "武器 - 22智力",
        desc = "武器 +22智力 (强效智力)",
        globalKeywords = { "22智", "22智力" },
        slotKeywords = { "22智", "22智力", "强效智力", "智力" },
    },
    {
        id = "weapon_spi20",
        slot = "WEAPON",
        name = "武器 - 20精神",
        desc = "武器 +20精神 (强效精神)",
        globalKeywords = { "20精", "20精神" },
        slotKeywords = { "20精", "20精神", "强效精神", "精神" },
    },
    {
        id = "weapon_glow",
        slot = "WEAPON",
        name = "武器 - 发光/屠魔/邪恶",
        desc = "屠魔、屠兽、邪恶武器或外观发光附魔",
        globalKeywords = { "屠魔", "邪恶武器", "发光" },
        slotKeywords = { "屠魔", "邪恶", "发光", "屠兽", "元素杀手" },
    },
    {
        id = "weapon_general",
        slot = "WEAPON",
        name = "武器 - 通用/全系列",
        desc = "喊话中提及武器附魔或武器全系列",
        globalKeywords = {},
        slotKeywords = { "全系列", "全套" },
        isGeneral = true,
    },

    -- ================= 项链（无限服专属） =================
    {
        id = "neck_sp6",
        slot = "NECK",
        name = "项链 - +6法术强度",
        desc = "无限服专属：项链提高最多6点法术伤害",
        globalKeywords = { "6法伤", "6法强", "6fs" },
        slotKeywords = { "6法伤", "6法强", "6fs", "法术强度", "法伤", "法强", "fs" },
    },
    {
        id = "neck_heal11",
        slot = "NECK",
        name = "项链 - +11治疗强度",
        desc = "无限服专属：项链提高最多11点治疗效果",
        globalKeywords = { "11治疗", "11zl" },
        slotKeywords = { "11治疗", "11zl", "治疗强度", "治疗", "zl" },
    },
    {
        id = "neck_str5",
        slot = "NECK",
        name = "项链 - +5力量",
        desc = "无限服专属：项链 +5力量",
        globalKeywords = {},
        slotKeywords = { "5力", "5力量", "力量", "力" },
    },
    {
        id = "neck_agi5",
        slot = "NECK",
        name = "项链 - +5敏捷",
        desc = "无限服专属：项链 +5敏捷",
        globalKeywords = {},
        slotKeywords = { "5敏", "5敏捷", "敏捷", "敏" },
    },
    {
        id = "neck_def5",
        slot = "NECK",
        name = "项链 - +5防御 (偏斜)",
        desc = "无限服专属：项链 +5防御技能",
        globalKeywords = { "5防" },
        slotKeywords = { "5防", "5防御", "偏斜", "防御", "防" },
    },
    {
        id = "neck_general",
        slot = "NECK",
        name = "项链 - 全系列/通用",
        desc = "喊话中提及项链全系列或项链附魔",
        globalKeywords = { "项链全系列", "项链全套", "全项链" },
        slotKeywords = { "全系列", "全套", "全" },
        isGeneral = true,
    },

    -- ================= 护腕 =================
    {
        id = "bracer_sp16",
        slot = "BRACER",
        name = "护腕 - +16法术伤害",
        desc = "护腕提高法术伤害 (+16法伤)",
        globalKeywords = { "16法伤", "16法强", "16fs" },
        slotKeywords = { "16法伤", "16法强", "16fs", "法伤", "法强", "fs" },
    },
    {
        id = "bracer_heal24",
        slot = "BRACER",
        name = "护腕 - +24治疗",
        desc = "护腕提高治疗效果 (+24治疗)",
        globalKeywords = { "24治疗", "24zl" },
        slotKeywords = { "24治疗", "24zl", "治疗能量", "治疗", "zl" },
    },
    {
        id = "bracer_str9",
        slot = "BRACER",
        name = "护腕 - +9/+7力量 (超强力量)",
        desc = "护腕 +9力量 / +7力量",
        globalKeywords = { "9力", "超强力量" },
        slotKeywords = { "9力", "7力", "超强力量", "力量", "力" },
    },
    {
        id = "bracer_agi9",
        slot = "BRACER",
        name = "护腕 - +9敏捷",
        desc = "护腕 +9敏捷",
        globalKeywords = { "9敏" },
        slotKeywords = { "9敏", "9敏捷", "敏捷", "敏" },
    },
    {
        id = "bracer_sta9",
        slot = "BRACER",
        name = "护腕 - +9/+7耐力 (超强耐力)",
        desc = "护腕 +9耐力 / +7耐力 / 过渡耐力",
        globalKeywords = { "9耐", "超强耐力" },
        slotKeywords = { "9耐", "7耐", "5耐", "超强耐力", "耐力", "耐" },
    },
    {
        id = "bracer_int9",
        slot = "BRACER",
        name = "护腕 - +9/+7智力 (强效智力)",
        desc = "护腕 +9/+7智力 / 过渡智力",
        globalKeywords = { "9智", "7智" },
        slotKeywords = { "9智", "7智", "5智", "强效智力", "智力", "智" },
    },
    {
        id = "bracer_spi9",
        slot = "BRACER",
        name = "护腕 - +9精神 (超强精神)",
        desc = "护腕 +9精神",
        globalKeywords = { "9精", "超强精神" },
        slotKeywords = { "9精", "9精神", "超强精神", "精神", "精" },
    },
    {
        id = "bracer_def9",
        slot = "BRACER",
        name = "护腕 - +9防御",
        desc = "护腕 +9防御技能",
        globalKeywords = { "9防" },
        slotKeywords = { "9防", "防御", "防" },
    },
    {
        id = "bracer_mp5",
        slot = "BRACER",
        name = "护腕 - 法力回复",
        desc = "护腕每5秒恢复4点法力值",
        globalKeywords = { "4回蓝", "法力回复" },
        slotKeywords = { "回蓝", "法力回复", "回魔" },
    },
    {
        id = "bracer_general",
        slot = "BRACER",
        name = "护腕 - 通用/全系列",
        desc = "喊话中提及护腕附魔",
        globalKeywords = {},
        slotKeywords = { "全系列", "全套" },
        isGeneral = true,
    },

    -- ================= 手套 =================
    {
        id = "gloves_str15",
        slot = "GLOVES",
        name = "手套 - +15/+7力量",
        desc = "手套 +15力量 / +7力量",
        globalKeywords = { "15力" },
        slotKeywords = { "15力", "7力", "力量", "力" },
    },
    {
        id = "gloves_agi10",
        slot = "GLOVES",
        name = "手套 - +10/+15/+7敏捷",
        desc = "手套 +10敏捷 / +15敏捷 / +7敏捷",
        globalKeywords = { "10敏" },
        slotKeywords = { "10敏", "15敏", "7敏", "强效敏捷", "敏捷", "敏" },
    },
    {
        id = "gloves_riding",
        slot = "GLOVES",
        name = "手套 - 骑乘速度",
        desc = "手套略微提高骑乘速度",
        globalKeywords = { "骑乘技能", "乘骑", "骑乘", "骑术" },
        slotKeywords = { "骑乘技能", "乘骑", "骑乘", "骑术", "坐骑" },
    },
    {
        id = "gloves_haste",
        slot = "GLOVES",
        name = "手套 - 攻击速度",
        desc = "手套 +1%攻击速度",
        globalKeywords = { "1%攻速", "1攻速" },
        slotKeywords = { "攻速", "急速", "极速" },
    },
    {
        id = "gloves_sp",
        slot = "GLOVES",
        name = "手套 - 法伤/治疗/威胁",
        desc = "暗影/火焰/冰霜能量、治疗能量或2%威胁",
        globalKeywords = { "暗影能量", "火焰能量", "冰霜能量", "2%威胁" },
        slotKeywords = { "暗影", "火焰", "冰霜", "治疗", "法伤", "威胁", "仇恨", "fs", "zl" },
    },
    {
        id = "gloves_general",
        slot = "GLOVES",
        name = "手套 - 通用/全系列",
        desc = "喊话中提及手套附魔",
        globalKeywords = {},
        slotKeywords = { "全系列", "全套" },
        isGeneral = true,
    },

    -- ================= 胸甲 =================
    {
        id = "chest_stats4",
        slot = "CHEST",
        name = "胸甲 - +4全属性 (强效属性)",
        desc = "胸甲所有属性 +4",
        globalKeywords = { "4属性", "四属性", "强效属性" },
        slotKeywords = { "4属性", "四属性", "强效属性", "全属性", "属性" },
    },
    {
        id = "chest_stats3",
        slot = "CHEST",
        name = "胸甲 - +3全属性",
        desc = "胸甲所有属性 +3",
        globalKeywords = { "3属性", "三属性" },
        slotKeywords = { "3属性", "三属性" },
    },
    {
        id = "chest_sta10",
        slot = "CHEST",
        name = "胸甲 - +10耐力 / +100生命",
        desc = "胸甲 +10耐力（无限服耐力版）或+100生命值",
        globalKeywords = { "100血", "100生命", "极效生命" },
        slotKeywords = { "10耐", "8耐", "5耐", "耐力", "耐", "100血", "100生命", "生命" },
    },
    {
        id = "chest_int10",
        slot = "CHEST",
        name = "胸甲 - +10智力 / +100法力",
        desc = "胸甲 +10智力（无限服智力版）或+100法力值",
        globalKeywords = { "100蓝", "100法力", "极效法力" },
        slotKeywords = { "10智", "8智", "5智", "智力", "智", "100蓝", "100法力", "法力" },
    },
    {
        id = "chest_general",
        slot = "CHEST",
        name = "胸甲 - 通用/全系列",
        desc = "喊话中提及胸甲/衣服附魔",
        globalKeywords = {},
        slotKeywords = { "全系列", "全套" },
        isGeneral = true,
    },

    -- ================= 披风 =================
    {
        id = "cloak_agi5",
        slot = "CLOAK",
        name = "披风 - +5/+3敏捷",
        desc = "披风 +5敏捷 / +3敏捷",
        globalKeywords = { "披风5敏", "披风3敏" },
        slotKeywords = { "5敏", "3敏", "强效敏捷", "敏捷", "敏" },
    },
    {
        id = "cloak_res5",
        slot = "CLOAK",
        name = "披风 - 全抗/单抗 (强效抗性)",
        desc = "披风 +5所有抗性 或 +15火抗/自然抗/暗抗",
        globalKeywords = { "5全抗", "全抗", "强效抗性", "15火抗", "15自然抗", "15暗抗" },
        slotKeywords = { "5抗", "全抗", "强效抗性", "抗性", "火抗", "自然抗", "暗抗", "冰抗", "抗" },
    },
    {
        id = "cloak_dodge",
        slot = "CLOAK",
        name = "披风 - +1%躲闪",
        desc = "披风 +1%躲闪几率",
        globalKeywords = { "1%躲闪", "躲闪" },
        slotKeywords = { "躲闪", "闪避" },
    },
    {
        id = "cloak_subtlety",
        slot = "CLOAK",
        name = "披风 - 狡诈 (-2%威胁)",
        desc = "披风降低2%威胁值",
        globalKeywords = { "狡诈" },
        slotKeywords = { "狡诈", "减仇恨", "仇恨", "威胁" },
    },
    {
        id = "cloak_armor",
        slot = "CLOAK",
        name = "披风 - +70/+60护甲 (强效防御)",
        desc = "披风 +70/+60护甲",
        globalKeywords = { "70甲", "70护甲", "60甲", "60护甲", "强效防御" },
        slotKeywords = { "70甲", "60甲", "强效防御", "护甲", "防御", "甲" },
    },
    {
        id = "cloak_general",
        slot = "CLOAK",
        name = "披风 - 通用/全系列",
        desc = "喊话中提及披风附魔",
        globalKeywords = {},
        slotKeywords = { "全系列", "全套" },
        isGeneral = true,
    },

    -- ================= 鞋子 =================
    {
        id = "boots_speed",
        slot = "BOOTS",
        name = "鞋子 - 移动速度 (8%移速)",
        desc = "靴子略微提高移动速度 (+8%移速 / 初级速度)",
        globalKeywords = { "8%移速", "移速", "移动速度", "初级速度", "ys" },
        slotKeywords = { "8%移速", "移速", "移动速度", "初级速度", "速度", "ys" },
    },
    {
        id = "boots_agi7",
        slot = "BOOTS",
        name = "鞋子 - +7/+5敏捷",
        desc = "靴子 +7敏捷 / +5敏捷",
        globalKeywords = { "7敏" },
        slotKeywords = { "7敏", "5敏", "强效敏捷", "敏捷", "敏" },
    },
    {
        id = "boots_sta7",
        slot = "BOOTS",
        name = "鞋子 - +7/+5耐力",
        desc = "靴子 +7耐力 / +5耐力",
        globalKeywords = { "7耐" },
        slotKeywords = { "7耐", "5耐", "强效耐力", "耐力", "耐" },
    },
    {
        id = "boots_spi5",
        slot = "BOOTS",
        name = "鞋子 - +5精神",
        desc = "靴子 +5精神",
        globalKeywords = {},
        slotKeywords = { "5精", "精神", "精" },
    },
    {
        id = "boots_general",
        slot = "BOOTS",
        name = "鞋子 - 通用/全系列",
        desc = "喊话中提及鞋子/靴子附魔",
        globalKeywords = {},
        slotKeywords = { "全系列", "全套" },
        isGeneral = true,
    },

    -- ================= 盾牌 / 副手 =================
    {
        id = "offhand_int_spi",
        slot = "SHIELD",
        name = "副手 - +6智力+5精神",
        desc = "无限服专属：副手物品 +6智力 +5精神",
        globalKeywords = { "6智5精", "副手6智" },
        slotKeywords = { "6智5精", "6智", "5精", "智力", "智精" },
    },
    {
        id = "offhand_sp",
        slot = "SHIELD",
        name = "副手 - 法伤/治疗",
        desc = "无限服专属：副手法术伤害/治疗效果附魔",
        globalKeywords = { "副手法伤", "副手治疗" },
        slotKeywords = { "法伤", "法强", "治疗", "fs", "zl" },
    },
    {
        id = "shield_sta7",
        slot = "SHIELD",
        name = "盾牌 - +7耐力",
        desc = "盾牌 +7耐力",
        globalKeywords = { "盾7耐", "盾牌7耐" },
        slotKeywords = { "7耐", "耐力", "耐" },
    },
    {
        id = "shield_spi7",
        slot = "SHIELD",
        name = "盾牌 - +7精神",
        desc = "盾牌 +7精神",
        globalKeywords = { "盾7精", "盾牌7精" },
        slotKeywords = { "7精", "精神", "精" },
    },
    {
        id = "shield_block",
        slot = "SHIELD",
        name = "盾牌 - 格挡/护甲",
        desc = "盾牌 +2%格挡或护甲",
        globalKeywords = { "2%格挡" },
        slotKeywords = { "格挡", "护甲" },
    },
    {
        id = "shield_general",
        slot = "SHIELD",
        name = "盾牌/副手 - 通用/全系列",
        desc = "喊话中提及盾牌或副手附魔",
        globalKeywords = { "副手附魔", "副手" },
        slotKeywords = { "盾牌", "副手", "盾", "全系列", "全套" },
        isGeneral = true,
    },

    -- ================= 头腿秘药 =================
    {
        id = "hl_stats8",
        slot = "HEAD_LEGS",
        name = "头腿 - +8属性 (秘药)",
        desc = "头/腿永久附魔 +8属性",
        globalKeywords = { "8属性", "八属性", "头腿8属性" },
        slotKeywords = { "8属性", "八属性", "属性" },
    },
    {
        id = "hl_hp150",
        slot = "HEAD_LEGS",
        name = "头腿 - +150/+100血 (生命)",
        desc = "头/腿永久附魔 +150/+100生命值",
        globalKeywords = { "150血", "150生命" },
        slotKeywords = { "150血", "150生命", "100血", "血", "生命" },
    },
    {
        id = "hl_mp150",
        slot = "HEAD_LEGS",
        name = "头腿 - +150法力",
        desc = "头/腿永久附魔 +150法力值",
        globalKeywords = { "150蓝", "150法力" },
        slotKeywords = { "150蓝", "150法力", "法力", "蓝" },
    },
    {
        id = "hl_zg",
        slot = "HEAD_LEGS",
        name = "头腿 - 祖格/职业附魔",
        desc = "祖尔格拉布职业专属头腿附魔",
        globalKeywords = { "祖格附魔", "zg附魔", "职业附魔" },
        slotKeywords = { "祖格", "zg", "职业" },
    },
    {
        id = "hl_general",
        slot = "HEAD_LEGS",
        name = "头腿 - 通用/全系列",
        desc = "喊话中提及头腿秘药或职业附魔",
        globalKeywords = { "头腿" },
        slotKeywords = { "全系列", "全套" },
        isGeneral = true,
    },

    -- ================= 戒指 / 附魔代工 =================
    {
        id = "ring_general",
        slot = "OTHER",
        name = "戒指 - 附魔",
        desc = "喊话中提及戒指附魔",
        globalKeywords = { "戒指附魔", "附魔戒指" },
        slotKeywords = { "法伤", "治疗", "属性", "力量", "敏捷", "耐力", "全系列", "戒指" },
        isGeneral = true,
    },
    {
        id = "craft_wand_relic",
        slot = "OTHER",
        name = "代工 - 魔杖/圣物/附魔装备",
        desc = "无限服附魔专业制作魔杖、圣物、图腾、圣契、神像等",
        globalKeywords = { "魔杖代工", "代工魔杖", "附魔魔杖", "附魔圣物" },
        slotKeywords = { "魔杖", "圣物", "图腾", "圣契", "神像" },
    },
}

ns.Data.EnchantById = {}
ns.Data.EnchantsBySlot = {}
for _, ench in ipairs(ns.Data.Enchants) do
    ns.Data.EnchantById[ench.id] = ench
    if not ns.Data.EnchantsBySlot[ench.slot] then
        ns.Data.EnchantsBySlot[ench.slot] = {}
    end
    table.insert(ns.Data.EnchantsBySlot[ench.slot], ench)
end

-- 附魔广告正向关键词（均小写，匹配时统一转小写）
ns.Data.AdKeywords = {
    "附魔", "代附", "附魔师", "全附魔", "附魔齐全", "全配方",
    "满级附魔", "300附魔", "300fm", "全fm", "代fm", "专业fm",
    "包材料", "自备材料", "手工费", "手工", "代工", "秒回",
    "良心价", "白菜价", "免费送吃喝", "送吃喝", "私聊", "密我", "mmm",
    "银行门口", "暴风银行", "奥格银行", "铁炉堡银行",
}

-- 仅凭“全配方/满级附魔”即可归为综合附魔广告的强泛广告词
ns.Data.PanAdKeywords = {
    "附魔齐全", "全配方", "全附魔", "满级附魔", "300附魔",
    "300fm", "全fm", "专业附魔", "全系附魔", "代附魔", "代fm",
}

-- 求购/询问类负向关键词（单条短消息含这些词时避免误杀普通求附魔玩家）
ns.Data.BuyerKeywords = {
    "求附魔", "求个附魔", "找附魔", "找个附魔", "有附魔师吗",
    "有附魔吗", "谁会附魔", "求代附", "求一位附魔", "哪位附魔",
    "收附魔", "请问附魔", "求fm", "找fm", "有fm吗", "谁会fm",
}
