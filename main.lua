

-- 工具函数，用于序列化和反序列化Lua table
function serialize(val) if type(val) == "string" then return "'" .. val .. "'" end; if type(val) == "number" or type(val) == "boolean" then return tostring(val) end; if type(val) == "table" then local s = "{"; for k, v in pairs(val) do s = s .. "[" .. serialize(k) .. "]=" .. serialize(v) .. "," end; return s .. "}" end; return "nil" end

-- 调色板 (RGB, 0-255)
colors = { background = {20, 20, 30}, prism = {230, 230, 230}, orb = {255, 80, 120}, brick_hp1 = {60, 180, 220}, brick_hp2 = {250, 200, 80}, brick_mover = {180, 120, 255}, text = {255, 255, 255}, ui_bg = {40, 40, 60, 200}, ui_border = {100, 100, 120}, safety_net = {60, 180, 220, 150} }

-- 关卡蓝图


function isPointInRect(x, y, rect) return x > rect.x and x < rect.x + rect.w and y > rect.y and y < rect.y + rect.h end
function CheckCollision(a, b) return a.x < b.x + b.width and a.x + a.width > b.x and a.y < b.y + b.height and a.y + a.height > b.y end

function generateBricks(blueprint)
    bricks = {}; if not blueprint then return end; local brickSize = 24; local padding = 4; local blueprintHeight = #blueprint; local blueprintWidth = #blueprint[1]; local totalPatternWidth = blueprintWidth * (brickSize + padding) - padding; local offsetX = (love.graphics.getWidth() - totalPatternWidth) / 2; local offsetY = 70
    for i = 1, blueprintHeight do for j = 1, blueprintWidth do local char = blueprint[i]:sub(j, j)
        if char ~= " " then
            local brick = { x = offsetX + (j - 1) * (brickSize + padding), y = offsetY + (i - 1) * (brickSize + padding), width = brickSize, height = brickSize, active = true, type = 'normal' }
            if char == 'm' then brick.hp = 1; brick.type = 'mover'; brick.initial_x = brick.x; brick.move_speed = 60; brick.move_range = 90; brick.move_direction = 1; elseif char == 'X' then brick.hp = 1; brick.special = 'explosive'; elseif tonumber(char) then brick.hp = tonumber(char); brick.max_hp = tonumber(char); else brick.hp = 1; end
            table.insert(bricks, brick)
        end
    end end
end

function generateProceduralBlueprint(level)
    local quad_width = 5
    local quad_height = 4
    local blueprint_width = quad_width * 2
    local blueprint_height = quad_height * 2

    -- 根据关卡等级决定砖块密度，难度越高越密集
    local density = math.min(0.3 + level * 0.05, 0.8)

    local quadrant = {}
    for y = 1, quad_height do
        quadrant[y] = {}
        for x = 1, quad_width do
            if math.random() < density then
                -- 根据概率决定砖块类型
                local r = math.random()
                if r < 0.05 then -- 5% 几率爆裂砖
                    quadrant[y][x] = 'X'
                elseif r < 0.15 then -- 10% 几率移动砖
                    quadrant[y][x] = 'm'
                else -- 85% 几率普通砖
                    quadrant[y][x] = '1'
                end
            else
                quadrant[y][x] = ' '
            end
        end
    end

    local blueprint = {}
    -- 通过镜像填充完整蓝图
    for y = 1, quad_height do
        local row = ""
        for x = 1, quad_width do
            row = row .. quadrant[y][x]
        end
        local mirrored_row = string.reverse(row)
        blueprint[y] = row .. mirrored_row
    end

    for y = 1, quad_height do
        blueprint[blueprint_height - y + 1] = blueprint[y]
    end

    return blueprint
end

function savePlayerData() love.filesystem.write("player.dat", serialize(playerData)) end
function loadPlayerData()
    local success, data = pcall(love.filesystem.read, "player.dat"); if success and data then local func, err = load("return " .. data); if func then playerData = func() else playerData = nil end end
    if not playerData then playerData = { light_memory = 0, base_lives_bonus = 0, prism_width_bonus = 0 } end
    playerData.base_lives_bonus = playerData.base_lives_bonus or 0; playerData.prism_width_bonus = playerData.prism_width_bonus or 0
end

function love.load()
    love.filesystem.setIdentity("Solfract"); math.randomseed(os.time()); 
    local fontPath = "assets/fonts/zpix.ttf"
    titleFont = love.graphics.newFont(fontPath, 72); largeFont = love.graphics.newFont(fontPath, 40); mediumFont = love.graphics.newFont(fontPath, 22); smallFont = love.graphics.newFont(fontPath, 14)
    powers = { {name = "光棱加长", desc = "光棱宽度增加20%", effect = function() prism.width = prism.width * 1.2 end}, {name = "光球加速", desc = "光球速度增加15%", effect = function() orb.speed = orb.speed * 1.15 end}, {name = "额外生命", desc = "获得一条额外生命", effect = function() player_lives = player_lives + 1 end}, {name = "光棱加速", desc = "光棱移动速度增加25%", effect = function() prism.speed = prism.speed * 1.25 end}, {name = "穿透光球", desc = "光球可穿透1个砖块", effect = function() orb.penetration = (orb.penetration or 0) + 1 end}, {name = "安全网", desc = "在底部生成一个救急平台", effect = function() safety_net.active = true end}, {name = "爆炸光球", desc = "光球击中砖块时产生溅射伤害", effect = function() orb.is_explosive = true end}, {name = "分裂光球", desc = "击中砖块时30%几率分裂出一个光球", effect = function() orb.can_split = true end} }; powerUpChoices = {}; particleSystems = {}
    local s; s, sfx_bounce = pcall(love.audio.newSource, "assets/music/pingpongbat.ogg", "static"); if not s then print("Warning: bounce.ogg not found") end; s, sfx_break = pcall(love.audio.newSource, "assets/music/pingpongboard.ogg", "static"); if not s then print("Warning: break.ogg not found") end; s, bgm = pcall(love.audio.newSource, "assets/bgm/ctr_ingame.mp3", "stream"); if s then bgm:setLooping(true); bgm:setVolume(0.5); else print("Warning: BGM not found") end
    s, backgroundShader = pcall(love.graphics.newShader, "assets/shaders/background.fs"); if not s then print("Warning: Shader not found") end
    loadPlayerData(); gameState = "start"
end

function startGame()
    gameState = "playing"; player_lives = 3 + playerData.base_lives_bonus; current_level = 1
    prism = { width = 120 + playerData.prism_width_bonus, height = 20, speed = 500 }; prism.x = (love.graphics.getWidth() - prism.width) / 2; prism.y = love.graphics.getHeight() - 50
    orb = { radius = 10, penetration = 0, is_explosive = false, trail = {}, can_split = false }; extra_orbs = {}; particleSystems = {}; shockwaves = {}; safety_net = { active = false, y = love.graphics.getHeight() - 5, height = 5 }
    local p_img_data = love.image.newImageData(8, 8); p_img_data:mapPixel(function(x, y, r, g, b, a) return 255, 255, 255, 255 end); particleImage = love.graphics.newImage(p_img_data)
    if bgm and not bgm:isPlaying() then bgm:play() end
    local blueprint = generateProceduralBlueprint(current_level)
    generateBricks(blueprint); resetBall()
end

function createShockwave(x, y)
    local shockwave = {
        x = x,
        y = y,
        radius = 0,
        max_radius = 80, -- 冲击波最大半径
        lifetime = 0,
        max_lifetime = 0.4, -- 冲击波持续时间（秒）
        line_width = 10,
        color = {250, 200, 80} -- 黄色
    }
    table.insert(shockwaves, shockwave)
end

function resetBall() orb.x = prism.x + prism.width / 2; orb.y = prism.y - orb.radius; orb.speed = 450; orb.dx = (math.random(2) == 1 and 1 or -1); orb.dy = -1; orb.trail = {}; extra_orbs = {} end
function generatePowerUpChoices() powerUpChoices = {}; local tempPowers = {}; for _, p in ipairs(powers) do table.insert(tempPowers, p) end; for i = 1, 3 do if #tempPowers > 0 then local index = math.random(#tempPowers); table.insert(powerUpChoices, tempPowers[index]); table.remove(tempPowers, index) end end end
function createBrickParticles(x, y, color) local ps = love.graphics.newParticleSystem(particleImage, 30); ps:setParticleLifetime(0.4, 0.8); ps:setEmissionRate(100); ps:setSizeVariation(1); ps:setLinearAcceleration(-200, -200, 200, 200); ps:setColors(color[1], color[2], color[3], 255, color[1], color[2], color[3], 0); ps:emit(30); table.insert(particleSystems, {ps = ps, x = x, y = y, lifetime = 1.0}) end

function createExplosionParticles(x, y)
    local ps = love.graphics.newParticleSystem(particleImage, 100) -- 更多粒子
    ps:setParticleLifetime(0.6, 1.2) -- 更长生命周期
    ps:setEmissionRate(200)
    ps:setSizeVariation(1)
    ps:setLinearAcceleration(-350, -350, 350, 350) -- 更快速度
    local c = colors.brick_hp2 -- 爆炸的颜色（黄色）
    ps:setColors(c[1], c[2], c[3], 255, c[1], c[2], c[3], 0)
    ps:emit(100)
    table.insert(particleSystems, {ps = ps, x = x, y = y, lifetime = 1.5})
end

-- Juicy效果: 屏幕震动
local shake_duration = 0
local shake_intensity = 0
local shake_initial_duration = 0
local shake_offset = {x = 0, y = 0}
local shockwaves = {}
local particleSystems = {}
function triggerShake(intensity, duration)
    shake_intensity = intensity
    shake_duration = duration
    shake_initial_duration = duration
end

function love.update(dt)
    -- 更新屏幕震动
    if shake_duration > 0 then
        shake_duration = shake_duration - dt
        if shake_duration <= 0 then
            shake_offset.x = 0
            shake_offset.y = 0
        else
            -- 随时间线性衰减强度
            local current_intensity = shake_intensity * (shake_duration / shake_initial_duration)
            shake_offset.x = math.random(-current_intensity, current_intensity)
            shake_offset.y = math.random(-current_intensity, current_intensity)
        end
    end

    -- 更新冲击波
    for i = #shockwaves, 1, -1 do
        local sw = shockwaves[i]
        sw.lifetime = sw.lifetime + dt
        if sw.lifetime >= sw.max_lifetime then
            table.remove(shockwaves, i)
        end
    end

    for i = #particleSystems, 1, -1 do local ps_entry = particleSystems[i]; ps_entry.ps:update(dt); ps_entry.lifetime = ps_entry.lifetime - dt; if ps_entry.lifetime < 0 then table.remove(particleSystems, i) end end
    if gameState == "playing" then
        for _, brick in ipairs(bricks) do if brick.active and brick.type == 'mover' then brick.x = brick.x + brick.move_speed * brick.move_direction * dt; if brick.x > brick.initial_x + brick.move_range or brick.x < brick.initial_x - brick.move_range then brick.move_direction = brick.move_direction * -1 end end end
        if love.keyboard.isDown('a', 'left') then prism.x = prism.x - prism.speed * dt end; if love.keyboard.isDown('d', 'right') then prism.x = prism.x + prism.speed * dt end

        -- 响应鼠标/触摸拖拽
        if love.mouse.isDown(1) then
            local mouse_x = love.mouse.getX()
            prism.x = mouse_x - prism.width / 2
        end

        if prism.x < 0 then prism.x = 0 end; if prism.x + prism.width > love.graphics.getWidth() then prism.x = love.graphics.getWidth() - prism.width end

        local function updateAndCheckOrb(o, is_main_orb)
            o.x = o.x + o.speed * o.dx * dt; o.y = o.y + o.speed * o.dy * dt
            table.insert(o.trail, {x = o.x, y = o.y}); if #o.trail > 20 then table.remove(o.trail, 1) end
            if (o.x - o.radius < 0 and o.dx < 0) or (o.x + o.radius > love.graphics.getWidth() and o.dx > 0) then o.dx = -o.dx; if sfx_bounce then sfx_bounce:play() end end
            if (o.y - o.radius < 0 and o.dy < 0) then o.dy = -o.dy; if sfx_bounce then sfx_bounce:play() end end
            if o.y - o.radius > love.graphics.getHeight() then
                if is_main_orb then
                    if safety_net.active then o.y = safety_net.y - o.radius; o.dy = -o.dy; safety_net.active = false; if sfx_bounce then sfx_bounce:play() end
                    else player_lives = player_lives - 1; if player_lives == 0 then playerData.light_memory = playerData.light_memory + (current_level - 1) * 10; savePlayerData(); gameState = "gameover" else resetBall() end end
                else return true end
            end
            local orb_rect = {x = o.x - o.radius, y = o.y - o.radius, width = o.radius * 2, height = o.radius * 2}; if CheckCollision(orb_rect, prism) and o.dy > 0 then o.y = prism.y - o.radius; local p_center = prism.x + prism.width / 2; local diff = o.x - p_center; local norm_diff = diff / (prism.width / 2); o.dx = norm_diff * 1.5; o.dy = -1; local len = math.sqrt(o.dx^2 + o.dy^2); o.dx = o.dx / len; o.dy = o.dy / len; if sfx_bounce then sfx_bounce:play() end end
            for _, brick in ipairs(bricks) do if brick.active and CheckCollision(orb_rect, brick) then
                if o.penetration and o.penetration > 0 then o.penetration = o.penetration - 1 else o.dy = -o.dy end
                if sfx_bounce then sfx_bounce:play() end
                if o.is_explosive then for _, other_brick in ipairs(bricks) do if other_brick.active and other_brick ~= brick then local dist = math.sqrt((brick.x-other_brick.x)^2 + (brick.y-other_brick.y)^2); if dist < 50 then other_brick.hp = other_brick.hp - 1 end end end end
                if is_main_orb and orb.can_split and math.random() < 0.3 then local new_orb = { x = o.x, y = o.y, radius = o.radius, speed = o.speed, dx = -o.dx, dy = o.dy, trail = {}, penetration = o.penetration, is_explosive = o.is_explosive, can_split = false }; table.insert(extra_orbs, new_orb) end
                brick.hp = brick.hp - 1
            end end
            return false
        end

        updateAndCheckOrb(orb, true)
        for i = #extra_orbs, 1, -1 do
            local o = extra_orbs[i]
            if updateAndCheckOrb(o, false) then table.remove(extra_orbs, i) end
        end

        local allBricksCleared = true
        for i, brick in ipairs(bricks) do if brick.active then allBricksCleared = false; if brick.hp <= 0 then brick.active = false; local c = (brick.type == 'mover' and colors.brick_mover or (brick.max_hp == 1 and colors.brick_hp1 or colors.brick_hp2)); createBrickParticles(brick.x + brick.width / 2, brick.y + brick.height / 2, c); triggerShake(4, 0.15); 
                if brick.special == 'explosive' then
                    createShockwave(brick.x + brick.width/2, brick.y + brick.height/2)
                    createExplosionParticles(brick.x + brick.width/2, brick.y + brick.height/2)
                    local explosion_radius = 60
                    for _, other_brick in ipairs(bricks) do
                        if other_brick.active and other_brick ~= brick then
                            local dist_x = (brick.x + brick.width/2) - (other_brick.x + other_brick.width/2)
                            local dist_y = (brick.y + brick.height/2) - (other_brick.y + other_brick.height/2)
                            if math.sqrt(dist_x^2 + dist_y^2) < explosion_radius then
                                other_brick.hp = 0
                            end
                        end
                    end
                end
                if sfx_break then sfx_break:play() end end end end
        if allBricksCleared then generatePowerUpChoices(); gameState = "levelup" end
    elseif (gameState == "win" or gameState == "gameover") and love.keyboard.isDown('r') then gameState = "start" end
end

function love.draw()
    -- 1. 绘制背景 (不受震动影响)
    if backgroundShader then backgroundShader:send("time", love.timer.getTime()); love.graphics.setShader(backgroundShader); love.graphics.rectangle("fill", 0, 0, love.graphics.getWidth(), love.graphics.getHeight()); love.graphics.setShader() else love.graphics.clear(colors.background[1]/255, colors.background[2]/255, colors.background[3]/255, 1) end

    -- 2. 开始应用震动效果
    love.graphics.push()
    love.graphics.translate(shake_offset.x, shake_offset.y)

    -- 3. 绘制所有受震动影响的游戏世界元素
    if gameState == "playing" or gameState == "levelup" then
        if safety_net.active then local c = colors.safety_net; love.graphics.setColor(c[1]/255, c[2]/255, c[3]/255, c[4]/255); love.graphics.rectangle("fill", 0, safety_net.y, love.graphics.getWidth(), safety_net.height) end
        for i, brick in ipairs(bricks) do if brick.active then local c; if brick.type == 'mover' then c = colors.brick_mover else c = (brick.hp == 2 and colors.brick_hp2 or colors.brick_hp1) end; love.graphics.setColor(c[1]/255, c[2]/255, c[3]/255); love.graphics.rectangle("fill", brick.x, brick.y, brick.width, brick.height) end end
        love.graphics.setColor(colors.prism[1]/255, colors.prism[2]/255, colors.prism[3]/255); love.graphics.rectangle("fill", prism.x, prism.y, prism.width, prism.height)
        for i, p in ipairs(orb.trail) do local alpha = (i / #orb.trail) * 0.6; love.graphics.setColor(colors.orb[1]/255, colors.orb[2]/255, colors.orb[3]/255, alpha); love.graphics.circle("fill", p.x, p.y, orb.radius * (i / #orb.trail)) end
        love.graphics.setColor(colors.orb[1]/255, colors.orb[2]/255, colors.orb[3]/255); love.graphics.circle("fill", orb.x, orb.y, orb.radius)
        for _, o in ipairs(extra_orbs) do
            for i, p in ipairs(o.trail) do local alpha = (i / #o.trail) * 0.6; love.graphics.setColor(colors.orb[1]/255, colors.orb[2]/255, colors.orb[3]/255, alpha); love.graphics.circle("fill", p.x, p.y, o.radius * (i / #o.trail)) end
            love.graphics.setColor(colors.orb[1]/255, colors.orb[2]/255, colors.orb[3]/255); love.graphics.circle("fill", o.x, o.y, o.radius)
        end
        love.graphics.setColor(1, 1, 1); for i, ps_entry in ipairs(particleSystems) do love.graphics.draw(ps_entry.ps, ps_entry.x, ps_entry.y) end

        -- 绘制冲击波
        for _, sw in ipairs(shockwaves) do
            local progress = sw.lifetime / sw.max_lifetime
            local current_alpha = 1 - progress
            local current_radius = sw.max_radius * progress
            local current_line_width = sw.line_width * (1 - progress)
            
            if current_line_width > 0 then
                love.graphics.setColor(sw.color[1]/255, sw.color[2]/255, sw.color[3]/255, current_alpha)
                love.graphics.setLineWidth(current_line_width)
                love.graphics.circle('line', sw.x, sw.y, current_radius)
            end
        end
        -- 重置线宽和颜色
        love.graphics.setLineWidth(1)
        love.graphics.setColor(1, 1, 1, 1)
    end

    -- 4. 结束震动效果
    love.graphics.pop()

    -- 5. 绘制所有不受震动影响的UI元素
    if gameState == "start" then
        love.graphics.setFont(titleFont); love.graphics.setColor(colors.text[1]/255, colors.text[2]/255, colors.text[3]/255); love.graphics.printf("SOLFRACT", 0, 100, love.graphics.getWidth(), "center")
        love.graphics.setFont(mediumFont); love.graphics.printf("Light Memory: " .. playerData.light_memory, 0, 180, love.graphics.getWidth(), "center")
        local btnW, btnH, btnMargin = 320, 60, 20
        local btnX = (love.graphics.getWidth() - btnW) / 2
        startButtonRect = {x = btnX, y = 250, w = btnW, h = btnH}
        upgradeLivesButtonRect = {x = btnX, y = startButtonRect.y + btnH + btnMargin, w = btnW, h = btnH}
        upgradeWidthButtonRect = {x = btnX, y = upgradeLivesButtonRect.y + btnH + btnMargin, w = btnW, h = btnH}
        love.graphics.setColor(colors.ui_bg[1]/255, colors.ui_bg[2]/255, colors.ui_bg[3]/255, colors.ui_bg[4]/255); love.graphics.rectangle("fill", startButtonRect.x, startButtonRect.y, startButtonRect.w, startButtonRect.h, 10); love.graphics.setLineWidth(2); love.graphics.setColor(colors.ui_border[1]/255, colors.ui_border[2]/255, colors.ui_border[3]/255); love.graphics.rectangle("line", startButtonRect.x, startButtonRect.y, startButtonRect.w, startButtonRect.h, 10); love.graphics.setFont(largeFont); love.graphics.setColor(colors.text[1]/255, colors.text[2]/255, colors.text[3]/255); love.graphics.printf("Start Game", startButtonRect.x, startButtonRect.y + 10, startButtonRect.w, "center")
        local upgLivesCost = 50 * (playerData.base_lives_bonus + 1); love.graphics.setColor(colors.ui_bg[1]/255, colors.ui_bg[2]/255, colors.ui_bg[3]/255, colors.ui_bg[4]/255); love.graphics.rectangle("fill", upgradeLivesButtonRect.x, upgradeLivesButtonRect.y, upgradeLivesButtonRect.w, upgradeLivesButtonRect.h, 10); love.graphics.setLineWidth(2); love.graphics.setColor(colors.ui_border[1]/255, colors.ui_border[2]/255, colors.ui_border[3]/255); love.graphics.rectangle("line", upgradeLivesButtonRect.x, upgradeLivesButtonRect.y, upgradeLivesButtonRect.w, upgradeLivesButtonRect.h, 10); love.graphics.setFont(mediumFont); love.graphics.setColor(colors.text[1]/255, colors.text[2]/255, colors.text[3]/255); love.graphics.printf("Upgrade Lives ("..upgLivesCost.." M)", upgradeLivesButtonRect.x, upgradeLivesButtonRect.y + 5, upgradeLivesButtonRect.w, "center"); love.graphics.setFont(smallFont); love.graphics.printf("Current Bonus: +"..playerData.base_lives_bonus, upgradeLivesButtonRect.x, upgradeLivesButtonRect.y + 35, upgradeLivesButtonRect.w, "center")
        local upgWidthCost = 75 * ((playerData.prism_width_bonus / 10) + 1); love.graphics.setColor(colors.ui_bg[1]/255, colors.ui_bg[2]/255, colors.ui_bg[3]/255, colors.ui_bg[4]/255); love.graphics.rectangle("fill", upgradeWidthButtonRect.x, upgradeWidthButtonRect.y, upgradeWidthButtonRect.w, upgradeWidthButtonRect.h, 10); love.graphics.setLineWidth(2); love.graphics.setColor(colors.ui_border[1]/255, colors.ui_border[2]/255, colors.ui_border[3]/255); love.graphics.rectangle("line", upgradeWidthButtonRect.x, upgradeWidthButtonRect.y, upgradeWidthButtonRect.w, upgradeWidthButtonRect.h, 10); love.graphics.setFont(mediumFont); love.graphics.setColor(colors.text[1]/255, colors.text[2]/255, colors.text[3]/255); love.graphics.printf("Upgrade Prism ("..upgWidthCost.." M)", upgradeWidthButtonRect.x, upgradeWidthButtonRect.y + 5, upgradeWidthButtonRect.w, "center"); love.graphics.setFont(smallFont); love.graphics.printf("Current Bonus: +"..playerData.prism_width_bonus, upgradeWidthButtonRect.x, upgradeWidthButtonRect.y + 35, upgradeWidthButtonRect.w, "center")
    elseif gameState == "playing" or gameState == "levelup" then
        love.graphics.setColor(colors.text[1]/255, colors.text[2]/255, colors.text[3]/255); love.graphics.setFont(mediumFont); love.graphics.print("Level: " .. current_level, 10, 10); love.graphics.print("Lives: " .. player_lives, love.graphics.getWidth() - 100, 10); love.graphics.setFont(smallFont); local ct = "PC: 'A'/'D' or Arrows to move. 'R' to restart."; local tw = smallFont:getWidth(ct); love.graphics.print(ct, (love.graphics.getWidth() - tw) / 2, love.graphics.getHeight() - 20)
        if gameState == "levelup" then
            local boxW, boxH, padding = 250, 100, 20; local totalH = (boxH * 3 + padding * 2); local startY = (love.graphics.getHeight() - totalH) / 2; love.graphics.setColor(0, 0, 0, 0.7); love.graphics.rectangle("fill", 0, 0, love.graphics.getWidth(), love.graphics.getHeight()); love.graphics.setFont(largeFont); love.graphics.setColor(colors.text[1]/255, colors.text[2]/255, colors.text[3]/255); love.graphics.printf("CHOOSE POWER", 0, startY - 80, love.graphics.getWidth(), "center")
            for i, choice in ipairs(powerUpChoices) do local boxY = startY + (i - 1) * (boxH + padding); choice.ui_rect = {x = (love.graphics.getWidth() - boxW) / 2, y = boxY, w = boxW, h = boxH}; love.graphics.setColor(colors.ui_bg[1]/255, colors.ui_bg[2]/255, colors.ui_bg[3]/255, colors.ui_bg[4]/255); love.graphics.rectangle("fill", choice.ui_rect.x, choice.ui_rect.y, choice.ui_rect.w, choice.ui_rect.h, 10); love.graphics.setLineWidth(2); love.graphics.setColor(colors.ui_border[1]/255, colors.ui_border[2]/255, colors.ui_border[3]/255); love.graphics.rectangle("line", choice.ui_rect.x, choice.ui_rect.y, choice.ui_rect.w, choice.ui_rect.h, 10); love.graphics.setColor(colors.text[1]/255, colors.text[2]/255, colors.text[3]/255); love.graphics.setFont(mediumFont); love.graphics.printf(choice.name, choice.ui_rect.x, choice.ui_rect.y + 20, choice.ui_rect.w, "center"); love.graphics.setFont(smallFont); love.graphics.printf(choice.desc, choice.ui_rect.x, choice.ui_rect.y + 55, choice.ui_rect.w, "center") end
        end
    end
    if gameState == "win" or gameState == "gameover" then
        if gameState == "gameover" then local mem_earn = (current_level - 1) * 10; love.graphics.setFont(mediumFont); love.graphics.printf("Memory Earned: "..mem_earn, 0, love.graphics.getHeight()/2 - 80, love.graphics.getWidth(), "center") end
        local msg = (gameState == "win" and "YOU WIN" or "GAME OVER"); local tw = largeFont:getWidth(msg); love.graphics.printf(msg, largeFont, (love.graphics.getWidth() - tw) / 2, love.graphics.getHeight() / 2 - 50, love.graphics.getWidth()); local rm = "Press 'R' to return to menu"; local rw = mediumFont:getWidth(rm); love.graphics.printf(rm, mediumFont, (love.graphics.getWidth() - rw) / 2, love.graphics.getHeight() / 2 + 20, love.graphics.getWidth())
    end
end

function love.mousepressed(x, y, button, istouch, presses)
    if gameState == "start" and button == 1 then
        if isPointInRect(x, y, startButtonRect) then startGame() end
        if upgradeLivesButtonRect and isPointInRect(x, y, upgradeLivesButtonRect) then local cost = 50 * (playerData.base_lives_bonus + 1); if playerData.light_memory >= cost then playerData.light_memory = playerData.light_memory - cost; playerData.base_lives_bonus = playerData.base_lives_bonus + 1; savePlayerData() end end
        if upgradeWidthButtonRect and isPointInRect(x, y, upgradeWidthButtonRect) then local cost = 75 * ((playerData.prism_width_bonus / 10) + 1); if playerData.light_memory >= cost then playerData.light_memory = playerData.light_memory - cost; playerData.prism_width_bonus = playerData.prism_width_bonus + 10; savePlayerData() end end
    elseif gameState == "levelup" and button == 1 then
        for i, choice in ipairs(powerUpChoices) do if isPointInRect(x, y, choice.ui_rect) then choice.effect(); current_level = current_level + 1;                     if current_level > 10 then gameState = "win" -- 暂时设定10关胜利
                    else 
                        local blueprint = generateProceduralBlueprint(current_level)
                        generateBricks(blueprint); 
                        resetBall(); 
                        gameState = "playing" 
                    end; break end end
    end
end
