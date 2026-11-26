-- easyButtonAuraByCDM.lua
-- Easy Button Aura by CDM
--
-- 把暴雪冷却管理器（Cooldown Manager，下称 CDM）里【已启用】的增益光环，手动绑定到
-- 暴雪原生动作条按钮上：在按钮上显示该光环的剩余时间与层数，可选「发光 / 反发光」提醒。
--
-- 本文件负责：命名空间 / 本地化 / 样式常量 / CDM 增益扫描 / 动作条按钮解析 / 绑定存档 / 事件驱动。
-- 渲染见 AuraDisplay.lua，设置界面见 Options.lua。
--
-- 与上游 ActionbarEnhanced/Manual.lua 的关键差异（2026-10-08 用户指定）：
--   · 绝不隐藏 / 移动 CDM 的原有显示。CDM 只被【只读】使用（取已启用增益列表 +
--     判断光环当前是否激活）；按钮上的倒计时 / 层数改用暴雪 12.1 的 AuraContainer 自绘，
--     不再 reparent CDM 已渲染对象，也不再把 CDM 图标移出屏幕。
--   · 发光用内嵌的 LibCustomGlow-1.0（Proc Glow）；本地化仍为自维护纯 Lua 表。
--     库文件内嵌在本插件 Libs/ 下（LibStub + LibCustomGlow-1.0），.toc 先于本文件加载。
--   · 设置界面 = 暴雪插件设置里的占位页（提示 + 按钮）+ 自有独立配置窗口（/babc 打开）；
--     战斗中配置窗口自动隐藏、战斗结束恢复。
--   · 12.x secret 值红线：一律 issecretvalue 判定，不比较 secret 数值，外部数据 pcall 兜底。

EasyButtonAuraByCDM = EasyButtonAuraByCDM or {}
local B = EasyButtonAuraByCDM
B.ADDON_NAME = ...

-- 内嵌库：LibStub + LibCustomGlow-1.0（.toc 已先于本文件加载）
B.LCG = LibStub and LibStub("LibCustomGlow-1.0", true)

-- =========================================================
-- 本地化（自维护纯 Lua 表；本插件未引入本地化库）
-- 仅 enUS（默认 / 回退）+ zhCN + zhTW 三语
-- =========================================================
local LOCALES = {
    enUS = {
        SPEC_LABEL        = "Config Spec",
        CLASS_LABEL       = "Current Class",
        SPEC_UNKNOWN      = "Unknown",
        ENABLE            = "Enable",
        PAGE_DESC         = "Bind auras from Blizzard's Cooldown Manager to action bar buttons. The Cooldown Manager display itself is left untouched.",
        NO_AURAS          = "No auras found. Enable buffs in Blizzard's Cooldown Manager (Buffs) first, then reopen this page.",
        COL_BIND          = "Bind",
        POS_DEFAULT       = "Default",
        POS_UP            = "Up",
        POS_DOWN          = "Down",
        POS_LEFT          = "Left",
        POS_RIGHT         = "Right",
        POS_NONE          = "None",
        COL_TIME          = "Time",
        COL_STACK         = "Stacks",
        GLOW              = "Glow",
        GLOW_TIP          = "Glow the button while the aura is active.",
        INVERSE           = "Missing",
        INVERSE_TIP       = "Glow the button red while the aura is missing.",
        ERR_INVALID       = "Spell not found",
        STATUS_NOT_ON_BAR = "not on action bars",
        OPEN_OPTIONS      = "Open Options",
        STUB_HINT         = "Click the button below, or type /babc, to open the configuration window.",
    },
    zhCN = {
        SPEC_LABEL        = "配置专精",
        CLASS_LABEL       = "当前职业",
        SPEC_UNKNOWN      = "未知",
        ENABLE            = "启用",
        PAGE_DESC         = "把暴雪冷却管理器中的增益光环手动绑定到动作条按钮。冷却管理器本身的显示保持原样。",
        NO_AURAS          = "未找到可绑定的光环。请先在暴雪冷却管理器的「增益」里启用要追踪的光环，然后重新打开本页面。",
        COL_BIND          = "绑定",
        POS_DEFAULT       = "默认",
        POS_UP            = "上",
        POS_DOWN          = "下",
        POS_LEFT          = "左",
        POS_RIGHT         = "右",
        POS_NONE          = "无",
        COL_TIME          = "时间",
        COL_STACK         = "层数",
        GLOW              = "发光",
        GLOW_TIP          = "光环存在时按钮发光。",
        INVERSE           = "反发光",
        INVERSE_TIP       = "光环缺失时按钮亮红光。",
        ERR_INVALID       = "未找到该法术",
        STATUS_NOT_ON_BAR = "不在动作条上",
        OPEN_OPTIONS      = "打开配置",
        STUB_HINT         = "点击按钮，或者输入 /babc 打开配置窗口。",
    },
    zhTW = {
        SPEC_LABEL        = "配置專精",
        CLASS_LABEL       = "目前職業",
        SPEC_UNKNOWN      = "未知",
        ENABLE            = "啟用",
        PAGE_DESC         = "把暴雪冷卻管理器中的增益光環手動綁定到快捷列按鈕。冷卻管理器本身的顯示維持原樣。",
        NO_AURAS          = "找不到可綁定的光環。請先在暴雪冷卻管理器的「增益」中啟用要追蹤的光環，然後重新開啟本頁面。",
        COL_BIND          = "綁定",
        POS_DEFAULT       = "預設",
        POS_UP            = "上",
        POS_DOWN          = "下",
        POS_LEFT          = "左",
        POS_RIGHT         = "右",
        POS_NONE          = "無",
        COL_TIME          = "時間",
        COL_STACK         = "堆疊",
        GLOW              = "發光",
        GLOW_TIP          = "光環存在時按鈕發光。",
        INVERSE           = "反發光",
        INVERSE_TIP       = "光環缺失時按鈕亮紅光。",
        ERR_INVALID       = "找不到該法術",
        STATUS_NOT_ON_BAR = "不在快捷列上",
        OPEN_OPTIONS      = "開啟設定",
        STUB_HINT         = "點擊按鈕，或者輸入 /babc 開啟設定視窗。",
    },
}

local activeLocale = LOCALES[GetLocale()] or LOCALES.enUS

local function L(key)
    local v = activeLocale[key]
    if v == nil then v = LOCALES.enUS[key] end
    return v
end
B.L = L

-- =========================================================
-- 样式常量（时间 / 层数 / 发光的字体与颜色；画面风格集中在此）
-- =========================================================
B.Style = {
    FONT               = STANDARD_TEXT_FONT,
    FONT_SIZE          = 16,
    OUTLINE            = "THICKOUTLINE",
    TIME_COLOR         = { 1.00, 1.00, 0.00 },                       -- 倒计时：#FFFF00
    STACK_COLOR        = { 0x3F / 255, 0xC7 / 255, 0xEB / 255 },     -- 层数：#3FC7EB
    GLOW_COLOR         = { 0x16 / 255, 0xF2 / 255, 0xFA / 255, 1 },  -- 发光（光环存在）：#16F2FA 青色
    INVERSE_GLOW_COLOR = { 1.00, 0.00, 0.00, 1 },                    -- 反发光（光环缺失）：#FF0000 亮红
}

-- 时间 / 层数位置：存盘用规范化键（显示时本地化），顺序即循环顺序
B.POS_KEYS = { "default", "up", "down", "left", "right", "none" }
local POS_LABELS = {
    default = "POS_DEFAULT", up = "POS_UP", down = "POS_DOWN",
    left = "POS_LEFT", right = "POS_RIGHT", none = "POS_NONE",
}
function B.PosLabel(key)
    return L(POS_LABELS[key] or "POS_DEFAULT")
end

-- =========================================================
-- Secret Value 安全工具（12.x 红线）
-- =========================================================
-- 12.1+ 的 secret 值类型可能是 number / boolean / string 等，不能靠 type() 预判，
-- 统一用 issecretvalue 识别；pcall 兜底 nil 等异常输入。
local function IsSecret(v)
    local ok, res = pcall(function() return issecretvalue and issecretvalue(v) end)
    return ok and res
end
B.IsSecret = IsSecret

-- 安全读取普通布尔：secret / nil / 非 boolean 一律返回 nil（= 无法判定）
local function ReadBool(v)
    if v == nil or IsSecret(v) then return nil end
    if type(v) ~= "boolean" then return nil end
    return v
end

-- 判断 CDM item frame 的光环当前是否激活（供发光 / 反发光）。
-- 优先 IsActive()：暴雪特权代码消费 secret 光环数据后落盘的【明文布尔】（战斗中可读）。
-- 回退 IsShown()（普通 Frame 状态，pcall 兜底）。两者都无法判定时返回 nil。
local function IsItemActive(item)
    if not item then return nil end
    if item.IsActive then
        local ok, active = pcall(item.IsActive, item)
        if ok then
            local v = ReadBool(active)
            if v ~= nil then return v end
        end
    end
    local ok2, shown = pcall(function() return item:IsShown() end)
    if ok2 then
        local v = ReadBool(shown)
        if v ~= nil then return v end
    end
    return nil
end
B.IsItemActive = IsItemActive

-- =========================================================
-- CDM 扫描：取「已启用」的增益（= CDM 当前为其创建了 item frame 的条目）
-- 数据源：4 个查看器的当前活动帧。CDM 只为玩家在冷却管理器里实际启用追踪的条目建帧，
-- 因此「帧里出现的」=「已启用的」。spellID 经 GetCooldownViewerCooldownInfo 解析；
-- 名称 / 图标取自 C_Spell.GetSpellInfo（不读单位光环数据）。
-- =========================================================
local VIEWER_NAMES = { "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer", "BuffBarCooldownViewer" }

-- 「增益光环」类查看器：可绑定列表只收录这两个（排除主冷却 / 功能冷却技能）
local AURA_VIEWERS = { BuffIconCooldownViewer = true, BuffBarCooldownViewer = true }

-- 运行时：CDM 已启用的增益（每次重新扫描重建）
-- spellID -> { spellID, name, icon, ids = { 候选 spellID... } }
B.knownBuffs = {}

-- 从 info 解析主 spellID：linkedSpellIDs[1] > overrideSpellID > spellID
local function ResolveSpellID(info)
    if not info then return nil end
    local linked = info.linkedSpellIDs and info.linkedSpellIDs[1]
    if linked and linked > 0 and not IsSecret(linked) then return linked end
    if info.overrideSpellID and info.overrideSpellID > 0 and not IsSecret(info.overrideSpellID) then return info.overrideSpellID end
    if info.spellID and info.spellID > 0 and not IsSecret(info.spellID) then return info.spellID end
    return nil
end

-- 收集 info 里的全部候选 spellID（去重）。
-- 12.1+ 天赋改名场景下光环名与技能名不一致（光环「烈焰震击」vs 按钮「流电炽焰」），
-- 只记一个 ID 会导致按钮匹配失败，故全部候选都要留。
local function CollectItemSpellIDs(info)
    local seen, result = {}, {}
    local function add(id)
        if id and id > 0 and not IsSecret(id) and not seen[id] then
            seen[id] = true
            result[#result + 1] = id
        end
    end
    if not info then return result end
    add(info.spellID)
    add(info.overrideSpellID)
    add(info.overrideTooltipSpellID)
    add(info.linkedSpellID)
    if info.linkedSpellIDs then
        for _, id in ipairs(info.linkedSpellIDs) do add(id) end
    end
    return result
end

-- 读取 CDM item frame 的追踪单位（明文）。
-- CDM item frame 上有明文字段 auraDataUnit（如 "player" / "target"）；
-- 取不到时回退 cooldownInfo.selfAura（明文布尔：true=自身，false=目标）。
-- 绝对不读 frame.auraSpellID 等 secret 字段。
local function FrameAuraUnit(f)
    if not f then return nil end
    local unit = f.auraDataUnit
    if unit ~= nil and not IsSecret(unit) and type(unit) == "string" and unit ~= "" then
        return unit
    end
    local ok, sel = pcall(function()
        local ci = f.cooldownInfo
        return ci and ci.selfAura
    end)
    if ok then
        local v = ReadBool(sel)
        if v == true then return "player" end
        if v == false then return "target" end
    end
    return nil
end

-- 写入 knownBuffs（重复出现时只刷新名称 / 图标 / 候选表 / 单位）
local function RegisterBuff(spellID, ids, unit)
    if not spellID or IsSecret(spellID) then return end
    local okInfo, spellInfo = pcall(C_Spell.GetSpellInfo, spellID)
    if not okInfo or not spellInfo or not spellInfo.name then return end

    local b = B.knownBuffs[spellID]
    if not b then
        b = { spellID = spellID, name = spellInfo.name, icon = spellInfo.iconID }
        B.knownBuffs[spellID] = b
    else
        b.name = spellInfo.name
        b.icon = spellInfo.iconID or b.icon
    end
    b.ids = ids or b.ids
    b.unit = unit or b.unit
end

-- 某 CDM 增益的追踪单位（缺省 player）
function B.GetAuraUnit(spellID)
    local b = B.knownBuffs and B.knownBuffs[spellID]
    return (b and b.unit) or "player"
end

-- 取查看器的当前活动帧。
-- 优先 itemFramePool:EnumerateActive（= 正在显示的 active 帧，拖动 CDM 时不会瞬间变空）；
-- 仅在无该接口时兜底 GetItemFrames。
local function GetViewerFrames(viewer)
    if not viewer then return nil end
    if viewer.itemFramePool and viewer.itemFramePool.EnumerateActive then
        local ok, iter = pcall(viewer.itemFramePool.EnumerateActive, viewer.itemFramePool)
        if ok and iter then
            local t = {}
            for f in iter do t[#t + 1] = f end
            return t
        end
    end
    if viewer.GetItemFrames then
        local ok, frames = pcall(viewer.GetItemFrames, viewer)
        if ok and frames then return frames end
    end
    return nil
end

local function FrameCooldownID(frame)
    if not frame then return nil end
    local cdID = frame.cooldownID
    if not cdID and frame.cooldownInfo then
        cdID = frame.cooldownInfo.cooldownID
    end
    if not cdID and frame.GetCooldownID then
        local ok, id = pcall(frame.GetCooldownID, frame)
        if ok then cdID = id end
    end
    return cdID
end

-- 记下某个 CDM item frame 对应的候选 spellID（我们自己写的非 secret 字段）
-- 并钩住它的 RefreshData：暴雪驱动刷新时（战斗中照常触发）即时同步该增益的发光状态。
local function HookViewerItem(item)
    if not item or item.__EBACHooked then return end
    item.__EBACHooked = true
    hooksecurefunc(item, "RefreshData", function()
        if item.__EBACSpellID and B.OnCdmItemRefreshed then
            B.OnCdmItemRefreshed(item.__EBACSpellID, item)
        end
    end)
end

local function ScanViewerFrames()
    local total = 0
    for _, viewerName in ipairs(VIEWER_NAMES) do
        local viewer = _G[viewerName]
        local frames = GetViewerFrames(viewer)
        if frames then
            for _, f in ipairs(frames) do
                total = total + 1
                local cdID = FrameCooldownID(f)
                if cdID then
                    local ok, info = pcall(C_CooldownViewer.GetCooldownViewerCooldownInfo, cdID)
                    if ok and info then
                        local spellID = ResolveSpellID(info)
                        if spellID and not IsSecret(spellID) then
                            local ids = CollectItemSpellIDs(info)
                            if AURA_VIEWERS[viewerName] then
                                RegisterBuff(spellID, ids, FrameAuraUnit(f))
                            end
                            f.__EBACSpellID = spellID
                            f.__EBACSpellIDs = ids
                            HookViewerItem(f)
                        end
                    end
                end
            end
        end
    end
    return total
end

-- 当前活动帧里 spellID 集合的签名（排序后拼接）：用于检测 CDM 里启用 / 禁用条目，
-- 只在签名变化时重扫，平稳游戏时开销可控。
function B.GetActiveViewerSignature()
    local ids = {}
    for _, viewerName in ipairs(VIEWER_NAMES) do
        local frames = GetViewerFrames(_G[viewerName])
        if frames then
            for _, f in ipairs(frames) do
                local cdID = FrameCooldownID(f)
                if cdID then
                    local ok, info = pcall(C_CooldownViewer.GetCooldownViewerCooldownInfo, cdID)
                    if ok and info then
                        local spellID = ResolveSpellID(info)
                        if spellID and not IsSecret(spellID) then
                            ids[#ids + 1] = spellID
                        end
                    end
                end
            end
        end
    end
    table.sort(ids)
    return table.concat(ids, ",")
end

-- 实时查找当前正在显示该 spellID 的 CDM item frame。
-- 不使用静态缓存：CDM 会把同一帧对象复用于别的光环，静态引用会失效。
-- 匹配我们写在帧上的非 secret 字段，绝不读 secret 的 frame.auraSpellID。
function B.FindFrameForSpell(spellID)
    if not spellID then return nil end
    for _, viewerName in ipairs(VIEWER_NAMES) do
        local frames = GetViewerFrames(_G[viewerName])
        if frames then
            for _, f in ipairs(frames) do
                if f.__EBACSpellID == spellID then return f end
                local ids = f.__EBACSpellIDs
                if ids then
                    for _, id in ipairs(ids) do
                        if id == spellID then return f end
                    end
                end
            end
        end
    end
    return nil
end

-- 增量 hook：CDM 新帧出现时实时登记（覆盖加载后 CDM 布局变化的情况）
local hookedViewers = {}
local function EnsureHooks()
    for _, name in ipairs(VIEWER_NAMES) do
        if not hookedViewers[name] then
            local v = _G[name]
            -- ⚠️ 必须捕获 name 的副本：for 循环变量是所有闭包共享的同一 upvalue，
            --    循环结束后 name = 最后一个 viewer，直接引用会让所有 viewer 都按最后一个判断。
            local viewerName = name
            if v and v.OnAcquireItemFrame then
                hooksecurefunc(v, "OnAcquireItemFrame", function(_, f)
                    local cdID = FrameCooldownID(f)
                    if not cdID then return end
                    local ok, info = pcall(C_CooldownViewer.GetCooldownViewerCooldownInfo, cdID)
                    if not ok or not info then return end
                    local spellID = ResolveSpellID(info)
                    if not spellID or IsSecret(spellID) then return end
                    local ids = CollectItemSpellIDs(info)
                    if AURA_VIEWERS[viewerName] then
                        RegisterBuff(spellID, ids, FrameAuraUnit(f))
                    end
                    f.__EBACSpellID = spellID
                    f.__EBACSpellIDs = ids
                    HookViewerItem(f)
                    if B.OnCdmItemRefreshed then B.OnCdmItemRefreshed(spellID, f) end
                    B.NotifyBuffsChanged()
                end)
                hookedViewers[name] = true
            end
        end
    end
end

-- 主入口：重新扫描 CDM 已启用的增益。
-- 换新表扫描，扫到 0 帧时保留旧表，避免 CDM 帧重建的过渡态把列表清空。
function B.Rescan()
    if not C_CooldownViewer or not C_CooldownViewer.GetCooldownViewerCooldownInfo then
        B.NotifyBuffsChanged()
        return
    end
    local old = B.knownBuffs
    B.knownBuffs = {}
    local total = ScanViewerFrames()
    if total == 0 and next(old) then
        B.knownBuffs = old
    end
    -- 重扫后重建条目：应用「CDM 移除即撤下覆盖层」的过滤，并刷新定位 / 发光。
    -- 战斗中 RebuildEntries 自身会跳过，这里用 RefreshAll 兜底做一次纯定位刷新。
    if B.RebuildEntries then B.RebuildEntries() end
    if B.RefreshAll then B.RefreshAll() end
    B.NotifyBuffsChanged()
end

-- =========================================================
-- 原生动作条按钮解析
-- 绑定不再记具体槽位：运行时扫动作条按「目标技能」定位，跟随变形 / 翻页 / 槽位变化。
-- =========================================================
local BAR_BAR_GROUPS = {
    { prefix = "ActionButton" },
    { prefix = "MultiBarBottomLeftButton" },
    { prefix = "MultiBarBottomRightButton" },
    { prefix = "MultiBarLeftButton" },
    { prefix = "MultiBarRightButton" },
    { prefix = "MultiBar5Button" },
    { prefix = "MultiBar6Button" },
    { prefix = "MultiBar7Button" },
}

-- 枚举所有原生动作条按钮的全局名
function B.GetActionBarButtonNames()
    local names, seen = {}, {}
    local maxBtns = NUM_ACTIONBAR_BUTTONS or 12

    local function addPrefix(prefix)
        for i = 1, maxBtns do
            local g = prefix .. i
            if _G[g] and not seen[g] then
                seen[g] = true
                names[#names + 1] = g
            end
        end
    end

    if ActionButtonUtil and ActionButtonUtil.ActionBarButtonNames then
        for _, prefix in ipairs(ActionButtonUtil.ActionBarButtonNames) do
            if type(prefix) == "string" then addPrefix(prefix) end
        end
    end

    -- 兜底：API 缺失 / 返回空时，枚举已知的原生动作条前缀（仅暴雪原生）
    if #names == 0 then
        for _, g in ipairs(BAR_BAR_GROUPS) do addPrefix(g.prefix) end
    end

    return names
end

-- 按钮当前载物的精确状态：
--   number = 该按钮载有可读的 spellID
--   false  = 按钮是【空槽】（没放任何技能 / 物品）→ 该绑定肯定不在此按钮
--   nil    = 无法判定（按钮不存在 / 载物不可读：宏、物品、secret 等）
-- ⚠️ 必须区分 false 与 nil：翻页后「原格子放了别的技能」能读出 id、自然判为不匹配；
--    而「原格子是空的」若也返回 nil，会被当成「无法判定」而不撤下覆盖层 → 数字残留。
local function GetButtonSpellState(buttonName)
    local btn = _G[buttonName]
    if not btn then return nil end
    local action = btn.action
    if action == nil or action == 0 then return false end
    if IsSecret(action) then return nil end
    local ok, atype, id = pcall(GetActionInfo, action)
    if not ok or not atype or not id then return nil end
    if atype ~= "spell" and atype ~= "macro" then return nil end
    if IsSecret(id) then return nil end
    local okInfo, info = pcall(C_Spell.GetSpellInfo, id)
    if okInfo and info and info.name then return id end
    return nil
end

-- 从按钮全局名取当前所载技能的 spellID（仅 spell；宏 / 空槽 / 不可读 → nil）
local function GetButtonSpellID(buttonName)
    local sid = GetButtonSpellState(buttonName)
    if type(sid) == "number" then return sid end
    return nil
end

-- 按钮的 action 槽位 ID（明文数字，战斗中一定可读；空槽 / 读不出 → nil）。
-- 战斗中无法增删 / 替换动作条技能（受保护），故槽位 ID 变化只可能来自【翻页 / 形态切换】——
-- 正是「需要撤下覆盖层」的场景，可作精确比对无法判定时的可靠回退信号。
function B.GetButtonActionID(buttonName)
    local btn = buttonName and _G[buttonName]
    if not btn then return nil end
    local action = btn.action
    if action == nil or action == 0 then return nil end
    if IsSecret(action) then return nil end
    return action
end

-- 一次性扫描所有动作条，建立 spellID -> 按钮全局名 映射（首个匹配为准）
function B.BuildSpellButtonMap()
    local map = {}
    for _, name in ipairs(B.GetActionBarButtonNames()) do
        local sid = GetButtonSpellID(name)
        if sid and not map[sid] then map[sid] = name end
    end
    return map
end

-- 一次性扫描所有动作条，建立【技能名】-> 按钮全局名 映射（首个匹配为准）。
-- 用途：Forever 同一技能每级是不同 spellID、名字相同。升 Rank 后存档里的 bindSpell 与
-- 按钮上载的新 ID 不再相等，只按 ID 精确比对会永远失配（配置窗口红字「不在动作条上」、
-- 覆盖层不挂靠）。名字是这里唯一稳定的锚，故按名字做回退匹配。
function B.BuildSpellNameButtonMap()
    local map = {}
    for _, name in ipairs(B.GetActionBarButtonNames()) do
        local sid = GetButtonSpellID(name)
        if sid then
            local ok, info = pcall(C_Spell.GetSpellInfo, sid)
            if ok and info and info.name and info.name ~= "" and not map[info.name] then
                map[info.name] = name
            end
        end
    end
    return map
end

-- 绑定的目标技能名：优先读绑定时存下的名字（cfg.bindSpellName）。
-- 升 Rank 后旧 ID 的 C_Spell.GetSpellInfo 可能已查不到名字（部分客户端返回 ID 数字串），
-- 所以以存档名字为准；老存档没这个字段时用旧 ID 现查一次，兼作迁移。
function B.GetBindingSpellName(cfg)
    if not cfg then return nil end
    local saved = cfg.bindSpellName
    if type(saved) == "string" and saved ~= "" then return saved end
    local id = cfg.bindSpell
    if not id then return nil end
    local ok, info = pcall(C_Spell.GetSpellInfo, id)
    if ok and info and info.name and info.name ~= ""
        and tostring(info.name) ~= tostring(id) then
        return info.name
    end
    return nil
end

-- 解析「绑定 → 动作条按钮」：先按 spellID 精确匹配，失配再按技能名匹配同名各 Rank。
-- cache 为调用方在同一轮内复用的表（{ id=..., name=... }），name 索引懒建：
-- bindings 全部精确命中时不会遍历动作条查 GetSpellInfo（1s 巡检也不会多付这份开销）。
-- fallbackName（可选）：本绑定的 CDM 光环名。老存档没有 bindSpellName、且旧 ID 已反查不到
-- 名字时用它兜底 —— 对「光环名 = 技能名」的情形（荆棘术这类）能直接救回来。
function B.ResolveBoundButton(cfg, cache, fallbackName)
    if not cfg or not cfg.bindSpell then return nil end
    cache = cache or {}
    cache.id = cache.id or B.BuildSpellButtonMap()
    local exact = cache.id[cfg.bindSpell]
    if exact then return exact end
    if cache.name == nil then cache.name = B.BuildSpellNameButtonMap() end
    local spellName = B.GetBindingSpellName(cfg) or fallbackName
    if not spellName then return nil end
    return cache.name[spellName]
end

-- 某按钮当前所载技能是否仍等于该绑定的目标技能。
-- true / false（不匹配，按钮已被翻页或换技能改作他用）/ nil（无法判定，勿据此隐藏）。
-- expectAction（可选，挂靠时记录的 btn.action）：精确比对无法判定（战斗中 GetActionInfo 的 id
--   可能是 secret → nil）时，回退比对「按钮 action 槽位 ID」——明文数字，战斗中一定可读。
function B.ButtonMatchesBinding(buttonName, auraSpellID, expectAction)
    if not buttonName then return nil end
    local cfg = B.GetBinding(auraSpellID)
    local target = cfg and cfg.bindSpell
    if not target then return nil end
    local state = GetButtonSpellState(buttonName)
    if state == false then return false end        -- 空槽：肯定不在此按钮
    if type(state) == "number" then
        if state == target then return true end     -- 精确比对：读到 spellID，直接比
        -- 升 Rank：按钮载的是同一技能的另一个 Rank（spellID 变、名字不变）→ 按名字认定匹配。
        -- 不放开这层的话，升 Rank 后 1s 巡检会立刻判「不匹配」把覆盖层停靠撤下。
        -- 名字来源与 ResolveBoundButton 保持一致（存盘名 → 光环名兜底），否则会出现
        -- 「挂靠成功但巡检立刻停靠」的自相矛盾。
        local wantName = B.GetBindingSpellName(cfg)
            or (B.knownBuffs and B.knownBuffs[auraSpellID] and B.knownBuffs[auraSpellID].name)
        if wantName then
            local ok, info = pcall(C_Spell.GetSpellInfo, state)
            if ok and info and info.name == wantName then return true end
        end
        return false
    end
    -- 无法判定（宏 / secret）：回退 action 槽位 ID 比对
    if expectAction then
        local cur = B.GetButtonActionID(buttonName)
        if cur == nil then return nil end          -- 槽位 ID 也读不出 → 仍无法判定
        return cur == expectAction
    end
    return nil
end

-- =========================================================
-- 技能名 / ID 解析与显示
-- =========================================================
function B.ParseSpellInput(text)
    text = strtrim(tostring(text or ""))
    if text == "" then return nil end
    local num = tonumber(text)
    if num then
        local ok, info = pcall(C_Spell.GetSpellInfo, num)
        if ok and info and info.name then return num end
        return nil
    end
    local okID, id = pcall(function() return C_Spell.GetSpellID(text) end)
    if okID and id and id > 0 then
        local ok, info = pcall(C_Spell.GetSpellInfo, id)
        if ok and info and info.name then return id end
    end
    local ok2, info2 = pcall(C_Spell.GetSpellInfo, text)
    if ok2 and info2 and info2.name then
        return info2.spellID or info2.id
    end
    return nil
end

function B.GetSpellDisplayName(spellID)
    if not spellID then return "" end
    local ok, info = pcall(C_Spell.GetSpellInfo, spellID)
    if ok and info and info.name then return info.name end
    return tostring(spellID)
end

-- =========================================================
-- 存档：全部配置都在专精级 specs[specID] 子表（2026-10-09 起启用开关也下沉；
-- 想整体关闭直接在插件列表禁用插件即可，无需保留角色级开关）
-- easyButtonAuraByCDMDB.specs[specID] = { enabled = true|false,
--                                         bindings = { [auraSpellID] = cfg } }
--   enabled：本专精显示开关（旧版角色级根字段仅在 SelectSpec 作为迁移种子读取）
--   cfg = { bindSpell = <目标技能 spellID，nil = 未绑定>,
--           timePos = "default|up|down|left|right|none",
--           stackPos = 同上, glow = bool, inverseGlow = bool }
-- specID 取自 GetSpecializationInfo(GetSpecialization())，拿不到时用 0（通用槽）。
-- =========================================================
local function GetCurrentSpecID()
    local ok, specID = pcall(function()
        local idx = GetSpecialization()
        if not idx or idx == 0 then return nil end
        return (select(1, GetSpecializationInfo(idx)))
    end)
    if ok and specID then return specID end
    return 0
end

function B.InitStorage()
    easyButtonAuraByCDMDB = easyButtonAuraByCDMDB or {}
    -- enabled 已下沉为专精级（specs[specID].enabled）：
    -- 根级旧字段仅作为迁移种子保留（见 SelectSpec），不再读写、不再设默认值。
    if not easyButtonAuraByCDMDB.specs then
        easyButtonAuraByCDMDB.specs = { [0] = { bindings = {} } }
    end
end

-- 启用开关（专精级：只关当前专精的显示；整体关闭请禁用插件）
function B.IsEnabled()
    if B.db then return B.db.enabled ~= false end
    -- PLAYER_LOGIN 前尚未选择专精槽：回退读根级旧字段（迁移种子，语义不变）
    return easyButtonAuraByCDMDB and easyButtonAuraByCDMDB.enabled ~= false
end

function B.SetEnabled(v)
    B.SelectSpec()
    B.db.enabled = v and true or false
    -- 关闭 / 开启都走一次重建：RebuildEntries → RefreshAll 会按开关状态撤下 / 恢复覆盖层与发光
    if B.RebuildEntries then B.RebuildEntries() end
    if B.RefreshPanel then B.RefreshPanel() end
end

-- 切换到「当前专精」配置槽：B.db 指向 specs[specID] 子表
function B.SelectSpec(specID)
    B.InitStorage()
    specID = specID or GetCurrentSpecID()
    local specs = easyButtonAuraByCDMDB.specs
    if not specs[specID] then
        specs[specID] = { bindings = {} }
    end
    specs[specID].bindings = specs[specID].bindings or {}
    -- 旧版迁移：enabled 曾是角色级根字段 → 首次进入某专精槽时种入该槽
    -- （根字段保留不清除：先建的槽先继承，之后新出现的专精槽也能从旧值继承）
    if specs[specID].enabled == nil then
        specs[specID].enabled = (easyButtonAuraByCDMDB.enabled ~= false)
    end
    B.db = specs[specID]
    B.currentSpecID = specID
    B.NotifyBindingsChanged()
end

function B.GetCurrentSpecName()
    local ok, name = pcall(function()
        local idx = GetSpecialization()
        if not idx or idx == 0 then return nil end
        return (select(2, GetSpecializationInfo(idx)))
    end)
    if ok and name then return name end
    return L("SPEC_UNKNOWN")
end

function B.GetBindings()
    if B.db and B.db.bindings then return B.db.bindings end
    return {}
end

function B.GetBinding(spellID)
    if not spellID or not B.db or not B.db.bindings then return nil end
    local cfg = B.db.bindings[spellID]
    if type(cfg) == "table" then return cfg end
    return nil
end

function B.IsBound(spellID)
    local cfg = B.GetBinding(spellID)
    return (cfg and cfg.bindSpell ~= nil) and true or false
end

-- 内部：写一条绑定配置（不存在则新建）
local function WriteBinding(spellID, mutate)
    if not spellID or not B.db then return end
    B.db.bindings = B.db.bindings or {}
    local cfg = B.db.bindings[spellID]
    if type(cfg) ~= "table" then cfg = {} end
    mutate(cfg)
    B.db.bindings[spellID] = cfg
end

-- 绑定某 CDM 增益到「目标技能」（targetSpellID = nil 表示解绑，保留其它显示选项）。
-- 同时把目标技能名存进 cfg.bindSpellName：Forever 升 Rank 后旧 spellID 反查名字会落空，
-- 名字必须在绑定时就记下来，否则升 Rank 后无从按名字回退（见 B.ResolveBoundButton）。
function B.SetBoundSpell(spellID, targetSpellID)
    if not spellID or not B.db then return end
    local name
    if targetSpellID then
        local ok, info = pcall(C_Spell.GetSpellInfo, targetSpellID)
        if ok and info and info.name and info.name ~= "" then name = info.name end
    end
    WriteBinding(spellID, function(cfg)
        cfg.bindSpell = targetSpellID
        cfg.bindSpellName = name
    end)
    B.NotifyBindingsChanged()
end

-- 设置某绑定的显示选项（timePos / stackPos / glow / inverseGlow）
function B.SetBindingOption(spellID, key, val)
    if not spellID or not key or not B.db then return end
    WriteBinding(spellID, function(cfg) cfg[key] = val end)
    B.NotifyBindingsChanged()
end

-- 读绑定配置的显示项（缺省值集中在此）
function B.GetDisplayOptions(spellID)
    local cfg = B.GetBinding(spellID) or {}
    local glowOn = cfg.glow == true
    local inverseOn = cfg.inverseGlow == true
    return cfg.timePos or "default", cfg.stackPos or "default", glowOn, inverseOn
end

-- =========================================================
-- 变更通知（AuraDisplay / Options 各自实现对应入口，避免被相互覆盖）
-- =========================================================
function B.NotifyBuffsChanged()
    if B.RefreshPanel then B.RefreshPanel() end
end

function B.NotifyBindingsChanged()
    if B.RebuildEntries then B.RebuildEntries() end
    if B.RefreshPanel then B.RefreshPanel() end
end

-- 防抖全量刷新（渲染层）
local refreshTimer
function B.ScheduleRefresh(delay)
    if refreshTimer then refreshTimer:Cancel() end
    refreshTimer = C_Timer.NewTimer(delay or 0.2, function()
        refreshTimer = nil
        if B.RefreshAll then B.RefreshAll() end
    end)
end

-- 法术书变化后的 CDM 重扫（防抖 + 双时点）。
-- 与 ScheduleRefresh 分开：必须走 B.Rescan（重扫查看器活动帧 → 重新登记帧上的 spellID
-- → 重建条目 → 刷新发光），单纯 RefreshAll 不重扫 CDM，修不了查看器侧的登记失效。
-- 双时点与登录时 0.5s / 2.0s 两次 Rescan 同理：查看器可能分帧重建，单次扫描有可能
-- 落在空帧的过渡态（Rescan 遇 0 帧会保留旧表，等于没扫）。
local rescanTimerA, rescanTimerB
function B.ScheduleRescan()
    if rescanTimerA then rescanTimerA:Cancel() end
    if rescanTimerB then rescanTimerB:Cancel() end
    rescanTimerA = C_Timer.NewTimer(0.2, function()
        rescanTimerA = nil
        B.Rescan()
    end)
    rescanTimerB = C_Timer.NewTimer(1.2, function()
        rescanTimerB = nil
        B.Rescan()
    end)
end

-- =========================================================
-- 事件驱动
-- =========================================================
-- 动作条 / 形态 / 页面 / 载具 / 御龙术切换：这些场景未必触发 ACTIONBAR_SLOT_CHANGED，
-- 统一监听，驱动按钮重解析与覆盖层重定位。
local actionbarEvents = {
    ACTIONBAR_SLOT_CHANGED       = true,
    ACTIONBAR_PAGE_CHANGED       = true,
    UPDATE_BONUS_ACTIONBAR       = true,
    UPDATE_OVERRIDE_ACTIONBAR    = true,
    UPDATE_SHAPESHIFT_FORM       = true,
    UPDATE_POSSESS_BAR           = true,
    UPDATE_MULTI_CAST_ACTIONBAR  = true,
    PLAYER_TALENT_UPDATE         = true,
}

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("ACTIVE_PLAYER_SPECIALIZATION_CHANGED")
-- 法术书变化（学到新技能 / 新 Rank）：CDM 查看器会重建或复用 item frame，帧上的
-- __EBACSpellID 登记随之失效 → 光环激活信号断掉，发光 / 反发光卡在旧状态。
-- ⚠️ 只注册 SPELLS_CHANGED，不注册 PLAYER_LEVEL_UP：Forever 升级不会自动学技能，
--    升 Rank 要去训练师学，法术书变化由 SPELLS_CHANGED 覆盖（用户 2026-11-15 指定）。
eventFrame:RegisterEvent("SPELLS_CHANGED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
-- 追踪 player（自身 buff / 自身减益）与 target（自己挂在目标身上的 DoT 等）
eventFrame:RegisterUnitEvent("UNIT_AURA", "player", "target")
-- 切目标：CDM 的条目会随之变化，覆盖层必须重新判定「光环是否还在」
eventFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
for ev in pairs(actionbarEvents) do eventFrame:RegisterEvent(ev) end

eventFrame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        B.SelectSpec()
        EnsureHooks()
        C_Timer.After(0.5, function() EnsureHooks(); B.Rescan() end)
        C_Timer.After(2.0, function() EnsureHooks(); B.Rescan() end)
    elseif event == "PLAYER_ENTERING_WORLD" then
        B.SelectSpec()
        C_Timer.After(0.5, function() EnsureHooks(); B.Rescan() end)
    elseif event == "ACTIVE_PLAYER_SPECIALIZATION_CHANGED" then
        B.SelectSpec()
    elseif event == "SPELLS_CHANGED" then
        -- 学到新技能 / 新 Rank：主动重扫 CDM，等价于用户手动打开一次配置窗口
        -- （窗口 OnShow 会 Rescan）。1s 签名巡检可能看不到这种变化——主 spellID 未变，
        -- 但 item frame 已被重建 / 复用、帧上的登记失效，签名不变就不会触发重扫。
        -- 双时点延迟：等查看器完成重建（Forever 荆棘术升 Rank 后反发光卡住，2026-11-15 实测）。
        B.ScheduleRescan()
    elseif event == "UNIT_AURA" or event == "PLAYER_TARGET_CHANGED" then
        -- 切目标：unit token 未变但实体已变 → 目标单位槽位候选强制重置（坑 17），
        -- 否则倒计时可能冻在旧目标的光环实例上。UNIT_AURA（同实体光环增删）无需重置。
        if event == "PLAYER_TARGET_CHANGED" and B.ResetTargetUnitSlots then
            B.ResetTargetUnitSlots()
        end
        -- 光环增删 / 切目标 → 防抖刷新（数字显隐 + 发光 / 反发光即时纠正）
        B.ScheduleRefresh(0.2)
    elseif actionbarEvents[event] then
        -- 延迟 0.1s：等动作条布局完成后再读按钮坐标 / 重算匹配
        C_Timer.After(0.1, function()
            if InCombatLockdown() then
                -- 战斗中不重建条目（容器只能脱战创建 / 重建）：只做战斗安全的按钮重解析 + 重挂靠，
                -- 对齐 easyButtonAuraByUnit 的动作条事件处理（InvalidateButtons + RefreshAll）。
                -- 修「野兽之眼 trick」（2026-10-14，docs 坑 18）：脱战覆盖窗口内 RebuildEntries
                -- 清掉按钮引用，取消瞬间进战斗把唯一重解析入口锁死 → 数字等脱战才恢复。
                if B.RebindButtons then B.RebindButtons() end
            else
                B.NotifyBindingsChanged()
            end
            if B.RefreshAll then B.RefreshAll() end
        end)
    elseif event == "PLAYER_REGEN_ENABLED" then
        -- 脱战：清掉战斗中建容器失败的限制，重建 + 刷新
        if B.ResetInitFailed then B.ResetInitFailed() end
        B.NotifyBindingsChanged()
        if B.RefreshAll then B.RefreshAll() end
        if B.OnCombatChanged then B.OnCombatChanged(false) end
    elseif event == "PLAYER_REGEN_DISABLED" then
        if B.OnCombatChanged then B.OnCombatChanged(true) end
    end
end)

-- 低频签名巡检：CDM 里启用 / 禁用条目、或活动帧集合变化时重扫。
-- 仅在「有绑定」或「设置界面打开」时运行（无消费者时零开销）。
local lastSignature
C_Timer.NewTicker(1.0, function()
    if not next(B.GetBindings()) and not B.panelShown then return end
    -- 战斗中挂起的容器创建（RebuildEntries 战斗中只置 _pendingBuild）：脱战后补建
    -- （RebuildEntries 自身在战斗中会早退，故这里调用是安全的；同时兜住 REGEN 事件漏触发）
    if B._pendingBuild and B.RebuildEntries then B.RebuildEntries() end
    -- 切目标时的槽位候选重置若失败（理论不应发生），低频重试直至成功（错误留痕，防静默）
    if B._slotResetPending and B.ResetTargetUnitSlots then B.ResetTargetUnitSlots() end
    local sig = B.GetActiveViewerSignature()
    if sig ~= lastSignature then
        lastSignature = sig
        B.Rescan()
    end
    -- 兜底：翻页 / 换技能后按钮被改作他用时，撤下滞留在该按钮上的覆盖层
    if B.HideStaleEntries then B.HideStaleEntries() end
end)
