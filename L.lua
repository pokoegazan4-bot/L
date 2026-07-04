-- ============================================
--   TOUCH FLING V2 - ДЛЯ ЭКЗЕКЬЮТОРА
--   Работает на мобильных устройствах
--   Совместим с большинством Executor'ов
-- ============================================

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local VirtualInputManager = game:GetService("VirtualInputManager")

local player = Players.LocalPlayer
local character = player.Character or player.CharacterAdded:Wait()
local humanoid = character:WaitForChild("Humanoid")
local rootPart = character:WaitForChild("HumanoidRootPart")

-- ========== НАСТРОЙКИ (МЕНЯЙ ПОД СЕБЯ) ==========
local CONFIG = {
    FlingPower = 80,           -- Сила полёта (рекомендую 60-120)
    UpwardForce = 0.4,         -- Вертикальная составляющая (0-1)
    SwipeTime = 0.3,           -- Макс. время для свайпа (сек)
    Cooldown = 1.2,            -- Задержка между флингами (сек)
    MinSwipeDistance = 40,     -- Минимальная длина свайпа (пикселей)
    UseTween = true,           -- Плавный полёт (true/false)
    AntiKick = true,           -- Защита от вылета (true/false)
}

-- ========== ПЕРЕМЕННЫЕ ==========
local isTouching = false
local touchStartPos = Vector2.new()
local touchStartTime = 0
local lastFlingTime = 0
local currentTween = nil
local isFlinging = false
local originalGravity = game.Workspace.Gravity

-- ========== ФУНКЦИЯ ФЛИНГА ==========
local function DoFling(direction)
    if not rootPart or not humanoid then 
        warn("❌ Нет rootPart или humanoid")
        return 
    end
    
    if tick() - lastFlingTime < CONFIG.Cooldown then
        warn("⏳ Кулдаун: " .. math.floor(CONFIG.Cooldown - (tick() - lastFlingTime)) .. " сек")
        return
    end
    
    if isFlinging then return end
    isFlinging = true
    
    -- Останавливаем старые анимации движения
    humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
    humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
    
    -- Рассчитываем силу
    local force = direction * CONFIG.FlingPower
    local upward = Vector3.new(0, CONFIG.FlingPower * CONFIG.UpwardForce, 0)
    local finalForce = force + upward
    
    -- ===== СПОСОБ 1: TWEEN (ПЛАВНЫЙ) =====
    if CONFIG.UseTween then
        if currentTween then
            currentTween:Cancel()
            currentTween = nil
        end
        
        local tweenInfo = TweenInfo.new(
            0.15,
            Enum.EasingStyle.Quad,
            Enum.EasingDirection.Out
        )
        
        local goal = { Velocity = finalForce }
        currentTween = TweenService:Create(rootPart, tweenInfo, goal)
        currentTween:Play()
        
        currentTween.Completed:Connect(function()
            currentTween = nil
        end)
    end
    
    -- ===== СПОСОБ 2: ПРЯМОЙ ТОЛЧОК (ДЛЯ НАДЁЖНОСТИ) =====
    rootPart.Velocity = rootPart.Velocity + finalForce * 0.7
    
    -- ===== АНТИ-КИК (ОТКЛЮЧАЕМ ГРАВИТАЦИЮ НА МГНОВЕНИЕ) =====
    if CONFIG.AntiKick then
        game.Workspace.Gravity = 0
        task.wait(0.05)
        game.Workspace.Gravity = originalGravity
    end
    
    -- ===== ВИЗУАЛЬНЫЙ ЭФФЕКТ =====
    -- Создаём вспышку (опционально)
    local spark = Instance.new("Attachment")
    spark.Parent = rootPart
    spark.Position = Vector3.new(0, 0, 0)
    
    local sparkEffect = Instance.new("Spark")
    sparkEffect.Parent = spark
    sparkEffect.Color = Color3.new(0, 1, 1)
    sparkEffect.Enabled = true
    
    task.wait(0.1)
    sparkEffect.Enabled = false
    task.wait(0.1)
    spark:Destroy()
    
    -- ===== ОБНОВЛЯЕМ ВРЕМЯ =====
    lastFlingTime = tick()
    
    -- ===== ВОЗВРАЩАЕМ НАСТРОЙКИ =====
    task.wait(0.3)
    humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, true)
    humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
    
    isFlinging = false
    
    print("🚀 ФЛИНГ! Сила: " .. math.floor(finalForce.Magnitude) .. " | Направление: " .. tostring(direction))
end

-- ========== ОБРАБОТКА КАСАНИЙ ==========
UserInputService.TouchStarted:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if not character or not rootPart then return end
    if isFlinging then return end
    
    isTouching = true
    touchStartPos = input.Position
    touchStartTime = tick()
end)

UserInputService.TouchEnded:Connect(function(input, gameProcessed)
    if gameProcessed or not isTouching then return end
    
    isTouching = false
    local touchEndPos = input.Position
    local delta = touchEndPos - touchStartPos
    local magnitude = delta.Magnitude
    local holdTime = tick() - touchStartTime
    
    -- Проверяем условия для флинга
    if magnitude > CONFIG.MinSwipeDistance and holdTime < CONFIG.SwipeTime then
        -- Получаем направление свайпа (2D -> 3D)
        local direction = Vector3.new(delta.X, 0, -delta.Y).Unit
        
        -- Поворачиваем относительно камеры
        local camera = workspace.CurrentCamera
        if camera then
            local camRight = camera.CFrame.RightVector
            local camForward = -camera.CFrame.LookVector
            
            -- Проецируем на горизонтальную плоскость
            camRight = Vector3.new(camRight.X, 0, camRight.Z).Unit
            camForward = Vector3.new(camForward.X, 0, camForward.Z).Unit
            
            if camRight.Magnitude > 0.1 and camForward.Magnitude > 0.1 then
                direction = (camRight * direction.X + camForward * direction.Z).Unit
            end
        end
        
        DoFling(direction)
    end
end)

-- ========== ОБРАБОТКА ОШИБОК ==========
UserInputService.TouchMoved:Connect(function(input, gameProcessed)
    -- Можно добавить отладочную информацию
    if not gameProcessed and isTouching then
        -- Не делаем ничего, просто чтобы не было ошибок
    end
end)

-- ========== ПЕРЕЗАГРУЗКА ПРИ РЕСПАВНЕ ==========
player.CharacterAdded:Connect(function(newChar)
    character = newChar
    humanoid = character:WaitForChild("Humanoid")
    rootPart = character:WaitForChild("HumanoidRootPart")
    lastFlingTime = 0
    isFlinging = false
    
    if currentTween then
        currentTween:Cancel()
        currentTween = nil
    end
    
    print("🔄 Персонаж перезагружен")
end)

-- ========== GUI ИНТЕРФЕЙС (ДЛЯ УДОБСТВА) ==========
local function CreateUI()
    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "FlingUI"
    screenGui.Parent = player.PlayerGui
    
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(0, 200, 0, 50)
    frame.Position = UDim2.new(0.5, -100, 0, 20)
    frame.BackgroundColor3 = Color3.new(0, 0, 0)
    frame.BackgroundTransparency = 0.6
    frame.BorderSizePixel = 2
    frame.BorderColor3 = Color3.new(0, 1, 1)
    frame.Parent = screenGui
    
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, 0, 1, 0)
    label.BackgroundTransparency = 1
    label.Text = "🚀 TOUCH FLING ACTIVE"
    label.TextColor3 = Color3.new(0, 1, 1)
    label.TextScaled = true
    label.Font = Enum.Font.GothamBold
    label.Parent = frame
    
    -- Кнопка для изменения силы (опционально)
    local slider = Instance.new("TextButton")
    slider.Size = UDim2.new(0, 180, 0, 30)
    slider.Position = UDim2.new(0.5, -90, 0, 55)
    slider.BackgroundColor3 = Color3.new(0.2, 0.2, 0.2)
    slider.Text = "Сила: " .. CONFIG.FlingPower
    slider.TextColor3 = Color3.new(1, 1, 1)
    slider.Parent = screenGui
    
    slider.MouseButton1Click:Connect(function()
        CONFIG.FlingPower = CONFIG.FlingPower + 10
        if CONFIG.FlingPower > 200 then CONFIG.FlingPower = 20 end
        slider.Text = "Сила: " .. CONFIG.FlingPower
        print("⚡ Сила изменена на: " .. CONFIG.FlingPower)
    end)
end

-- Создаём UI с защитой от ошибок
pcall(CreateUI)

-- ========== КОНСОЛЬНЫЙ ВЫВОД ==========
print("========================================")
print("    🔥 TOUCH FLING ЗАГРУЖЕН! 🔥")
print("    Свайпай по экрану для полёта")
print("    Сила: " .. CONFIG.FlingPower)
print("    Кулдаун: " .. CONFIG.Cooldown .. " сек")
print("========================================")
print("📱 Настройки:")
print("   - Минимальный свайп: " .. CONFIG.MinSwipeDistance .. "px")
print("   - Вертикальная сила: " .. CONFIG.UpwardForce * 100 .. "%")
print("   - Плавный полёт: " .. tostring(CONFIG.UseTween))
print("   - Анти-кик: " .. tostring(CONFIG.AntiKick))
print("========================================")

-- ========== АВТО-ОБНОВЛЕНИЕ (ДЛЯ СТАБИЛЬНОСТИ) ==========
-- Каждые 5 секунд проверяем валидность персонажа
task.spawn(function()
    while task.wait(5) do
        if not character or not character.Parent then
            character = player.Character
            if character then
                humanoid = character:FindFirstChild("Humanoid")
                rootPart = character:FindFirstChild("HumanoidRootPart")
                print("🔄 Персонаж переподключен")
            end
        end
    end
end)

-- ========== ГОРЯЧИЕ КЛАВИШИ (ДЛЯ ПК) ==========
-- Для тестирования на ПК можно использовать клавиши
UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if input.KeyCode == Enum.KeyCode.Q then
        DoFling(Vector3.new(1, 0, 0)) -- Флинг вправо
    elseif input.KeyCode == Enum.KeyCode.E then
        DoFling(Vector3.new(-1, 0, 0)) -- Флинг влево
    elseif input.KeyCode == Enum.KeyCode.R then
        DoFling(Vector3.new(0, 0, -1)) -- Флинг вперёд
    end
end)
