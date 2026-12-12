require 'lib.sampfuncs'
require 'lib.moonloader'
local script_version = 122 --[[ Используется для автообновления, во избежание проблем 
с получением новых обновлений, рекомендуется не изменять. В случае их появления измените значение на "1" ]]
local text_version = '2.2' -- версия для вывода в окне настроек, не изменять
local dlstatus = require('moonloader').download_status
sw, sh = getScreenResolution()

local function loadLibs()
    inicfg = require 'inicfg'
    vkeys = require 'vkeys'
    ltn12 = require 'ltn12'
    encoding = require 'encoding'
    memory = require 'memory'
    ffi = require 'ffi'
    wm = require 'windows.message'
    _, sampev = pcall(require, 'samp.events')
    _, imgui = pcall(require, 'mimgui')
    _, mimgui = pcall(require, 'mimgui_addons')
    _, screenshot = pcall(require, 'screenshot')
    _, fa = pcall(require, 'fAwesome5')
end
loadLibs()

-- ==================== ТЕМА ОФОРМЛЕНИЯ: цвета и положение ====================
-- Всё хранится в hh_config.ini, секция [theme]. Цвета в формате xRRGGBBAA (например x5B8CFFFF).
-- Менять можно прямо в игре: меню скрипта -> вкладка "Оформление".
ICA_TH = {}
ICA_TH.items = {
    -- {ключ, название, значение по умолчанию, есть ли прозрачность, группа (1 - меню, 2 - HUD)}
    {'accent',     'Акцентный цвет',   'x5B8CFFFF', false, 1},
    {'window_bg',  'Фон окна',         'x14151BF2', true,  1},
    {'sidebar_bg', 'Боковая панель',   'x0F1015FF', true,  1},
    {'card_bg',    'Фон блоков',       'x1B1D25FF', true,  1},
    {'border',     'Рамки',            'x2A2D38FF', true,  1},
    {'text',       'Основной текст',   'xE8EAF0FF', false, 1},
    {'text_dim',   'Вторичный текст',  'x8A90A2FF', false, 1},
    {'hud_bg',     'Фон',              'x101116E6', true,  2},
    {'hud_back',   'Подложка полосок', 'xFFFFFF22', true,  2},
    {'hud_armor',  'Броня',            'x8FB8FFFF', true,  2},
    {'hud_health', 'Здоровье',         'xFF6B7CFF', true,  2},
    {'hud_line',   'Верхняя линия',    'x5B8CFFFF', true,  2},
    {'hud_text',   'Текст',            'xFFFFFFFF', false, 2},
    {'hud_border', 'Рамка',            'x00000066', true,  2},
    {'hud_label',  'Надписи над HUD',  'xFFFFFFAA', true,  2},
}
ICA_TH.defaults = {}
for _, it in ipairs(ICA_TH.items) do ICA_TH.defaults[it[1]] = it[3] end
ICA_TH.cache, ICA_TH.buf = {}, {}

-- готовые темы: меню + HUD одним нажатием
do
    local function P(name, accent, wbg, sbg, cbg, brd, txt, dim, hbg, hback, harm, hhp, htxt)
        return {name = name, colors = {
            accent = accent, window_bg = wbg, sidebar_bg = sbg, card_bg = cbg, border = brd, text = txt, text_dim = dim,
            hud_bg = hbg, hud_back = hback, hud_armor = harm, hud_health = hhp, hud_line = accent, hud_text = htxt
        }}
    end
    ICA_TH.presets = {
        P('Полночь', 'x5B8CFFFF', 'x14151BF2', 'x0F1015FF', 'x1B1D25FF', 'x2A2D38FF', 'xE8EAF0FF', 'x8A90A2FF', 'x101116E6', 'xFFFFFF22', 'x8FB8FFFF', 'xFF6B7CFF', 'xFFFFFFFF'),
        P('Изумруд', 'x2ECC8FFF', 'x101614F2', 'x0B1110FF', 'x16201DFF', 'x24332EFF', 'xE6F2EEFF', 'x86A096FF', 'x0D1412E6', 'xFFFFFF22', 'x9BE8C8FF', 'xFF7A7AFF', 'xFFFFFFFF'),
        P('Сакура',  'xFF6FA8FF', 'x181318F2', 'x120E12FF', 'x211A21FF', 'x35283AFF', 'xF5E9F1FF', 'xA8909FFF', 'x140F14E6', 'xFFFFFF22', 'xFFC2DAFF', 'xFF5C7AFF', 'xFFFFFFFF'),
        P('Закат',   'xFF8A3DFF', 'x171412F2', 'x110E0CFF', 'x211B17FF', 'x382D25FF', 'xF3EBE4FF', 'xA8978AFF', 'x12100EE6', 'xFFFFFF22', 'xFFD2A8FF', 'xFF5A4DFF', 'xFFFFFFFF'),
        P('Лёд',     'x2F6BFFFF', 'xF3F5F9F5', 'xE6E9F0FF', 'xFFFFFFFF', 'xD5DAE5FF', 'x1B1F2AFF', 'x6B7385FF', 'xF3F5F9E6', 'x00000024', 'x3B7DFFFF', 'xE5484DFF', 'x1B1F2AFF'),
    }
end

function ICA_TH.defaultsTable()
    local t = {lock = false, menu_x = -1, menu_y = -1, rounding = 10}
    for k, v in pairs(ICA_TH.defaults) do t[k] = v end
    return t
end

function ICA_TH.parse(hex)
    local r, g, b, a = tostring(hex):match('^x(%x%x)(%x%x)(%x%x)(%x%x)$')
    if not r then return nil end
    return tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255, tonumber(a, 16) / 255
end

function ICA_TH.toHex(r, g, b, a)
    local function c(v) return math.max(0, math.min(255, math.floor(v * 255 + 0.5))) end
    return string.format('x%02X%02X%02X%02X', c(r), c(g), c(b), c(a))
end

function ICA_TH.get(key)
    local hex = mainIni.theme and mainIni.theme[key]
    local c = ICA_TH.cache[key]
    if c and c.hex == hex then return c end
    local r, g, b, a = ICA_TH.parse(hex)
    if not r then r, g, b, a = ICA_TH.parse(ICA_TH.defaults[key]) end
    c = {hex = hex, r = r, g = g, b = b, a = a}
    c.argb = math.floor(a * 255 + 0.5) * 16777216 + math.floor(r * 255 + 0.5) * 65536 + math.floor(g * 255 + 0.5) * 256 + math.floor(b * 255 + 0.5)
    ICA_TH.cache[key] = c
    return c
end

function ICA_TH.vec(key, alpha) -- цвет для imgui (alpha можно переопределить)
    local c = ICA_TH.get(key)
    return imgui.ImVec4(c.r, c.g, c.b, alpha or c.a)
end

function ICA_TH.argb(key) -- цвет для render-функций (0xAARRGGBB)
    return ICA_TH.get(key).argb
end

function ICA_TH.syncBuf(key)
    local c = ICA_TH.get(key)
    local b = ICA_TH.buf[key]
    if not b then
        b = imgui.new.float[4](c.r, c.g, c.b, c.a)
        ICA_TH.buf[key] = b
    else
        b[0], b[1], b[2], b[3] = c.r, c.g, c.b, c.a
    end
    return b
end

function ICA_TH.setMenuPos(x, y)
    mainIni.theme.menu_x, mainIni.theme.menu_y = x, y
    ICA_TH.force, ICA_TH.dirty = true, true
end

function ICA_TH.applyPreset(p)
    for k, v in pairs(p.colors) do mainIni.theme[k] = v end
    ICA_TH.buf = {}
    ICA_TH.dirty = true
end

function ICA_TH.reset()
    for k, v in pairs(ICA_TH.defaultsTable()) do mainIni.theme[k] = v end
    mainIni.hud.xpos, mainIni.hud.ypos = sw - 370, sh - 44
    mainIni.afk.xpos, mainIni.afk.ypos = sw - 370, sh - 120
    if ICA_HUD then ICA_HUD.resetStyle() end
    ICA_TH.buf = {}
    ICA_TH.rnd, ICA_TH.lockBuf = nil, nil
    ICA_TH.force, ICA_TH.dirty = true, true
end

-- текст для render-шрифтов с мягкой тенью (HUD)
function ICA_TH.drawText(fnt, text, x, y, color)
    renderFontDrawText(fnt, text, x + 1, y + 1, 0x99000000)
    renderFontDrawText(fnt, text, x, y, color)
end

-- ==================== НАСТРОЙКИ ВНЕШНЕГО ВИДА HUD ====================
-- Секция [hs] в hh_config.ini. Все значения можно менять в меню: вкладка "HUD".
ICA_HS = {}
function ICA_HS.defaults()
    return {
        width = 357, opacity = 100, rounding = 0, pad_x = 8, pad_top = 4, pad_bottom = 4,
        border = true, border_w = 1, shadow_box = false,
        line_pos = 1, line_w = 2,
        bars_hp = true, bars_ar = true, bar_ar_always = false, bar_round = false,
        bar_pos = 1, bar_dir = 0, bar_h = 4, bar_gap = 3, bar_inset = 8, bar_seg = 0, bar_text_gap = 3,
        font_name = 'BigNoodleTitlingCyr', font_size = 16, font_bold = false, font_italic = false,
        text_shadow = true, text_shadow_off = 1, dim_alpha = 40,
        money_show = true, money_prefix = false, money_sep = '.', money_align = 1,
        show_hpnum = false, show_arnum = false,
        weapon_show_money = true, weapon_ammo = true, weapon_swap = false,
        car_speed = true, car_hp = true, car_fuel = true, car_ind = true,
        label_size = 10, label_nametag = true,
    }
end

-- готовые стили (s - параметры, c - цвета)
ICA_HS.presets = {
    {name = 'Классика', s = {}, c = {}},
    {name = 'Минимализм', s = {border = false, line_pos = 0, bar_h = 2, bar_text_gap = 2, bar_inset = 0, shadow_box = false}, c = {hud_bg = 'x00000000'}},
    {name = 'Скруглённый', s = {rounding = 5, border = false, shadow_box = true, bar_round = true, bar_h = 5, line_pos = 0, bar_inset = 10, pad_x = 10}, c = {}},
    {name = 'Сегменты', s = {bar_seg = 10, bar_h = 6, bar_gap = 3, line_pos = 2, line_w = 2}, c = {}},
    {name = 'Компакт', s = {width = 280, font_size = 14, pad_top = 3, pad_bottom = 3, bar_h = 3, bar_ar_always = false, bars_ar = false}, c = {}},
    {name = 'Крупный', s = {width = 430, font_size = 22, bar_h = 6, bar_gap = 4, pad_top = 5, pad_bottom = 5}, c = {}},
}

ICA_HUD = {fonts = {'BigNoodleTitlingCyr', 'Bahnschrift Bold', 'Bahnschrift', 'Arial', 'Arial Black', 'Segoe UI', 'Tahoma', 'Verdana', 'Consolas', 'Calibri', 'Trebuchet MS', 'Impact', 'Courier New'}}

function ICA_HUD.resetStyle()
    for k, v in pairs(ICA_HS.defaults()) do mainIni.hs[k] = v end
    ICA_TH.dirty = true
end

function ICA_HUD.applyPreset(p)
    ICA_HUD.resetStyle()
    for k, v in pairs(p.s) do mainIni.hs[k] = v end
    for k, v in pairs(p.c) do mainIni.theme[k] = v end
    ICA_TH.buf = {}
    ICA_TH.dirty = true
end

-- шрифты HUD пересоздаются только при изменении настроек
function ICA_HUD.makeFonts()
    local S = mainIni.hs
    local flags = (S.font_bold and 1 or 0) + (S.font_italic and 2 or 0)
    local key = tostring(S.font_name) .. '|' .. tostring(S.font_size) .. '|' .. flags
    if ICA_HUD.fkey ~= key then
        local old = font_hud
        font_hud = renderCreateFont(tostring(S.font_name), tonumber(S.font_size) or 16, flags)
        if old and ICA_HUD.fkey then pcall(renderReleaseFont, old) end
        ICA_HUD.fkey = key
    end
    local lkey = tostring(S.label_size)
    if ICA_HUD.lkey ~= lkey then
        local old = font
        font = renderCreateFont('Bahnschrift Bold', tonumber(S.label_size) or 10)
        if old and ICA_HUD.lkey then pcall(renderReleaseFont, old) end
        ICA_HUD.lkey = lkey
    end
end

function ICA_HUD.money(n)
    local S = mainIni.hs
    local s = tostring(math.floor(math.abs(n or 0)))
    local sep = S.money_sep
    if sep == nil or sep == 'none' then sep = '' elseif sep == 'space' then sep = ' ' end
    local out, len = '', #s
    for i = 1, len do
        out = out .. s:sub(i, i)
        local rem = len - i
        if sep ~= '' and rem > 0 and rem % 3 == 0 then out = out .. sep end
    end
    if (n or 0) < 0 then out = '-' .. out end
    return S.money_prefix and ('$' .. out) or (out .. '$')
end

-- Строит описание HUD (набор прямоугольников и надписей) в локальных координатах.
-- ctx: mode ('money'|'weapon'|'car'), money, wname, ammo, hp, hpmax, armor, speed, carhp, fuel, ind
-- fw(текст) -> ширина, fh() -> высота строки. Одна и та же функция рисует и HUD в игре, и превью в меню.
function ICA_HUD.build(ctx, fw, fh)
    local S = mainIni.hs
    local shapes, texts = {}, {}
    local op = math.max(0, math.min(100, tonumber(S.opacity) or 100)) / 100
    local function C(key)
        local c = ICA_TH.argb(key)
        local a = math.floor(math.floor(c / 16777216) * op + 0.5)
        return a * 16777216 + c % 16777216
    end
    local function box(x, y, w, h, col) if w > 0 and h > 0 then shapes[#shapes + 1] = {'b', x, y, w, h, col} end end
    local function rbox(x, y, w, h, col, r)
        r = math.min(math.floor(r or 0), math.floor(w / 2), math.floor(h / 2))
        if r <= 0 then return box(x, y, w, h, col) end
        box(x, y + r, w, h - 2 * r, col)
        for k = 0, r - 1 do
            local d = r - k - 0.5
            local dx = r - math.floor(math.sqrt(r * r - d * d) + 0.5)
            box(x + dx, y + k, w - 2 * dx, 1, col)
            box(x + dx, y + h - 1 - k, w - 2 * dx, 1, col)
        end
    end
    local function text(t, x, y, col) texts[#texts + 1] = {'t', t, x, y, col} end

    local tc = C('hud_text')
    local dim = math.floor(math.floor(tc / 16777216) * (tonumber(S.dim_alpha) or 40) / 100 + 0.5) * 16777216 + tc % 16777216
    local padx, padt, padb = tonumber(S.pad_x) or 8, tonumber(S.pad_top) or 4, tonumber(S.pad_bottom) or 4
    local th = fh()
    local hw = tonumber(S.width) or 357
    local armor = ctx.armor or 0
    local show_ar = S.bars_ar and (S.bar_ar_always or armor > 0)
    local nb = (S.bars_hp and 1 or 0) + (show_ar and 1 or 0)
    local barh, bgap = tonumber(S.bar_h) or 4, tonumber(S.bar_gap) or 3
    local bars_h = nb > 0 and (nb * barh + (nb - 1) * bgap) or 0
    local tgap = nb > 0 and (tonumber(S.bar_text_gap) or 3) or 0
    local ph = padt + th + tgap + bars_h + padb
    local ty = (S.bar_pos == 2 and nb > 0) and (padt + bars_h + tgap) or padt

    local function chips(with_money)
        local t = {}
        if with_money and S.money_show then t[#t + 1] = ICA_HUD.money(ctx.money) end
        if S.show_hpnum then t[#t + 1] = 'HP ' .. math.floor(ctx.hp or 0) end
        if S.show_arnum and armor > 0 then t[#t + 1] = 'AR ' .. math.floor(armor) end
        return t
    end
    local function gw(t) local w = 0 for i, s in ipairs(t) do w = w + fw(s) + (i > 1 and 14 or 0) end return w end
    local function put(t, x) for _, s in ipairs(t) do text(s, x, ty, tc) x = x + fw(s) + 14 end end

    local content = {}
    if ctx.mode == 'weapon' then
        local left = chips(S.weapon_show_money)
        local wtxt = tostring(ctx.wname or '') .. (S.weapon_ammo and tostring(ctx.ammo or '') or '')
        if S.weapon_swap then
            if #left > 0 then put(left, hw - padx - gw(left)) end
            text(wtxt, padx, ty, tc)
        else
            put(left, padx)
            text(wtxt, hw - padx - fw(wtxt), ty, tc)
        end
    elseif ctx.mode == 'car' then
        local texts_ = {}
        if S.money_show then texts_[#texts_ + 1] = ICA_HUD.money(ctx.money) end
        if S.car_speed then texts_[#texts_ + 1] = tostring(ctx.speed or 0) .. ' km/h' end
        if S.car_hp then texts_[#texts_ + 1] = tostring(ctx.carhp or 0) .. ' HP' end
        if S.car_fuel then texts_[#texts_ + 1] = tostring(ctx.fuel or '?') .. ' l' end
        local ind = {}
        if S.car_ind and ctx.ind then
            ind = {ctx.ind.sport and 'S' or '•', ctx.ind.lock and 'D' or '•', ctx.ind.light and 'L' or '•', ctx.ind.engine and 'E' or '•'}
        end
        local tw = 0
        for _, s in ipairs(texts_) do tw = tw + fw(s) end
        local iw = #ind > 0 and (#ind * fw('E') + (#ind - 1) * 6) or 0
        local nsep = #texts_ > 0 and (#ind > 0 and #texts_ or #texts_ - 1) or 0
        hw = math.max(hw, 2 * padx + tw + iw + nsep + 16 * nsep)
        local gap = nsep > 0 and (hw - 2 * padx - tw - iw - nsep) / (2 * nsep) or 0
        local x = padx
        for i, s in ipairs(texts_) do
            text(s, x, ty, tc)
            x = x + fw(s)
            if i <= nsep then
                x = x + gap
                box(x, ty + th * 0.2, 1, th * 0.6, dim)
                x = x + 1 + gap
            end
        end
        for _, ch in ipairs(ind) do
            text(ch, x, ty, ch == '•' and dim or tc)
            x = x + fw('E') + 6
        end
    else
        local g = chips(true)
        local w = gw(g)
        local x = padx
        if S.money_align == 1 then x = (hw - w) / 2 elseif S.money_align == 2 then x = hw - padx - w end
        put(g, x)
    end

    -- панель
    local R = math.max(0, tonumber(S.rounding) or 0)
    if S.shadow_box then rbox(2, 3, hw, ph, math.floor(0x55 * op + 0.5) * 16777216, R) end
    local bw = S.border and (tonumber(S.border_w) or 1) or 0
    if bw > 0 then rbox(-bw, -bw, hw + 2 * bw, ph + 2 * bw, C('hud_border'), R + bw) end
    rbox(0, 0, hw, ph, C('hud_bg'), R)
    local lw, lc = tonumber(S.line_w) or 2, C('hud_line')
    if S.line_pos == 1 then box(R, 0, hw - 2 * R, lw, lc)
    elseif S.line_pos == 2 then box(R, ph - lw, hw - 2 * R, lw, lc)
    elseif S.line_pos == 3 then box(0, R, lw, ph - 2 * R, lc) end

    -- полоски здоровья и брони
    local inset = tonumber(S.bar_inset) or 8
    local iw = hw - 2 * inset
    local rr = S.bar_round and math.min(2, math.floor(barh / 2)) or 0
    local function bar(frac, colfill, yy)
        frac = math.max(0, math.min(1, frac))
        local back = C('hud_back')
        local nseg = math.floor(tonumber(S.bar_seg) or 0)
        if nseg > 1 then
            local sw_ = (iw - (nseg - 1)) / nseg
            local filled = math.floor(frac * nseg + 0.5)
            if frac > 0 and filled == 0 then filled = 1 end
            for i = 1, nseg do
                local isfill = (S.bar_dir == 0) and (i <= filled) or (i > nseg - filled)
                rbox(inset + (i - 1) * (sw_ + 1), yy, sw_, barh, isfill and colfill or back, rr)
            end
        else
            rbox(inset, yy, iw, barh, back, rr)
            local len = math.floor(iw * frac)
            if len > 0 then rbox((S.bar_dir == 0) and inset or (inset + iw - len), yy, len, barh, colfill, rr) end
        end
    end
    local by = (S.bar_pos == 2) and padt or (padt + th + tgap)
    if show_ar then
        bar(armor / 100, C('hud_armor'), by)
        by = by + barh + bgap
    end
    if S.bars_hp then bar((ctx.hp or 0) / math.max(1, ctx.hpmax or 100), C('hud_health'), by) end

    local ops = shapes
    for _, t in ipairs(texts) do ops[#ops + 1] = t end
    return {ops = ops, w = hw, h = ph, shift = (tonumber(S.width) or 357) - hw, shadow = math.floor(0x99 * op + 0.5) * 16777216}
end

-- отрисовка в игре (render-функции MoonLoader)
function ICA_HUD.drawReal(fr, hx, hy)
    local S = mainIni.hs
    local ox = hx + fr.shift
    local off = tonumber(S.text_shadow_off) or 1
    for _, o in ipairs(fr.ops) do
        if o[1] == 'b' then
            renderDrawBox(ox + o[2], hy + o[3], o[4], o[5], o[6])
        else
            if S.text_shadow then renderFontDrawText(font_hud, o[2], ox + o[3] + off, hy + o[4] + off, fr.shadow) end
            renderFontDrawText(font_hud, o[2], ox + o[3], hy + o[4], o[5])
        end
    end
end

local defaultIni = {
    config = {
        cstream = false, -- Чекер контрактов в зоне стрима
        autoscreen = false, -- Авто-скриншот
        automobile = false, -- Авто-пополнение счёта моб. телефона
        autoburger = false, -- Авто-пополнение сытости
        autofill = false, -- Автоматическая заправка транспорта
        customid = false, -- Кастомный [ /id ]
        s_speed = false, -- Скрывать ли серверный спидометр
        customctstr = false, -- Кастомные строки о контрактах
        macrosses = true, -- Работают ли макросы
        metka = false, -- Метка на голове игрока в [ /cfd ]
        afkcheck = true, -- Чекер AFK игрока из [ /cfd ]
        autofind = true, -- Автоматический поиск игрока из [ /cfd ]
        without_screen = false, -- Скрывать ли скрипт при скриншоте
        ooc_only = false, -- OOC-чат по умолчанию
        search_other_servers = false, -- Работа поиска [ /cfd ] на других серверах
        onlypp = false, -- Работа скрипта только на сервере Pears Project
        autolib_download = true, -- докачивать недостающие библиотеки и шрифты при запуске
        autoupdate = true, -- проверять обновления скрипта при запуске
        anonymizer = false, -- Статус анонимайзера
        shud = false, -- Статус отображения стандартного HUD GTA: San Andreas
        hud = true, -- Статус отображения кастомного HUD
        hud_off = false, -- Полностью отключить HUD скрипта (останется HUD сервера)
        screen_type = false, -- Тип скриншота (встроенный модуль или имитация нажатия клавиш)
        fullhudhp = false, -- Количество HP в кастомном HUD
        points_ammo = 0.5, -- Баллы за доставку боеприпасов
        points_contracts = 2, -- Баллы за выполнение контрактов,
        hyperloop_dialog_id = 30000,
        hyperloop_disabled = false,
        agivec = false,
        ct_menu = true -- меню контрактов в стиле скрипта вместо диалога
    },

    regexs = {
        agent_rank_and_mask_stats = ''
    },

    agivec = {
        nil
    },

    agent_info = {
        acc_id = nil,
        acc_rank = nil
    },

    stats = {
        nil
    },

    nicks = {
        nil
    },

    i_chat = {
        channel = 1, -- Канал для чата
    },
    
    temp = {
        nametag = true,
        fakenick = false,
        accept_ct = 'Nick_Name',
        last_ct = 'Nick_Name'
    },

    chat = {
        misli = true,
        p_adm = true,
        frac = true,
        fam = true,
        ads = true,
        invites = true,
        gos_ads = true,
        a_adm = true,
        news_cnn = true,
        news_sekta = true,
        hit_ads = true,
        propose = true
    },

    weapons = {
        [1] = 'Fist',
        [2] = 'Brass Knuckles',
        [3] = 'Golf Club',
        [4] = 'Nitestick',
        [5] = 'Knife',
        [6] = 'Baseball Bat',
        [7] = 'Shovel',
        [8] = 'Pool Cue',
        [9] = 'Kantana',
        [10] = 'Chainsaw',
        [11] = 'Purple Dildo',
        [12] = 'Short Vibrator',
        [13] = 'Long Vibrator',
        [14] = 'White Dildo',
        [15] = 'Flowers',
        [16] = 'Cane',
        [17] = 'Grenade',
        [18] = 'Tear Gas',
        [19] = 'Molotov Cocktail',
        [22] = '9mm Pistol',
        [23] = 'Silenced 9mm',
        [24] = 'Desert Eagle',
        [25] = 'Shotgun',
        [26] = 'Sawn-off Shotgun',
        [27] = 'Combat Shotgun',
        [28] = 'Micro Uzi',
        [29] = 'MP5',
        [30] = 'AK-47',
        [31] = 'M4',
        [32] = 'Tec-9',
        [33] = 'Country Rifle',
        [34] = 'Sniper Rifle',
        [35] = 'RPG',
        [36] = 'HS Rocket',
        [37] = 'Flamethrower',
        [38] = 'Minigun',
        [39] = 'Satchel Charge',
        [40] = 'Detonator',
        [41] = 'Spraycan',
        [42] = 'Fire Extinguisher',
        [43] = 'Camera',
        [44] = 'Night Vision',
        [45] = 'Thermal Goggles',
        [46] = 'Parachute'      
    },

    theme = ICA_TH.defaultsTable(),
    hs = ICA_HS.defaults(),

    hud = {
        xpos = sw - 370,
        ypos = sh - 44
    },

    afk = {
        xpos = sw - 370,
        ypos = sh - 120
    },

    macrosses = {
        send_ad = 90 .. ' + ' .. 221,
        members = 90 ..' + '.. 186,
        contracts1 = 90 ..' + '.. 222, -- /contractas1
        contracts2 = 90 ..' + '.. 219, -- /contractas2
        cancel = 90 .. ' + '.. 190,
        myc = 90 .. ' + '.. 188,
        invis = 88 .. ' + '.. 90,
        admins = 90 .. ' + '.. 75,
        setting = 35,
        screen = 119,
        find = 88 .. ' + '.. 87,
        nametag = 90 .. ' + ' .. 66,
        tempname_real = 90 .. ' + ' .. 52
    },

    tempname = {
        contracts = 'Nick_Name',
        trainings = 'Nick_Name'
    }
}
local script_directory = getWorkingDirectory().. '/config/ICA Helper'
if not doesDirectoryExist(script_directory) then createDirectory(script_directory) end
config_path = script_directory..'/hh_config.ini'
if not doesFileExist(config_path) then io.open(config_path, 'w'):close() end
mainIni = inicfg.load(defaultIni, config_path)
if mainIni.config.hud_off == nil then mainIni.config.hud_off = false end
-- «Отключить весь HUD скрипта» заменён переключателем «HUD скрипта»: старая настройка переносится
if mainIni.config.hud_off then mainIni.config.hud, mainIni.config.shud = false, true end
mainIni.config.hud_off = not mainIni.config.hud
mainIni.theme = mainIni.theme or {}
mainIni.nicks = mainIni.nicks or {}
mainIni.rp = nil
-- миграция макросов: часть удалена, «Список контрактов» разделён на /contractas1 и /contractas2
do
    local M = mainIni.macrosses
    if M then
        if M.contracts ~= nil and M.contracts1 == nil then M.contracts1 = M.contracts end
        for _, k in ipairs({'contracts', 'boot', 'cartp1', 'cartp2', 'careng1', 'careng2', 'getct', 'takect', 'tempname_contracts', 'tempname_trainings'}) do M[k] = nil end
    end
end
for k, v in pairs(ICA_TH.defaultsTable()) do if mainIni.theme[k] == nil then mainIni.theme[k] = v end end
----------------------------------------------
local t_libs = {
    {getWorkingDirectory()..'/lib/samp/events.lua', 'https://drive.google.com/uc?export=download&confirm=no_antivirus&id=1kuVw9Xa7E1M98RsdNSKmz6lrwYbPjS3n'}, 
    {getWorkingDirectory()..'/lib/samp/raknet.lua', 'https://drive.google.com/uc?export=download&confirm=no_antivirus&id=19SDu3jppFDbyETq2mydyY5DWF-XliQms'}, 
    {getWorkingDirectory()..'/lib/samp/synchronization.lua', 'https://drive.google.com/uc?export=download&confirm=no_antivirus&id=14MlJzPInNGDH6mRFgw55Y4JepzGNe52M'},
    {getWorkingDirectory()..'/lib/samp/events/bitstream_io.lua', 'https://drive.google.com/uc?export=download&confirm=no_antivirus&id=1Un2LIzOUDFb0K5vAHWmGFEzPOVi8gIh4'}, 
    {getWorkingDirectory()..'/lib/samp/events/core.lua', 'https://drive.google.com/uc?export=download&confirm=no_antivirus&id=1mFatf6ENz6tZ9h6-S7C2u7P_hGDz9fnm'}, 
    {getWorkingDirectory()..'/lib/samp/events/extra_types.lua', 'https://drive.google.com/uc?export=download&confirm=no_antivirus&id=1VyGAQQGre4dlWTdomaXvXSYgFhmj-2zh'}, 
    {getWorkingDirectory()..'/lib/samp/events/handlers.lua', 'https://drive.google.com/uc?export=download&confirm=no_antivirus&id=1w3GsmVfK5TOTb9q9ZdvhW12X4b2aCnTq'}, 
    {getWorkingDirectory()..'/lib/samp/events/utils.lua', 'https://drive.google.com/uc?export=download&confirm=no_antivirus&id=1e7QwgTjmsqQ5aWDrVZqfB3i_19cxgE__'},
    {getWorkingDirectory()..'/lib/imgui.lua', 'https://drive.google.com/uc?export=download&confirm=no_antivirus&id=1JS89vIYW_N3_7mr_LSKToGa7HQwDsJs4'}, 
    {getWorkingDirectory()..'/lib/MoonImGui.dll', 'https://drive.google.com/uc?export=download&confirm=no_antivirus&id=1LMK3Z6GdllQHwxLWQuK1Us41-Mae6fo4'},
    {getWorkingDirectory()..'/lib/mimgui/cdefs.lua', 'https://drive.google.com/uc?export=download&confirm=no_antivirus&id=1pahtOPlEinpKcu2ttdhDStm2WF0a0pyP'}, 
    {getWorkingDirectory()..'/lib/mimgui/cimguidx9.dll', 'https://drive.google.com/uc?export=download&confirm=no_antivirus&id=1ak5-rIMZG13SYm0bG9n1LfxqocOJI4xH'}, 
    {getWorkingDirectory()..'/lib/mimgui/dx9.lua', 'https://drive.google.com/uc?export=download&confirm=no_antivirus&id=1KiUKbpDIk1CrmUfLvMYemgyluDJA4Uvg'}, 
    {getWorkingDirectory()..'/lib/mimgui/imgui.lua', 'https://drive.google.com/uc?export=download&confirm=no_antivirus&id=1Ps5X0WVH-DNASFP5h8z88dG9VUDL89gL'},
    {getWorkingDirectory()..'/lib/mimgui/init.lua', 'https://drive.google.com/uc?export=download&confirm=no_antivirus&id=1zx1tCzp5fccyipVFABMtAwWfRfBYjL-I'},
    {getWorkingDirectory()..'/lib/mimgui_addons.lua', 'https://drive.google.com/uc?export=download&confirm=no_antivirus&id=1FFecIy2jmqYY2Nv_AMQ-CMuTvuUzq8gy'},
    {getWorkingDirectory()..'/lib/screenshot.lua', 'https://drive.google.com/uc?export=download&confirm=no_antivirus&id=19JbXWeHDC4lJSWfRfG0-v6_yZd4bAmd_'},
    {getWorkingDirectory()..'/lib/asyncoperations.lua', 'https://drive.google.com/uc?export=download&confirm=no_antivirus&id=1Ys_G4ZCbWHIa64Km59nYdqwJ0EoqaZFv'},
    {getWorkingDirectory()..'/lib/handlers.lua', 'https://drive.google.com/uc?export=download&confirm=no_antivirus&id=10Jm-3gcEIn3y_LKxIruIVrsDwz7D0XOp'},
    {getWorkingDirectory()..'/lib/util.lua', 'https://drive.google.com/uc?export=download&confirm=no_antivirus&id=1YXXcxaEOkgeW0_DP8nS4CKReZ_9BXAIB'},
    {getWorkingDirectory()..'/lib/fAwesome5.lua', 'https://drive.google.com/uc?export=download&confirm=no_antivirus&id=1o9egT4D_JY-q5nRurgZW8N51fJyopixY'},
    {getWorkingDirectory()..'/lib/fa-solid-900.ttf', 'https://drive.google.com/uc?export=download&confirm=no_antivirus&id=1wjXtJnbzuWCOA9UUspVU5xcXgXFk2Lrj'},
    {getWorkingDirectory()..'/lib/fa5.ttf', 'https://drive.google.com/uc?export=download&confirm=no_antivirus&id=1FpDUiInkHiax2vU9pZJxpNYiAdHg-JUb'},
    {getWorkingDirectory()..'/lib/fontawesome-webfont.ttf', 'https://drive.google.com/uc?export=download&confirm=no_antivirus&id=1oyC4nVhejdlSgOT-ojLxlgRkWrQFh4Pm'},
    {script_directory..'/fonts/BAHNSCHRIFT_LIGHT.ttf', 'https://drive.google.com/uc?export=download&confirm=no_antivirus&id=17SX8dyh-a3kUzx7Fg_qTBoAGQockzrtH'},
    {script_directory..'/fonts/BAHNSCHRIFT_REGULAR.ttf', 'https://drive.google.com/uc?export=download&confirm=no_antivirus&id=1xQCFopg4zy2RY5M0e5Xw1TgM0KOWAe-b'},
}

if mainIni.config.autolib_download then
    for _, v in pairs(t_libs) do
        local path, url = v[1], v[2]
        local dir_path = path:match('(.+)%/')
        if not doesDirectoryExist(dir_path) then createDirectory(dir_path) end
        if not doesFileExist(path) then
            lua_thread.create(function ()
                --print('Попытка скачивания недостающего файла: "' .. path:match('.+%/(.+)') .. '"')
                downloadUrlToFile(url, path, function(id, status) end)
                wait(3000)
                loadLibs()
                --thisScript():reload()
            end)
        end
    end
end
--------------------------------
local currentdate = os.date("*t")
encoding.default = 'CP1251'
local u8 = encoding.UTF8
local getBonePosition = ffi.cast("int (__thiscall*)(void*, float*, int, bool)", 0x5E4280)
local new, str, sizeof = imgui.new, ffi.string, ffi.sizeof
local ScriptMainMenu, freezePlayer, removeCursor = new.bool(), new.bool(), new.bool()
local sizeX, sizeY = getScreenResolution()
local MenuListID = 0
local carmenu_count = 0
local engineID, lockID = 0, 0
font = renderCreateFont('Bahnschrift Bold', 10) -- подключение шрифта для большей части надписей
font_hud = renderCreateFont("BigNoodleTitlingCyr", 16) -- подключение шрифта для остального текста

--local auth_u, auth_p = 'Не задано', 'Не задано' -- переменные для авторизации в системе
local nkeys_bind = {} -- хранит id клавиш при изменении макроса
local anonymizer_path = script_directory..'/anonymizer' -- путь к настройкам анонимайзера
local D_SETCOLOR = 7130 -- диалог для выбора цвета
local D_INVALID = 7131 -- диалог, использующийся для вывода информации
local D_AUTH_MAIN = 7145 -- диалог для авторизации в системе
local D_AUTH_INPUT = 7146 -- диалог для ввода данных при авторизации в системе
local D_CHAT_SET = 7147 -- диалог для настройки чата (канал и т.д.)
local time_find = os.clock() -- таймер /find
local time_stream = os.clock() -- таймер чекера контрактов в зоне стрима
local dialog_cooldown = 0 -- задержка для избежания проблем с некликабельными диалоговыми окнами
local cfd -- хранит ID жертвы
local c_ids = {} -- хранит список из [/contractas]
local anonymizer_names = {} -- хранит ники из анонимайзера
local weapons_list = {} -- хранит названия оружий для кастомного HUD
local macrosses_list = {} -- хранит ID клавиш для макросов
local lastdamage = {} -- хранит информацию о последнем попадании
local car = {
    engine = false,
    light = false,
    lock = false,
    sport = false,
    health = 1000,
    fuel = 100,
    speed = 0
}

function char_to_hex(str)
    return string.format("%%%02X", string.byte(str))
end
function url_encode(str)
    local str = string.gsub(str, "\\", "\\")
    local str = string.gsub(str, "([^%w])", char_to_hex)
    return str
end

sampUnregisterChatCommand('q')
sampRegisterChatCommand('q', function()
    if doesFileExist(getGameDirectory()..'/gtasa.exe') then
        os.execute('taskkill /IM gtasa.exe /F')
    else
        os.execute('taskkill /IM gta_sa.exe /F')
    end
end)

--[[sampRegisterChatCommand('getpos', function(arg)
    if #arg > 0 then
        local x, y, z = getCharCoordinates(PLAYER_PED)
        local f = io.open(getWorkingDirectory()..'/positions.txt', 'a')
        local string = x..', '..y..', '..(z - 1)..' | '..arg
        f:write('\n'..string)
        f:close()
        scriptMessage("Позиция сохранена: "..string)
    else
        scriptMessage("Укажите название сохраняемой позиции.")
    end
end)]]

function scriptMessage(msg)
    return sampAddChatMessage('{CCCCCC}[ {850000}ICA Helper'..' {CCCCCC}]: '..msg, 0xCCCCCC)
end

function getAgentInfo()
    if thispp then
        openStats = true
        sampSendChat('/stats')
    end
end

function imgui.TextColoredRGB(text)
    local style = imgui.GetStyle()
    local colors = style.Colors
    local ImVec4 = imgui.ImVec4

    local explode_argb = function(argb)
        local a = bit.band(bit.rshift(argb, 24), 0xFF)
        local r = bit.band(bit.rshift(argb, 16), 0xFF)
        local g = bit.band(bit.rshift(argb, 8), 0xFF)
        local b = bit.band(argb, 0xFF)
        return a, r, g, b
    end

    local getcolor = function(color)
        if color:sub(1, 6):upper() == 'SSSSSS' then
            local r, g, b = colors[1].x, colors[1].y, colors[1].z
            local a = tonumber(color:sub(7, 8), 16) or colors[1].w * 255
            return ImVec4(r, g, b, a / 255)
        end
        local color = type(color) == 'string' and tonumber(color, 16) or color
        if type(color) ~= 'number' then return end
        local r, g, b, a = explode_argb(color)
        return imgui.ImVec4(r/255, g/255, b/255, a/255)
    end

    local render_text = function(text_)
        for w in text_:gmatch('[^\r\n]+') do
            local text, colors_, m = {}, {}, 1
            w = w:gsub('{(......)}', '{%1FF}')
            while w:find('{........}') do
                local n, k = w:find('{........}')
                local color = getcolor(w:sub(n + 1, k - 1))
                if color then
                    text[#text], text[#text + 1] = w:sub(m, n - 1), w:sub(k + 1, #w)
                    colors_[#colors_ + 1] = color
                    m = n
                end
                w = w:sub(1, n - 1) .. w:sub(k + 1, #w)
            end
            if text[0] then
                for i = 0, #text do
                    imgui.TextColored(colors_[i] or colors[1], text[i])
                    imgui.SameLine(nil, 0)
                end
                imgui.NewLine()
            else imgui.Text(w) end
        end
    end

    render_text(u8(text))
end

function imgui.CenterTextColoredRGB(text)
    local width = imgui.GetWindowWidth()
    local style = imgui.GetStyle()
    local colors = style.Colors
    local ImVec4 = imgui.ImVec4

    local explode_argb = function(argb)
        local a = bit.band(bit.rshift(argb, 24), 0xFF)
        local r = bit.band(bit.rshift(argb, 16), 0xFF)
        local g = bit.band(bit.rshift(argb, 8), 0xFF)
        local b = bit.band(argb, 0xFF)
        return a, r, g, b
    end

    local getcolor = function(color)
        if color:sub(1, 6):upper() == 'SSSSSS' then
            local r, g, b = colors[1].x, colors[1].y, colors[1].z
            local a = tonumber(color:sub(7, 8), 16) or colors[1].w * 255
            return ImVec4(r, g, b, a / 255)
        end
        local color = type(color) == 'string' and tonumber(color, 16) or color
        if type(color) ~= 'number' then return end
        local r, g, b, a = explode_argb(color)
        return imgui.ImVec4(r/255, g/255, b/255, a/255)
    end

    local render_text = function(text_)
        for w in text_:gmatch('[^\r\n]+') do
            local textsize = w:gsub('{.-}', '')
            local text_width = imgui.CalcTextSize(u8(textsize))
            imgui.SetCursorPosX( width / 2 - text_width .x / 2 )
            local text, colors_, m = {}, {}, 1
            w = w:gsub('{(......)}', '{%1FF}')
            while w:find('{........}') do
                local n, k = w:find('{........}')
                local color = getcolor(w:sub(n + 1, k - 1))
                if color then
                    text[#text], text[#text + 1] = w:sub(m, n - 1), w:sub(k + 1, #w)
                    colors_[#colors_ + 1] = color
                    m = n
                end
                w = w:sub(1, n - 1) .. w:sub(k + 1, #w)
            end
            if text[0] then
                for i = 0, #text do
                    imgui.TextColored(colors_[i] or colors[1], u8(text[i]))
                    imgui.SameLine(nil, 0)
                end
                imgui.NewLine()
            else
                imgui.Text(u8(w))
            end
        end
    end
    render_text(text)
end

function imgui.TextQuestion(text)
    imgui.TextDisabled("(?)")
    if imgui.IsItemHovered() then
        imgui.BeginTooltip()
        local p = imgui.GetCursorScreenPos()
        imgui.SetCursorScreenPos(imgui.ImVec2(p.x + 14,p.y + 14))
        imgui.PushTextWrapPos(450)
        imgui.TextUnformatted(text)
        local p = imgui.GetCursorScreenPos()
        local obrez = imgui.GetFont():CalcTextSizeA(imgui.GetFont().FontSize,450,450,text).x
        imgui.SetCursorScreenPos(imgui.ImVec2(p.x + obrez + 28,p.y + 14))
        imgui.PopTextWrapPos()
        imgui.EndTooltip()
    end
end
function imgui.Hint(text)
    if imgui.IsItemHovered() then
		imgui.PushStyleVarFloat(imgui.StyleVar.WindowRounding, 12.0)
			imgui.BeginTooltip()
			local p = imgui.GetCursorScreenPos()
			imgui.SetCursorScreenPos(imgui.ImVec2(p.x + 14,p.y + 14))
			imgui.PushTextWrapPos(450)
			imgui.TextUnformatted(text)
			local p = imgui.GetCursorScreenPos()
			local obrez = imgui.GetFont():CalcTextSizeA(imgui.GetFont().FontSize,450,450,text).x
			imgui.SetCursorScreenPos(imgui.ImVec2(p.x + obrez + 28,p.y + 14))
			imgui.PopTextWrapPos()
			imgui.EndTooltip()
		imgui.PopStyleVar()
    end
end
function imgui.CenterColumnTitleText(text)
    imgui.SetCursorPosX((imgui.GetColumnOffset() + (imgui.GetColumnWidth() / 2)) - imgui.CalcTextSize(text).x / 2)
    imgui.TextColored(imgui.ImVec4(0.09, 0.09, 0.43, 1.0), text)
end
function imgui.CenterColumnText(text)
    imgui.SetCursorPosX((imgui.GetColumnOffset() + (imgui.GetColumnWidth() / 2)) - imgui.CalcTextSize(text).x / 2)
    imgui.Text(text)
end
function imgui.CenterColumnTextColored(color, text)
    imgui.SetCursorPosX((imgui.GetColumnOffset() + (imgui.GetColumnWidth() / 2)) - imgui.CalcTextSize(text).x / 2)
    imgui.TextColored(color, text)
end
function imgui.CreatePaddingX(padding_custom)
	padding_custom = padding_custom or 8 
	imgui.SetCursorPosX(imgui.GetCursorPos().x + padding_custom)
end
function imgui.CreatePaddingY(padding_custom)
	padding_custom = padding_custom or 8
	imgui.SetCursorPosY(imgui.GetCursorPos().y + padding_custom)
end
function imgui.CreatePadding(padding_custom,padding_custom2)
	padding_custom, padding_custom2 = padding_custom or 8, padding_custom2 or 8
	imgui.CreatePaddingX(padding_custom)
	imgui.CreatePaddingY(padding_custom2)
end

-- ==================== ИНТЕРФЕЙС МЕНЮ ====================
-- Боковая навигация + карточки с переключателями. Картинки не используются: всё рисуется кодом.
ICA_UI = {anim = {}, F = {}, ROW = 28, PAD = 14, HEAD = 38, GAP = 14, SB = 196}

function ICA_UI.mix(c1, c2, t)
    return imgui.ImVec4(c1.x + (c2.x - c1.x) * t, c1.y + (c2.y - c1.y) * t, c1.z + (c2.z - c1.z) * t, c1.w + (c2.w - c1.w) * t)
end

function ICA_UI.u32(v) return imgui.ColorConvertFloat4ToU32(v) end
function ICA_UI.k32(key, alpha) return imgui.ColorConvertFloat4ToU32(ICA_TH.vec(key, alpha)) end

function ICA_UI.onAccent() -- цвет текста на акцентной заливке
    local c = ICA_TH.get('accent')
    if (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) > 0.62 then return imgui.ImVec4(0.07, 0.08, 0.10, 1.0) end
    return imgui.ImVec4(1.0, 1.0, 1.0, 1.0)
end

function ICA_UI.closeMenu()
    ScriptMainMenu[0] = false
    lockPlayerControl(false)
    inicfg.save(mainIni, config_path)
end

-- общий стиль окна (цвета берутся из настроек оформления)
function ICA_UI.pushStyle()
    local C, V = imgui.Col, imgui.StyleVar
    local th = ICA_TH
    local nc, nv = 0, 0
    local function pc(idx, key, alpha) imgui.PushStyleColor(idx, th.vec(key, alpha)); nc = nc + 1 end
    local function pvf(idx, val) imgui.PushStyleVarFloat(idx, val); nv = nv + 1 end
    local function pv2(idx, x, y) imgui.PushStyleVarVec2(idx, imgui.ImVec2(x, y)); nv = nv + 1 end

    pc(C.Text, 'text'); pc(C.TextDisabled, 'text_dim')
    pc(C.WindowBg, 'window_bg'); pc(C.ChildBg, 'window_bg', 0.0); pc(C.PopupBg, 'card_bg', 1.0)
    pc(C.Border, 'border')
    pc(C.FrameBg, 'sidebar_bg', 1.0); pc(C.FrameBgHovered, 'border', 1.0); pc(C.FrameBgActive, 'border', 1.0)
    pc(C.Button, 'accent', 0.85); pc(C.ButtonHovered, 'accent', 1.0); pc(C.ButtonActive, 'accent', 0.7)
    pc(C.Header, 'accent', 0.25); pc(C.HeaderHovered, 'accent', 0.35); pc(C.HeaderActive, 'accent', 0.45)
    pc(C.SliderGrab, 'accent', 1.0); pc(C.SliderGrabActive, 'accent', 0.8)
    pc(C.CheckMark, 'accent', 1.0); pc(C.Separator, 'border', 1.0)
    pc(C.ScrollbarBg, 'window_bg', 0.0); pc(C.ScrollbarGrab, 'border', 1.0)
    pc(C.ScrollbarGrabHovered, 'text_dim', 0.6); pc(C.ScrollbarGrabActive, 'accent', 1.0)

    local r = tonumber(mainIni.theme.rounding) or 10
    pvf(V.WindowRounding, r); pvf(V.ChildRounding, math.max(0, r - 2)); pvf(V.PopupRounding, math.max(0, r - 3))
    pvf(V.FrameRounding, 6); pvf(V.GrabRounding, 6); pvf(V.ScrollbarRounding, 6)
    pvf(V.WindowBorderSize, 1); pvf(V.ChildBorderSize, 1); pvf(V.PopupBorderSize, 1); pvf(V.FrameBorderSize, 0)
    pvf(V.ScrollbarSize, 8); pvf(V.GrabMinSize, 14)
    pv2(V.FramePadding, 8, 5); pv2(V.ItemSpacing, 10, 8); pv2(V.ItemInnerSpacing, 8, 6)
    return nc, nv
end

-- ---------- виджеты ----------

-- карточка: заголовок с акцентной чёрточкой, внутри body()
function ICA_UI.card(id, title, x, y, w, h, body)
    local U = ICA_UI
    imgui.SetCursorPos(imgui.ImVec2(x, y))
    imgui.PushStyleColor(imgui.Col.ChildBg, ICA_TH.vec('card_bg'))
    imgui.PushStyleVarVec2(imgui.StyleVar.WindowPadding, imgui.ImVec2(0, 0))
    imgui.BeginChild('##card_' .. id, imgui.ImVec2(w, h), true, imgui.WindowFlags.NoScrollbar + imgui.WindowFlags.NoScrollWithMouse)
    imgui.PopStyleVar()
    imgui.PopStyleColor()
    imgui.PushStyleVarVec2(imgui.StyleVar.ItemSpacing, imgui.ImVec2(8, 0))

    local dl = imgui.GetWindowDrawList()
    local p = imgui.GetWindowPos()
    dl:AddRectFilled(imgui.ImVec2(p.x + U.PAD, p.y + 13), imgui.ImVec2(p.x + U.PAD + 3, p.y + 27), U.k32('accent', 1.0), 2)
    imgui.PushFont(U.F.title)
    imgui.SetCursorPos(imgui.ImVec2(U.PAD + 11, 9))
    imgui.Text(u8(title))
    imgui.PopFont()
    imgui.SetCursorPos(imgui.ImVec2(U.PAD, U.HEAD))
    body()

    imgui.PopStyleVar()
    imgui.EndChild()
end

-- переключатель во всю ширину строки: подпись слева, бегунок справа
function ICA_UI.switch(id, label, v, hint)
    local U = ICA_UI
    imgui.SetCursorPosX(U.PAD)
    local dl = imgui.GetWindowDrawList()
    local p = imgui.GetCursorScreenPos()
    local w, h = imgui.GetWindowWidth() - 2 * U.PAD, U.ROW
    local pressed = imgui.InvisibleButton('##sw_' .. id, imgui.ImVec2(w, h))
    local hovered = imgui.IsItemHovered()
    if pressed then v[0] = not v[0] end

    local target = v[0] and 1 or 0
    local a = U.anim[id]
    if a == nil then a = target end
    a = a + (target - a) * math.min(1, imgui.GetIO().DeltaTime * 16)
    U.anim[id] = a

    local tw, th = 34, 18
    local tx, ty = p.x + w - tw, p.y + (h - th) / 2
    local off = U.mix(ICA_TH.vec('card_bg', 1.0), ICA_TH.vec('text_dim', 1.0), 0.38)
    local track = U.mix(off, ICA_TH.vec('accent', 1.0), a)
    if hovered then track = U.mix(track, imgui.ImVec4(1, 1, 1, 1), 0.10) end
    dl:AddRectFilled(imgui.ImVec2(tx, ty), imgui.ImVec2(tx + tw, ty + th), U.u32(track), th / 2)
    dl:AddCircleFilled(imgui.ImVec2(tx + th / 2 + a * (tw - th), ty + th / 2), th / 2 - 3, U.u32(imgui.ImVec4(1, 1, 1, 1)), 20)

    local txt = u8(label)
    local ts = imgui.CalcTextSize(txt)
    dl:AddText(imgui.ImVec2(p.x, p.y + (h - ts.y) / 2), U.k32('text', hovered and 1.0 or 0.88), txt)
    if hint and hovered then imgui.Hint(u8(hint)) end
    return pressed
end

-- кнопка в текущей позиции курсора
function ICA_UI.btnRaw(id, text, w, h, primary)
    local U = ICA_UI
    local dl = imgui.GetWindowDrawList()
    local p = imgui.GetCursorScreenPos()
    local pressed = imgui.InvisibleButton('##btn_' .. id, imgui.ImVec2(w, h))
    local hovered, held = imgui.IsItemHovered(), imgui.IsItemActive()
    local a, b = imgui.ImVec2(p.x, p.y), imgui.ImVec2(p.x + w, p.y + h)
    local txtcol
    if primary then
        local col = ICA_TH.vec('accent', 1.0)
        if held then col = U.mix(col, imgui.ImVec4(0, 0, 0, 1), 0.18) elseif hovered then col = U.mix(col, imgui.ImVec4(1, 1, 1, 1), 0.12) end
        dl:AddRectFilled(a, b, U.u32(col), 8)
        txtcol = U.u32(U.onAccent())
    else
        local k = held and 0.16 or (hovered and 0.11 or 0.06)
        dl:AddRectFilled(a, b, U.u32(U.mix(ICA_TH.vec('card_bg', 1.0), ICA_TH.vec('text', 1.0), k)), 8)
        dl:AddRect(a, b, U.k32('border', 1.0), 8)
        txtcol = U.k32('text', 1.0)
    end
    local txt = u8(text)
    local ts = imgui.CalcTextSize(txt)
    dl:AddText(imgui.ImVec2(p.x + (w - ts.x) / 2, p.y + (h - ts.y) / 2), txtcol, txt)
    return pressed
end

-- кнопка: opts = {h =, primary =, w =, x =, y =}
function ICA_UI.button(id, text, opts)
    local U = ICA_UI
    opts = opts or {}
    if opts.y then imgui.SetCursorPosY(opts.y) end
    imgui.SetCursorPosX(opts.x or U.PAD)
    return U.btnRaw(id, text, opts.w or (imgui.GetWindowWidth() - 2 * U.PAD), opts.h or 32, opts.primary)
end

-- открыть меню сразу на нужной вкладке (используется командами и бывшими диалогами)
function ICA_UI.openTab(id)
    MenuListID = id
    ScriptMainMenu[0] = true
    lockPlayerControl(true)
end

-- строка списка (выбор дня и т.п.)
function ICA_UI.listRow(id, left, right, selected)
    local U = ICA_UI
    local dl = imgui.GetWindowDrawList()
    local p = imgui.GetCursorScreenPos()
    local w, h = imgui.GetWindowWidth() - 12, 30
    local pressed = imgui.InvisibleButton('##lr_' .. id, imgui.ImVec2(w, h))
    local hovered = imgui.IsItemHovered()
    if selected or hovered then
        dl:AddRectFilled(p, imgui.ImVec2(p.x + w, p.y + h), U.k32('accent', selected and 0.16 or 0.07), 6)
    end
    local l = u8(left)
    local ls = imgui.CalcTextSize(l)
    dl:AddText(imgui.ImVec2(p.x + 10, p.y + (h - ls.y) / 2), U.k32(selected and 'accent' or 'text', 1.0), l)
    if right then
        local r = u8(right)
        local rs = imgui.CalcTextSize(r)
        dl:AddText(imgui.ImVec2(p.x + w - 10 - rs.x, p.y + (h - rs.y) / 2), U.k32('accent', 1.0), r)
    end
    return pressed
end

-- строка «подпись слева, значение справа» (без взаимодействия)
function ICA_UI.rowText(left, lcol, right, rcol, h)
    local dl = imgui.GetWindowDrawList()
    local p = imgui.GetCursorScreenPos()
    local w = imgui.GetWindowWidth() - 12
    dl:AddText(imgui.ImVec2(p.x, p.y), lcol, u8(left))
    if right then
        local r = u8(right)
        local ts = imgui.CalcTextSize(r)
        dl:AddText(imgui.ImVec2(p.x + w - ts.x, p.y), rcol, r)
    end
    imgui.Dummy(imgui.ImVec2(w, h or 20))
end

function ICA_UI.kv(label, value)
    local U = ICA_UI
    imgui.SetCursorPosX(U.PAD)
    local dl = imgui.GetWindowDrawList()
    local p = imgui.GetCursorScreenPos()
    local w = imgui.GetWindowWidth() - 2 * U.PAD
    local ls, vs = u8(label), u8(value)
    local vts = imgui.CalcTextSize(vs)
    dl:AddText(imgui.ImVec2(p.x, p.y + 5), U.k32('text_dim', 1.0), ls)
    dl:AddText(imgui.ImVec2(p.x + w - vts.x, p.y + 5), U.k32('text', 1.0), vs)
    imgui.Dummy(imgui.ImVec2(w, U.ROW))
end

function ICA_UI.caption(text)
    imgui.SetCursorPosX(ICA_UI.PAD)
    imgui.PushFont(ICA_UI.F.small)
    imgui.TextColored(ICA_TH.vec('text_dim', 1.0), u8(text))
    imgui.PopFont()
    imgui.Dummy(imgui.ImVec2(0, 6))
end

function ICA_UI.paragraph(text, small)
    imgui.SetCursorPosX(ICA_UI.PAD)
    imgui.PushFont(small and ICA_UI.F.small or ICA_UI.F.body)
    imgui.PushStyleColor(imgui.Col.Text, ICA_TH.vec('text_dim', 1.0))
    imgui.PushTextWrapPos(imgui.GetWindowWidth() - ICA_UI.PAD)
    imgui.TextUnformatted(u8(text))
    imgui.PopTextWrapPos()
    imgui.PopStyleColor()
    imgui.PopFont()
end

function ICA_UI.sliderInt(id, label, ptr, mn, mx, fmt)
    local U = ICA_UI
    U.caption(label)
    imgui.SetCursorPosX(U.PAD)
    imgui.PushItemWidth(imgui.GetWindowWidth() - 2 * U.PAD)
    local changed = imgui.SliderInt('##' .. id, ptr, mn, mx, fmt or '%d px')
    imgui.PopItemWidth()
    imgui.Dummy(imgui.ImVec2(0, 8))
    return changed
end

function ICA_UI.sliderFloat(id, label, ptr, mn, mx, fmt)
    local U = ICA_UI
    U.caption(label)
    imgui.SetCursorPosX(U.PAD)
    imgui.PushItemWidth(imgui.GetWindowWidth() - 2 * U.PAD)
    local changed = imgui.SliderFloat('##' .. id, ptr, mn, mx, fmt or '%.0f px')
    imgui.PopItemWidth()
    imgui.Dummy(imgui.ImVec2(0, 8))
    return changed
end

-- прокручиваемая область внутри карточки
function ICA_UI.scrollArea(id, w, h, fn)
    imgui.SetCursorPosX(ICA_UI.PAD)
    imgui.PushStyleVarVec2(imgui.StyleVar.WindowPadding, imgui.ImVec2(0, 0))
    imgui.BeginChild('##sa_' .. id, imgui.ImVec2(w, h), false)
    imgui.PopStyleVar()
    fn()
    imgui.EndChild()
end

-- строка выбора цвета: квадратик-образец + подпись
function ICA_UI.colorRow(it)
    local U, T = ICA_UI, ICA_TH
    imgui.SetCursorPosX(U.PAD)
    local key = it[1]
    local buf = T.buf[key] or T.syncBuf(key)
    local CEF = imgui.ColorEditFlags
    local flags = (CEF.NoInputs or 0) + (it[4] and (CEF.AlphaBar or 0) or 0)
    local changed
    if it[4] then changed = imgui.ColorEdit4('##th_' .. key, buf, flags) else changed = imgui.ColorEdit3('##th_' .. key, buf, flags) end
    imgui.SameLine(nil, 10)
    imgui.AlignTextToFramePadding()
    imgui.Text(u8(it[2]))
    imgui.Dummy(imgui.ImVec2(0, 5))
    if changed then
        mainIni.theme[key] = T.toHex(buf[0], buf[1], buf[2], buf[3])
        T.dirty = true
    end
end

-- строка готовой темы
function ICA_UI.presetRow(idx, pr)
    local U, T = ICA_UI, ICA_TH
    imgui.SetCursorPosX(U.PAD)
    local dl = imgui.GetWindowDrawList()
    local p = imgui.GetCursorScreenPos()
    local w, h = imgui.GetWindowWidth() - 2 * U.PAD, 30
    local pressed = imgui.InvisibleButton('##pr_' .. idx, imgui.ImVec2(w, h))
    local hovered = imgui.IsItemHovered()
    local active = tostring(mainIni.theme.accent):upper() == pr.colors.accent:upper()
    if active or hovered then
        dl:AddRectFilled(p, imgui.ImVec2(p.x + w, p.y + h), U.k32('accent', active and 0.16 or 0.08), 7)
    end
    local r, g, b = T.parse(pr.colors.accent)
    local wr, wg, wb = T.parse(pr.colors.card_bg)
    dl:AddCircleFilled(imgui.ImVec2(p.x + 22, p.y + h / 2), 8, U.u32(imgui.ImVec4(wr, wg, wb, 1.0)), 20)
    dl:AddCircleFilled(imgui.ImVec2(p.x + 14, p.y + h / 2), 8, U.u32(imgui.ImVec4(r, g, b, 1.0)), 20)
    local txt = u8(pr.name)
    local ts = imgui.CalcTextSize(txt)
    dl:AddText(imgui.ImVec2(p.x + 40, p.y + (h - ts.y) / 2), active and U.k32('accent', 1.0) or U.k32('text', 1.0), txt)
    if pressed then T.applyPreset(pr) end
end

-- миниатюра HUD с текущими цветами
function ICA_UI.hudPreview()
    local U, T = ICA_UI, ICA_TH
    imgui.SetCursorPosX(U.PAD)
    local dl = imgui.GetWindowDrawList()
    local p = imgui.GetCursorScreenPos()
    local w, h = imgui.GetWindowWidth() - 2 * U.PAD, 74
    imgui.Dummy(imgui.ImVec2(w, h))
    dl:AddRectFilled(p, imgui.ImVec2(p.x + w, p.y + h), U.u32(imgui.ImVec4(0.30, 0.34, 0.40, 1.0)), 8)
    local bx, by, bw = p.x + 14, p.y + 12, w - 28
    dl:AddRectFilled(imgui.ImVec2(bx, by), imgui.ImVec2(bx + bw, by + 41), U.u32(T.vec('hud_bg')))
    dl:AddRectFilled(imgui.ImVec2(bx, by), imgui.ImVec2(bx + bw, by + 2), U.k32('hud_line'))
    local ht = U.k32('hud_text')
    dl:AddText(imgui.ImVec2(bx + 8, by + 5), ht, '1 250 000$')
    local s2 = 'DESERT EAGLE (7/35)'
    local ts = imgui.CalcTextSize(s2)
    dl:AddText(imgui.ImVec2(bx + bw - 8 - ts.x, by + 5), ht, s2)
    local iw = bw - 16
    dl:AddRectFilled(imgui.ImVec2(bx + 8, by + 27), imgui.ImVec2(bx + 8 + iw, by + 31), U.k32('hud_back'))
    dl:AddRectFilled(imgui.ImVec2(bx + 8, by + 27), imgui.ImVec2(bx + 8 + iw * 0.7, by + 31), U.k32('hud_armor'))
    dl:AddRectFilled(imgui.ImVec2(bx + 8, by + 34), imgui.ImVec2(bx + 8 + iw, by + 38), U.k32('hud_back'))
    dl:AddRectFilled(imgui.ImVec2(bx + 8, by + 34), imgui.ImVec2(bx + 8 + iw * 0.9, by + 38), U.k32('hud_health'))
    imgui.Dummy(imgui.ImVec2(0, 8))
end

-- пункт боковой навигации
function ICA_UI.navItem(id, title, active, y)
    local U = ICA_UI
    imgui.SetCursorPos(imgui.ImVec2(12, y))
    local dl = imgui.GetWindowDrawList()
    local p = imgui.GetCursorScreenPos()
    local w, h = U.SB - 24, 38
    local pressed = imgui.InvisibleButton('##nav_' .. id, imgui.ImVec2(w, h))
    local hovered = imgui.IsItemHovered()
    if active then
        dl:AddRectFilled(p, imgui.ImVec2(p.x + w, p.y + h), U.k32('accent', 0.16), 8)
        dl:AddRectFilled(imgui.ImVec2(p.x, p.y + 10), imgui.ImVec2(p.x + 3, p.y + h - 10), U.k32('accent', 1.0), 2)
    elseif hovered then
        dl:AddRectFilled(p, imgui.ImVec2(p.x + w, p.y + h), U.k32('text', 0.06), 8)
    end
    imgui.PushFont(U.F.title)
    local txt = u8(title)
    local ts = imgui.CalcTextSize(txt)
    dl:AddText(imgui.ImVec2(p.x + 18, p.y + (h - ts.y) / 2), active and U.k32('accent', 1.0) or U.k32('text', hovered and 1.0 or 0.75), txt)
    imgui.PopFont()
    return pressed
end

-- ---------- страница «Основное» ----------
function ICA_UI.pageMain(colW)
    local U = ICA_UI
    local R, G, HD = U.ROW, U.GAP, U.HEAD
    local x1, x2, x3 = 10, 10 + colW + G, 10 + 2 * (colW + G)

    -- колонка 1
    local y = 0
    local h = HD + 22 + 3 * R + 10 + 32 + 14
    U.card('shots', 'Скриншоты', x1, y, colW, h, function()
        U.caption('Способ сохранения')
        if U.switch('stmod', 'Встроенный модуль', cb_stypemodule, 'Скрипт сам сохраняет скриншот в папку SAMP/screens.') then
            mainIni.config.screen_type = cb_stypemodule[0]
            cb_stypemacross[0] = not mainIni.config.screen_type
        end
        if U.switch('stmac', 'Клавиша из макросов', cb_stypemacross, 'Скрипт нажимает сочетание клавиш, указанное в макросах.') then
            mainIni.config.screen_type = not cb_stypemacross[0]
            cb_stypemodule[0] = mainIni.config.screen_type
        end
        if U.switch('autoscr', 'Авто-скриншот', cb_autoscreen, 'Делать скриншот после выполненного контракта.') then
            mainIni.config.autoscreen = cb_autoscreen[0]
        end
        imgui.Dummy(imgui.ImVec2(0, 10))
        if U.button('shottest', 'Тест скриншота') then
            if mainIni.config.screen_type then
                scriptMessage('Сейчас скрипт использует метод сохранения скриншотов через встроенный в него модуль.')
                scriptMessage('По умолчанию скриншоты сохраняются по этому пути: [GTA San Andreas User Files/SAMP/screens]')
                scriptMessage('Нажмите F4, чтобы скрипт сделал скриншот, либо F5, чтобы выйти из этого режима')
            else
                scriptMessage('После выполненного контракта скрипт автоматически нажимает сочетание клавиш [ '..layoutMacrossString('screen')..' ]')
                scriptMessage('Вам необходимо выбрать это сочетание клавиш в любой программе для сохранения скриншотов')
                scriptMessage('Нажмите F4, чтобы скрипт нажал данное сочетание клавиш, либо F5, чтобы выйти из этого режима')
            end
            test_as = true
            U.closeMenu()
        end
    end)
    y = y + h + G

    h = HD + 4 * R + 10 + 32 + 14
    U.card('hud', 'HUD', x1, y, colW, h, function()
        cb_hud[0] = mainIni.config.hud and true or false
        cb_shud[0] = mainIni.config.shud and true or false
        if U.switch('hud', 'HUD скрипта', cb_hud, 'Свой HUD скрипта: деньги, оружие и транспорт.') then
            mainIni.config.hud = cb_hud[0]
            mainIni.config.hud_off = not cb_hud[0]
        end
        if U.switch('shud', 'Серверный HUD', cb_shud, 'Стандартный HUD GTA: San Andreas (команда /shud). Можно включить вместе с HUD скрипта.') then
            mainIni.config.shud = cb_shud[0]
        end
        if U.switch('hudhp', 'Шкала здоровья до 160 HP', cb_fullhudhp, 'В кастомном HUD полоска здоровья считается от 160 HP.') then
            mainIni.config.fullhudhp = cb_fullhudhp[0]
        end
        if U.switch('sspeed', 'Скрывать серверный спидометр', cb_sspeed) then
            mainIni.config.s_speed = cb_sspeed[0]
            if mainIni.config.s_speed then
                scriptMessage("Положение спидометра [/mm - Настройки оформления] должно быть дефолтным. Имейте это ввиду :)")
            end
        end
        imgui.Dummy(imgui.ImVec2(0, 10))
        if U.button('hudpos', 'Изменить положение') then
            scriptMessage('Перемещайте курсор для установки нового положения кастомного HUD')
            scriptMessage('ЛКМ - установить новое положение | ПКМ - вернуть предыдущее положение')
            showCursor(true, true)
            hud_move = true
            U.closeMenu()
        end
    end)
    y = y + h + G

    h = HD + 2 * R + 14
    U.card('find', 'Поиск игрока', x1, y, colW, h, function()
        if U.switch('metka', 'Метка над игроком [/CFD]', cb_metka, 'Метка на голове игрока, которого вы ищете через /CFD.') then mainIni.config.metka = cb_metka[0] end
        if U.switch('autofind', 'Постоянный поиск [/CFD]', cb_autofind) then mainIni.config.autofind = cb_autofind[0] end
    end)

    -- колонка 2
    y = 0
    h = HD + 12 * R + 14
    U.card('filters', 'Фильтр чата', x2, y, colW, h, function()
        if U.switch('f_misli', 'Мысли персонажа', cb_chat_misli) then mainIni.chat.misli = cb_chat_misli[0] end
        if U.switch('f_padm', 'Наказания от администрации', cb_chat_padm) then mainIni.chat.p_adm = cb_chat_padm[0] end
        if U.switch('f_frac', 'Чат организации', cb_chat_frac) then mainIni.chat.frac = cb_chat_frac[0] end
        if U.switch('f_fam', 'Чат семьи', cb_chat_fam) then mainIni.chat.fam = cb_chat_fam[0] end
        if U.switch('f_ads', 'Объявления игроков', cb_chat_ads) then mainIni.chat.ads = cb_chat_ads[0] end
        if U.switch('f_inv', 'Оповещения о наборах', cb_chat_invites) then mainIni.chat.invites = cb_chat_invites[0] end
        if U.switch('f_gads', 'Государственные объявления', cb_chat_gos_ads) then mainIni.chat.gos_ads = cb_chat_gos_ads[0] end
        if U.switch('f_aadm', 'Сообщения от администрации', cb_chat_a_adm) then mainIni.chat.a_adm = cb_chat_a_adm[0] end
        if U.switch('f_cnn', 'Новости от CNN', cb_chat_ncnn) then mainIni.chat.news_cnn = cb_chat_ncnn[0] end
        if U.switch('f_sekta', 'Новости от Секты', cb_chat_nsekta) then mainIni.chat.news_sekta = cb_chat_nsekta[0] end
        if U.switch('f_hads', 'Реклама агентства', cb_chat_hads) then mainIni.chat.hit_ads = cb_chat_hads[0] end
        if U.switch('f_prop', 'Оповещения о свадьбах', cb_chat_propose) then mainIni.chat.propose = cb_chat_propose[0] end
    end)
    y = y + h + G

    h = HD + 3 * R + 14
    U.card('chat', 'Чат', x2, y, colW, h, function()
        if U.switch('ooc', 'OOC-чат по умолчанию', cb_ooconly) then mainIni.config.ooc_only = cb_ooconly[0] end
        if U.switch('ctstr', 'Свои строки о контрактах', cb_customctstr, 'Изменённые строки о взятии, отказе и выполнении контракта.') then
            mainIni.config.customctstr = cb_customctstr[0]
        end
        if U.switch('cid', 'Кастомный [ /ID ]', cb_customid) then mainIni.config.customid = cb_customid[0] end
    end)

    -- колонка 3
    y = 0
    h = HD + 5 * R + 14
    U.card('contracts', 'Контракты', x3, y, colW, h, function()
        if U.switch('c_stream', 'Чекер контрактов', cb_cstream) then mainIni.config.cstream = cb_cstream[0] end
        if U.switch('c_afk', 'AFK-чекер игрока [/CFD]', cb_afkcheck, 'Пока вы ищете игрока через /CFD, на экране показывается, находится ли он в AFK. Положение: Оформление - HUD.') then mainIni.config.afkcheck = cb_afkcheck[0] end
        if U.switch('c_hyper', 'Не показывать hyperloop', cb_hyperloop) then mainIni.config.hyperloop_disabled = cb_hyperloop[0] end
        if U.switch('c_give', 'Автовыдача контрактов', cb_agivec) then mainIni.config.agivec = cb_agivec[0] end
        if U.switch('c_ctmenu', 'Меню контрактов и цвета ника', cb_ctmenu, 'Списки /contractas1, /contractas2 и выбор цвета ника в стиле меню скрипта вместо обычных диалогов.') then mainIni.config.ct_menu = cb_ctmenu[0] end
    end)
    y = y + h + G

end

-- ---------- страница «Оформление» ----------
function ICA_UI.pageTheme(colW, CH)
    local U, T = ICA_UI, ICA_TH
    local R, G, HD = U.ROW, U.GAP, U.HEAD
    local x1, x2, x3 = 10, 10 + colW + G, 10 + 2 * (colW + G)
    local SL = 52

    -- колонка 1: готовые темы
    local h = HD + #T.presets * 30 + 14
    U.card('presets', 'Готовые темы', x1, 0, colW, h, function()
        for i, pr in ipairs(T.presets) do U.presetRow(i, pr) end
    end)
    U.card('hint', 'Подсказка', x1, h + G, colW, HD + 70 + 14, function()
        U.paragraph('Готовая тема меняет цвета меню и HUD. Размеры, полоски и шрифт худа настраиваются на вкладке «HUD» вверху справа.', true)
    end)

    -- колонка 2: цвета меню
    local nm = 0
    for _, it in ipairs(T.items) do if it[5] == 1 then nm = nm + 1 end end
    h = HD + nm * 30 + 14
    U.card('c_menu', 'Цвета меню', x2, 0, colW, h, function()
        for _, it in ipairs(T.items) do if it[5] == 1 then U.colorRow(it) end end
    end)

    -- колонка 3: окно и сброс
    h = HD + R + 8 + 2 * SL + 32 + 10 + SL + 14
    U.card('window', 'Окно меню', x3, 0, colW, h, function()
        T.lockBuf = T.lockBuf or imgui.new.bool(mainIni.theme.lock and true or false)
        if U.switch('lock', 'Закрепить окно', T.lockBuf, 'Закреплённое окно нельзя перетаскивать мышью.') then
            mainIni.theme.lock = T.lockBuf[0]
            T.dirty = true
        end
        imgui.Dummy(imgui.ImVec2(0, 8))
        T.mx = T.mx or imgui.new.int(0)
        T.my = T.my or imgui.new.int(0)
        if not imgui.IsMouseDown(0) then
            T.mx[0], T.my[0] = math.floor(T.curx or 0), math.floor(T.cury or 0)
        end
        if U.sliderInt('mx', 'Положение по горизонтали', T.mx, 0, math.max(0, sizeX - (T.winW or 1100))) then T.setMenuPos(T.mx[0], T.my[0]) end
        if U.sliderInt('my', 'Положение по вертикали', T.my, 0, math.max(0, sizeY - (T.winH or 660))) then T.setMenuPos(T.mx[0], T.my[0]) end
        if U.button('center', 'По центру экрана') then
            T.setMenuPos(math.max(0, math.floor((sizeX - (T.winW or 1100)) / 2)), math.max(0, math.floor((sizeY - (T.winH or 660)) / 2)))
        end
        imgui.Dummy(imgui.ImVec2(0, 10))
        T.rnd = T.rnd or imgui.new.float(tonumber(mainIni.theme.rounding) or 10.0)
        if U.sliderFloat('rnd', 'Скругление углов', T.rnd, 0.0, 20.0) then
            mainIni.theme.rounding = T.rnd[0]
            T.dirty = true
        end
    end)
    U.card('reset', 'Сброс', x3, h + G, colW, HD + 40 + 14 + 32 + 14, function()
        U.paragraph('Вернёт цвета меню, оформление HUD и положение окна к значениям по умолчанию.', true)
        imgui.Dummy(imgui.ImVec2(0, 24))
        if U.button('resetall', 'Сбросить оформление') then T.reset() end
    end)
end

-- ---------- настройки HUD: общие элементы ----------
ICA_UI.hsBuf = {}
ICA_UI.pvMode = 'money'
ICA_UI.themeTab = 'menu'

function ICA_UI.hsHeight(entries)
    local h = 0
    for _, e in ipairs(entries) do
        local k = e[1]
        if k == 'sw' then h = h + 28
        elseif k == 'slider' then h = h + 52
        elseif k == 'choice' or k == 'font' then h = h + 58
        elseif k == 'space' then h = h + e[2]
        elseif k == 'custom' then h = h + e[3] end
    end
    return ICA_UI.HEAD + h + 14
end

function ICA_UI.hsBody(entries)
    local U, T = ICA_UI, ICA_TH
    local S = mainIni.hs
    for _, e in ipairs(entries) do
        local k = e[1]
        if k == 'sw' then
            local key = e[3]
            local b = U.hsBuf['b_' .. key]
            if not b then b = imgui.new.bool(false) U.hsBuf['b_' .. key] = b end
            b[0] = S[key] and true or false
            if U.switch('hs_' .. key, e[2], b, e[4]) then S[key] = b[0] T.dirty = true end
        elseif k == 'slider' then
            local key = e[3]
            local b = U.hsBuf['i_' .. key]
            if not b then b = imgui.new.int(0) U.hsBuf['i_' .. key] = b end
            if not imgui.IsMouseDown(0) then b[0] = tonumber(S[key]) or 0 end
            if U.sliderInt('hs_' .. key, e[2], b, e[4], e[5], e[6]) then S[key] = b[0] T.dirty = true end
        elseif k == 'choice' then
            local key, opts = e[3], e[4]
            U.caption(e[2])
            imgui.SetCursorPosX(U.PAD)
            local n = #opts
            local bw = math.floor((imgui.GetWindowWidth() - 2 * U.PAD - (n - 1) * 6) / n)
            for i, o in ipairs(opts) do
                if i > 1 then imgui.SameLine(nil, 6) end
                if U.btnRaw('hsc_' .. key .. i, o[2], bw, 30, S[key] == o[1]) then S[key] = o[1] T.dirty = true end
            end
            imgui.Dummy(imgui.ImVec2(0, 8))
        elseif k == 'font' then
            U.caption(e[2])
            imgui.SetCursorPosX(U.PAD)
            local list = ICA_HUD.fonts
            local idx = 1
            for i, f in ipairs(list) do if f == S.font_name then idx = i end end
            local w = imgui.GetWindowWidth() - 2 * U.PAD
            local aw = 34
            if U.btnRaw('hsf_prev', '<', aw, 30, false) then idx = (idx - 2) % #list + 1 S.font_name = list[idx] T.dirty = true end
            imgui.SameLine(nil, 6)
            local p = imgui.GetCursorScreenPos()
            local dl = imgui.GetWindowDrawList()
            local bw2 = w - 2 * aw - 12
            dl:AddRectFilled(p, imgui.ImVec2(p.x + bw2, p.y + 30), U.k32('sidebar_bg', 1.0), 8)
            local nm = u8(tostring(S.font_name))
            local ts = imgui.CalcTextSize(nm)
            dl:AddText(imgui.ImVec2(p.x + (bw2 - ts.x) / 2, p.y + (30 - ts.y) / 2), U.k32('text', 1.0), nm)
            imgui.Dummy(imgui.ImVec2(bw2, 30))
            imgui.SameLine(nil, 6)
            if U.btnRaw('hsf_next', '>', aw, 30, false) then idx = idx % #list + 1 S.font_name = list[idx] T.dirty = true end
            imgui.Dummy(imgui.ImVec2(0, 8))
        elseif k == 'space' then
            imgui.Dummy(imgui.ImVec2(0, e[2]))
        elseif k == 'custom' then
            e[2]()
        end
    end
end

function ICA_UI.hsCard(id, title, x, y, w, entries)
    local U = ICA_UI
    local h = U.hsHeight(entries)
    U.card(id, title, x, y, w, h, function() U.hsBody(entries) end)
    return h
end

-- цвет 0xAARRGGBB -> ImU32 (ABGR)
function ICA_UI.argbToU32(c)
    local a = math.floor(c / 16777216) % 256
    local r = math.floor(c / 65536) % 256
    local g = math.floor(c / 256) % 256
    local b = c % 256
    return a * 16777216 + b * 65536 + g * 256 + r
end

-- карточка с живым предпросмотром HUD (рисуется тем же кодом, что и HUD в игре)
function ICA_UI.hudPreviewCard(x, y, w, h)
    local U, T = ICA_UI, ICA_TH
    U.card('hud_pv', 'Предпросмотр', x, y, w, h, function()
        local S = mainIni.hs
        local dl = imgui.GetWindowDrawList()
        local p = imgui.GetCursorScreenPos()
        local areaW, areaH = 480, h - U.HEAD - 14
        dl:AddRectFilled(p, imgui.ImVec2(p.x + areaW, p.y + areaH), U.u32(imgui.ImVec4(0.30, 0.34, 0.40, 1.0)), 8)
        local fk = (tonumber(S.font_size) or 16) / 15
        local fw_ = function(t) return imgui.CalcTextSize(t).x * fk * 0.85 end
        local fh_ = function() return imgui.CalcTextSize('A').y * fk * 0.95 end
        local ctx = {mode = U.pvMode, money = 4572, wname = 'DESERT EAGLE', ammo = ' (7/35)', hp = 85, hpmax = 100, armor = 60,
                     speed = 96, carhp = 950, fuel = 42, ind = {sport = true, lock = false, light = true, engine = true}}
        local fr = ICA_HUD.build(ctx, fw_, fh_)
        local ox = p.x + 14 + fr.shift
        local oy = p.y + math.max(24, (areaH - fr.h) / 2 + 8)
        if S.label_nametag then
            dl:AddText(imgui.ImVec2(ox, oy - 20), U.argbToU32(ICA_TH.argb('hud_label')), 'NAMETAG [ON]')
        end
        local off = tonumber(S.text_shadow_off) or 1
        for _, o in ipairs(fr.ops) do
            if o[1] == 'b' then
                dl:AddRectFilled(imgui.ImVec2(ox + o[2], oy + o[3]), imgui.ImVec2(ox + o[2] + o[4], oy + o[3] + o[5]), U.argbToU32(o[6]))
            else
                if S.text_shadow then dl:AddText(imgui.ImVec2(ox + o[3] + off, oy + o[4] + off), U.argbToU32(fr.shadow), o[2]) end
                dl:AddText(imgui.ImVec2(ox + o[3], oy + o[4]), U.argbToU32(o[5]), o[2])
            end
        end

        -- справа: режим и готовые стили
        local x0 = U.PAD + areaW + 14
        local wr = imgui.GetWindowWidth() - x0 - U.PAD
        local function cap(text)
            imgui.SetCursorPosX(x0)
            imgui.PushFont(U.F.small)
            imgui.TextColored(T.vec('text_dim', 1.0), u8(text))
            imgui.PopFont()
            imgui.Dummy(imgui.ImVec2(0, 6))
        end
        imgui.SetCursorPos(imgui.ImVec2(x0, U.HEAD))
        cap('Показать режим')
        imgui.SetCursorPosX(x0)
        local modes = {{'money', 'Деньги'}, {'weapon', 'Оружие'}, {'car', 'Транспорт'}}
        local mw = math.floor((wr - 12) / 3)
        for i, m in ipairs(modes) do
            if i > 1 then imgui.SameLine(nil, 6) end
            if U.btnRaw('pvm' .. i, m[2], mw, 30, U.pvMode == m[1]) then U.pvMode = m[1] end
        end
        imgui.Dummy(imgui.ImVec2(0, 12))
        cap('Готовые стили')
        for row = 0, 1 do
            imgui.SetCursorPosX(x0)
            for c = 1, 3 do
                local pr = ICA_HS.presets[row * 3 + c]
                if pr then
                    if c > 1 then imgui.SameLine(nil, 6) end
                    if U.btnRaw('pvp' .. (row * 3 + c), pr.name, mw, 30, false) then ICA_HUD.applyPreset(pr) end
                end
            end
            imgui.Dummy(imgui.ImVec2(0, 6))
        end
    end)
end

-- ---------- страница «HUD» ----------
function ICA_UI.pageHud(colW, CH)
    local U, T = ICA_UI, ICA_TH
    local G = U.GAP
    local x1, x2, x3 = 10, 10 + colW + G, 10 + 2 * (colW + G)
    local px = function(label, key, mn, mx, fmt) return {'slider', label, key, mn, mx, fmt or '%d px'} end

    -- колонка 1
    local y = 0
    y = y + G + U.hsCard('h_panel', 'Панель', x1, y, colW, {
        px('Ширина', 'width', 200, 600), px('Непрозрачность', 'opacity', 10, 100, '%d%%'), px('Скругление углов', 'rounding', 0, 8),
        px('Отступ по бокам', 'pad_x', 0, 30), px('Отступ сверху', 'pad_top', 0, 20), px('Отступ снизу', 'pad_bottom', 0, 20),
        {'sw', 'Рамка', 'border'}, px('Толщина рамки', 'border_w', 1, 4), {'sw', 'Тень панели', 'shadow_box'},
    })
    y = y + G + U.hsCard('h_line', 'Акцентная линия', x1, y, colW, {
        {'choice', 'Положение', 'line_pos', {{0, 'Нет'}, {1, 'Верх'}, {2, 'Низ'}, {3, 'Слева'}}}, px('Толщина', 'line_w', 1, 6),
    })
    y = y + G + U.hsCard('h_labels', 'Надписи над HUD', x1, y, colW, {
        px('Размер шрифта надписей', 'label_size', 8, 20, '%d'), {'sw', 'Показывать NAMETAG', 'label_nametag'},
    })
    U.hsCard('h_pos', 'Положение HUD', x1, y, colW, {
        {'custom', function()
            T.hx = T.hx or imgui.new.int(0)
            T.hy = T.hy or imgui.new.int(0)
            if not imgui.IsMouseDown(0) then
                T.hx[0], T.hy[0] = math.floor(tonumber(mainIni.hud.xpos) or 0), math.floor(tonumber(mainIni.hud.ypos) or 0)
            end
            if U.sliderInt('hx', 'По горизонтали', T.hx, 0, math.max(0, sw - 100)) then mainIni.hud.xpos = T.hx[0] T.dirty = true end
            if U.sliderInt('hy', 'По вертикали', T.hy, 0, math.max(0, sh - 45)) then mainIni.hud.ypos = T.hy[0] T.dirty = true end
            if U.button('hudmove', 'Переместить курсором') then
                scriptMessage('Перемещайте курсор для установки нового положения кастомного HUD')
                scriptMessage('ЛКМ - установить новое положение | ПКМ - вернуть предыдущее положение')
                showCursor(true, true)
                hud_move = true
                U.closeMenu()
            end
        end, 52 * 2 + 32},
    })

    -- колонка 2
    y = 0
    y = y + G + U.hsCard('h_bars', 'Полоски', x2, y, colW, {
        {'sw', 'Полоска здоровья', 'bars_hp'}, {'sw', 'Полоска брони', 'bars_ar'},
        {'sw', 'Броня всегда видна', 'bar_ar_always', 'Иначе полоска брони появляется только при наличии брони.'},
        {'sw', 'Скруглённые края', 'bar_round'},
        {'choice', 'Расположение', 'bar_pos', {{1, 'Под текстом'}, {2, 'Над текстом'}}},
        {'choice', 'Заполнение', 'bar_dir', {{0, 'Слева направо'}, {1, 'Справа налево'}}},
        px('Толщина', 'bar_h', 2, 14), px('Расстояние между полосками', 'bar_gap', 0, 10), px('Отступ от краёв', 'bar_inset', 0, 30),
        px('Отступ от текста', 'bar_text_gap', 0, 12), px('Сегменты (0 - сплошная)', 'bar_seg', 0, 20, '%d'),
    })
    y = y + G + U.hsCard('h_weapon', 'Режим с оружием', x2, y, colW, {
        {'sw', 'Показывать деньги', 'weapon_show_money'}, {'sw', 'Показывать патроны', 'weapon_ammo'}, {'sw', 'Поменять стороны', 'weapon_swap'},
    })
    y = y + G + U.hsCard('h_car', 'Режим в транспорте', x2, y, colW, {
        {'sw', 'Скорость', 'car_speed'}, {'sw', 'Состояние машины', 'car_hp'}, {'sw', 'Топливо', 'car_fuel'},
        {'sw', 'Индикаторы [S D L E]', 'car_ind', 'S - спорт, D - двери, L - фары, E - двигатель.'},
    })
    U.hsCard('h_afk', 'Положение AFK-чекера', x2, y, colW, {
        {'custom', function()
            T.ax = T.ax or imgui.new.int(0)
            T.ay = T.ay or imgui.new.int(0)
            if not imgui.IsMouseDown(0) then
                T.ax[0], T.ay[0] = math.floor(tonumber(mainIni.afk.xpos) or 0), math.floor(tonumber(mainIni.afk.ypos) or 0)
            end
            if U.sliderInt('ax', 'По горизонтали', T.ax, 0, math.max(0, sw - 100)) then mainIni.afk.xpos = T.ax[0] T.dirty = true end
            if U.sliderInt('ay', 'По вертикали', T.ay, 0, math.max(0, sh - 30)) then mainIni.afk.ypos = T.ay[0] T.dirty = true end
            if U.button('afkmove', 'Переместить курсором') then
                scriptMessage('Перемещайте курсор для установки нового положения AFK-чекера')
                scriptMessage('ЛКМ - установить новое положение | ПКМ - вернуть предыдущее положение')
                showCursor(true, true)
                afk_move = true
                U.closeMenu()
            end
        end, 52 * 2 + 32},
    })

    -- колонка 3
    y = 0
    y = y + G + U.hsCard('h_text', 'Текст', x3, y, colW, {
        {'font', 'Шрифт'}, px('Размер шрифта', 'font_size', 10, 34, '%d'),
        {'sw', 'Жирный', 'font_bold'}, {'sw', 'Курсив', 'font_italic'}, {'sw', 'Тень текста', 'text_shadow'},
        px('Смещение тени', 'text_shadow_off', 1, 3), px('Яркость вторичного текста', 'dim_alpha', 10, 100, '%d%%'),
    })
    y = y + G + U.hsCard('h_money', 'Деньги и значения', x3, y, colW, {
        {'sw', 'Показывать деньги', 'money_show'}, {'sw', 'Знак $ спереди', 'money_prefix'},
        {'choice', 'Разделитель тысяч', 'money_sep', {{'.', '.'}, {',', ','}, {'space', 'пробел'}, {'none', 'нет'}}},
        {'choice', 'Выравнивание', 'money_align', {{0, 'Слева'}, {1, 'Центр'}, {2, 'Справа'}}},
        {'sw', 'Значение здоровья (HP)', 'show_hpnum'}, {'sw', 'Значение брони (AR)', 'show_arnum'},
    })
    local nh = 0
    for _, it in ipairs(T.items) do if it[5] == 2 then nh = nh + 1 end end
    U.hsCard('h_colors', 'Цвета HUD', x3, y, colW, {
        {'custom', function() for _, it in ipairs(T.items) do if it[5] == 2 then U.colorRow(it) end end end, nh * 30},
    })
end

-- ---------- страница «О скрипте» ----------
-- текст по центру с переносом по словам (список изменений в «О скрипте»)
function ICA_UI.centerWrapped(text, font, col, width)
    imgui.PushFont(font)
    local lines, cur = {}, ''
    for w in text:gmatch('%S+') do
        local try = (cur == '') and w or (cur .. ' ' .. w)
        if cur == '' or imgui.CalcTextSize(u8(try)).x <= width then
            cur = try
        else
            lines[#lines + 1] = cur
            cur = w
        end
    end
    if cur ~= '' then lines[#lines + 1] = cur end
    for _, l in ipairs(lines) do
        local s = u8(l)
        local ts = imgui.CalcTextSize(s)
        imgui.SetCursorPosX(math.max(0, (imgui.GetWindowWidth() - ts.x) / 2))
        imgui.TextColored(col, s)
    end
    imgui.PopFont()
end

function ICA_UI.pageAbout(colW)
    local U, T = ICA_UI, ICA_TH
    local G, HD = U.GAP, U.HEAD
    local x1, x2, x3 = 10, 10 + colW + G, 10 + 2 * (colW + G)
    local ch = 520

    U.card('about', 'О скрипте', x1, 0, colW, 250, function()
        U.paragraph('Скрипт создан в целях упрощения работы сотрудникам Международного Контрактного Агентства. Его разрешено использовать агентам любого уровня доступа.')
        imgui.Dummy(imgui.ImVec2(0, 8))
        U.paragraph('Весь функционал разделён по вкладкам, а оформление можно настроить под себя: цвета, положение окна и HUD.')
        imgui.Dummy(imgui.ImVec2(0, 14))
        U.paragraph('Текущая версия: v'..text_version..' ['..script_version..']', true)
    end)

    U.card('news', 'Что нового', x3, 0, colW, ch, function()
        local items = {
            '#Версия 2.2',
            'Скрипт больше не скачивает плагин Screenshot.asi: он мог вызывать вылеты игры. Встроенный способ скриншотов работает, только если этот файл уже лежит в папке игры, иначе используется сочетание клавиш из макросов.',
            '#Версия 2.1',
            'Скрипт больше не устанавливает шрифты в систему при автоскачивании файлов, внешний вид шрифтов не меняется.',
            '#Версия 2.0 - Глобальное обновление',
            'Полностью новое оформление меню: боковая панель, карточки и переключатели, без картинок.',
            'Раздел «Оформление»: готовые темы, цвета меню, закрепление и положение окна, скругление углов.',
            'Расширенная настройка HUD: размер, рамка, линия, полоски и сегменты, шрифты, режимы оружия и транспорта, готовые стили и предпросмотр.',
            'Серверный HUD и HUD скрипта включаются независимо в «Основное - HUD»: можно показывать оба, любой из них или ни одного. Команда /shud перенесена туда же в виде переключателя «Серверный HUD».',
            'Вместо «Кастомный HUD» и «Отключить весь HUD скрипта» один переключатель «HUD скрипта», старая настройка переносится автоматически.',
            '«Работоспособность» и «Макросы» стали вкладками меню вместо диалогов. Названия оружий и анонимайзер убраны из меню, сохранённые настройки продолжают работать.',
            'Убрано автоматическое открытие /stats при входе на сервер.',
            'Новая вкладка «Ник-неймы»: свои ники, клик применяет ник командой /sign (с вашим уровнем или заданным для ника). Ники можно добавлять и удалять прямо в меню: ввод латиницей, Enter - добавить, Tab - следующее поле, Ctrl+V. Пока вы печатаете, макросы не срабатывают.',
            'Команды /contractas1, /contractas2, /setcolor, /hh_reload и /hh_turnoff перенесены в меню: «О скрипте - Управление».',
            'Списки контрактов (nonRP и РП) открываются окном в стиле меню: ник по ID игрока, сумма, тип КТ и оружие. Клик по контракту отправляет /goc ID. Фоновая проверка контрактов не забирает список, который вы запросили сами.',
            'Выбор цвета ника (/setcolor) теперь окно в стиле скрипта, в нём есть кнопка «Убрать цвет организации (клист)» (/cvet 100).',
            'Пока открыты окна контрактов и выбора цвета, персонаж может двигаться. Вернуть обычные диалоги можно переключателем «Меню контрактов и цвета ника» в «Основное - Контракты».',
            'Вместо «Истории изменений» на вкладке «О скрипте» теперь «Что нового».',
            'AFK-чекер в «Основное - Контракты»: пока вы ищете игрока через /cfd, на экране показывается, в AFK он или нет. Положение чекера меняется в «Оформление - HUD» (ползунки или перемещение курсором).',
            'Макрос «Список контрактов» разделён на /contractas1 и /contractas2, прежняя настройка переносится на /contractas1. Удалены неактуальные макросы: багажник, телепорт и двигатель личного транспорта, контракт из зоны прорисовки, пришедший контракт, временные ники.',
            'Исправлена ошибка при записи статистики, если контракт закрыт без вашего попадания. Оружие определяется по тому, что у вас в руках (например, снайперская винтовка), статистика сразу сохраняется.',
            'Из «Основное» убрана карточка «Автоматические функции».',
            'Удалены команды /tempname, /autogoc и /calc, а также автовзлом базы данных SWAT вместе с решателем примеров.',
            'Добавлена служебная команда /hudscan: запись текстдравов транспорта в moonloader/ICA_hudscan.txt.',
            'Удалённое обновление: скрипт сам проверяет новую версию при запуске и обновляется. Проверить вручную можно командой /hh_update.',
        }
        local groups, cur = {}, nil
        for _, it in ipairs(items) do
            if it:sub(1, 1) == '#' then
                cur = {title = it:sub(2), lines = {}}
                groups[#groups + 1] = cur
            elseif cur then
                cur.lines[#cur.lines + 1] = it
            end
        end
        local RED = imgui.ImVec4(0.8, 0.0, 0.0, 1.0)
        U.scrollArea('news', colW - 2 * U.PAD, ch - HD - 12, function()
            local first = true
            local function head(t)
                if not first then imgui.Dummy(imgui.ImVec2(0, 12)) end
                first = false
                U.centerWrapped(t, U.F.body, RED, imgui.GetWindowWidth() - 24)
                imgui.Dummy(imgui.ImVec2(0, 4))
            end
            local function line(t)
                U.centerWrapped('- ' .. t, U.F.small, ICA_TH.vec('text', 1.0), imgui.GetWindowWidth() - 24)
                imgui.Dummy(imgui.ImVec2(0, 4))
            end
            -- прежняя история изменений (как в старом окне «О скрипте»)
            if changelog then
                for l in tostring(changelog):gmatch('[^\r\n]+') do
                    local ver = l:match('{cc0000}(.-){ffffff}')
                    if ver then
                        head(ver)
                    else
                        local s2 = l:gsub('^%s*%-?%s*', '')
                        if #s2 > 0 then line(s2) end
                    end
                end
            else
                line('404 Not Found')
            end
            -- версии этой сборки, от старых к новым
            for gi = #groups, 1, -1 do
                head(groups[gi].title)
                for _, t in ipairs(groups[gi].lines) do line(t) end
            end
        end)
    end)

    U.card('actions', 'Управление', x1, 250 + G, colW, ch - 250 - G, function()
        local function act(id, text, fn)
            if U.button(id, text, {h = 32}) then fn() end
            imgui.Dummy(imgui.ImVec2(0, 6))
        end
        U.caption('Быстрые действия')
        act('ac_ct1', 'Контракты nonRP', function() U.closeMenu() nonRpContractas = true sampSendChat('/contractas') end)
        act('ac_ct2', 'Контракты RP', function() U.closeMenu() rpContractas = true sampSendChat('/contractas') end)
        act('ac_color', 'Выбор цвета ника', function() U.closeMenu() sampSendChat('/setcolor') end)
        act('ac_reload', 'Перезагрузить скрипт', function() U.closeMenu() thisScript():reload() end)
        act('ac_off', 'Выключить скрипт', function() U.closeMenu() thisScript():unload() end)
    end)

    U.card('cmds', 'Команды', x2, 0, colW, ch, function()
        local cmds = {
            {'/cfd [id]', 'постоянный поиск игрока'},
            {'/zask [id]', 'запросить контракт'},
            {'/contractas1', 'открыть список nonRP-контрактов: ник, сумма, тип КТ и оружие. Клик по контракту отправляет /goc ID'},
            {'/contractas2', 'открыть список РП-контрактов в том же окне'},
            {'/setcolor', 'окно выбора цвета ника в стиле меню скрипта, внутри есть кнопка «Убрать цвет организации (клист)» (/cvet 100). С номером, например /setcolor 5, работает как обычная серверная команда'},
            {'/shud', 'включить или выключить серверный HUD (то же, что переключатель «Серверный HUD» в «Основное - HUD»)'},
            {'/hh_reload', 'перезагрузить скрипт'},
            {'/hh_turnoff', 'выключить скрипт'},
            {'/hh_update', 'проверить обновления скрипта вручную (при запуске проверка идёт сама)'},
            {'/hudscan', 'служебная: 20 секунд записывает текстдравы транспорта в moonloader/ICA_hudscan.txt, нужна для настройки HUD'},
            {'/q', 'мгновенно закрыть игру (принудительно завершает процесс GTA SA)'},
        }
        U.scrollArea('cmds', colW - 2 * U.PAD, ch - HD - 12, function()
            for _, c in ipairs(cmds) do
                imgui.TextColored(ICA_TH.vec('accent', 1.0), u8(c[1]))
                imgui.PushFont(U.F.small)
                imgui.PushStyleColor(imgui.Col.Text, ICA_TH.vec('text_dim', 1.0))
                imgui.PushTextWrapPos(imgui.GetWindowWidth() - 10)
                imgui.TextUnformatted(u8(c[2]))
                imgui.PopTextWrapPos()
                imgui.PopStyleColor()
                imgui.PopFont()
                imgui.Dummy(imgui.ImVec2(0, 9))
            end
        end)
    end)
end

-- ---------- страница «Работоспособность» ----------
function ICA_UI.statsData()
    local S = ICA_UI.st
    if not S then S = {} ICA_UI.st = S end
    local n = 0
    for _ in pairs(mainIni.stats) do n = n + 1 end
    local pc, pa = tonumber(mainIni.config.points_contracts) or 0, tonumber(mainIni.config.points_ammo) or 0
    if S.n == n and S.pc == pc and S.pa == pa then return S end
    S.n, S.pc, S.pa = n, pc, pa
    S.points, S.count = 0, {[1] = 0, [3] = 0}
    S.days = {[1] = {}, [3] = {}}
    local idx = {[1] = {}, [3] = {}}
    for _, line in pairs(mainIni.stats) do
        local ty = tonumber(line:match('(%d-),'))
        local ts = tonumber(line:match('%d-,.-,(%d+),*'))
        S.points = S.points + (ty == 1 and pc or pa)
        if (ty == 1 or ty == 3) and ts then
            local e = {}
            if ty == 1 then
                local time, nick, dmg, weapon, sum = line:match('.-,.-,(.-),(.-),(.-),(.-),(.+)')
                e.time, e.nick, e.dmg, e.weapon, e.sum = tonumber(time) or ts, nick or '?', dmg or '0', weapon or '?', sum or '0'
            else
                local ammo, time, sum = line:match('.-,(.+),(%d+),(%d+)')
                e.time, e.ammo, e.sum = tonumber(time) or ts, ammo or '?', sum or '0'
            end
            local d = os.date('%d.%m.%Y', ts)
            local day = idx[ty][d]
            if not day then
                day = {date = d, ts = ts, items = {}}
                idx[ty][d] = day
                table.insert(S.days[ty], day)
            end
            if ts > day.ts then day.ts = ts end
            table.insert(day.items, e)
            S.count[ty] = S.count[ty] + 1
        end
    end
    for _, ty in ipairs({1, 3}) do
        table.sort(S.days[ty], function(a, b) return a.ts > b.ts end)
        for _, day in ipairs(S.days[ty]) do table.sort(day.items, function(a, b) return a.time < b.time end) end
    end
    return S
end

function ICA_UI.pageStats(colW, CH)
    local U, T = ICA_UI, ICA_TH
    local R, G, HD = U.ROW, U.GAP, U.HEAD
    local x1, x2, x3 = 10, 10 + colW + G, 10 + 2 * (colW + G)
    local S = U.statsData()
    U.stType = U.stType or 1
    local ty = U.stType -- режим фиксируется на весь кадр
    U.stSel = U.stSel or {}

    -- колонка 1: итоги, баллы, очистка
    local y = 0
    local h = HD + 36 + 22 + 2 * R + 14
    U.card('st_sum', 'Итоги', x1, y, colW, h, function()
        imgui.SetCursorPosX(U.PAD)
        imgui.PushFont(U.F.head)
        local pts = S.points
        imgui.TextColored(T.vec('accent', 1.0), (pts % 1 == 0) and string.format('%d', pts) or string.format('%.1f', pts))
        imgui.PopFont()
        U.caption('баллов набрано')
        U.kv('Выполнено контрактов', tostring(S.count[1]))
        U.kv('Доставлено боеприпасов', tostring(S.count[3]))
    end)
    y = y + h + G

    h = HD + 2 * 52 + 14
    U.card('st_pts', 'Баллы за действия', x1, y, colW, h, function()
        U.pcBuf = U.pcBuf or imgui.new.float(tonumber(mainIni.config.points_contracts) or 2)
        U.paBuf = U.paBuf or imgui.new.float(tonumber(mainIni.config.points_ammo) or 0.5)
        U.caption('За выполненный контракт')
        imgui.SetCursorPosX(U.PAD)
        imgui.PushItemWidth(imgui.GetWindowWidth() - 2 * U.PAD)
        if imgui.InputFloat('##pc', U.pcBuf, 0, 0, '%.2f') then
            if U.pcBuf[0] < 0 then U.pcBuf[0] = 0 end
            mainIni.config.points_contracts = U.pcBuf[0]
            T.dirty = true
        end
        imgui.PopItemWidth()
        imgui.Dummy(imgui.ImVec2(0, 8))
        U.caption('За доставку боеприпасов')
        imgui.SetCursorPosX(U.PAD)
        imgui.PushItemWidth(imgui.GetWindowWidth() - 2 * U.PAD)
        if imgui.InputFloat('##pa', U.paBuf, 0, 0, '%.2f') then
            if U.paBuf[0] < 0 then U.paBuf[0] = 0 end
            mainIni.config.points_ammo = U.paBuf[0]
            T.dirty = true
        end
        imgui.PopItemWidth()
    end)
    y = y + h + G

    h = U.confirmClear and (HD + 36 + 14 + 32 + 8 + 32 + 14) or (HD + 36 + 14 + 32 + 14)
    U.card('st_clear', 'Очистка', x1, y, colW, h, function()
        U.paragraph('Удалит всю сохранённую статистику контрактов и боеприпасов.', true)
        imgui.Dummy(imgui.ImVec2(0, 20))
        if not U.confirmClear then
            if U.button('clr', 'Очистить работоспособность') then U.confirmClear = true end
        else
            if U.button('clr_yes', 'Да, очистить', {primary = true}) then
                mainIni.stats = {}
                scriptMessage('Ваша работоспособность была очищена.')
                inicfg.save(mainIni, config_path)
                U.confirmClear = false
            end
            imgui.Dummy(imgui.ImVec2(0, 8))
            if U.button('clr_no', 'Отмена') then U.confirmClear = false end
        end
    end)

    -- колонка 2: дни
    local days = S.days[ty]
    local ch2 = math.max(260, CH - 8)
    U.card('st_days', 'По дням', x2, 0, colW, ch2, function()
        local half = math.floor((imgui.GetWindowWidth() - 2 * U.PAD - 8) / 2)
        imgui.SetCursorPosX(U.PAD)
        if U.btnRaw('t1', 'Контракты', half, 30, ty == 1) then U.stType = 1 end
        imgui.SameLine(nil, 8)
        if U.btnRaw('t3', 'Боеприпасы', half, 30, ty == 3) then U.stType = 3 end
        imgui.Dummy(imgui.ImVec2(0, 10))
        U.scrollArea('days', colW - 2 * U.PAD, ch2 - HD - 30 - 10 - 12, function()
            if #days == 0 then
                imgui.TextColored(T.vec('text_dim', 1.0), u8('Записей пока нет'))
                return
            end
            if not U.stSel[ty] then U.stSel[ty] = days[1].date end
            U.listRow('total', 'Всего', tostring(S.count[ty]), false)
            for i, day in ipairs(days) do
                if U.listRow('d' .. ty .. i, day.date, tostring(#day.items), U.stSel[ty] == day.date) then
                    U.stSel[ty] = day.date
                end
            end
        end)
    end)

    -- колонка 3: подробности выбранного дня
    U.card('st_det', 'Подробности', x3, 0, colW, ch2, function()
        local sel = U.stSel[ty]
        local cur
        for _, day in ipairs(days) do if day.date == sel then cur = day end end
        U.caption(cur and ('День: ' .. cur.date) or 'День не выбран')
        U.scrollArea('det', colW - 2 * U.PAD, ch2 - HD - 22 - 12, function()
            if not cur then return end
            for i, e in ipairs(cur.items) do
                local tm = os.date('[%H:%M:%S]', e.time)
                if ty == 1 then
                    U.rowText(tm .. ' ' .. e.nick, U.k32('text', 1.0), e.sum, U.k32('accent', 1.0), 18)
                    imgui.PushFont(U.F.small)
                    U.rowText(e.weapon .. '  [-' .. e.dmg .. ' HP]', U.k32('text_dim', 1.0), nil, nil, 16)
                    imgui.PopFont()
                else
                    U.rowText(tm .. ' ' .. e.ammo, U.k32('text', 1.0), e.sum, U.k32('accent', 1.0), 18)
                end
                imgui.Dummy(imgui.ImVec2(0, 8))
            end
        end)
    end)
end

-- ---------- страница «Макросы» ----------
ICA_UI.macroNames = {
    {'send_ad', 'Отправить рекламу организации'},
    {'members', 'Члены организации онлайн'}, {'contracts1', 'Список контрактов /contractas1'},
    {'contracts2', 'Список контрактов /contractas2'},
    {'cancel', 'Отказаться от контракта'},
    {'myc', 'Информация о взятом контракте'}, {'invis', 'Невидимость на карте'},
    {'nametag', 'Никнеймы над головами'}, {'admins', 'Администрация онлайн'},
    {'find', 'Найти человека из [/cfd]'}, {'screen', 'Сочетание для автоскриншота'},
    {'tempname_real', 'Вернуть настоящий ник'},
    {'setting', 'Открыть меню настроек'},
}

function ICA_UI.macroDefaults()
    return {
        send_ad = {17, 82},
        members = {17, 77}, contracts1 = {17, 67}, contracts2 = {17, 66}, cancel = {17, 88}, myc = {17, 81}, invis = {17, 73},
        nametag = {17, 78}, admins = {17, 65}, find = {17, 70}, screen = {18, 83},
        tempname_real = {18, 82}, setting = {17, 79},
    }
end

function ICA_UI.bindRow(key, label)
    local U = ICA_UI
    local dl = imgui.GetWindowDrawList()
    local p = imgui.GetCursorScreenPos()
    local w, h = imgui.GetWindowWidth() - 12, 34
    local ls = u8(label)
    local lts = imgui.CalcTextSize(ls)
    dl:AddText(imgui.ImVec2(p.x + 2, p.y + (h - lts.y) / 2), U.k32('text', 0.92), ls)
    local combo = u8(macrosses_list[key] and layoutMacrossString(key) or 'Не назначено')
    local cts = imgui.CalcTextSize(combo)
    local bw, cw = 84, imgui.CalcTextSize(combo).x + 20
    local cx = p.x + w - bw - 10 - cw
    dl:AddRectFilled(imgui.ImVec2(cx, p.y + 4), imgui.ImVec2(cx + cw, p.y + h - 4), U.k32('sidebar_bg', 1.0), 6)
    dl:AddText(imgui.ImVec2(cx + 10, p.y + (h - cts.y) / 2), U.k32('text', 1.0), combo)
    dl:AddLine(imgui.ImVec2(p.x, p.y + h), imgui.ImVec2(p.x + w, p.y + h), U.k32('border', 0.6), 1.0)
    imgui.SetCursorPosX(w - bw)
    imgui.SetCursorPosY(imgui.GetCursorPosY() + 4)
    local pressed = U.btnRaw('bind_' .. key, 'Изменить', bw, 26, false)
    imgui.Dummy(imgui.ImVec2(0, 4))
    return pressed
end

function ICA_UI.pageMacros(colW, CH)
    local U, T = ICA_UI, ICA_TH
    local R, G, HD = U.ROW, U.GAP, U.HEAD
    local x1, x2 = 10, 10 + colW + G

    local h = HD + R + 10 + 32 + 14 + 100 + 14
    U.card('m_main', 'Общее', x1, 0, colW, h, function()
        U.macOn = U.macOn or imgui.new.bool(false)
        U.macOn[0] = mainIni.config.macrosses and true or false
        if U.switch('mac_on', 'Бинды активны', U.macOn, 'Выключает все сочетания клавиш скрипта.') then
            mainIni.config.macrosses = U.macOn[0]
            T.dirty = true
        end
        imgui.Dummy(imgui.ImVec2(0, 10))
        if U.button('mac_reset', 'Значения по умолчанию') then
            for k, v in pairs(U.macroDefaults()) do macrosses_list[k] = v end
            saveMacrosses()
            scriptMessage('Макросы сброшены до значений по умолчанию.')
        end
        imgui.Dummy(imgui.ImVec2(0, 14))
        U.paragraph('Нажмите «Изменить», затем по очереди нажмите до трёх клавиш. Backspace стирает сочетание, Enter сохраняет его.', true)
    end)

    local lw = 2 * colW + G
    local lh = math.max(300, CH - 8)
    U.card('m_list', 'Сочетания клавиш', x2, 0, lw, lh, function()
        U.scrollArea('binds', lw - 2 * U.PAD, lh - HD - 12, function()
            for _, m in ipairs(U.macroNames) do
                if U.bindRow(m[1], m[2]) then
                    setting_bind = m[1]
                    nkeys_bind = {}
                    U.reopenTab = 5
                    scriptMessage('Нажмите до трёх клавиш для макроса «'..m[2]..'». Backspace - стереть, Enter - сохранить.')
                    U.closeMenu()
                end
            end
        end)
    end)
end

imgui.OnInitialize(function()
    imgui.GetIO().IniFilename = nil
	local config = imgui.ImFontConfig()
    config.MergeMode = true
    local iconRanges = imgui.new.ImWchar[3](fa.min_range, fa.max_range, 0)
    icon = imgui.GetIO().Fonts:AddFontFromFileTTF('moonloader/lib/fa-solid-900.ttf', 14.0, config, iconRanges)
	----------------------
    local font_file = script_directory..'/fonts/BAHNSCHRIFT_REGULAR.ttf'
    local ranges = imgui.GetIO().Fonts:GetGlyphRangesCyrillic()
    local F = ICA_UI.F
    F.body = imgui.GetIO().Fonts:AddFontFromFileTTF(font_file, 15.0, nil, ranges)
    F.small = imgui.GetIO().Fonts:AddFontFromFileTTF(font_file, 13.0, nil, ranges)
    F.title = imgui.GetIO().Fonts:AddFontFromFileTTF(font_file, 17.0, nil, ranges)
    F.head = imgui.GetIO().Fonts:AddFontFromFileTTF(font_file, 26.0, nil, ranges)
end)

local newFrame = imgui.OnFrame(
    function() return ScriptMainMenu[0] end,
    function(player)
        local U, T, tset = ICA_UI, ICA_TH, mainIni.theme
        local WW, WH = math.min(1120, sizeX - 40), math.min(680, sizeY - 30)
        T.winW, T.winH = WW, WH

        local cond = T.force and imgui.Cond.Always or imgui.Cond.FirstUseEver
        if (tonumber(tset.menu_x) or -1) >= 0 and (tonumber(tset.menu_y) or -1) >= 0 then
            imgui.SetNextWindowPos(imgui.ImVec2(math.min(tset.menu_x, math.max(0, sizeX - 100)), math.min(tset.menu_y, math.max(0, sizeY - 60))), cond, imgui.ImVec2(0.0, 0.0))
        else
            imgui.SetNextWindowPos(imgui.ImVec2(sizeX / 2, sizeY / 2), cond, imgui.ImVec2(0.5, 0.5))
        end
        imgui.SetNextWindowSize(imgui.ImVec2(WW, WH), imgui.Cond.Always)

        local nc, nv = U.pushStyle()
        local wflags = imgui.WindowFlags.NoResize + imgui.WindowFlags.NoTitleBar + imgui.WindowFlags.NoScrollbar + imgui.WindowFlags.NoScrollWithMouse
        if tset.lock then wflags = wflags + imgui.WindowFlags.NoMove end
        imgui.PushStyleVarVec2(imgui.StyleVar.WindowPadding, imgui.ImVec2(0, 0))
        imgui.Begin('Main Window', ScriptMainMenu, wflags)
        imgui.PopStyleVar()
        imgui.PushFont(U.F.body)

        -- запоминаем положение окна (его можно перетаскивать за любое свободное место)
        local wp = imgui.GetWindowPos()
        T.curx, T.cury = wp.x, wp.y
        if T.force then
            T.force = false
        elseif math.floor(wp.x) ~= math.floor(tonumber(tset.menu_x) or -1) or math.floor(wp.y) ~= math.floor(tonumber(tset.menu_y) or -1) then
            tset.menu_x, tset.menu_y = math.floor(wp.x), math.floor(wp.y)
            T.dirty = true
        end

        -- боковая панель
        local dl = imgui.GetWindowDrawList()
        local rnd = tonumber(tset.rounding) or 10
        dl:AddRectFilled(imgui.ImVec2(wp.x + 1, wp.y + 1), imgui.ImVec2(wp.x + U.SB, wp.y + WH - 1), U.k32('sidebar_bg'), math.max(0, rnd - 1), 5)
        dl:AddLine(imgui.ImVec2(wp.x + U.SB, wp.y + 1), imgui.ImVec2(wp.x + U.SB, wp.y + WH - 1), U.k32('border', 1.0), 1.0)

        imgui.PushFont(U.F.head)
        imgui.SetCursorPos(imgui.ImVec2(22, 20))
        imgui.TextColored(T.vec('accent', 1.0), 'ICA')
        imgui.SameLine(nil, 7)
        imgui.Text('Helper')
        imgui.PopFont()
        imgui.SetCursorPos(imgui.ImVec2(23, 54))
        imgui.PushFont(U.F.small)
        imgui.TextColored(T.vec('text_dim', 1.0), u8('Контрактное агентство'))
        imgui.PopFont()

        local nav = {{0, 'Основное'}, {4, 'Работоспособность'}, {5, 'Макросы'}, {7, 'Ник-неймы'}, {'-'}, {3, 'Оформление'}, {2, 'О скрипте'}}
        local ny = 92
        for _, n in ipairs(nav) do
            if n[1] == '-' then
                dl:AddLine(imgui.ImVec2(wp.x + 24, wp.y + ny + 5), imgui.ImVec2(wp.x + U.SB - 24, wp.y + ny + 5), U.k32('border', 1.0), 1.0)
                ny = ny + 14
            else
                if U.navItem('n' .. n[1], n[2], MenuListID == n[1], ny) then MenuListID = n[1] end
                ny = ny + 42
            end
        end

        imgui.PushFont(U.F.small)
        local hint1, hint2 = u8('ESC - закрыть меню'), u8('v'..text_version..' ['..script_version..']')
        local s1, s2 = imgui.CalcTextSize(hint1), imgui.CalcTextSize(hint2)
        imgui.SetCursorPos(imgui.ImVec2((U.SB - s1.x) / 2, WH - 58))
        imgui.TextColored(T.vec('text_dim', 1.0), hint1)
        imgui.SetCursorPos(imgui.ImVec2((U.SB - s2.x) / 2, WH - 38))
        imgui.TextColored(T.vec('text_dim', 0.6), hint2)
        imgui.PopFont()

        -- шапка страницы
        local titles = {[0] = {'Основное', 'Главные настройки скрипта'}, [4] = {'Работоспособность', 'Баллы, контракты и доставленные боеприпасы'}, [5] = {'Макросы', 'Сочетания клавиш для быстрых действий'}, [7] = {'Ник-неймы', 'Список ников: нажмите, чтобы применить через /sign'}, [3] = {'Оформление', U.themeTab == 'hud' and 'Внешний вид худа: размеры, полоски, шрифт, режимы' or 'Цвета меню, готовые темы и положение окна'}, [2] = {'О скрипте', 'Команды, быстрые действия и что нового'}}
        local pg = titles[MenuListID] or titles[0]
        imgui.PushFont(U.F.head)
        imgui.SetCursorPos(imgui.ImVec2(U.SB + 24, 16))
        imgui.Text(u8(pg[1]))
        imgui.PopFont()
        imgui.PushFont(U.F.small)
        imgui.SetCursorPos(imgui.ImVec2(U.SB + 25, 50))
        imgui.TextColored(T.vec('text_dim', 1.0), u8(pg[2]))
        imgui.PopFont()

        -- кнопка закрытия
        imgui.SetCursorPos(imgui.ImVec2(WW - 46, 16))
        local cp = imgui.GetCursorScreenPos()
        if imgui.InvisibleButton('##close', imgui.ImVec2(30, 30)) then U.closeMenu() end
        local hv = imgui.IsItemHovered()
        if hv then dl:AddRectFilled(cp, imgui.ImVec2(cp.x + 30, cp.y + 30), U.k32('text', 0.08), 8) end
        local cc = U.k32('text', hv and 1.0 or 0.6)
        dl:AddLine(imgui.ImVec2(cp.x + 10, cp.y + 10), imgui.ImVec2(cp.x + 20, cp.y + 20), cc, 1.6)
        dl:AddLine(imgui.ImVec2(cp.x + 20, cp.y + 10), imgui.ImVec2(cp.x + 10, cp.y + 20), cc, 1.6)

        -- переключатель «Меню / HUD» внутри раздела «Оформление»
        if MenuListID == 3 then
            imgui.SetCursorPos(imgui.ImVec2(WW - 46 - 12 - 198, 17))
            if U.btnRaw('tt_menu', 'Меню', 96, 28, U.themeTab ~= 'hud') then U.themeTab = 'menu' end
            imgui.SameLine(nil, 6)
            if U.btnRaw('tt_hud', 'HUD', 96, 28, U.themeTab == 'hud') then U.themeTab = 'hud' end
        end

        -- содержимое страницы
        local CW, CH = WW - U.SB - 28, WH - 78 - 14
        local colW = math.floor((CW - 10 - 16 - 2 * U.GAP) / 3)
        local top = 0
        local hudTab = (MenuListID == 3 and U.themeTab == 'hud')
        if hudTab then
            top = 210
            U.hudPreviewCard(U.SB + 14 + 10, 78, 3 * colW + 2 * U.GAP, 200)
            CH = CH - top
        end
        imgui.SetCursorPos(imgui.ImVec2(U.SB + 14, 78 + top))
        imgui.PushStyleVarVec2(imgui.StyleVar.WindowPadding, imgui.ImVec2(0, 0))
        imgui.BeginChild('##content', imgui.ImVec2(CW, CH), false)
        imgui.PopStyleVar()
        if hudTab then U.pageHud(colW, CH)
        elseif MenuListID == 3 then U.pageTheme(colW, CH)
        elseif MenuListID == 2 then U.pageAbout(colW, CH)
        elseif MenuListID == 4 then U.pageStats(colW, CH)
        elseif MenuListID == 5 then U.pageMacros(colW, CH)
        elseif MenuListID == 7 then U.pageNicks(colW, CH)
        else U.pageMain(colW, CH) end
        imgui.EndChild()

        if T.dirty and not imgui.IsMouseDown(0) then
            T.dirty = false
            inicfg.save(mainIni, config_path)
        end
        imgui.PopFont()
        imgui.End()
        imgui.PopStyleVar(nv)
        imgui.PopStyleColor(nc)
    end
)
ICA_UI.frame = newFrame

-- ==================== Меню контрактов (/contractas1, /contractas2) ====================
ICA_CT = {show = imgui.new.bool(false), items = {}, rp = false, pending = false}

function ICA_CT.parse(style, text, rp)
    local items, idx, first = {}, -1, true
    for line in text:gmatch('[^\r\n]+') do
        local header = (style == 5 and first)
        first = false
        if not header then
            idx = idx + 1
            if (rp and line:find('РП')) or (not rp and line:find('Скрытое')) then
                local clean = (line:gsub('{%x%x%x%x%x%x}', ''))
                local cols = {}
                for c in (clean .. '\t'):gmatch('(.-)\t') do cols[#cols + 1] = c end
                local c1 = cols[1] or ''
                print('[ICA] contract: ' .. line)
                local sum = (c1:match('|%s*(.-)%s*$') or ''):gsub('^[^%d]*', '')
                table.insert(items, {
                    nick = c1:match('^%s*([^%s%[|]+)') or c1,
                    id = tonumber(c1:match('%[(%d+)%]') or clean:match('%[(%d+)%]') or clean:match('[Ii][Dd]%s*:?%s*(%d+)')),
                    sum = sum,
                    typ = cols[2] or '',
                    weapon = cols[3] or '',
                    listitem = idx,
                    input = clean,
                    raw = line,
                })
            end
        end
    end
    return items
end

function ICA_CT.open(dialogid, style, text, rp)
    ICA_CT.items = ICA_CT.parse(style, text, rp)
    ICA_CT.rp, ICA_CT.dialogid, ICA_CT.pending = rp, dialogid, true
    ICA_CT.show[0] = true
end

function ICA_CT.respond(it)
    if ICA_CT.pending then
        ICA_CT.pending = false
        local did = ICA_CT.dialogid
        if it and it.id then
            -- как и задумано: клик по контракту = команда /goc ID
            print(string.format('[ICA] contract pick: /goc %s', tostring(it.id)))
            lua_thread.create(function()
                sampSendDialogResponse(did, 0, -1, '') -- закрываем диалог списка на сервере
                wait(150)
                sampSendChat('/goc ' .. it.id)
            end)
        elseif it then
            print(string.format('[ICA] contract pick: нет ID в строке, dialog=%s listitem=%s input=%s', tostring(did), tostring(it.listitem), tostring(it.input)))
            lua_thread.create(function()
                wait(50)
                sampSendDialogResponse(did, 1, it.listitem, it.input)
            end)
        else sampSendDialogResponse(did, 0, -1, '') end
    end
    ICA_CT.show[0] = false
end

imgui.OnFrame(
    function() return ICA_CT.show[0] end,
    function(player)
        local U, T = ICA_UI, ICA_TH
        local items = ICA_CT.items
        local n = #items
        local rowH = 34
        local WW = math.min(640, sizeX - 40)
        local listH = math.max(1, math.min(n, 8)) * rowH
        local WH = 126 + listH
        imgui.SetNextWindowPos(imgui.ImVec2(sizeX / 2, sizeY / 2), imgui.Cond.FirstUseEver, imgui.ImVec2(0.5, 0.5))
        imgui.SetNextWindowSize(imgui.ImVec2(WW, WH), imgui.Cond.Always)

        local nc, nv = U.pushStyle()
        local wflags = imgui.WindowFlags.NoResize + imgui.WindowFlags.NoTitleBar + imgui.WindowFlags.NoScrollbar + imgui.WindowFlags.NoScrollWithMouse + imgui.WindowFlags.NoCollapse
        imgui.PushStyleVarVec2(imgui.StyleVar.WindowPadding, imgui.ImVec2(0, 0))
        imgui.Begin('ICA Contracts', nil, wflags)
        imgui.PopStyleVar()
        imgui.PushFont(U.F.body)

        local wp = imgui.GetWindowPos()
        local dl = imgui.GetWindowDrawList()

        -- заголовок
        dl:AddRectFilled(imgui.ImVec2(wp.x + 22, wp.y + 21), imgui.ImVec2(wp.x + 25, wp.y + 43), U.k32('accent', 1.0), 2)
        imgui.PushFont(U.F.head)
        imgui.SetCursorPos(imgui.ImVec2(34, 14))
        imgui.Text(u8(ICA_CT.rp and 'Контракты РП' or 'Контракты nonRP'))
        imgui.PopFont()
        imgui.PushFont(U.F.small)
        imgui.SetCursorPos(imgui.ImVec2(35, 48))
        imgui.TextColored(T.vec('text_dim', 1.0), u8('Нажмите на контракт, чтобы принять его. ESC - закрыть'))
        imgui.PopFont()

        -- кнопка закрытия
        imgui.SetCursorPos(imgui.ImVec2(WW - 46, 16))
        local cp = imgui.GetCursorScreenPos()
        if imgui.InvisibleButton('##ct_close', imgui.ImVec2(30, 30)) then ICA_CT.respond(nil) end
        local hv = imgui.IsItemHovered()
        if hv then dl:AddRectFilled(cp, imgui.ImVec2(cp.x + 30, cp.y + 30), U.k32('text', 0.08), 8) end
        local cc = U.k32('text', hv and 1.0 or 0.6)
        dl:AddLine(imgui.ImVec2(cp.x + 10, cp.y + 10), imgui.ImVec2(cp.x + 20, cp.y + 20), cc, 1.6)
        dl:AddLine(imgui.ImVec2(cp.x + 20, cp.y + 10), imgui.ImVec2(cp.x + 10, cp.y + 20), cc, 1.6)

        -- шапка таблицы
        local LW = WW - 28
        local cx = {14, LW * 0.42, LW * 0.58, LW * 0.74}
        local heads = {'Ник', 'Сумма', 'Тип КТ', 'Оружие'}
        imgui.PushFont(U.F.small)
        for i, h in ipairs(heads) do
            dl:AddText(imgui.ImVec2(wp.x + 14 + cx[i], wp.y + 82), U.k32('text_dim', 1.0), u8(h))
        end
        imgui.PopFont()
        dl:AddLine(imgui.ImVec2(wp.x + 14, wp.y + 101), imgui.ImVec2(wp.x + WW - 14, wp.y + 101), U.k32('border', 1.0), 1.0)

        -- список
        imgui.SetCursorPos(imgui.ImVec2(14, 106))
        imgui.PushStyleVarVec2(imgui.StyleVar.WindowPadding, imgui.ImVec2(0, 0))
        imgui.PushStyleVarVec2(imgui.StyleVar.ItemSpacing, imgui.ImVec2(0, 2))
        imgui.BeginChild('##ct_list', imgui.ImVec2(LW, listH), false)
        imgui.PopStyleVar(2)
        local ldl = imgui.GetWindowDrawList()
        local pick
        if n == 0 then
            local msg = u8('Подходящих контрактов нет')
            local ts = imgui.CalcTextSize(msg)
            local p = imgui.GetCursorScreenPos()
            ldl:AddText(imgui.ImVec2(p.x + (LW - ts.x) / 2, p.y + (rowH - ts.y) / 2), U.k32('text_dim', 1.0), msg)
        end
        for i, it in ipairs(items) do
            local p = imgui.GetCursorScreenPos()
            local w, h = LW - 10, rowH - 2
            local pressed = imgui.InvisibleButton('##ct_' .. i, imgui.ImVec2(w, h))
            local hovered = imgui.IsItemHovered()
            if hovered then
                ldl:AddRectFilled(p, imgui.ImVec2(p.x + w, p.y + h), U.k32('accent', 0.14), 7)
            end
            local th = imgui.CalcTextSize('A').y
            local ty = p.y + (h - th) / 2
            local ncol = U.k32('text', 1.0)
            if it.id and sampIsPlayerConnected(it.id) then
                ncol = U.argbToU32(0xFF000000 + bit.band(sampGetPlayerColor(it.id), 0xFFFFFF))
            end
            local nm = it.nick
            if it.id and sampIsPlayerConnected(it.id) then nm = sampGetPlayerNickname(it.id) end
            local nick = nm .. (it.id and (' [' .. it.id .. ']') or '')
            ldl:AddText(imgui.ImVec2(p.x + cx[1] - 14 + 10, ty), ncol, u8(nick))
            ldl:AddText(imgui.ImVec2(p.x + cx[2] - 14 + 10, ty), U.k32('accent', 1.0), u8(it.sum))
            ldl:AddText(imgui.ImVec2(p.x + cx[3] - 14 + 10, ty), U.k32('text_dim', 1.0), u8(it.typ))
            ldl:AddText(imgui.ImVec2(p.x + cx[4] - 14 + 10, ty), U.k32('text', 1.0), u8(it.weapon))
            if pressed then pick = it end
        end
        imgui.EndChild()

        imgui.PopFont()
        imgui.End()
        imgui.PopStyleVar(nv)
        imgui.PopStyleColor(nc)
        if pick then ICA_CT.respond(pick) end
    end
)

-- ==================== Меню выбора цвета ника (/setcolor) ====================
ICA_CL = {show = imgui.new.bool(false), items = {}}

function ICA_CL.open(text)
    local items = {}
    for line in text:gmatch('[^\r\n]+') do
        local hex, name = line:match('^{(%x%x%x%x%x%x)}(.+)$')
        if hex then items[#items + 1] = {name = name, col = tonumber(hex, 16), idx = #items + 1} end
    end
    ICA_CL.items = items
    ICA_CL.show[0] = true
end

function ICA_CL.close() ICA_CL.show[0] = false end

imgui.OnFrame(
    function() return ICA_CL.show[0] end,
    function(player)
        local U, T = ICA_UI, ICA_TH
        local items = ICA_CL.items
        local rowH = 34
        local WW = math.min(600, sizeX - 40)
        local rows = math.ceil(#items / 2)
        local listH = math.max(1, math.min(rows, 9)) * rowH + rowH + 8
        local WH = 106 + listH
        imgui.SetNextWindowPos(imgui.ImVec2(sizeX / 2, sizeY / 2), imgui.Cond.FirstUseEver, imgui.ImVec2(0.5, 0.5))
        imgui.SetNextWindowSize(imgui.ImVec2(WW, WH), imgui.Cond.Always)

        local nc, nv = U.pushStyle()
        local wflags = imgui.WindowFlags.NoResize + imgui.WindowFlags.NoTitleBar + imgui.WindowFlags.NoScrollbar + imgui.WindowFlags.NoScrollWithMouse + imgui.WindowFlags.NoCollapse
        imgui.PushStyleVarVec2(imgui.StyleVar.WindowPadding, imgui.ImVec2(0, 0))
        imgui.Begin('ICA Color', nil, wflags)
        imgui.PopStyleVar()
        imgui.PushFont(U.F.body)

        local wp = imgui.GetWindowPos()
        local dl = imgui.GetWindowDrawList()

        dl:AddRectFilled(imgui.ImVec2(wp.x + 22, wp.y + 21), imgui.ImVec2(wp.x + 25, wp.y + 43), U.k32('accent', 1.0), 2)
        imgui.PushFont(U.F.head)
        imgui.SetCursorPos(imgui.ImVec2(34, 14))
        imgui.Text(u8('Выбор цвета ника'))
        imgui.PopFont()
        imgui.PushFont(U.F.small)
        imgui.SetCursorPos(imgui.ImVec2(35, 48))
        imgui.TextColored(T.vec('text_dim', 1.0), u8('Нажмите на цвет, чтобы применить, или уберите цвет организации. ESC - закрыть'))
        imgui.PopFont()

        imgui.SetCursorPos(imgui.ImVec2(WW - 46, 16))
        local cp = imgui.GetCursorScreenPos()
        if imgui.InvisibleButton('##cl_close', imgui.ImVec2(30, 30)) then ICA_CL.close() end
        local hv = imgui.IsItemHovered()
        if hv then dl:AddRectFilled(cp, imgui.ImVec2(cp.x + 30, cp.y + 30), U.k32('text', 0.08), 8) end
        local cc = U.k32('text', hv and 1.0 or 0.6)
        dl:AddLine(imgui.ImVec2(cp.x + 10, cp.y + 10), imgui.ImVec2(cp.x + 20, cp.y + 20), cc, 1.6)
        dl:AddLine(imgui.ImVec2(cp.x + 20, cp.y + 10), imgui.ImVec2(cp.x + 10, cp.y + 20), cc, 1.6)

        local LW = WW - 28
        dl:AddLine(imgui.ImVec2(wp.x + 14, wp.y + 80), imgui.ImVec2(wp.x + WW - 14, wp.y + 80), U.k32('border', 1.0), 1.0)
        imgui.SetCursorPos(imgui.ImVec2(14, 88))
        imgui.PushStyleVarVec2(imgui.StyleVar.WindowPadding, imgui.ImVec2(0, 0))
        imgui.PushStyleVarVec2(imgui.StyleVar.ItemSpacing, imgui.ImVec2(6, 2))
        imgui.BeginChild('##cl_list', imgui.ImVec2(LW, listH), false)
        imgui.PopStyleVar(2)
        local ldl = imgui.GetWindowDrawList()
        local cw = math.floor((LW - 10 - 6) / 2)
        local pick
        -- убрать цвет организации (клист): /cvet 100
        do
            local p = imgui.GetCursorScreenPos()
            local w, h = LW - 10, rowH - 2
            local pressed = imgui.InvisibleButton('##cl_off', imgui.ImVec2(w, h))
            local hov = imgui.IsItemHovered()
            ldl:AddRectFilled(p, imgui.ImVec2(p.x + w, p.y + h), U.k32(hov and 'accent' or 'text', hov and 0.16 or 0.06), 7)
            ldl:AddRect(p, imgui.ImVec2(p.x + w, p.y + h), U.k32('border', 1.0), 7)
            local cx0, cy0 = p.x + 20, p.y + h / 2
            local cc = U.k32('text', hov and 1.0 or 0.75)
            ldl:AddCircle(imgui.ImVec2(cx0, cy0), 8, cc, 20, 1.5)
            ldl:AddLine(imgui.ImVec2(cx0 - 4, cy0 + 4), imgui.ImVec2(cx0 + 4, cy0 - 4), cc, 1.5)
            local label = u8('Убрать цвет организации (клист)')
            local ts = imgui.CalcTextSize(label)
            ldl:AddText(imgui.ImVec2(p.x + 38, p.y + (h - ts.y) / 2), U.k32('text', 1.0), label)
            if pressed then pick = {off = true} end
            imgui.Dummy(imgui.ImVec2(0, 6))
        end
        for i, it in ipairs(items) do
            if i % 2 == 0 then imgui.SameLine(nil, 6) end
            local p = imgui.GetCursorScreenPos()
            local h = rowH - 2
            local pressed = imgui.InvisibleButton('##cl_' .. i, imgui.ImVec2(cw, h))
            if imgui.IsItemHovered() then
                ldl:AddRectFilled(p, imgui.ImVec2(p.x + cw, p.y + h), U.k32('accent', 0.14), 7)
            end
            ldl:AddCircleFilled(imgui.ImVec2(p.x + 20, p.y + h / 2), 8, U.argbToU32(0xFF000000 + it.col), 20)
            local nm = u8(it.name)
            local ts = imgui.CalcTextSize(nm)
            ldl:AddText(imgui.ImVec2(p.x + 38, p.y + (h - ts.y) / 2), U.k32('text', 1.0), nm)
            if pressed then pick = it end
        end
        imgui.EndChild()

        imgui.PopFont()
        imgui.End()
        imgui.PopStyleVar(nv)
        imgui.PopStyleColor(nc)
        if pick then
            ICA_CL.close()
            if pick.off then sampSendChat('/cvet 100') else sampSendChat('/setcolor ' .. pick.idx) end
        end
    end
)

-- ---------- вкладка "Ник-неймы" ----------
ICA_NK = {}

-- хранилище mainIni.nicks: массив строк "Nick_Name" или "Nick_Name|уровень"
function ICA_NK.norm()
    local tmp = {}
    for k, v in pairs(mainIni.nicks) do
        local n = tonumber(k)
        if n then tmp[#tmp + 1] = {n, tostring(v)} end
    end
    table.sort(tmp, function(a, b) return a[1] < b[1] end)
    for k in pairs(mainIni.nicks) do mainIni.nicks[k] = nil end
    for i, e in ipairs(tmp) do mainIni.nicks[i] = e[2] end
end
pcall(ICA_NK.norm)

function ICA_NK.list()
    local out = {}
    for i = 1, #mainIni.nicks do
        local v = tostring(mainIni.nicks[i])
        local nick, lvl = v:match('^([^|]+)|?(%d*)$')
        out[#out + 1] = {nick = nick or v, lvl = tonumber(lvl)}
    end
    return out
end

function ICA_NK.myLevel()
    local ok, id = sampGetPlayerIdByCharHandle(PLAYER_PED)
    if ok then return sampGetPlayerScore(id) end
    return 1
end

-- собственное поле ввода: символы ловим из оконных сообщений, пока поле активно
ICA_NK.nick, ICA_NK.lvl, ICA_NK.editing = '', '', nil

function ICA_NK.commit()
    if ICA_NK.add(ICA_NK.nick, tonumber(ICA_NK.lvl)) then
        ICA_NK.nick, ICA_NK.lvl, ICA_NK.editing, ICA_NK.err = '', '', nil, nil
        ICA_TH.dirty = true
    else
        ICA_NK.err = 'Ник: только латиница, цифры и _ (минимум 3 символа)'
    end
end

local function nkAppend(chars)
    for c in tostring(chars):gmatch('.') do
        if ICA_NK.editing == 'nick' then
            if c:match('[%w_]') and #ICA_NK.nick < 24 then ICA_NK.nick = ICA_NK.nick .. c end
        elseif ICA_NK.editing == 'lvl' then
            if c:match('%d') and #ICA_NK.lvl < 3 then ICA_NK.lvl = ICA_NK.lvl .. c end
        end
    end
end

-- возвращает true, если сообщение обработано (его нужно поглотить)
function ICA_NK.winMsg(msg, wparam, lparam)
    ICA_UI.typingT = os.clock()
    if msg == 0x102 then -- WM_CHAR
        local f = ICA_NK.editing
        if wparam == 8 then
            if f == 'nick' then ICA_NK.nick = ICA_NK.nick:sub(1, -2) elseif f == 'lvl' then ICA_NK.lvl = ICA_NK.lvl:sub(1, -2) end
        elseif wparam == 13 then
            ICA_NK.commit()
        elseif wparam == 22 then -- Ctrl+V
            local ok, cb = pcall(imgui.GetClipboardText)
            if ok and cb ~= nil then
                local ok2, str2 = pcall(ffi.string, cb)
                nkAppend(ok2 and str2 or tostring(cb))
            end
        elseif wparam >= 32 and wparam < 127 then
            nkAppend(string.char(wparam))
        end
        return true
    elseif msg == 0x100 or msg == 0x101 or msg == 0x104 or msg == 0x105 then -- клавиши
        if msg == 0x100 and wparam == 27 then ICA_NK.editing = nil end -- ESC закрывает только поле
        if msg == 0x100 and wparam == 9 then ICA_NK.editing = (ICA_NK.editing == 'nick') and 'lvl' or 'nick' end -- Tab
        return true
    end
    return false
end

function ICA_NK.apply(e)
    local lvl = e.lvl or ICA_NK.myLevel()
    sampSendChat('/sign ' .. e.nick .. ' ' .. tostring(lvl))
end

function ICA_NK.add(nick, lvl)
    nick = (nick or ''):gsub('^%s+', ''):gsub('%s+$', '')
    if not nick:match('^[%w_]+$') or #nick < 3 then return false end
    local rec = nick .. ((lvl and lvl > 0) and ('|' .. lvl) or '')
    for i = 1, #mainIni.nicks do
        if tostring(mainIni.nicks[i]):match('^([^|]+)') == nick then mainIni.nicks[i] = rec return true end
    end
    mainIni.nicks[#mainIni.nicks + 1] = rec
    return true
end

function ICA_UI.pageNicks(colW, CH)
    local U, T = ICA_UI, ICA_TH
    local G, HD = U.GAP, U.HEAD
    local x1, x2 = 10, 10 + colW + G
    local function field(id, key, value, hint)
        imgui.SetCursorPosX(U.PAD)
        local w = imgui.GetWindowWidth() - 2 * U.PAD
        local p = imgui.GetCursorScreenPos()
        local dl = imgui.GetWindowDrawList()
        local pressed = imgui.InvisibleButton('##nkf_' .. id, imgui.ImVec2(w, 32))
        local hov = imgui.IsItemHovered()
        local act = ICA_NK.editing == key
        if pressed then ICA_NK.editing = key act = true end
        local a, b = imgui.ImVec2(p.x, p.y), imgui.ImVec2(p.x + w, p.y + 32)
        dl:AddRectFilled(a, b, U.k32('sidebar_bg', 1.0), 6)
        dl:AddRect(a, b, act and U.k32('accent', 1.0) or U.k32('border', 1.0), 6)
        local shown, col = value, U.k32('text', 1.0)
        if value == '' and not act then shown, col = hint, U.k32('text_dim', 1.0) end
        if act and (os.clock() % 1) < 0.55 then shown = shown .. '|' end
        local ts = imgui.CalcTextSize(u8(shown))
        dl:AddText(imgui.ImVec2(p.x + 10, p.y + (32 - ts.y) / 2), col, u8(shown))
        return hov
    end

    local h = HD + 36 + 40 + 36 + 40 + 12 + 32 + 14 + 70
    U.card('nk_add', 'Добавить ник', x1, 0, colW, h, function()
        U.caption('Ник')
        local h1 = field('nick', 'nick', ICA_NK.nick, 'Nick_Name')
        imgui.Dummy(imgui.ImVec2(0, 8))
        U.caption('Уровень (пусто = мой уровень)')
        local h2 = field('lvl', 'lvl', ICA_NK.lvl, 'авто')
        imgui.Dummy(imgui.ImVec2(0, 12))
        local hb = false
        if U.button('nk_addbtn', 'Добавить', {primary = true}) then ICA_NK.commit() end
        hb = imgui.IsItemHovered()
        if ICA_NK.err then
            imgui.Dummy(imgui.ImVec2(0, 8))
            U.paragraph(ICA_NK.err, true)
        end
        imgui.Dummy(imgui.ImVec2(0, 8))
        U.paragraph('Нажмите на поле и печатайте латиницей (английская раскладка). Enter - добавить, Tab - следующее поле, ESC - выйти из поля.', true)
        -- клик мимо полей снимает фокус
        if imgui.IsMouseClicked(0) and not h1 and not h2 and not hb then ICA_NK.editing = nil end
    end)
    if ICA_NK.editing then U.typingT = os.clock() end

    local lw = 2 * colW + G
    local lh = math.max(300, CH - 8)
    local list = ICA_NK.list()
    U.card('nk_list', 'Мои ники', x2, 0, lw, lh, function()
        U.scrollArea('nk_scroll', lw - 2 * U.PAD, lh - HD - 12, function()
            if #list == 0 then
                imgui.TextColored(T.vec('text_dim', 1.0), u8('Список пуст. Добавьте ник слева.'))
                return
            end
            local del
            for i, e in ipairs(list) do
                local right = 'ур. ' .. tostring(e.lvl or ICA_NK.myLevel())
                imgui.PushStyleVarVec2(imgui.StyleVar.ItemSpacing, imgui.ImVec2(6, 2))
                local w = imgui.GetWindowWidth() - 12 - 36
                local p = imgui.GetCursorScreenPos()
                local dl = imgui.GetWindowDrawList()
                local pressed = imgui.InvisibleButton('##nkrow_' .. i, imgui.ImVec2(w, 32))
                local hov = imgui.IsItemHovered()
                if hov then dl:AddRectFilled(p, imgui.ImVec2(p.x + w, p.y + 32), U.k32('accent', 0.12), 6) end
                local nt = u8(e.nick)
                local ts = imgui.CalcTextSize(nt)
                dl:AddText(imgui.ImVec2(p.x + 10, p.y + (32 - ts.y) / 2), U.k32('text', 1.0), nt)
                local rt = u8(right)
                local rs = imgui.CalcTextSize(rt)
                dl:AddText(imgui.ImVec2(p.x + w - 10 - rs.x, p.y + (32 - rs.y) / 2), U.k32('accent', 1.0), rt)
                if pressed then
                    ICA_NK.apply(e)
                    U.closeMenu()
                end
                imgui.SameLine(nil, 6)
                if U.btnRaw('nkdel_' .. i, 'X', 30, 32, false) then del = i end
                imgui.PopStyleVar()
            end
            if del then
                table.remove(mainIni.nicks, del)
                T.dirty = true
            end
        end)
    end)
end

-- ==================== Удалённое обновление ====================
-- Куда выкладывать обновления (адрес папки со слэшем в конце), например:
-- 'https://raw.githubusercontent.com/ВАШ_ЛОГИН/ВАШ_РЕПОЗИТОРИЙ/main/'
-- В этой папке должны лежать два файла: version.txt (число, как script_version) и ICA_Helper.lua.
-- Пока адрес пустой, обновления отключены.
local UPDATE_URL = 'https://raw.githubusercontent.com/youngpink000-spec/ica-helper/refs/heads/main/'
local UPDATE_FILE = 'ICA%20Helper.lua' -- имя файла скрипта в репозитории (пробел записывается как %20)

ICA_UPD = {busy = false}

local function updWait(flag, sec)
    local t0 = os.clock()
    while not flag.done and os.clock() - t0 < sec do wait(100) end
    return flag.done
end

local function updDownload(url, path, sec)
    -- две попытки: сначала с меткой времени (чтобы обойти кэш), затем по чистому адресу
    for attempt = 1, 2 do
        pcall(os.remove, path)
        local flag = {done = false}
        local full = (attempt == 1) and (url .. '?t=' .. os.time()) or url
        downloadUrlToFile(full, path, function(id, status)
            if status == dlstatus.STATUS_ENDDOWNLOADDATA then flag.done = true end
        end)
        if updWait(flag, sec) and doesFileExist(path) then return true end
    end
    print('[ICA] update: не удалось скачать ' .. url)
    return false
end

local function updRead(path)
    local f = io.open(path, 'rb')
    if not f then return nil end
    local d = f:read('*a')
    f:close()
    return d
end

-- manual = true: писать в чат результат проверки, даже если обновлений нет
function ICA_UPD.check(manual)
    if ICA_UPD.busy then return end
    if UPDATE_URL == '' then
        if manual then scriptMessage('Адрес обновлений не задан, автообновление отключено.') end
        return
    end
    ICA_UPD.busy = true
    local vpath = script_directory .. '/update_version.tmp'
    local npath = script_directory .. '/update_new.tmp'
    local ok, err = pcall(function()
        if not updDownload(UPDATE_URL .. 'version.txt', vpath, 20) then
            if manual then
                scriptMessage('Не удалось скачать ' .. UPDATE_URL .. 'version.txt')
                scriptMessage('Проверьте, что этот адрес открывается в браузере и показывает число.')
            end
            return
        end
        local remote = tonumber((updRead(vpath) or ''):match('%d+'))
        if not remote then
            if manual then scriptMessage('Не удалось проверить обновление: файл версии повреждён.') end
            return
        end
        if remote <= script_version then
            if manual then scriptMessage('У вас последняя версия скрипта ['..text_version..'].') end
            return
        end
        scriptMessage('Найдено обновление скрипта, скачиваю...')
        if not updDownload(UPDATE_URL .. UPDATE_FILE, npath, 60) then
            scriptMessage('Не удалось скачать обновление, попробуйте позже.')
            return
        end
        local data = updRead(npath)
        local fn = loadfile(npath)
        local embedded = data and tonumber(data:match('local script_version = (%d+)'))
        if not data or #data < 50000 or not fn or embedded ~= remote then
            scriptMessage('Скачанный файл обновления не прошёл проверку, обновление отменено.')
            return
        end
        local old = updRead(thisScript().path)
        if old then
            local b = io.open(script_directory .. '/ICA_Helper.bak', 'wb')
            if b then b:write(old) b:close() end
        end
        local out = io.open(thisScript().path, 'wb')
        if not out then
            scriptMessage('Не удалось записать обновление в файл скрипта.')
            return
        end
        out:write(data)
        out:close()
        scriptMessage('Скрипт обновлён до версии '..remote..', перезагружаю...')
        wait(500)
        thisScript():reload()
    end)
    if not ok then print('[ICA] update error: ' .. tostring(err)) end
    pcall(os.remove, vpath)
    pcall(os.remove, npath)
    ICA_UPD.busy = false
end

function main()
    if not isSampLoaded() or not isSampfuncsLoaded() then return end
    while not isSampAvailable() do wait(100) end

    repeat wait(500) until sampIsLocalPlayerSpawned() and isCharOnScreen(PLAYER_PED)
    changelog = [[{cc0000}Версия 2.6{ffffff}
    - Фиксы под сампик роле плау =/
    
    {cc0000}Версия 2.7{ffffff}
    - Удаление неактуальных макросов
    - Исправление проблемы с сохранением макросов
    
    {cc0000}Версия 2.8{ffffff}
    - Исправление неактуальных фильтров чата
    - Автоматическое взятие контракта в CFD, если включен чекер КТ
    - Макрос для отправки рекламы ( по умолчанию: Z + ] )
    - Исправление под версию сервера v3.7
    - Удалены неактуальные функции
    - Добавлена возможность смены макс. количества HP в худе
    
    {cc0000}Версия 2.9{ffffff}
    - Добавлено новогоднее мероприятие для агентов ICA
    
    {cc0000}Версия 3.0{ffffff}
    - Прекращение поддержки скрипта
    - Удаление привязки
    
    {cc0000}Версия 3.1{ffffff}
    - Пофиксил то что сломалось при обновлении сервера
    - Добавил /contractas1, /contractas2
    - Добавил возможность отключать диалоговое окно HyperLoop
    - Чекер контрактов по-близости работает ебано, ломает инвентарь
    - Автовыдача КТ не работает
    - Автообновлений НЕТ, только ручками]]

    if not doesDirectoryExist(script_directory) then createDirectory(script_directory) end
    if not doesFileExist(script_directory..'/hh_config.ini') then io.open(script_directory..'/hh_config.ini', 'w+'):close() end

    cb_stypemodule = new.bool(mainIni.config.screen_type)
    cb_stypemacross = new.bool(not mainIni.config.screen_type)
    cb_fullhudhp = new.bool(mainIni.config.fullhudhp)
    
    cb_autoscreen = new.bool(mainIni.config.autoscreen)
    cb_wscreen = new.bool(mainIni.config.without_screen)
    
    cb_hud = new.bool(mainIni.config.hud)
    cb_shud = new.bool(mainIni.config.shud and true or false)
    cb_hudoff = new.bool(mainIni.config.hud_off and true or false)
    cb_sspeed = new.bool(mainIni.config.s_speed)
    
    cb_chat_misli = new.bool(mainIni.chat.misli)
    cb_chat_padm = new.bool(mainIni.chat.p_adm)
    cb_chat_frac = new.bool(mainIni.chat.frac)
    cb_chat_fam = new.bool(mainIni.chat.fam)
    cb_chat_ads = new.bool(mainIni.chat.ads)
    cb_chat_invites = new.bool(mainIni.chat.invites)
    cb_chat_gos_ads = new.bool(mainIni.chat.gos_ads)
    cb_chat_a_adm = new.bool(mainIni.chat.a_adm)
    cb_chat_ncnn = new.bool(mainIni.chat.news_cnn)
    cb_chat_nsekta = new.bool(mainIni.chat.news_sekta)
    cb_chat_hads = new.bool(mainIni.chat.hit_ads)
    cb_chat_propose = new.bool(mainIni.chat.propose)
    
    cb_ooconly = new.bool(mainIni.config.ooc_only)
    cb_customctstr = new.bool(mainIni.config.customctstr)
    cb_customid = new.bool(mainIni.config.customid)
    cb_automobile = new.bool(mainIni.config.automobile)
    cb_autoburger = new.bool(mainIni.config.autoburger)
    cb_autofill = new.bool(mainIni.config.autofill)
    cb_cstream = new.bool(mainIni.config.cstream)
    cb_afkcheck = new.bool(mainIni.config.afkcheck ~= false)
    cb_hyperloop = new.bool(mainIni.config.hyperloop_disabled)
    cb_agivec = new.bool(mainIni.config.agivec)
    cb_ctmenu = new.bool(mainIni.config.ct_menu ~= false)
    cb_metka = new.bool(mainIni.config.metka)
    cb_autofind = new.bool(mainIni.config.autofind)

    local ip = select(1, sampGetCurrentServerAddress())..':'..select(2, sampGetCurrentServerAddress())
    local sname = tostring(sampGetCurrentServerName() or ''):lower()
    if not (ip:find('5%.252%.35%.11%:7777') or sname:find('pears') or sname:find('pepeland')) then
        scriptMessage('Вы находитесь на сервере '..ip)
        mainIni.temp.nametag = true
        mainIni.temp.fakenick = false
        if mainIni.config.onlypp then
            thisScript():unload()
        end
    else
        scriptMessage('Вы находитесь на сервере Pepeland RP')
        thispp = true
    end

    for k, v in pairs(mainIni.weapons) do weapons_list[k] = v end
    for k, v in pairs(mainIni.macrosses) do
        macrosses_list[k] = {}
        for key in tostring(v):gmatch('[^%s?%+]+') do
            table.insert(macrosses_list[k], tonumber(key))
        end
    end

    local f = (not doesFileExist(anonymizer_path) and io.open(anonymizer_path, 'w+') or io.open(anonymizer_path, 'r+'))
    for line in f:lines() do
        table.insert(anonymizer_names, u8:decode(line))
    end
    f:close()

    if mainIni.config.anonymizer then
        for k, v in pairs(anonymizer_names) do
            local name, mask = v:match('(.+) = (.+)')
            if sampGetPlayerNickname(select(2, sampGetPlayerIdByCharHandle(PLAYER_PED))) == name or sampGetPlayerIdByNickname(name) ~= -1 then
                changeName(name, mask)
            end
        end
    else
        for k, v in pairs(anonymizer_names) do
            local name, mask = v:match('(.+) = (.+)')
            if sampGetPlayerNickname(select(2, sampGetPlayerIdByCharHandle(PLAYER_PED))) == name or sampGetPlayerIdByNickname(mask) ~= -1 then
                changeName(mask, name)
            end
        end
    end
    
    lua_thread.create(function ()
        if not update then
            local c_one, c_two = 0, 16777215
            local name = sampGetPlayerNickname(select(2, sampGetPlayerIdByCharHandle(PLAYER_PED)))
            local length = renderGetFontDrawTextLength(font, "Settings: " .. layoutMacrossString('setting')) > renderGetFontDrawTextLength(font, "Hello, " .. name:gsub("_", " ")) + 80 and renderGetFontDrawTextLength(font, "Settings: " .. layoutMacrossString('setting')) or renderGetFontDrawTextLength(font, "Hello, " .. name:gsub("_", " ")) + 80
            local w_one, w_two = renderGetFontDrawHeight(font) + 20, renderGetFontDrawHeight(font)
            local timer = os.clock()

            while os.clock() - timer < 10 do
                wait(0)

                if os.clock() - timer < 5 then
                    if c_one < 2852126720.0 then
                        c_one = c_one + 83886080
                    elseif c_two < 4278190080.0 then
                        c_two = c_two + 16777216
                    end
                elseif c_one < c_two then
                    c_two = c_two - 167772160
                else
                    if c_one - 16777216 > 0 then
                        c_one = c_one - 16777216
                    end

                    if c_two - 16777216 > 0 then
                        c_two = c_two - 16777216
                    end
                end
                
                renderDrawBox(sw / 2 - length / 2, sh / 2 - w_one / 2, length, w_one, c_one)
                renderDrawBox(sw / 2 - length / 2, sh / 2 + renderGetFontDrawHeight(font) / 2 + renderGetFontDrawHeight(font) / 2 + 4, length, renderGetFontDrawHeight(font), c_one)
                renderFontDrawText(font, "Hello, " .. name:gsub("_", " "), sw / 2 - renderGetFontDrawTextLength(font, "Hello, " .. name:gsub("_", " ")) / 2, sh / 2 - renderGetFontDrawHeight(font) / 2, c_two)
                renderFontDrawText(font, "Settings: " .. layoutMacrossString('setting'), sw / 2 - renderGetFontDrawTextLength(font, "Settings: " .. layoutMacrossString('setting')) / 2, sh / 2 + renderGetFontDrawHeight(font) / 2 + renderGetFontDrawHeight(font) / 2 + 4, c_two)
            end
        end
    end)

    id = select(2, sampGetPlayerIdByCharHandle(PLAYER_PED))
    lua_thread.create(scriptBody)
    lua_thread.create(dialogFunc)
    lua_thread.create(macrossesFunc)
    if mainIni.config.autoupdate ~= false then
        lua_thread.create(function() wait(15000) ICA_UPD.check(false) end)
    end
    
    mainIni.temp.nametag = true 
    mainIni.temp.fakenick = false

    sampRegisterChatCommand('contractas1', function()
        sampSendChat('/contractas')
        nonRpContractas = true
    end)

    sampRegisterChatCommand('contractas2', function()
        sampSendChat('/contractas')
        rpContractas = true
    end)

    sampRegisterChatCommand('hh_turnoff', function() thisScript():unload() end)
    sampRegisterChatCommand('hh_reload', function() thisScript():reload() end)
    sampRegisterChatCommand('hh_update', function() lua_thread.create(function() ICA_UPD.check(true) end) end)

    sampRegisterChatCommand('shud', function(arg)
        mainIni.config.shud = not mainIni.config.shud
        scriptMessage('Теперь серверный HUD {FF6347}'..(mainIni.config.shud and 'отображается' or 'не отображается'))
    end)

    sampRegisterChatCommand('cfd', function(arg)
        cfd = tonumber(arg) == nil and -1 or tonumber(arg)
    end)

    sampRegisterChatCommand('hudscan', function()
        ICA_scan_until = os.clock() + 20
        scriptMessage('Запись текстдравов 20 секунд: выйдите из машины и сядьте снова. Результат: moonloader/ICA_hudscan.txt')
    end)

    sampRegisterChatCommand('zask', function(id)
        lua_thread.create(function()
            if not mainIni.agent_info.acc_id then
                getAgentInfo()
                wait(200)
            end
            if not id:find('%D') and #id ~= 0 then
                sampSendChat('/r Я, Агент '..mainIni.agent_info.acc_id..', готов приступить к выполнению контракта №'..id)
            else
                scriptMessage('Запрос контракта: {FF6347}/zask [id]')
            end
        end)
    end)

    while true do
        wait(0)

        if setting_bind ~= nil then
            renderFontDrawText(font, "Изменение макроса. Поочередно нажимайте клавиши:", sw / 2 - renderGetFontDrawTextLength(font, "Изменение макроса. Поочерёдно нажимайте клавиши:") / 2, sh / 2, 0xFFFFFFFF, true)
            renderFontDrawText(font, "Максимум - 3. Backspace - стереть. Enter - применить.", sw / 2 - renderGetFontDrawTextLength(font, "Максимум - 3. Backspace - стереть. Enter - применить.") / 2, sh / 2 + 20, 0xFFFFFFFF, true)
            
            local sh_plus = 40

            for i = 1, #nkeys_bind, 1 do
                renderFontDrawText(font, i .. " клавиша: " .. vkeys.id_to_name(nkeys_bind[i]), sw / 2 - renderGetFontDrawTextLength(font, i .. " клавиша: " .. vkeys.id_to_name(nkeys_bind[i])) / 2, sh / 2 + sh_plus, 0xFFFFFFFF, true)
                sh_plus = sh_plus + 20
            end
        end
        
        if hud_move then
            mainIni.hud.xpos, mainIni.hud.ypos = getCursorPos()
            if isKeyJustPressed(0x01) then
                showCursor(false, false)
                hud_move = false
                inicfg.save(mainIni, config_path)
            end
            if isKeyJustPressed(0x02) then
                showCursor(false, false)
                hud_move = false
                local restore = {}
                inicfg.load(restore, config_path)
                mainIni.hud = restore.hud
            end
        end

        if afk_move then
            mainIni.afk.xpos, mainIni.afk.ypos = getCursorPos()
            if isKeyJustPressed(0x01) then
                showCursor(false, false)
                afk_move = false
                inicfg.save(mainIni, config_path)
            end
            if isKeyJustPressed(0x02) then
                showCursor(false, false)
                afk_move = false
                local restore = {}
                inicfg.load(restore, config_path)
                if restore.afk then mainIni.afk = restore.afk end
            end
        end

        if test_as then
            if isKeyJustPressed(0x73) then -- F4
                makeScreen()
            end
            if isKeyJustPressed(0x74) then -- F5
                scriptMessage('Вы вышли из режима тестирования авто-скриншота')
                test_as = false
            end
        end
    end
end

function getBodyPartCoordinates(id, handle)
    local pedptr = getCharPointer(handle)
    local vec = ffi.new("float[3]")
    getBonePosition(ffi.cast("void*", pedptr), vec, id, true)
    return vec[0], vec[1], vec[2]
end

function getHeaders()
    local headers = {}
    if doesFileExist(cookies_path) then
        local f = io.open(cookies_path, 'r+')
        local index_line = 0
        for line in f:lines() do
            index_line = index_line + 1
            if index_line == 1 then
                headers.cookie = line 
            end
        end
        f:close()
    end
    return headers
end

function char_to_hex(str)
    return string.format("%%%02X", string.byte(str))
end
  
function url_encode(str)
    local str = string.gsub(str, "\\", "\\")
    local str = string.gsub(str, "([^%w])", char_to_hex)
    if str:find([[%%20]]) then str = str:gsub([[%%20]], [[+]]) end
    return str
end

function sampGetNearestPlayer()
	for i = 0, sampGetMaxPlayerId(true) do
		if sampIsPlayerConnected(i) then
			playerStreamed, playerHandle = sampGetCharHandleBySampPlayerId(i)

			if playerStreamed then
				local vhandle, phandle = storeClosestEntities(PLAYER_PED)
				local result, id = sampGetPlayerIdByCharHandle(phandle)

				return id
			end
		end
	end

	return -1
end

function isKeysDown(key, state)
	if state == nil then
		state = false
	end

	if key[1] == nil then
		return false
	end

	local result = false
	slot4 = #key < 2 and tonumber(key[1]) or tonumber(key[2])

	if #key < 2 then
		if not isKeyDown(VK_RMENU) and not isKeyDown(VK_LMENU) and not isKeyDown(VK_LSHIFT) and not isKeyDown(VK_RSHIFT) and not isKeyDown(VK_LCONTROL) and not isKeyDown(VK_RCONTROL) then
			if wasKeyPressed(slot4) and not state then
				result = true
			elseif isKeyDown(slot4) and state then
				result = true
			end
		end
	elseif isKeyDown(tonumber(key[1])) and not wasKeyReleased(tonumber(key[1])) then
		if wasKeyPressed(slot4) and not state then
			result = true
		elseif isKeyDown(slot4) and state then
			result = true
		end
	end

	if nextLockKey == key then
		if state and not wasKeyReleased(slot4) then
			result = false
		else
			result = false
			nextLockKey = ""
		end
	end

	return result
end

function sampev.onDisplayGameText(style, time, text)
    if style == 6 then
        --if cfd ~= nil and mainIni.config.autofind then 
            return false
        --end
    end
    --if text == "~w~CЈop¦ ~r~‹Ёkћ" then car.sport = false elseif text == "~w~C?op¦ ~g~‹k?" then car.sport = true end
    if text == "~w~CЈop¦ ~g~‹kћ" then car.sport = true end
    if text == "~w~CЈop¦ ~r~‹Ёkћ" then car.sport = false end
    if text == "~w~ЃapЁ ~g~‹kћ" then car.light = true end
    if text == "~w~ЃapЁ ~r~‹Ёkћ" then car.light = false end

    --sampAddChatMessage('style: '..style..' | time: '..time..' | text: '..text, -1)
end

function sampev.onPlayerJoin(playerid, color, isnpc, nick)
    if mainIni.config.anonymizer then
        for k, v in pairs(anonymizer_names) do
            local name, mask = v:match('(.+) = (.+)')
            if sampGetPlayerNickname(select(2, sampGetPlayerIdByCharHandle(PLAYER_PED))) == name or sampGetPlayerIdByNickname(name) ~= -1 then
                changeName(name, mask)
            end
        end
    end
end

function showSettingMacrosses()
    ICA_UI.openTab(5)
end

function layoutMacrossString(m_key)
    local string
    if type(m_key) == 'string' then
        for k, v in pairs(macrosses_list[m_key]) do
            local key = vkeys.id_to_name(v)
            string = (macrosses_list[m_key][k + 1] ~= nil and (string == nil and key..' + ' or string..key..' + ') or (string == nil and key or string..key))
        end
    elseif type(m_key) == 'table' then
        for k, v in pairs(m_key) do
            local key = vkeys.id_to_name(v)
            string = (m_key[k + 1] ~= nil and (string == nil and key..' + ' or string..key..' + ') or (string == nil and key or string..key))
        end
    end
    return (string == nil and 'Не назначено' or string)
end

function sampev.onSendGiveDamage(playerid, damage, weapon, bodypart)
    lastdamage.playerid, lastdamage.damage, lastdamage.weapon, lastdamage.bodypart = playerid, damage, {id = weapon, name = weapons_list[((weapon ~= nil and weapon <= 19) and weapon + 1 or weapon)]}, bodypart

    if (sampGetPlayerHealth(playerid) - damage <= 0 or (weapon == 34 and bodypart == 9)) and getCharArmour(select(2, sampGetCharHandleBySampPlayerId(playerid))) <= 0 then
        if playerid == cfd then cfd = nil end
    end
end

local lower, sub, char, upper = string.lower, string.sub, string.char, string.upper
local concat = table.concat

-- initialization table
local lu_rus, ul_rus = {}, {}
for i = 192, 223 do
    local A, a = char(i), char(i + 32)
    ul_rus[A] = a
    lu_rus[a] = A
end
local E, e = char(168), char(184)
ul_rus[E] = e
lu_rus[e] = E

function string.nlower(s)
    s = lower(s)
    local len, res = #s, {}
    for i = 1, len do
        local ch = sub(s, i, i)
        res[i] = ul_rus[ch] or ch
    end
    return concat(res)
end

function string.nupper(s)
    s = upper(s)
    local len, res = #s, {}
    for i = 1, len do
        local ch = sub(s, i, i)
        res[i] = lu_rus[ch] or ch
    end
    return concat(res)
end

function sampev.onSendCommand(cmd)
    if cmd:find('{......}') then cmd = cmd:gsub('{......}', '') end
    if cmd:find('^/goc') then
        lastgocid = cmd:match('(%d+)')
    end
    if cmd:find('{......}') then cmd = cmd:gsub('{......}', '') end
    if cmd:find('/setcolor%s*$') then
        local dialog_text = [[
{0066FF}LSPD [1]
{6666FF}FBI [2]
{336633}Национальная гвардия [3]
{FF6666}Министерство здравоохранения [4]
{CCCC00}La Cosa Nostra [5]
{990000}Yakuza Mafia [6]
{FFFFFF}Правительство [7]
{CCCCCC}Hitman's Agency [8]
{FFCC66}CNN [9]
{003366}Triada Mafia [10]
{122FAA}SFPD [11]
{333333}Russian Mafia [12]
{00CC00}Grove Street [13]
{9900CC}Ballas [14]
{FFCC33}Vagos [15]
{00FFFF}Aztecas [16]
{339999}Rifa Gang [17]
{808000}Arabian Mafia [18]
{CCCC99}Street Racers [19]
{996666}Bikers [20]
{2B6CC4}LVPD [21]
{191970}SWAT [22]
{333300}Призывник [23]
{00CC99}ВВС [24]
{339966}ВМС [25]
]]
        if mainIni.config.ct_menu ~= false then ICA_CL.open(dialog_text) else sampShowDialog(D_SETCOLOR, 'Выбор цвета', dialog_text, 'Ок', 'Отмена', DIALOG_STYLE_LIST) end
        return false
    end

    if cmd:find('^/id ') then
        if mainIni.config.customid then
            local nick_colours = {
                [4281169149] = "/cvet 60",
                [4280767010] = "/cvet 33",
                [2868856064] = "/orangered",
                [4287636381] = "/cvet 41",
                [4287317267] = "/cvet 11",
                [2867919103] = "/aqua",
                [4284701443] = "/cvet 24",
                [2859441775] = "/col13",
                [2861666705] = "/col12",
                [2868880896] = "/col4",
                [4279782715] = "/cvet 81",
                [6750207] = "Хелпер",
                [16711680] = "Администратор",
                [4282957824] = "/cvet 63",
                [4279826207] = "/cvet 53",
                [4290589914] = "/cvet 21",
                [4293503791] = "/cvet 42",
                [4290199746] = "/cvet 69",
                [4291526355] = "/cvet 25",
                [4282993056] = "/cvet 12",
                [2868887755] = "/pink",
                [2858718701] = "/flblue",
                [4294907027] = "/cvet 7",
                [4284782061] = "/cvet 4",
                [4294937619] = "/cvet 0",
                [4283646081] = "/cvet 18",
                [2868864614] = "Медик",
                [4287867676] = "/cvet 50",
                [4282129421] = "/cvet 61",
                [2868838655] = "/col6",
                [4278550420] = "/cvet 44",
                [2868890675] = "Вагос",
                [4294956832] = "/cvet 10",
                [2860515072] = "/chartreuse",
                [2862179942] = "Байкер",
                [4290756802] = "Незалогинившийся",
                [2865548288] = "Макаронник",
                [4286265770] = "/cvet 30",
                [553648127]  = "/inv",
                [4290901996] = "/cvet 76",
                [4294583500] = "/cvet 85",
                [2853771632] = "/midnightblue",
                [4288309632] = "/cvet 38",
                [4290348313] = "/cvet 45",
                [4291785385] = "/cvet 95",
                [4286750151] = "/cvet 56",
                [4281768310] = "/cvet 52",
                [4286023833] = "/cvet 6",
                [4279228922] = "/cvet 16",
                [2864035253] = "/col11",
                [2868903810] = "/ivory",
                [4279367825] = "/cvet 29",
                [2868903680] = "/yellow",
                [2868838544] = "/col7",
                [2858824448] = "/olive",
                [2860317696] = "/lawngreen",
                [2861236363] = "/mediummagenta",
                [2865548441] = "Стритрейсер",
                [4294113363] = "/cvet 28",
                [2864882394] = "/purple",
                [2868896964] = "/bisque",
                [2862271794] = "/yellowgreen",
                [4288002800] = "/cvet 51",
                [4281896682] = "/cvet 46",
                [4294902015] = "/magenta",
                [4279424724] = "/cvet 62",
                [4280581147] = "/cvet 22",
                [2855508377] = "Рифа",
                [2854972612] = "Полицейский ЛВ",
                [4282981278] = "/cvet 55",
                [4280963554] = "/cvet 64",
                [2868892928] = "/col3",
                [4289024067] = "/cvet 48",
                [2862950954] = "/brown",
                [4293110802] = "/cvet 65",
                [4281321511] = "/cvet 67",
                [2865548492] = "/grey",
                [4282559733] = "/cvet 70",
                [2868870992] = "/coral",
                [4281326046] = "/cvet 71",
                [4294638449] = "/cvet 72",
                [4278571469] = "/cvet 73",
                [2852139878] = "Триадовец",
                [4291064253] = "/cvet 74",
                [2862153932] = "Баллас",
                [4291721710] = "/cvet 77",
                [4287870948] = "/cvet 79",
                [4291237375] = "/cvet 1",
                [4280332970] = "/cvet 2",
                [2863530239] = "/col10",
                [2862153728] = "Якудза",
                [4281472170] = "/cvet 80",
                [4288648284] = "/cvet 88",
                [4289612697] = "/cvet 82",
                [4281832442] = "/cvet 40",
                [2860548096] = "/olive",
                [2866549820] = "/brightred",
                [4283188078] = "/cvet 84",
                [4280481639] = "/cvet 36",
                [4291720894] = "/cvet 86",
                [2852192255] = "Ацтек",
                [4288695818] = "/cvet 87",
                [2856714240] = "/darkred",
                [4278490573] = "/cvet 19",
                [4292664893] = "/cvet 89",
                [4292227124] = "/cvet 37",
                [4278969458] = "/cvet 92",
                [4287245527] = "/cvet 93",
                [4284568258] = "/cvet 94",
                [2868863815] = "/tomato",
                [4284853739] = "/cvet 26",
                [4293959515] = "/cvet 34",
                [4293235512] = "/cvet 96",
                [2858837759] = "ФБР",
                [4293844013] = "/cvet 97",
                [4292396898] = "/cvet 98",
                [2853318570] = "Полицейский СФ",
                [4279566207] = "/cvet 14",
                [4293821166] = "/cvet 9",
                [4292613180] = "/cvet 3",
                [2852178944] = "Грувовец",
                [2865299200] = "/col1",
                [2857042096] = "/indigo",
                [4283689744] = "/cvet 31",
                [4279290309] = "/cvet 90",
                [4283140487] = "/cvet 54",
                [4291733215] = "/cvet 58",
                [2868877568] = "/orange",
                [4279099416] = "/cvet 49",
                [16777215] = "/inv",
                [4284226252] = "/cvet 27",
                [4278354257] = "/cvet 47",
                [2860515328] = "/maroon",
                [4283700093] = "/cvet 32",
                [4286466519] = "/cvet 83",
                [2855521535] = "/lightblue",
                [4290584306] = "/cvet 78",
                [2855456050] = "/limegreen",
                [4287906670] = "/cvet 75",
                [4292852021] = "/cvet 39",
                [4279295017] = "/cvet 17",
                [4294722216] = "/cvet 66",
                [4279536523] = "/cvet 13",
                [4285551181] = "/cvet 91",
                [2868890726] = "Репортер",
                [2868159584] = "/cvet 8",
                [4290569781] = "/cvet 57",
                [4289671155] = "/cvet 43",
                [2853568256] = "/col9",
                [4280341677] = "/cvet 59",
                [4293881064] = "/cvet 20",
                [4279906495] = "/cvet 68",
                [2863529775] = "/greenyellow",
                [2853237825] = "/lime",
                [2855482163] = "Русская Мафия",
                [4279012957] = "/cvet 23",
                [2852153087] = "Полицейский LS",
                [2852192153] = "/col8",
                [2860761023] = "/mediumaqua",
                [2855482112] = "Срочник",
                [4293977740] = "/cvet 5",
                [2863280947] = "/red",
                [2855495219] = "Армия",
                [2852192127] = "/springgreen",
                [4282377820] = "/cvet 99",
                [2861367040] = "/col2",
                [4282190415] = "/cvet 35",
                [4283788079] = "/cvet 15",
                [2868903935] = "Правительство"
            }
            local players = {}
            local colour, target_lower
            local target = cmd:match('/id (.+)')
            target_lower = string.nlower(target)

            for k, v in pairs(nick_colours) do
                if string.nlower(v):find(target_lower) then
                    for i = 0, sampGetMaxPlayerId() do
                        local _, l_id = sampGetPlayerIdByCharHandle(PLAYER_PED)
                        if (sampGetPlayerColor(i) == k) and (sampIsPlayerConnected(i) or i == l_id) then
                            table.insert(players, {name = sampGetPlayerNickname(i), id = i, colour = sampGetPlayerColor(i), level = sampGetPlayerScore(i), ping = sampGetPlayerPing(i)})
                        end
                    end
                end
            end
            if not target:find('%D') then
                local id = tonumber(target)
                local _, l_id = sampGetPlayerIdByCharHandle(PLAYER_PED) 
                if sampIsPlayerConnected(tonumber(target_lower)) or tonumber(target_lower) == l_id then
                    table.insert(players, {name = sampGetPlayerNickname(id), id = id, colour = sampGetPlayerColor(id), level = sampGetPlayerScore(id), ping = sampGetPlayerPing(id)})
                end
            end
            
            for i = 0, sampGetMaxPlayerId() do
                local _, l_id = sampGetPlayerIdByCharHandle(PLAYER_PED)
                if sampIsPlayerConnected(i) or i == l_id then
                    if string.nlower(sampGetPlayerNickname(i)):find(target_lower) or sampGetPlayerNickname(select(2, sampGetPlayerIdByCharHandle(PLAYER_PED))):find(target_lower) then
                        table.insert(players, {name = sampGetPlayerNickname(i), id = i, colour = sampGetPlayerColor(i), level = sampGetPlayerScore(i), ping = sampGetPlayerPing(i)})
                    end
                end
            end
            if table.maxn(players) ~= 0 then
                scriptMessage('По запросу "'..target..'" найдены следующие игроки:')
                for i = 1, table.maxn(players) do
                    colour = (nick_colours[players[i]['colour']] == nil and 'Неизвестно' or nick_colours[players[i]['colour']])
                    local color = string.format('%06X', bit.band(sampGetPlayerColor(players[i]['id']),  0xFFFFFF))
                    sampAddChatMessage('[ '..colour..' ]: {'..color..'}'..players[i]['name']..'{cccccc} ['..players[i]['id']..'] | Уровень: '..players[i]['level']..' | Пинг: '..players[i]['ping'], 0xCCCCCC)
                end
            else
                if not target:find('%D') then
                    if sampIsPlayerConnected(tonumber(target_lower)) or select(2, sampGetPlayerIdByCharHandle(PLAYER_PED)) == tonumber(target_lower) then
                        target = tonumber(target_lower)
                        colour = (nick_colours[sampGetPlayerColor(target_lower)] == nil and 'Неизвестно' or nick_colours[sampGetPlayerColor(target)])
                        local color = string.format('%06X', bit.band(sampGetPlayerColor(target),  0xFFFFFF))
                        scriptMessage('По запросу "'..target..'" найден следующий игрок:')
                        sampAddChatMessage('[ '..colour..' ]: {'..color..'}'..sampGetPlayerNickname(target)..'{cccccc} ['..target..'] | Уровень: '..sampGetPlayerScore(target)..' | Пинг: '..sampGetPlayerPing(target), 0xCCCCCC)
                    else
                        scriptMessage('По запросу "'..target..'" ничего не найдено')
                    end
                else
                    scriptMessage('По запросу "'..target..'" ничего не найдено')
                end
            end
            return false
        end
    end
    return {cmd}
end

function sampev.onPlayerStreamIn(playerid)
    for k,v in ipairs(c_ids) do
        if k == playerid then
            lastct_instream = playerid
        end
    end
end

function sampev.onShowDialog(dialogid, style, title, b1, b2, text)
    if text:find('{99ff66}Теперь все видят это имя:') then mainIni.temp.fakenick = true end
    if text:find('{99ff66}Вы вернули своё имя:') then mainIni.temp.fakenick = false end
    if dialogid == mainIni.config.hyperloop_dialog_id then
        return not mainIni.config.hyperloop_disabled
    end

    if dialogid == 66 then -- меню управления транспортом
        if openCarDoors then
            carmenu_count = carmenu_count + 1
            if carmenu_count == 1 then
                sampSendDialogResponse(dialogid, 1, 0, -1)
            else
                carmenu_count = 0
                openCarDoors = false
            end
            return false
        end
    end

    if dialogid == 318 then
        if incInvis then
            sampSendDialogResponse(dialogid, 1, 2, -1)
            incInvis = false
            return false
        end
        if incSendAd then
            sampSendDialogResponse(dialogid, 1, 5, -1)
            incSendAd = false
            return false
        end
    end

    if dialogid == 586 then -- диалог менюшки агентства
        if incInvis then
            sampSendDialogResponse(dialogid, 1, 0, -1)
            incInvis = false
            return false
        end
        if incSendAd then
            sampSendDialogResponse(dialogid, 1, 2, -1)
            incSendAd = false
            return false
        end
        text = text:gsub('Отключить Цвет', 'Отключить цвет') text = text:gsub('Список Заказов', 'Список заказов') text = text:gsub('Реклама Агенства', 'Реклама агентства')
        return {dialogid, style, title, b1, b2, text}
    end

    if dialogid == 706 then
        if text:find('%w+_%w+%[%d+%]') then
            local signs = {}
            for member in text:gmatch('%w+_%w+%[%d+%]') do
                if member:match('(.+)%[') ~= sampGetPlayerNickname(member:match('%[(%d+)%]')) then
                    table.insert(signs, {name = member, sign = sampGetPlayerNickname(member:match('%[(%d+)%]'))})
                end
            end
            if #signs > 0 then 
                text = text..'\n \n{cccccc}Временные никнеймы:\n'
                for _, value in pairs(signs) do
                    text = string.format("%s%s = %s\n", text, value.name, value.sign)
                end
                return {dialogid, style, title, b1, b2, text}
            end
        end
    end

    if dialogid == 1700 and title:find("goc") then -- диалог списка заказов
        if openContractas and (nonRpContractas or rpContractas) then
            openContractas = false -- фоновый опрос не должен забирать диалог, который запросил игрок
        end
        if openContractas then
            for line in text:gmatch("[^\r\n]+") do
                if line:find('Скрытое') then
                    local id = line:match('.*%{ff9000%}.-%[(%d+)%].*')
                    local sum = line:match('.*Сумма%: %{99ff66%}(%d+).*')
                    if id ~= nil and sum ~= nil then
                        table.insert(c_ids, id, sum)
                    end
                end
            end
            openContractas = false
            return false
        end

        if nonRpContractas or rpContractas then
            if mainIni.config.ct_menu ~= false then
                local rp = rpContractas and true or false
                nonRpContractas = false
                rpContractas = false
                ICA_CT.open(dialogid, style, text, rp)
                return false
            end
            local result = '{444444}* {ff9000}NickName {444444}| Сумма	Тип КТ	Оружие\r\n'
            for line in text:gmatch('[^\r\n]+') do
                if (rpContractas and line:find('РП')) or (nonRpContractas and line:find('Скрытое')) then
                    print(line)
                    local id = line:match('%[(%d+)%]')
                    if id ~= nil then
                        line = line:gsub('ff9000', string.format('%06X', bit.band(sampGetPlayerColor(id),  0xFFFFFF)))
                    end
                    result = (result ~= nil and result or "")..line..'\n'
                end
            end
            if not result then return scriptMessage('Список контрактов пуст') end
            nonRpContractas = false
            rpContractas = false
            return {dialogid, style, title, b1, b2, result}
        end
    end

    if openStats and dialogid == 1700 then -- диалог статистики
        mainIni.agent_info.acc_rank, mainIni.agent_info.acc_id = text:match('{0088ff}Ранг: {ffffff}.-%[(%d+)%] {%d+}(.-)[\r\n]')
        if mainIni.agent_info.acc_rank ~= nil and mainIni.agent_info.acc_id ~= nil then
            inicfg.save(mainIni, config_path)
        else
            print('DEBUG: acc_rank: '..mainIni.agent_info.acc_rank..' acc_id: '..mainIni.agent_info.acc_id)
        end
        openStats = false
        return false
    end
    if dialogid == 1700 then -- диалог ошибки (у вашего персонажа заняты руки и т.п.)
		if text:find('{FF6347}Вы не за рулём транспортного средства %[ Управление транспортом ALT %]') then
			goKeyPressed(0x12)
			openCarDoors = true
			return false
		end
        if text:find('Вам поручили выполнить контракт!') then
            return false
        end
    end
    if openCar then
        if dialogid == 653 then -- диалог выбора транспорта в [/car]
            if openCar[1] ~= 3 then
                sampSendDialogResponse(dialogid, 1, openCar[2] - 1, -1)
                return false
            else
                openCar = false
            end
        elseif dialogid == 298 then -- меню взаимодействия с транспортом, после того как он был выбран
            if openCar[1] == 1 then
                sampSendDialogResponse(dialogid, 1, 0, -1)
            elseif openCar[1] == 2 then
                sampSendDialogResponse(dialogid, 1, 6, -1)
            elseif openCar[1] == 3 then
                return false
            end
            openCar = {3}
            return false
        end
    end
    if mainIni.config.automobile then
        if dialogid == 1178 then -- диалог при оплате счета мобильного телефона
            for line in text:gmatch('[^\r\n]+') do
                if line:find('%$') then
                    local pay = 5000 - line:match('(%d+)%$')
                    sampSendDialogResponse(dialogid, 1, nil, pay)
                    break
                end
            end
            return false
        end
    end
    if mainIni.config.autoburger then
        if dialogid == 392 then -- диалог при нажатии "H" в закусочной
            if not eat_state then
                checkPotreb = true
                sampSendChat('/potreb')
                return false
            end
        end
        if checkPotreb and dialogid == 1982 then -- диалог при вводе /potreb
            hungry = text:match("{0088ff}Голод {66ff99}(%d+)")
            return false
        end
    end
    if mainIni.config.autofill then
        if dialogid == 484 then -- диалог при заправке наземного транспорта
            for line in text:gmatch('[^\r\n]+') do
                if line:find('{99ff66}') then
                    local fill = line:match('Для полного бака вам требуется: (%d-) литров')
                    sampSendDialogResponse(dialogid, 1, -1, fill)
                end
            end
            return false
        end
        if dialogid == 764 then -- диалог при заправке воздушного транспорта
            if car.fuel ~= nil then
                sampSendDialogResponse(dialogid, 1, nil, 100 - car.fuel)
                return false
            end
        end
        if dialogid == 1990 then return false end -- юзлесс диалог :)
    end
    if mainIni.config.anonymizer then
        local result = text
        for k, v in pairs(anonymizer_names) do
            local name, mask = v:match('(.+) = (.+)')
            if result:find(name) then
                result = result:gsub(name, mask)
            end
        end
        return {dialogid, style, title, b1, b2, result}
    end
end

function sampev.onSendDialogResponse(dialogid, button, listitem, input)
    -- костыльное решение для фикса хуйни с некликабельными диалогами)
    dialog_cooldown = 2
    lua_thread.create(function()
        while dialog_cooldown > 0 do
            wait(1000)
            dialog_cooldown = dialog_cooldown - 1
        end
    end)
end

function sampev.onServerMessage(color, text)
    if mainIni.config.agivec then
        local agent_mask, contract_id = text:match('%*%* .- %|  (.-)%: {cccccc}Я.-готов.-выполн.-контракт.-[№#](%d+)')
        if agent_mask ~= nil and contract_id ~= nil then
            scriptMessage("Вы автоматически поручили контракт агенту "..agent_mask.." на "..contract_id)
            local agent_number = agent_mask:match("(%d+)")
            scriptMessage("Поиск агента по номеру "..agent_number.."...")
        end
    end
    if mainIni.agent_info.acc_id ~= nil then
        if text:find('{FF0000}%<%< {0088ff}Агент '..mainIni.agent_info.acc_id..' выполнил контракт на .+, и получил {00BC12}%d+%$ {FF0000}%>%>') then
            local ct_name = text:match('выполнил контракт на (.-), и получил')
            lua_thread.create(function () wait(1000) mainIni.temp.accept_ct = nil end)
            if cfd == sampGetPlayerIdByNickname(ct_name) then cfd = nil end
            -- lastdamage может быть пустым (контракт закрыт без нашего попадания) - не даём записи падать с ошибкой
            local ld_dmg = tonumber(lastdamage.damage) and select(1, math.modf(tonumber(lastdamage.damage))) or 0
            local ld_wpn = lastdamage.weapon and lastdamage.weapon.name
            if not ld_wpn then
                -- onSendGiveDamage не сработал (так бывает со снайперкой): берём оружие из рук
                local okw, cw = pcall(getCurrentCharWeapon, PLAYER_PED)
                if okw and cw and cw > 0 then
                    ld_wpn = weapons_list[(cw <= 19) and cw + 1 or cw]
                end
            end
            ld_wpn = tostring(ld_wpn or '?'):gsub(',', ' ')
            local ct_sum = text:match('и получил {00BC12}(%d+%$)') or '0$'
            table.insert(mainIni.stats, '1,0,'..os.time()..','..ct_name..','..ld_dmg..','..ld_wpn..','..ct_sum)
            pcall(inicfg.save, mainIni, config_path)
        end
        if text:find('{8B8B8B}Агент '..mainIni.agent_info.acc_id..' {FF0000}принял контракт на: {8B8B8B}.-%[%d-%] {00AC31}Цена: %d-$ {cccccc}') then
            mainIni.temp.accept_ct = text:match('на: {8B8B8B}(.-)%[%d-%]')
        end
        if text:find('{FF0000}%*%* {8B8B8B}.- поручил {FF0000}Агенту {8B8B8B}'..mainIni.agent_info.acc_id..' {FF0000}выполнить контракт на: {8B8B8B}.- %*%*') then
            mainIni.temp.accept_ct = text:match('на: {8B8B8B}(.-) %*%*')
        end
        if text:find('{FF0000}%*%* {8B8B8B}Агент '..mainIni.agent_info.acc_id..' {FF0000}отказывается выполнять контракт на: {8B8B8B}.+%[%d+%] {FF0000}%*%*') then
            mainIni.temp.accept_ct = nil
        end
    end
    if mainIni.config.customctstr then
        if text:find('%*%* %{......%}Агент №(%d+) %{......%}принял контракт на: %{......%}.+%[(%d+)%] %{......%}Цена: (%d+)$ %{......%}%*%*') then
            local number, id, price = text:match('%*%* %{......%}Агент №(%d+) %{......%}принял контракт на: %{......%}.+%[(%d+)%] %{......%}Цена: (%d+)$ %{......%}%*%*')
            local colour = string.format('%06X', bit.band(sampGetPlayerColor(id),  0xFFFFFF))
            return {color, '{828282}Агент №'..number..' принял контракт на: {'..colour..'}'..sampGetPlayerNickname(id)..'{828282} ['..id..'] | Цена: {00BC12}'..price..'$'}
        end

        if text:find('%{......%}%*%* %{......%}Агент №(%d+) %{......%}отказывается выполнять контракт на: %{......%}.+%[(%d+)%] %{......%}%*%*') then
            local number, id = text:match('%{......%}%*%* %{......%}Агент №(%d+) %{......%}отказывается выполнять контракт на: %{......%}.+%[(%d+)%] %{......%}%*%*')
            local colour = string.format('%06X', bit.band(sampGetPlayerColor(id),  0xFFFFFF))
            return {color, '{828282}Агент №'..number..' отказывается выполнять контракт на {'..colour..'}'..sampGetPlayerNickname(id)..'{828282} ['..id..']'} 
        end

        if text:find('{FF0000}<< {0088ff}Агент № %d- выполнил контракт на .-, и получил {00BC12}%d-$ {FF0000}>>') then
            local number, nick, price = text:match('{FF0000}<< {0088ff}Агент № (%d-) выполнил контракт на (.-), и получил {00BC12}(%d-)$ {FF0000}>>')
            local id = sampGetPlayerIdByNickname(nick)
            local colour = string.format('%06X', bit.band(sampGetPlayerColor(id),  0xFFFFFF))
            return {color, '{828282}Агент №'..number..' выполнил контракт на {'..colour..'}'..nick..'{828282} ['..id..'], получив {00BC12}'..price..'$'}
        end
    end
    if text == "{0088ff}[Агентство]: {FFFFFF}Деньги перечислены на ваш банковский счёт" then
        sampAddChatMessage(text, 0x0088FF)
        --if lastdamage.bodypart == 9 then emul_rpc('onDisplayGameText', {1, 4000, '~g~HEADSHOT'}) end
        if mainIni.config.autoscreen then makeScreen('[КТ]') end
        return false
    end
    if text:find('%[ Мысли %]%: Я положила? ящик на склад {ff9000}%[ (.-) %]') then
        local ammo, n = text:match('Я положила? ящик на склад {......}%[ (.+) | (%d+) ]')
        table.insert(mainIni.stats, '3,'..(ammo:find(',') and ammo:gsub(',','.') or ammo)..','..os.time()..','..n) 
        if mainIni.config.autoscreen then makeScreen('[БП]') end
    end
    if text:find('{8B8B8B}Агентство: {FF0000}новый контракт {8B8B8B}.+{FF0000}, сумма {8B8B8B}%d+$ %[ /goc принять %]%[ /givec поручить %]') then
        local name = text:match('новый контракт {8B8B8B}(.-){')
        mainIni.temp.last_ct = name
        text = text:gsub(name, name..'['..sampGetPlayerIdByNickname(name)..']')
        return {color, text}
    end
    if text == '[ Мысли ]: Я не могу видеть список потенциальных жертв' then return false end
    if text == '[ Мысли ]: Я не могу искать человека' then return false end
    if text == '[ Мысли ]: На его нет контракта' then 
        local result = text:gsub('его', 'него') 
        return {color, result} 
    end
    if text == "[ Мысли ]: Я уже выполняю контракт [ /myc ]" then
        if mainIni.agent_info.acc_rank then
            if mainIni.agent_info.acc_rank > 1 then
                sampSendChat('/cancel')
                sampSendChat('/goc '..lastgocid)
                return false
            end
        end
    end

    if mainIni.config.anonymizer then
        for k, v in pairs(anonymizer_names) do
            local name, mask = v:match('(.+) = (.+)')
            if text:find(name) then
                text = text:gsub(name, mask)
                return {color, text}
            end
        end
    end

    if text:find('сбил.+с ног .+, ударом по голове') then lastknocked = sampGetPlayerIdByNickname(text:match('с ног (.+), ударом')) end

    local chat_filter = {
        ['misli'] = text:find('^%[ Мысли %]: '), -- Мысли
        ['p_adm'] = text:find('^%[RP%]'), -- Наказания от администрации
        ['frac'] = (text:find('{333333}%* .+%[%d+%]: {850000}Братья и сёстры, я объявляю общее собрание!') or text:find('{850000}%*%* .+ {333333}%w+_%w+{870000}%[%d+%]: .+ %*%*') or text:find('{460000}%*%* .+ .+{C4C4C4}%[%d+%]: .+ %*%*')) or text:find("%*%* .+ %{......%}.+: ") or text:find('%*%* %{......%}.+№ %d+: {......}.+') or text:find('%*%* %{......%}.+ %{......%}.+%{......}%[%d+%]: .+') or text:find("%*%* .+%[%d+%]: {......}"), -- Чат организации (скрывает рации госок/банд/хитов, /d и /u оставлены)
        ['fam'] = text:find('%[F%] .+ %{......%}.+%[%d+%]: {......}.+'), -- Чат семьи
        ['ads'] = text:find('%* %[.*Реклама%]:{......}.+, {......}Контакт: [^Неизвестный]') or text:find('%* Обработал:{......} .+ %*'), -- Объявления от игроков
        ['invites'] = (color == -86 or color == -858993494) and (text:find("%*%*%p+{") or text:find("%[ {00cc00}Открыт {ffffff}| {00cc00}/invites {ffffff}%]") or text:find("Открыт призыв в NGSA: %[ {333300}Открыт {ffffff}|")), -- Наборы в организации
        ['gos_ads'] = ((color == 869072810 and text:find("выдал ордер адвокату") or (color == -86 or color == -858993494) and (text:find("%*%*%p+%P") or text:find("%a+_%a+:"))) and not text:find('%[ Мероприятие %]')), -- Гос. объявления
        ['a_adm'] = (text:find("%{ff9000%}%* %[ADM%]%a+_%a+%[%d+%]:") or text:find("{0088ff}%(%( %a+_%a+%[%d+%]%: {FFFFFF}")), -- Сообщения от администрации
        ['news_cnn'] = text:find("%* CNN %* .+%: ") or text:find("%[Прямой Эфир%]"), -- Новости CNN
        ['news_sekta'] = color == -5963606 and text:find("{FFFFFF}%* CNN %* Сектант:"), -- Новости Секты
        ['hit_ads'] = color == -1 and text:find("{FF6C00}%* %[Реклама%]:{00FF0C}") or text:find("{FF0000}отправил рекламу %*%*"), -- Реклама организации (подфракции)
        ['propose'] = text:find("{aeff00}Поздравляем.+! Теперь они новая семейная пара штата") or text:find("{0088ff}___________________________________________________________________________________________________________") -- Оповещения о свадьбах
    }

    for index, result in pairs(chat_filter) do
        if not mainIni.chat[index] then
            if result then
                if not text == "[ Мысли ]: Этот человек в другом помещении, я не могу его найти" then -- исключение, во избежание флуда юзлес хуйни в консоль
                    print(text)
                end
                return false
            end
        end
    end
    
    if text:find('{FFFFFF}%* CNN %* .-: {AA8C00}') then
        local name = text:match('{FFFFFF}%* CNN %* (.-): {AA8C00}')
        if name ~= 'Сектант' then
            text = text:gsub(name, name..' ['..sampGetPlayerIdByNickname(name)..']')
            return {color, text}
        end
    end
end

function sampev.onPlaySound(id, position)
    if id == 40405 then 
        if mainIni.config.cstream then
            return false
        end
    end
    if id == 4203 or id == 40405 then
        if openCarDoors then
            return false
        end
    end
end

function sampev.onSendChat(msg)
    if msg:find('{......}') then msg = msg:gsub('{......}', '') end
    if mainIni.config.ooc_only then
        if not msg:find('^>') then
            sampSendChat('/b '..msg)
            return false
        else
            msg = msg:gsub('^>', '')
            if not msg:find('^/') then
                return {msg}
            else
                sampSendChat(msg)
                return false
            end
        end
    end
    return {msg}
end

function getInvisibility(id)
    if sampGetPlayerColor(id) == 16777215 then return true end
end

function sampGetPlayerIdByNickname(nick)
    local _, myid = sampGetPlayerIdByCharHandle(playerPed)
    if tostring(nick) == sampGetPlayerNickname(myid) then return myid end
    for i = 0, 1000 do if sampIsPlayerConnected(i) and sampGetPlayerNickname(i) == tostring(nick) then return i end end
	return -1
end

function goKeyPressed(id)
    lua_thread.create(function ()
        setVirtualKeyDown(id, true)
        wait(100)
        setVirtualKeyDown(id, false)
    end)
end

function statsMenu()
    ICA_UI.openTab(4)
end

function macrossesFunc()
    while true do
        wait(0)

        if hungry and not eat_state then
            eat_state = true
            local times = select(1, math.modf((100 - hungry) / 10))
            if times > 1 then
                for i = 1, times do
                    goKeyPressed(18)
                    while not sampIsDialogActive(392) do wait(0) end
                    sampSendDialogResponse(392, 1, 1, -1)
                end
            end
            for i = 1, ((100 - (hungry + times * 10) > 5) and 2 or 1) do
                goKeyPressed(18)
                while not sampIsDialogActive(392) do wait(0) end
                sampSendDialogResponse(392, 1, 0, -1)
            end
            eat_state = false
            hungry = nil
            while not sampIsDialogActive(392) do wait(0) end
            sampCloseCurrentDialogWithButton(0)
        end

        if not setting_bind then
            if isKeysDown(macrosses_list.setting, true) and not isPauseMenuActive() and not sampIsChatInputActive() and not sampIsDialogActive() then
                ScriptMainMenu[0] = not ScriptMainMenu[0]
                lockPlayerControl(ScriptMainMenu[0])
                inicfg.save(mainIni, config_path)
                wait(250)
            end

            if mainIni.config.macrosses then
                if not sampIsChatInputActive() and not sampIsDialogActive() and (os.clock() - (ICA_UI.typingT or -10)) > 0.4 then
                    if isKeysDown(macrosses_list.send_ad, true) then
                        incSendAd = true
                        sampSendChat("/hmenu")
                        wait(300)

                    elseif isKeysDown(macrosses_list.members, true) then
                        sampSendChat('/members')
                        wait(300)

                    elseif isKeysDown(macrosses_list.contracts1, true) then
                        nonRpContractas = true
                        sampSendChat('/contractas')
                        wait(300)

                    elseif isKeysDown(macrosses_list.contracts2, true) then
                        rpContractas = true
                        sampSendChat('/contractas')
                        wait(300)

                    elseif isKeysDown(macrosses_list.cancel, true) then
                        sampSendChat('/cancel')
                        wait(300)

                    elseif isKeysDown(macrosses_list.myc, true) then
                        sampSendChat('/myc')
                        wait(300)

                    elseif isKeysDown(macrosses_list.invis, true) then
                        if getInvisibility(select(2, sampGetPlayerIdByCharHandle(PLAYER_PED))) then
                            sampSendChat('/inv')
                        else
                            sampSendChat("/hmenu")
                            incInvis = true
                        end
                        wait(300)

                    elseif isKeysDown(macrosses_list.nametag, true) then
                        sampSendChat('/nametag')
                        wait(300)

                    elseif isKeysDown(macrosses_list.admins, true) then
                        sampSendChat('/admins')
                        wait(300)
                    
                    elseif isKeysDown(macrosses_list.find, true) then
                        if cfd ~= nil then sampSendChat('/find '..cfd) end
                        wait(300)

                    end
                    
                    if isKeysDown(macrosses_list.tempname_real, true) then 
                        if mainIni.temp.fakenick then incFakeNick('real') wait(300) end
                    end
                end
            end
        end
    end
end

function incFakeNick(type)
    -- types: contracts, trainings, real
    if mainIni.temp.fakenick or type == 'real' then sampSendChat('/sign') end
    if type ~= 'real' then sampSendChat('/sign '..mainIni['tempname'][type]) end
end

function dialogFunc()
    while true do
        wait(0)

        local result, button, listitem, input = sampHasDialogRespond(D_CHAT_SET)
        if result and button == 1 then
            if sampGetDialogCaption():find("Настройка чата") then
                if listitem == 0 then
                    sampShowDialog(D_CHAT_SET, "{FFFFFF}Выбор канала", "{FFFFFF}Впишите номер желаемого канала [1-99]\nв поле ниже:", "Ок", "Назад", DIALOG_STYLE_INPUT)
                end
            else
                if button == 1 then
                    local new_channel = tonumber(input)
                    if new_channel then
                        if new_channel > 0 and new_channel < 100 then
                            mainIni.i_chat.channel = new_channel
                            inicfg.save(mainIni, config_path)
                            scriptMessage("Новый канал чата успешно установлен: "..new_channel..'.')
                        end
                    end
                    if not new_channel or not (new_channel > 0 and new_channel < 100) then
                        sampShowDialog(D_CHAT_SET, "{FFFFFF}Выбор канала", "{FFFFFF}Впишите номер желаемого канала [1-99]\nв поле ниже:", "Ок", "Назад", DIALOG_STYLE_INPUT)
                    end
                else
                    sampShowDialog(D_CHAT_SET, "{FFFFFF}Настройка чата", "Канал:\t"..mainIni.i_chat.channel, "Ок", "Закрыть", DIALOG_STYLE_LIST)
                end
            end
        end

        local result, button, listitem, input = sampHasDialogRespond(D_SETCOLOR)
        if result then
            if button == 1 then
                sampSendChat('/setcolor '..listitem + 1)
            end
        end

    end
end

function chatSettings()
    return sampShowDialog(D_CSETTING, 'Настройка чата', 'Тип\tЗначение\nМысли персонажа\t'..(mainIni.chat.misli and '{008000}V' or '{ff0000}X')..'\nНаказания от администрации\t'..(mainIni.chat.p_adm and '{008000}V' or '{ff0000}X')..'\nЧат организации [/f]\t'..(mainIni.chat.frac and '{008000}V' or '{ff0000}X')..'\nЧат семьи [/c]\t'..(mainIni.chat.fam and '{008000}V' or '{ff0000}X')..'\nОбъявления игроков\t'..(mainIni.chat.ads and '{008000}V' or '{ff0000}X')..'\nОповещения о наборах\t'..(mainIni.chat.invites and '{008000}V' or '{ff0000}X')..'\nГосударственные объявления\t'..(mainIni.chat.gos_ads and '{008000}V' or '{ff0000}X')..'\nСообщения администрации\t'..(mainIni.chat.a_adm and '{008000}V' or '{ff0000}X')..'\nНовости от CNN\t'..(mainIni.chat.news_cnn and '{008000}V' or '{ff0000}X')..'\nНовости от Секты\t'..(mainIni.chat.news_sekta and '{008000}V' or '{ff0000}X')..'\nРеклама агентства\t'..(mainIni.chat.hit_ads and '{008000}V' or '{ff0000}X')..'\nОповещения о свадьбах\t'..(mainIni.chat.propose and '{008000}V' or '{ff0000}X'), 'Ок', 'Отмена', DIALOG_STYLE_TABLIST_HEADERS)
end

function authDialog()
    return sampShowDialog(D_AUTH_MAIN, 'Авторизация', (auth_serial and '\n{0088FF}Авторизоваться с помощью жесткого диска' or '').. '\nВведите имя учетной записи:{cccccc}\t\t'..auth_u..'\nВведите пароль:{cccccc}\t\t\t\t'..auth_p..'\nВойти\nВыйти', 'ОК', 'Отмена', DIALOG_STYLE_LIST)
end

function makeScreen(tag)
    if not tag then tag = '' end
    if mainIni.config.screen_type and screenshot and doesFileExist(getGameDirectory()..'/Screenshot.asi') then -- Используя модуль
        lua_thread.create(function ()
            wait(250)
            local filePath = screenshot.getUserDirectoryPath()..'/SAMP/screens'
            local fileName = os.date(tag..' %Y-%m-%d %H-%M-%S')
            screenshot.requestEx(filePath, fileName)
        end)
    else -- Используя сторонние программы
        for k, v in pairs(macrosses_list.screen) do goKeyPressed(v) end
    end
    --sampAddChatMessage('Screenshot completed', 0x850000)
end

function comma_value(n)
	local left,num,right = string.match(n,'^([^%d]*%d)(%d*)(.-)$')
	return left..(num:reverse():gsub('(%d%d%d)','%1.'):reverse())..right
end

function scriptBody()
    while true do
        wait(0)

        if not ultrazoom then
            memory.write(5310892, 235, 1)
            memory.write(5310917, 235, 1)
            ultrazoom = true
        end
        local pressed_screen = isKeysDown(macrosses_list.screen, true) or isKeyDown(0x74) or isKeyDown(0x77) or isKeyDown(0x2C) or isKeyDown(0x79)
        local showed = true if (pressed_screen and mainIni.config.without_screen) or isKeyDown(0x79) then showed = false end
        displayHud(mainIni.config.shud and true or false)

        if showed and mainIni.config.hud and not mainIni.config.hud_off then
            local weapon = getCurrentCharWeapon(PLAYER_PED)
            local weaponline = string.upper(weapons_list[((weapon ~= nil and weapon <= 19) and weapon + 1 or weapon)])
            local weaponammo = (weapon > 15 and weapon ~= 46 and ' ('..getAmmoInClip() ..'/'.. getAmmoInCharWeapon(PLAYER_PED, weapon) - getAmmoInClip()..')' or '')

            local is_driver = isCharInAnyCar(PLAYER_PED) and PLAYER_PED == getDriverOfCar(storeCarCharIsInNoSave(PLAYER_PED))
            local hud_mode = 'money'
            if getCurrentCharWeapon(PLAYER_PED) ~= 0 and not is_driver then
                hud_mode = 'weapon'
            elseif thispp and is_driver then
                hud_mode = 'car'
            end

            hp_multiplier = mainIni.config.fullhudhp and 160 or 100
            local hctx = {mode = hud_mode, money = getPlayerMoney(PLAYER_HANDLE), wname = weaponline, ammo = weaponammo,
                          hp = getCharHealth(PLAYER_PED), hpmax = hp_multiplier, armor = getCharArmour(PLAYER_PED)}
            if hud_mode == 'car' then
                do local veh = storeCarCharIsInNoSave(PLAYER_PED) if not (car.speed_t and os.clock() - car.speed_t < 2) then car.speed = select(1, math.modf(getCarSpeed(veh) * 4.5)) end car.health = math.floor(getCarHealth(veh)) end
                hctx.speed, hctx.carhp, hctx.fuel = car.speed, car.health, car.fuel
                hctx.ind = {sport = car.sport, lock = car.lock, light = car.light, engine = car.engine}
            end

            -- весь внешний вид HUD настраивается в меню (вкладка HUD), см. ICA_HUD
            ICA_HUD.makeFonts()
            ICA_HUD.drawReal(ICA_HUD.build(hctx,
                function(txt) return renderGetFontDrawTextLength(font_hud, txt) end,
                function() return renderGetFontDrawHeight(font_hud) end), mainIni.hud.xpos, mainIni.hud.ypos)

            if cfd ~= nil then
                if not isPauseMenuActive() and sampIsPlayerConnected(tonumber(cfd)) then
                    local cfd_name = sampGetPlayerNickname(cfd)
                    renderFontDrawText(font, 'SEARCH: '..string.nupper(cfd_name:find('%w+_%w+') and cfd_name:gsub('_', ' ', 1) or cfd_name)..' ['..cfd..']', mainIni.hud.xpos - 1, mainIni.hud.ypos - 27, ICA_TH.argb('hud_label'), 1)
                    
                    if mainIni.config.metka then
                        local result, handle = sampGetCharHandleBySampPlayerId(cfd)

                        if result and doesCharExist(handle) and isCharOnScreen(handle) then
                            local px, py, pz = getActiveCameraCoordinates()
                            local tpx, tpy, tpz = getBodyPartCoordinates(5, handle)

                            local result = processLineOfSight(px, py, pz, tpx, tpy, tpz, true, false, false, true, false, true, false, false)
                            if not result then
                                local wposX, wposY = convert3DCoordsToScreen(tpx, tpy, tpz)

                                renderDrawLine(wposX - 2, wposY - 2, wposX + 2, wposY + 2, 1, 0xFFFFFFFF)
                                renderDrawLine(wposX - 2, wposY + 2, wposX + 2, wposY - 2, 1, 0xFFFFFFFF)
                            end
                        end
                    end
                end
            end

            local checkstream_pos = (cfd ~= nil and (getInvisibility(select(2, sampGetPlayerIdByCharHandle(PLAYER_PED))) and mainIni.hud.ypos - 60 or mainIni.hud.ypos - 40) or mainIni.hud.ypos - 35)

            if mainIni.config.cstream then
                local found, ct_stream = false, {}
                for id = 0, sampGetMaxPlayerId(true) do
                    if sampIsPlayerConnected(id) then
                        for k,v in pairs(c_ids) do
                            if k == id then
                                table.insert(ct_stream, k, v)
                            end
                        end
                    end
                end

                for id, sum in pairs(ct_stream) do
                    local p_xpos, p_ypos, p_zpos = getCharCoordinates(PLAYER_PED)
                    local res, handle = sampGetCharHandleBySampPlayerId(id)
                    if res then
                        checkstream_pos = checkstream_pos - 15
                        local o_xpos, o_ypos, o_zpos = getCharCoordinates(handle)
                        local result, distance = pcall(getDistanceBetweenCoords3d, p_xpos, p_ypos, p_zpos, o_xpos, o_ypos, o_zpos)
                        if result then
                            renderFontDrawText(font, sampGetPlayerNickname(id)..' [ '..id..' ] ('..sum..'$) | '..select(1, math.modf(distance))..'m', mainIni.hud.xpos - 1, checkstream_pos, ICA_TH.argb('hud_label'))
                            found = true
                        end
                    end
                end
                checkstream_pos = checkstream_pos - 15
                if found then renderFontDrawText(font, 'Контракты:', mainIni.hud.xpos - 1, checkstream_pos, ICA_TH.argb('hud_label')) end
            end
        
            if getInvisibility(id) then renderFontDrawText(font, 'INVISIBILITY', mainIni.hud.xpos - 1, (cfd ~= nil and mainIni.hud.ypos - 50 or mainIni.hud.ypos - 27), ICA_TH.argb('hud_label')) end
            if mainIni.hs.label_nametag then renderFontDrawText(font, 'NAMETAG ['..(mainIni.temp.fakenick and 'FAKE / '..(mainIni.temp.nametag and 'ON' or 'OFF') or mainIni.temp.nametag and 'ON' or 'OFF')..']', (cfd ~= nil and (mainIni.temp.fakenick and mainIni.hud.xpos + 230 or mainIni.hud.xpos + 270) or getInvisibility(id) and mainIni.hud.xpos + 100 or mainIni.hud.xpos), mainIni.hud.ypos - 27, ICA_TH.argb('hud_label'), 1) end
        end

        if mainIni.config.cstream then
            if (os.clock() - time_stream >= 10) and not sampIsDialogActive() and dialog_cooldown <= 0 and not ICA_CT.show[0] then
                c_ids = {}
                sampSendChat('/contractas')
                openContractas = true
                time_stream = os.clock()
            end
        end

        if cfd ~= nil and cfd >= 0 and mainIni.config.afkcheck ~= false and showed and not isPauseMenuActive() and sampIsPlayerConnected(cfd) then
            local okp, paused = pcall(sampIsPlayerPaused, cfd)
            local label = 'AFK ['..cfd..']: '
            local ax, ay = mainIni.afk.xpos, mainIni.afk.ypos
            renderFontDrawText(font, label, ax, ay, ICA_TH.argb('hud_label'), 1)
            local lw = renderGetFontDrawTextLength(font, label)
            if not okp then
                renderFontDrawText(font, '?', ax + lw, ay, 0xFFAAAAAA, 1)
            elseif paused then
                renderFontDrawText(font, 'ДА', ax + lw, ay, 0xFFFF4444, 1)
            else
                renderFontDrawText(font, 'НЕТ', ax + lw, ay, 0xFF3CAA3C, 1)
            end
        end

        if cfd ~= nil then
            if mainIni.config.autofind then
                if (os.clock() - time_find >= 4) and (cfd ~= nil) then
                    sampSendChat('/find '..cfd)
                    time_find = os.clock()
                end
            end

            if not sampIsPlayerConnected(cfd) then
                cfd = nil
                --sampAddChatMessage('[ Мысли ]: Преследование прекращено.', 0xCCCCCC)
            end
        end
    end
end

function getAmmoInClip()
	local struct = getCharPointer(PLAYER_PED)
	local prisv = struct + 0x0718
	local prisv = memory.getint8(prisv, false)
	local prisv = prisv * 0x1C
	local prisv2 = struct + 0x5A0
	local prisv2 = prisv2 + prisv
	local prisv2 = prisv2 + 0x8
	local ammo = memory.getint32(prisv2, false)
	return ammo
end

function emul_rpc(hook, parameters)
    local bs_io = require 'samp.events.bitstream_io'
    local handler = require 'samp.events.handlers'
    local extra_types = require 'samp.events.extra_types'
    local hooks = {
        ['onInitGame'] = { 139 },
        ['onPlayerJoin'] = { 'int16', 'int32', 'bool8', 'string8', 137 },
        ['onPlayerQuit'] = { 'int16', 'int8', 138 },
        ['onRequestClassResponse'] = { 'bool8', 'int8', 'int32', 'int8', 'vector3d', 'float', 'Int32Array3', 'Int32Array3', 128 },
        ['onRequestSpawnResponse'] = { 'bool8', 129 },
        ['onSetPlayerName'] = { 'int16', 'string8', 'bool8', 11 },
        ['onSetPlayerPos'] = { 'vector3d', 12 },
        ['onSetPlayerPosFindZ'] = { 'vector3d', 13 },
        ['onSetPlayerHealth'] = { 'float', 14 },
        ['onTogglePlayerControllable'] = { 'bool8', 15 },
        ['onPlaySound'] = { 'int32', 'vector3d', 16 },
        ['onSetWorldBounds'] = { 'float', 'float', 'float', 'float', 17 },
        ['onGivePlayerMoney'] = { 'int32', 18 },
        ['onSetPlayerFacingAngle'] = { 'float', 19 },
        ['onGivePlayerWeapon'] = { 'int32', 'int32', 22 },
        ['onSetPlayerTime'] = { 'int8', 'int8', 29 },
        ['onSetToggleClock'] = { 'bool8', 30 },
        ['onPlayerStreamIn'] = { 'int16', 'int8', 'int32', 'vector3d', 'float', 'int32', 'int8', 32 },
        ['onSetShopName'] = { 'string256', 33 },
        ['onSetPlayerSkillLevel'] = { 'int16', 'int32', 'int16', 34 },
        ['onSetPlayerDrunk'] = { 'int32', 35 },
        ['onCreate3DText'] = { 'int16', 'int32', 'vector3d', 'float', 'bool8', 'int16', 'int16', 'encodedString4096', 36 },
        ['onSetRaceCheckpoint'] = { 'int8', 'vector3d', 'vector3d', 'float', 38 },
        ['onPlayAudioStream'] = { 'string8', 'vector3d', 'float', 'bool8', 41 },
        ['onRemoveBuilding'] = { 'int32', 'vector3d', 'float', 43 },
        ['onCreateObject'] = { 44 },
        ['onSetObjectPosition'] = { 'int16', 'vector3d', 45 },
        ['onSetObjectRotation'] = { 'int16', 'vector3d', 46 },
        ['onDestroyObject'] = { 'int16', 47 },
        ['onPlayerDeathNotification'] = { 'int16', 'int16', 'int8', 55 },
        ['onSetMapIcon'] = { 'int8', 'vector3d', 'int8', 'int32', 'int8', 56 },
        ['onRemoveVehicleComponent'] = { 'int16', 'int16', 57 },
        ['onRemove3DTextLabel'] = { 'int16', 58 },
        ['onPlayerChatBubble'] = { 'int16', 'int32', 'float', 'int32', 'string8', 59 },
        ['onUpdateGlobalTimer'] = { 'int32', 60 },
        ['onShowDialog'] = { 'int16', 'int8', 'string8', 'string8', 'string8', 'encodedString4096', 61 },
        ['onDestroyPickup'] = { 'int32', 63 },
        ['onLinkVehicleToInterior'] = { 'int16', 'int8', 65 },
        ['onSetPlayerArmour'] = { 'float', 66 },
        ['onSetPlayerArmedWeapon'] = { 'int32', 67 },
        ['onSetSpawnInfo'] = { 'int8', 'int32', 'int8', 'vector3d', 'float', 'Int32Array3', 'Int32Array3', 68 },
        ['onSetPlayerTeam'] = { 'int16', 'int8', 69 },
        ['onPutPlayerInVehicle'] = { 'int16', 'int8', 70 },
        ['onSetPlayerColor'] = { 'int16', 'int32', 72 },
        ['onDisplayGameText'] = { 'int32', 'int32', 'string32', 73 },
        ['onAttachObjectToPlayer'] = { 'int16', 'int16', 'vector3d', 'vector3d', 75 },
        ['onInitMenu'] = { 76 },
        ['onShowMenu'] = { 'int8', 77 },
        ['onHideMenu'] = { 'int8', 78 },
        ['onCreateExplosion'] = { 'vector3d', 'int32', 'float', 79 },
        ['onShowPlayerNameTag'] = { 'int16', 'bool8', 80 },
        ['onAttachCameraToObject'] = { 'int16', 81 },
        ['onInterpolateCamera'] = { 'bool', 'vector3d', 'vector3d', 'int32', 'int8', 82 },
        ['onGangZoneStopFlash'] = { 'int16', 85 },
        ['onApplyPlayerAnimation'] = { 'int16', 'string8', 'string8', 'bool', 'bool', 'bool', 'bool', 'int32', 86 },
        ['onClearPlayerAnimation'] = { 'int16', 87 },
        ['onSetPlayerSpecialAction'] = { 'int8', 88 },
        ['onSetPlayerFightingStyle'] = { 'int16', 'int8', 89 },
        ['onSetPlayerVelocity'] = { 'vector3d', 90 },
        ['onSetVehicleVelocity'] = { 'bool8', 'vector3d', 91 },
        ['onServerMessage'] = { 'int32', 'string32', 93 },
        ['onSetWorldTime'] = { 'int8', 94 },
        ['onCreatePickup'] = { 'int32', 'int32', 'int32', 'vector3d', 95 },
        ['onMoveObject'] = { 'int16', 'vector3d', 'vector3d', 'float', 'vector3d', 99 },
        ['onEnableStuntBonus'] = { 'bool', 104 },
        ['onTextDrawSetString'] = { 'int16', 'string16', 105 },
        ['onSetCheckpoint'] = { 'vector3d', 'float', 107 },
        ['onCreateGangZone'] = { 'int16', 'vector2d', 'vector2d', 'int32', 108 },
        ['onPlayCrimeReport'] = { 'int16', 'int32', 'int32', 'int32', 'int32', 'vector3d', 112 },
        ['onGangZoneDestroy'] = { 'int16', 120 },
        ['onGangZoneFlash'] = { 'int16', 'int32', 121 },
        ['onStopObject'] = { 'int16', 122 },
        ['onSetVehicleNumberPlate'] = { 'int16', 'string8', 123 },
        ['onTogglePlayerSpectating'] = { 'bool32', 124 },
        ['onSpectatePlayer'] = { 'int16', 'int8', 126 },
        ['onSpectateVehicle'] = { 'int16', 'int8', 127 },
        ['onShowTextDraw'] = { 134 },
        ['onSetPlayerWantedLevel'] = { 'int8', 133 },
        ['onTextDrawHide'] = { 'int16', 135 },
        ['onRemoveMapIcon'] = { 'int8', 144 },
        ['onSetWeaponAmmo'] = { 'int8', 'int16', 145 },
        ['onSetGravity'] = { 'float', 146 },
        ['onSetVehicleHealth'] = { 'int16', 'float', 147 },
        ['onAttachTrailerToVehicle'] = { 'int16', 'int16', 148 },
        ['onDetachTrailerFromVehicle'] = { 'int16', 149 },
        ['onSetWeather'] = { 'int8', 152 },
        ['onSetPlayerSkin'] = { 'int32', 'int32', 153 },
        ['onSetInterior'] = { 'int8', 156 },
        ['onSetCameraPosition'] = { 'vector3d', 157 },
        ['onSetCameraLookAt'] = { 'vector3d', 'int8', 158 },
        ['onSetVehiclePosition'] = { 'int16', 'vector3d', 159 },
        ['onSetVehicleAngle'] = { 'int16', 'float', 160 },
        ['onSetVehicleParams'] = { 'int16', 'int16', 'bool8', 161 },
        ['onChatMessage'] = { 'int16', 'string8', 101 },
        ['onConnectionRejected'] = { 'int8', 130 },
        ['onPlayerStreamOut'] = { 'int16', 163 },
        ['onVehicleStreamIn'] = { 164 },
        ['onVehicleStreamOut'] = { 'int16', 165 },
        ['onPlayerDeath'] = { 'int16', 166 },
        ['onPlayerEnterVehicle'] = { 'int16', 'int16', 'bool8', 26 },
        ['onUpdateScoresAndPings'] = { 'PlayerScorePingMap', 155 },
        ['onSetObjectMaterial'] = { 84 },
        ['onSetObjectMaterialText'] = { 84 },
        ['onSetVehicleParamsEx'] = { 'int16', 'int8', 'int8', 'int8', 'int8', 'int8', 'int8', 'int8', 'int8', 'int8', 'int8', 'int8', 'int8', 'int8', 'int8', 'int8', 'int8', 24 },
        ['onSetPlayerAttachedObject'] = { 'int16', 'int32', 'bool', 'int32', 'int32', 'vector3d', 'vector3d', 'vector3d', 'int32', 'int32', 113 }
    }

    local handler_hook = {
        ['onInitGame'] = true,
        ['onCreateObject'] = true,
        ['onInitMenu'] = true,
        ['onShowTextDraw'] = true,
        ['onVehicleStreamIn'] = true,
        ['onSetObjectMaterial'] = true,
        ['onSetObjectMaterialText'] = true
    }
    local extra = {
        ['PlayerScorePingMap'] = true,
        ['Int32Array3'] = true
    }
    local hook_table = hooks[hook]
    if hook_table then
        local bs = raknetNewBitStream()
        if not handler_hook[hook] then
            local max = #hook_table-1
            if max > 0 then
                for i = 1, max do
                    local p = hook_table[i]
                    if extra[p] then extra_types[p]['write'](bs, parameters[i])
                    else bs_io[p]['write'](bs, parameters[i]) end
                end
            end
        else
            if hook == 'onInitGame' then handler.on_init_game_writer(bs, parameters)
            elseif hook == 'onCreateObject' then handler.on_create_object_writer(bs, parameters)
            elseif hook == 'onInitMenu' then handler.on_init_menu_writer(bs, parameters)
            elseif hook == 'onShowTextDraw' then handler.on_show_textdraw_writer(bs, parameters)
            elseif hook == 'onVehicleStreamIn' then handler.on_vehicle_stream_in_writer(bs, parameters)
            elseif hook == 'onSetObjectMaterial' then handler.on_set_object_material_writer(bs, parameters, 1)
            elseif hook == 'onSetObjectMaterialText' then handler.on_set_object_material_writer(bs, parameters, 2) end
        end
        raknetEmulRpcReceiveBitStream(hook_table[#hook_table], bs)
        raknetDeleteBitStream(bs)
    end
end

function setpoint(sum)
	if sum then
		sum = tostring(sum):reverse()
		array = {}
		for i in sum:gmatch(".") do
			table.insert(array, i)
		end
		sum = ""
		for k, _ in pairs(array) do
			if math.fmod(k, 4) == 0 then
				table.insert(array, k, ".")
			end
		end
		for _, v in pairs(array) do
			sum = sum .. v
		end
		return sum:reverse()
	else
		return "Error"
	end
end

function changeName(name, mask)
    local id = sampGetPlayerIdByNickname(name)
    emul_rpc("onSetPlayerName", {sampGetPlayerIdByNickname(name), mask, true})
end

function onWindowMessage(msg, wparam, lparam)
    if ICA_NK and ICA_NK.editing then
        if ScriptMainMenu[0] and MenuListID == 7 then
            if ICA_NK.winMsg(msg, wparam, lparam) then consumeWindowMessage(true, false) return end
        else
            ICA_NK.editing = nil
        end
    end
    if msg == 0x100 or msg == 0x104 then
    	if bit.band(lparam, 0x40000000) == 0 then
            if ICA_CL.show[0] and wparam == 27 then
                consumeWindowMessage(true, false)
                ICA_CL.close()
            end
            if ICA_CT.show[0] and wparam == 27 then
                consumeWindowMessage(true, false)
                ICA_CT.respond(nil)
            end
            if ScriptMainMenu[0] and not sampIsDialogActive() and wparam == 27 then
                consumeWindowMessage(true, false)
                ScriptMainMenu[0] = false
                lockPlayerControl(false)
                inicfg.save(mainIni, config_path)
            end
			if setting_bind ~= nil then
                consumeWindowMessage(true, false)
				if wparam == 8 or wparam == 13 then
					if wparam == 8 then
						nkeys_bind = {}
					end
					if wparam == 13 then
						macrosses_list[setting_bind] = nkeys_bind
                        nkeys_bind = {}
						setting_bind = nil
						lockPlayerControl(false)
                        saveMacrosses()
                        if ICA_UI.reopenTab then ICA_UI.openTab(ICA_UI.reopenTab) ICA_UI.reopenTab = nil end
					end
				else
					if #nkeys_bind < 3 then
						local state = true
						for k, v in pairs(nkeys_bind) do
							if v == wparam then
								state = false
							end
						end
						if state then table.insert(nkeys_bind, wparam) end
					end
				end
			end
		end
	end
end

function sampev.onShowPlayerNameTag(playerid, state)
    if playerid == select(2, sampGetPlayerIdByCharHandle(PLAYER_PED)) then mainIni.temp.nametag = state end
end

function sampev.onSetPlayerDrunk()
    return false -- бесконечная бодрость
end

function ICA_scanLog(line)
    local f = io.open(getWorkingDirectory()..'/ICA_hudscan.txt', 'a')
    if f then f:write(line..'\n') f:close() end
end

function sampev.onShowTextDraw(id, data)
    if ICA_scan_until and os.clock() < ICA_scan_until then
        pcall(ICA_scanLog, string.format('Show id=%d x=%.2f y=%.2f model=%s text=%s', id, data.position.x, data.position.y, tostring(data.modelId), tostring(data.text)))
    end
    --[[print("ID: "..id)
    for k,v in pairs(data) do
        if type(v) == "table" then
            for s,t in pairs(v) do
                print(k..": "..s, t)
            end
        else
            print(k,v)
        end
    end]]
    if id <= 4 and id >= 6 then return false end -- скрытие текстдрава сообщения рядом с лого
    do -- спидометр Pepeland RP: топливо, HP и скорость определяются по позиции текстдрава
        local px, py = data.position.x, data.position.y
        local function near(a, b) return math.abs(px - a) < 0.6 and math.abs(py - b) < 0.6 end
        local num = tostring(data.text):match('^%s*(%d+)%s*$')
        local handled
        if num and near(286, 412.69) then car.fuel = num fuelTD = id handled = true
        elseif num and near(354, 412.69) then car.health = num hpTD = id handled = true
        elseif num and near(320, 398.99) then car.speed = num speedTD = id car.speed_t = os.clock() handled = true
        elseif near(351, 409.29) or near(289, 409.29) or near(350, 408.29) or near(290, 408.29) or (data.modelId == 1650 and near(180.25, 405.29)) then handled = true
        end
        if handled and mainIni.config.s_speed and not mainIni.config.hud_off then return false end
    end
    local textdraws_table = {
        data.modelId == 1650 and tostring(data.position.x):find('133%.34794616699') and tostring(data.position.y):find('404%.06661987305'), -- иконка канистры
        tostring(data.position.x):find('143%.29100036621') and tostring(data.position.y):find('413%.05926513672'), -- счетчик бензина
        tostring(data.position.x):find('160%.96775817871') and tostring(data.position.y):find('413%.05926513672'), -- счетчик HP
        tostring(data.position.x):find('158%.12118530273') and tostring(data.position.y):find('384%.15548706055'), -- счетчик KM/H
        data.text == "KM/H", -- надпись KM/H
        data.modelId == 19804 and tostring(data.position.x):find('199%.43836975098') and tostring(data.position.y):find('404%.59994506836'), -- иконка замка
        tostring(data.position.x):find('158%.30000305176') and tostring(data.position.y):find('410%.23327636719'), -- юзлесс полоса 1
        tostring(data.position.x):find('150%.30000305176') and tostring(data.position.y):find('421%.43322753906'), -- юзлесс полоса 2
        tostring(data.position.x):find('157%.30000305176') and tostring(data.position.y):find('409%.23327636719'), -- юзлесс полоса 3
        tostring(data.position.x):find('149%.30000305176') and tostring(data.position.y):find('422%.43322753906'), -- юзлесс полоса 4
        tostring(data.position.x):find('155%.30000305176') and tostring(data.position.y):find('401%.43322753906'), -- юзлесс полоса 5
        data.position.x == 280 and data.position.y == 420 and data.modelId == 2709, -- подсказка клавиши для двигателя 1
        tostring(data.position.x):find('361%.6875') and tostring(data.position.y):find('421.11080932617'), -- подсказка клавиши для двигателя 2
        data.text:find("2_/_ALT"), -- подсказка клавиши для двигателя 3
        tostring(data.position.x):find('356%.9375') and tostring(data.position.y):find('423%.72216796875'), -- подсказка клавиши для двигателя 4
    }

    for k,v in pairs(textdraws_table) do
        if v then
            if k == 2 then car.fuel = data.text:match('(%d+)') fuelTD = id
            elseif k == 3 then car.health = data.text:match('(%d+)') hpTD = id
            elseif k == 4 then car.speed = data.text:match('(%d+)') speedTD = id
            elseif k == 5 then engineID = id car.engine = true
            elseif k == 6 then lockID = id car.lock = true
            end

            if mainIni.config.s_speed and not mainIni.config.hud_off then
                return false
            end
        end
    end
end

function sampev.onTextDrawHide(id)
    if id == engineID then car.engine = false end
    if id == lockID then car.lock = false end
    if id == speedTD then car.speed_t = nil end
end

function sampev.onTextDrawSetString(id, text)
    if ICA_scan_until and os.clock() < ICA_scan_until then ICA_scanLog(string.format('SetString id=%d text=%s', id, tostring(text))) end
    local num = tostring(text):match('(%d+)')
    if id == fuelTD then car.fuel = num
    elseif id == hpTD then car.health = num
    elseif id == speedTD then car.speed = num car.speed_t = os.clock() end
end

function saveMacrosses()
    local m_string
    for k, v in pairs(macrosses_list) do
        for kt, vt in pairs(macrosses_list[k]) do
            if macrosses_list[k][kt + 1] ~= nil then 
                m_string = (m_string == nil and vt..' + ' or m_string..vt..' + ')
            else
                m_string = (m_string == nil and vt or m_string..vt)
            end
        end
        mainIni['macrosses'][k] = m_string
        if m_string == nil then mainIni['macrosses'][k] = "" end
        m_string = nil
    end
    inicfg.save(mainIni, config_path)
end

function onScriptTerminate(script, quit)
    if script == thisScript() then
        io.open(anonymizer_path, 'w'):close()
        local f = io.open(anonymizer_path, 'r+')
        for k, v in pairs(anonymizer_names) do f:write((anonymizer_names[k + 1] ~= nil and u8(v)..'\n' or u8(v))) end
        f:close()
        saveMacrosses()
        for k, v in pairs(weapons_list) do
            mainIni.weapons[k] = v
        end
        lockPlayerControl(false)
        displayHud(true)
        inicfg.save(mainIni, config_path)
    end
end