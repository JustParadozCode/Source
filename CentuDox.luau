-- CentuDox UI Library v1.0.0
-- Single-file executor library. Load it with:
-- local CentuDox = loadstring(game:HttpGet("https://raw.githubusercontent.com/<you>/CentuDox/main/CentuDox.luau"))()

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

local CentuDox = {}
CentuDox.Version = "1.0.0"
CentuDox.Flags = {}

local THEME = {
    Background = Color3.fromRGB(11, 11, 17),
    Surface = Color3.fromRGB(19, 19, 28),
    SurfaceHigh = Color3.fromRGB(28, 28, 40),
    Stroke = Color3.fromRGB(60, 60, 90),
    Text = Color3.fromRGB(236, 236, 246),
    TextDim = Color3.fromRGB(138, 138, 165),
    Accent = Color3.fromRGB(0, 226, 255),
    Accent2 = Color3.fromRGB(255, 56, 196),
    Font = Enum.Font.GothamBold,
    FontBody = Enum.Font.Gotham,
}

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function new(class, props, parent)
    local inst = Instance.new(class)
    for key, value in pairs(props or {}) do
        inst[key] = value
    end
    if parent then inst.Parent = parent end
    return inst
end

local function corner(parent, radius)
    return new("UICorner", {CornerRadius = UDim.new(0, radius or 8)}, parent)
end

local function stroke(parent, color, thickness, transparency)
    return new("UIStroke", {
        Color = color or THEME.Stroke,
        Thickness = thickness or 1,
        Transparency = transparency or 0,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, parent)
end

local function tween(object, duration, goal, style)
    local info = TweenInfo.new(duration, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    local playing = TweenService:Create(object, info, goal)
    playing:Play()
    return playing
end

local function isClick(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch
end

local function isMove(input)
    return input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch
end

local function safeCall(callback, ...)
    if type(callback) ~= "function" then return end
    local ok, err = pcall(callback, ...)
    if not ok then warn("[CentuDox] callback error: " .. tostring(err)) end
end

local function keyName(key)
    if typeof(key) == "EnumItem" then return key.Name end
    return tostring(key)
end

local function getGuiParent()
    local okHui, hui = pcall(function() return gethui and gethui() end)
    if okHui and hui then return hui end
    local okCore, core = pcall(function() return game:GetService("CoreGui") end)
    if okCore and core then return core end
    return LocalPlayer:WaitForChild("PlayerGui")
end

local function nextOrder(section)
    section._order += 1
    return section._order
end

local function makeRow(section, height, clickable)
    local props = {
        Size = UDim2.new(1, 0, 0, height or 34),
        BackgroundColor3 = THEME.SurfaceHigh,
        BorderSizePixel = 0,
        LayoutOrder = nextOrder(section),
    }
    if clickable then
        props.Text = ""
        props.AutoButtonColor = false
    end
    local row = new(clickable and "TextButton" or "Frame", props, section.Frame)
    corner(row, 7)
    if clickable then
        row.MouseEnter:Connect(function()
            tween(row, 0.2, {BackgroundColor3 = THEME.SurfaceHigh:Lerp(THEME.Stroke, 0.45)})
        end)
        row.MouseLeave:Connect(function()
            tween(row, 0.2, {BackgroundColor3 = THEME.SurfaceHigh})
        end)
    end
    return row
end

local function rowLabel(row, text, reserve)
    return new("TextLabel", {
        Position = UDim2.fromOffset(12, 0),
        Size = UDim2.new(1, -((reserve or 0) + 24), 1, 0),
        BackgroundTransparency = 1,
        Text = tostring(text),
        Font = THEME.Font,
        TextSize = 13,
        TextColor3 = THEME.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, row)
end

local function makeDraggable(window, frame, handle)
    local dragging = false
    local dragStart, startPos
    window:_connect(handle.InputBegan, function(input)
        if isClick(input) then
            dragging = true
            dragStart = input.Position
            startPos = frame.Position
        end
    end)
    window:_connect(UserInputService.InputChanged, function(input)
        if dragging and isMove(input) then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end)
    window:_connect(UserInputService.InputEnded, function(input)
        if isClick(input) then dragging = false end
    end)
end

---------------------------------------------------------------------------
-- Classes
---------------------------------------------------------------------------

local Window = {}
Window.__index = Window

local Tab = {}
Tab.__index = Tab

local Section = {}
Section.__index = Section

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------

function CentuDox.new(options)
    options = options or {}
    local self = setmetatable({}, Window)
    self.Accent = options.Accent or THEME.Accent
    self.Accent2 = options.Accent2 or THEME.Accent2
    self.ToggleKey = options.ToggleKey or Enum.KeyCode.RightControl
    self.Visible = true
    self.Tabs = {}
    self.ActiveTab = nil
    self._connections = {}
    self._notifyOrder = 0
    self._destroyed = false
    self._time = 0
    self._baseScale = 1

    local gui = new("ScreenGui", {
        Name = "CentuDox",
        ResetOnSpawn = false,
        IgnoreGuiInset = true,
        DisplayOrder = 1000,
    })
    gui.Parent = getGuiParent()
    self.Gui = gui

    local main = new("Frame", {
        Name = "Main",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(620, 420),
        BackgroundColor3 = THEME.Background,
        BorderSizePixel = 0,
        ClipsDescendants = true,
    }, gui)
    corner(main, 14)
    local mainStroke = stroke(main, self.Accent, 1.5, 0.2)
    local mainScale = new("UIScale", {}, main)
    local bgGradient = new("UIGradient", {
        Color = ColorSequence.new(Color3.fromRGB(26, 26, 44), THEME.Background),
        Rotation = 90,
    }, main)
    self.Main = main
    self._scale = mainScale
    self._mainStroke = mainStroke

    local topBar = new("Frame", {
        Size = UDim2.new(1, 0, 0, 2),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
        ZIndex = 5,
    }, main)
    local barGradient = new("UIGradient", {
        Color = ColorSequence.new(self.Accent, self.Accent2),
    }, topBar)

    local header = new("Frame", {
        Size = UDim2.new(1, 0, 0, 52),
        Position = UDim2.fromOffset(0, 2),
        BackgroundTransparency = 1,
    }, main)
    local title = new("TextLabel", {
        Position = UDim2.fromOffset(16, 8),
        Size = UDim2.new(1, -120, 0, 22),
        BackgroundTransparency = 1,
        Text = tostring(options.Title or "CentuDox"),
        Font = THEME.Font,
        TextSize = 18,
        TextColor3 = Color3.new(1, 1, 1),
        TextXAlignment = Enum.TextXAlignment.Left,
    }, header)
    new("UIGradient", {Color = ColorSequence.new(self.Accent, self.Accent2)}, title)
    new("TextLabel", {
        Position = UDim2.fromOffset(16, 29),
        Size = UDim2.new(1, -120, 0, 16),
        BackgroundTransparency = 1,
        Text = tostring(options.Subtitle or ""),
        Font = THEME.FontBody,
        TextSize = 12,
        TextColor3 = THEME.TextDim,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, header)

    local function headerButton(text, offsetX, hoverColor, onClick)
        local button = new("TextButton", {
            Position = UDim2.new(1, offsetX, 0, 12),
            Size = UDim2.fromOffset(28, 28),
            BackgroundColor3 = THEME.SurfaceHigh,
            BorderSizePixel = 0,
            AutoButtonColor = false,
            Text = text,
            Font = THEME.Font,
            TextSize = 16,
            TextColor3 = THEME.TextDim,
        }, header)
        corner(button, 7)
        button.MouseEnter:Connect(function() tween(button, 0.15, {TextColor3 = hoverColor}) end)
        button.MouseLeave:Connect(function() tween(button, 0.15, {TextColor3 = THEME.TextDim}) end)
        button.MouseButton1Click:Connect(onClick)
        return button
    end
    headerButton("–", -74, self.Accent, function() self:SetVisible(false) end)
    headerButton("×", -40, THEME.Accent2, function() self:Destroy() end)

    local sidebar = new("Frame", {
        Position = UDim2.fromOffset(10, 58),
        Size = UDim2.new(0, 150, 1, -68),
        BackgroundColor3 = THEME.Surface,
        BorderSizePixel = 0,
    }, main)
    corner(sidebar, 10)
    local tabList = new("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
    }, sidebar)
    new("UIListLayout", {
        Padding = UDim.new(0, 5),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, tabList)
    new("UIPadding", {
        PaddingTop = UDim.new(0, 8),
        PaddingLeft = UDim.new(0, 8),
        PaddingRight = UDim.new(0, 8),
    }, tabList)
    local indicator = new("Frame", {
        Size = UDim2.fromOffset(3, 18),
        Position = UDim2.fromOffset(3, 8),
        BackgroundColor3 = self.Accent,
        BorderSizePixel = 0,
    }, sidebar)
    corner(indicator, 2)

    local content = new("Frame", {
        Position = UDim2.new(0, 170, 0, 58),
        Size = UDim2.new(1, -180, 1, -68),
        BackgroundTransparency = 1,
        ClipsDescendants = true,
    }, main)

    self.Sidebar = sidebar
    self.TabList = tabList
    self.Indicator = indicator
    self.Content = content

    local notifyHolder = new("Frame", {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -16, 0, 16),
        Size = UDim2.fromOffset(280, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, gui)
    new("UIListLayout", {
        Padding = UDim.new(0, 8),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, notifyHolder)
    self.NotifyHolder = notifyHolder

    local function updateScale()
        local camera = workspace.CurrentCamera
        if not camera then return end
        local viewport = camera.ViewportSize
        self._baseScale = math.clamp(math.min(viewport.X / 760, viewport.Y / 500), 0.6, 1)
        if self.Visible then mainScale.Scale = self._baseScale end
    end
    updateScale()
    local camera = workspace.CurrentCamera
    if camera then
        self:_connect(camera:GetPropertyChangedSignal("ViewportSize"), updateScale)
    end

    self:_connect(RunService.Heartbeat, function(dt)
        self._time += dt
        local t = self._time
        barGradient.Rotation = (t * 50) % 360
        bgGradient.Rotation = 90 + math.sin(t * 0.4) * 15
        mainStroke.Color = self.Accent:Lerp(self.Accent2, (math.sin(t * 1.5) + 1) / 2)
    end)

    makeDraggable(self, main, header)

    self:_connect(UserInputService.InputBegan, function(input, processed)
        if processed then return end
        if input.KeyCode == self.ToggleKey then
            self:SetVisible(not self.Visible)
        end
    end)

    return self
end

function Window:_connect(signal, callback)
    local connection = signal:Connect(callback)
    table.insert(self._connections, connection)
    return connection
end

function Window:SetVisible(state)
    if self._destroyed then return end
    self.Visible = state == true
    if self.Visible then
        self.Main.Visible = true
        tween(self._scale, 0.35, {Scale = self._baseScale}, Enum.EasingStyle.Back)
    else
        local playing = tween(self._scale, 0.2, {Scale = 0.85}, Enum.EasingStyle.Quad)
        playing.Completed:Connect(function(status)
            if status == Enum.PlaybackState.Completed and not self.Visible then
                self.Main.Visible = false
            end
        end)
    end
end

function Window:Tab(options)
    options = options or {}
    local index = #self.Tabs + 1
    local name = tostring(options.Name or ("Tab " .. index))

    local button = new("TextButton", {
        Name = name,
        Size = UDim2.new(1, 0, 0, 34),
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
        LayoutOrder = index,
    }, self.TabList)

    local iconText = tostring(options.Icon or "•")
    local icon
    if iconText:find("^rbxassetid://") then
        icon = new("ImageLabel", {
            Position = UDim2.fromOffset(8, 8),
            Size = UDim2.fromOffset(18, 18),
            BackgroundTransparency = 1,
            Image = iconText,
            ImageColor3 = THEME.TextDim,
        }, button)
    else
        icon = new("TextLabel", {
            Position = UDim2.fromOffset(8, 0),
            Size = UDim2.fromOffset(22, 34),
            BackgroundTransparency = 1,
            Text = iconText,
            TextColor3 = THEME.TextDim,
            Font = THEME.FontBody,
            TextSize = 16,
        }, button)
    end

    local label = new("TextLabel", {
        Position = UDim2.fromOffset(34, 0),
        Size = UDim2.new(1, -40, 1, 0),
        BackgroundTransparency = 1,
        Text = name,
        TextColor3 = THEME.TextDim,
        Font = THEME.Font,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, button)

    local page = new("ScrollingFrame", {
        Name = name .. "Page",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = self.Accent,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Visible = false,
    }, self.Content)
    new("UIPadding", {
        PaddingTop = UDim.new(0, 4),
        PaddingLeft = UDim.new(0, 4),
        PaddingRight = UDim.new(0, 8),
        PaddingBottom = UDim.new(0, 8),
    }, page)

    local columns = new("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, page)
    new("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        Padding = UDim.new(0, 10),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, columns)
    local left = new("Frame", {
        Size = UDim2.new(0.5, -5, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        LayoutOrder = 1,
    }, columns)
    new("UIListLayout", {Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder}, left)
    local right = new("Frame", {
        Size = UDim2.new(0.5, -5, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        LayoutOrder = 2,
    }, columns)
    new("UIListLayout", {Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder}, right)

    local tab = setmetatable({
        Window = self,
        Name = name,
        Button = button,
        Label = label,
        Icon = icon,
        IconProp = icon:IsA("ImageLabel") and "ImageColor3" or "TextColor3",
        Page = page,
        Left = left,
        Right = right,
        SectionCount = 0,
    }, Tab)

    button.MouseButton1Click:Connect(function() self:SelectTab(tab) end)
    button.MouseEnter:Connect(function()
        if self.ActiveTab ~= tab then tween(label, 0.2, {TextColor3 = THEME.Text}) end
    end)
    button.MouseLeave:Connect(function()
        if self.ActiveTab ~= tab then tween(label, 0.2, {TextColor3 = THEME.TextDim}) end
    end)

    table.insert(self.Tabs, tab)
    if not self.ActiveTab then self:SelectTab(tab) end
    return tab
end

function Window:SelectTab(tab)
    if self._destroyed or not tab then return end
    local old = self.ActiveTab
    if old and old ~= tab then
        old.Page.Visible = false
        tween(old.Label, 0.2, {TextColor3 = THEME.TextDim})
        tween(old.Icon, 0.2, {[old.IconProp] = THEME.TextDim})
    end
    self.ActiveTab = tab
    tab.Page.Visible = true
    tab.Page.Position = UDim2.fromOffset(24, 0)
    tween(tab.Page, 0.35, {Position = UDim2.fromOffset(0, 0)})
    tween(tab.Label, 0.25, {TextColor3 = THEME.Text})
    tween(tab.Icon, 0.25, {[tab.IconProp] = self.Accent})

    task.defer(function()
        if self._destroyed then return end
        local y = tab.Button.AbsolutePosition.Y - self.Sidebar.AbsolutePosition.Y
        tween(self.Indicator, 0.35, {Position = UDim2.fromOffset(3, y + 8)}, Enum.EasingStyle.Back)
    end)
end

function Window:Notify(options)
    if self._destroyed then return end
    options = options or {}
    local duration = tonumber(options.Duration) or 4
    local color = options.Color or self.Accent
    self._notifyOrder -= 1

    local card = new("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = THEME.Surface,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        LayoutOrder = self._notifyOrder,
    }, self.NotifyHolder)
    corner(card, 10)
    local cardStroke = stroke(card, color, 1, 0.3)
    new("UIPadding", {
        PaddingTop = UDim.new(0, 10),
        PaddingBottom = UDim.new(0, 10),
        PaddingLeft = UDim.new(0, 14),
        PaddingRight = UDim.new(0, 14),
    }, card)
    new("UIListLayout", {Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder}, card)
    new("TextLabel", {
        Size = UDim2.new(1, 0, 0, 18),
        BackgroundTransparency = 1,
        LayoutOrder = 1,
        Text = tostring(options.Title or "CentuDox"),
        Font = THEME.Font,
        TextSize = 14,
        TextColor3 = color,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, card)
    new("TextLabel", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        LayoutOrder = 2,
        Text = tostring(options.Text or ""),
        Font = THEME.FontBody,
        TextSize = 12,
        TextColor3 = THEME.TextDim,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
    }, card)
    local progress = new("Frame", {
        Size = UDim2.new(1, 0, 0, 2),
        BackgroundColor3 = color,
        BorderSizePixel = 0,
        LayoutOrder = 3,
    }, card)

    tween(card, 0.3, {BackgroundTransparency = 0.05})
    tween(progress, duration, {Size = UDim2.new(0, 0, 0, 2)}, Enum.EasingStyle.Linear)
    task.delay(duration, function()
        if not card.Parent then return end
        tween(card, 0.3, {BackgroundTransparency = 1})
        tween(cardStroke, 0.3, {Transparency = 1})
        task.delay(0.35, function()
            if card.Parent then card:Destroy() end
        end)
    end)
end

function Window:Destroy()
    if self._destroyed then return end
    self._destroyed = true
    for _, connection in ipairs(self._connections) do
        connection:Disconnect()
    end
    self._connections = {}
    if self.Gui then self.Gui:Destroy() end
end

---------------------------------------------------------------------------
-- Tab
---------------------------------------------------------------------------

function Tab:Select()
    self.Window:SelectTab(self)
end

function Tab:Section(options)
    if type(options) == "string" then options = {Name = options} end
    options = options or {}
    self.SectionCount += 1
    local column = (self.SectionCount % 2 == 1) and self.Left or self.Right

    local frame = new("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = THEME.Surface,
        BorderSizePixel = 0,
        LayoutOrder = self.SectionCount,
    }, column)
    corner(frame, 10)
    stroke(frame, THEME.Stroke, 1, 0.4)
    new("UIPadding", {
        PaddingTop = UDim.new(0, 10),
        PaddingBottom = UDim.new(0, 10),
        PaddingLeft = UDim.new(0, 10),
        PaddingRight = UDim.new(0, 10),
    }, frame)
    new("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, frame)
    new("TextLabel", {
        Size = UDim2.new(1, 0, 0, 20),
        BackgroundTransparency = 1,
        LayoutOrder = 0,
        Text = string.upper(tostring(options.Name or "Section")),
        Font = THEME.Font,
        TextSize = 12,
        TextColor3 = self.Window.Accent,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, frame)

    return setmetatable({Window = self.Window, Frame = frame, _order = 0}, Section)
end

---------------------------------------------------------------------------
-- Section controls
---------------------------------------------------------------------------

function Section:Toggle(options)
    options = options or {}
    local state = options.Default == true
    local flag = options.Flag
    local row = makeRow(self, 34, true)
    rowLabel(row, options.Name or "Toggle", 56)

    local track = new("Frame", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -10, 0.5, 0),
        Size = UDim2.fromOffset(40, 20),
        BackgroundColor3 = THEME.Stroke,
        BorderSizePixel = 0,
    }, row)
    corner(track, 10)
    local knob = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.25, 0.5),
        Size = UDim2.fromOffset(14, 14),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
    }, track)
    corner(knob, 7)

    local function render(animated)
        local color = state and self.Window.Accent or THEME.Stroke
        local position = state and UDim2.fromScale(0.75, 0.5) or UDim2.fromScale(0.25, 0.5)
        if animated then
            tween(track, 0.25, {BackgroundColor3 = color})
            tween(knob, 0.35, {Position = position}, Enum.EasingStyle.Back)
        else
            track.BackgroundColor3 = color
            knob.Position = position
        end
    end

    local control = {}
    function control.Set(value, silent)
        local nextState = value == true
        if nextState == state then return end
        state = nextState
        render(true)
        if flag then CentuDox.Flags[flag] = state end
        if not silent then safeCall(options.Callback, state) end
    end
    function control.Get() return state end

    row.MouseButton1Click:Connect(function() control.Set(not state) end)
    render(false)
    if flag then CentuDox.Flags[flag] = state end
    return control
end

function Section:Button(options)
    options = options or {}
    local row = makeRow(self, 34, true)
    local label = new("TextLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Text = tostring(options.Name or "Button"),
        Font = THEME.Font,
        TextSize = 13,
        TextColor3 = THEME.Text,
    }, row)

    row.MouseButton1Click:Connect(function()
        tween(row, 0.08, {BackgroundColor3 = self.Window.Accent})
        task.delay(0.12, function()
            if row.Parent then tween(row, 0.25, {BackgroundColor3 = THEME.SurfaceHigh}) end
        end)
        safeCall(options.Callback)
    end)

    local control = {}
    function control.Fire() safeCall(options.Callback) end
    function control.SetText(text) label.Text = tostring(text) end
    return control
end

function Section:Slider(options)
    options = options or {}
    local min = tonumber(options.Min) or 0
    local max = tonumber(options.Max) or 100
    if max <= min then max = min + 1 end
    local increment = tonumber(options.Increment) or 1
    local flag = options.Flag
    local suffix = tostring(options.Suffix or "")
    local value = min

    local row = makeRow(self, 52, false)
    rowLabel(row, options.Name or "Slider", 70).Position = UDim2.fromOffset(12, 6)
    local valueLabel = new("TextLabel", {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -12, 0, 6),
        Size = UDim2.fromOffset(70, 18),
        BackgroundTransparency = 1,
        Font = THEME.Font,
        TextSize = 13,
        TextColor3 = self.Window.Accent,
        TextXAlignment = Enum.TextXAlignment.Right,
        Text = "",
    }, row)
    local bar = new("Frame", {
        Position = UDim2.fromOffset(12, 32),
        Size = UDim2.new(1, -24, 0, 6),
        BackgroundColor3 = THEME.Stroke,
        BorderSizePixel = 0,
    }, row)
    corner(bar, 3)
    local fill = new("Frame", {
        Size = UDim2.fromScale(0, 1),
        BackgroundColor3 = self.Window.Accent,
        BorderSizePixel = 0,
    }, bar)
    corner(fill, 3)
    local knob = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0, 0.5),
        Size = UDim2.fromOffset(12, 12),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
        ZIndex = 2,
    }, bar)
    corner(knob, 6)
    local hit = new("TextButton", {
        Position = UDim2.fromOffset(0, -8),
        Size = UDim2.new(1, 0, 0, 22),
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
        ZIndex = 3,
    }, bar)

    local function format(v)
        if increment < 1 then return string.format("%.2f", v) end
        return tostring(math.floor(v + 0.5))
    end

    local function render(animated)
        local ratio = (value - min) / (max - min)
        valueLabel.Text = format(value) .. suffix
        if animated then
            tween(fill, 0.2, {Size = UDim2.fromScale(ratio, 1)})
            tween(knob, 0.2, {Position = UDim2.fromScale(ratio, 0.5)})
        else
            fill.Size = UDim2.fromScale(ratio, 1)
            knob.Position = UDim2.fromScale(ratio, 0.5)
        end
    end

    local function setValue(nextValue, silent, animated)
        local snapped = min + math.floor(((tonumber(nextValue) or min) - min) / increment + 0.5) * increment
        snapped = math.clamp(snapped, min, max)
        if snapped == value then return end
        value = snapped
        render(animated)
        if flag then CentuDox.Flags[flag] = value end
        if not silent then safeCall(options.Callback, value) end
    end

    local dragging = false
    local function fromPosition(x)
        local ratio = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
        return min + ratio * (max - min)
    end
    hit.InputBegan:Connect(function(input)
        if isClick(input) then
            dragging = true
            setValue(fromPosition(input.Position.X), false, false)
        end
    end)
    self.Window:_connect(UserInputService.InputChanged, function(input)
        if dragging and isMove(input) then
            setValue(fromPosition(input.Position.X), false, false)
        end
    end)
    self.Window:_connect(UserInputService.InputEnded, function(input)
        if isClick(input) then dragging = false end
    end)

    render(false)
    if flag then CentuDox.Flags[flag] = value end

    local control = {}
    function control.Set(nextValue, silent) setValue(nextValue, silent, true) end
    function control.Get() return value end
    return control
end

function Section:Dropdown(options)
    options = options or {}
    local items = options.Options or options.Values or {}
    local selected = options.Default or items[1]
    local flag = options.Flag
    local open = false

    local wrapper = new("Frame", {
        Size = UDim2.new(1, 0, 0, 34),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = THEME.SurfaceHigh,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        LayoutOrder = nextOrder(self),
    }, self.Frame)
    corner(wrapper, 7)
    new("UIListLayout", {SortOrder = Enum.SortOrder.LayoutOrder}, wrapper)

    local header = new("TextButton", {
        Size = UDim2.new(1, 0, 0, 34),
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
        LayoutOrder = 0,
    }, wrapper)
    rowLabel(header, options.Name or "Dropdown", 150)
    local valueLabel = new("TextLabel", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -30, 0.5, 0),
        Size = UDim2.new(0, 140, 1, 0),
        BackgroundTransparency = 1,
        Font = THEME.FontBody,
        TextSize = 12,
        TextColor3 = self.Window.Accent,
        TextXAlignment = Enum.TextXAlignment.Right,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Text = tostring(selected or "None"),
    }, header)
    local arrow = new("TextLabel", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -8, 0.5, 0),
        Size = UDim2.fromOffset(16, 16),
        BackgroundTransparency = 1,
        Font = THEME.FontBody,
        TextSize = 14,
        TextColor3 = THEME.TextDim,
        Text = "▾",
    }, header)

    local list = new("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Visible = false,
        LayoutOrder = 1,
    }, wrapper)
    new("UIListLayout", {Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder}, list)
    new("UIPadding", {
        PaddingLeft = UDim.new(0, 6),
        PaddingRight = UDim.new(0, 6),
        PaddingBottom = UDim.new(0, 6),
    }, list)

    local function setOpen(state)
        open = state
        list.Visible = open
        tween(arrow, 0.25, {Rotation = open and 180 or 0})
    end

    local control = {}
    local function choose(value, silent)
        selected = value
        valueLabel.Text = tostring(value)
        if flag then CentuDox.Flags[flag] = value end
        if not silent then safeCall(options.Callback, value) end
    end

    local function rebuild()
        for _, child in ipairs(list:GetChildren()) do
            if child:IsA("TextButton") then child:Destroy() end
        end
        for index, item in ipairs(items) do
            local option = new("TextButton", {
                Size = UDim2.new(1, 0, 0, 26),
                BackgroundColor3 = THEME.Surface,
                BorderSizePixel = 0,
                AutoButtonColor = false,
                Text = tostring(item),
                Font = THEME.FontBody,
                TextSize = 12,
                TextColor3 = THEME.TextDim,
                LayoutOrder = index,
            }, list)
            corner(option, 5)
            option.MouseEnter:Connect(function() tween(option, 0.15, {TextColor3 = THEME.Text}) end)
            option.MouseLeave:Connect(function() tween(option, 0.15, {TextColor3 = THEME.TextDim}) end)
            option.MouseButton1Click:Connect(function()
                choose(item)
                setOpen(false)
            end)
        end
    end

    header.MouseButton1Click:Connect(function() setOpen(not open) end)
    rebuild()
    if flag then CentuDox.Flags[flag] = selected end

    function control.Set(value, silent) choose(value, silent) end
    function control.Get() return selected end
    function control.SetOptions(nextItems)
        items = nextItems or {}
        rebuild()
        if not table.find(items, selected) then choose(items[1]) end
    end
    return control
end

function Section:Input(options)
    options = options or {}
    local flag = options.Flag
    local row = makeRow(self, 34, false)
    rowLabel(row, options.Name or "Input", 150)
    local box = new("TextBox", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -8, 0.5, 0),
        Size = UDim2.fromOffset(140, 24),
        BackgroundColor3 = THEME.Background,
        BorderSizePixel = 0,
        Font = THEME.FontBody,
        TextSize = 12,
        TextColor3 = THEME.Text,
        PlaceholderText = tostring(options.Placeholder or "..."),
        PlaceholderColor3 = THEME.TextDim,
        Text = tostring(options.Default or ""),
        ClearTextOnFocus = false,
    }, row)
    corner(box, 6)
    if flag then CentuDox.Flags[flag] = box.Text end

    box.FocusLost:Connect(function(enterPressed)
        if flag then CentuDox.Flags[flag] = box.Text end
        safeCall(options.Callback, box.Text, enterPressed)
    end)

    local control = {}
    function control.Set(text) box.Text = tostring(text or "") end
    function control.Get() return box.Text end
    return control
end

function Section:Keybind(options)
    options = options or {}
    local key = options.Default or Enum.KeyCode.Unknown
    local flag = options.Flag
    local listening = false

    local row = makeRow(self, 34, true)
    rowLabel(row, options.Name or "Keybind", 110)
    local keyLabel = new("TextLabel", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -10, 0.5, 0),
        Size = UDim2.fromOffset(100, 22),
        BackgroundColor3 = THEME.Background,
        BorderSizePixel = 0,
        Font = THEME.Font,
        TextSize = 12,
        TextColor3 = self.Window.Accent,
        Text = keyName(key),
    }, row)
    corner(keyLabel, 6)
    if flag then CentuDox.Flags[flag] = key end

    local function setKey(value, silent)
        key = value
        keyLabel.Text = keyName(value)
        if flag then CentuDox.Flags[flag] = value end
        if not silent then safeCall(options.OnChange, value) end
    end

    row.MouseButton1Click:Connect(function()
        listening = true
        keyLabel.Text = "..."
    end)

    self.Window:_connect(UserInputService.InputBegan, function(input, processed)
        if listening then
            if input.UserInputType == Enum.UserInputType.Keyboard then
                listening = false
                if input.KeyCode == Enum.KeyCode.Escape then
                    keyLabel.Text = keyName(key)
                    return
                end
                setKey(input.KeyCode)
            end
            return
        end
        if processed then return end
        if key ~= Enum.KeyCode.Unknown and input.KeyCode == key then
            safeCall(options.Callback, key)
        end
    end)

    local control = {}
    function control.Set(value, silent) setKey(value, silent) end
    function control.Get() return key end
    return control
end

function Section:Label(text)
    local label = new("TextLabel", {
        Size = UDim2.new(1, 0, 0, 22),
        BackgroundTransparency = 1,
        LayoutOrder = nextOrder(self),
        Text = tostring(text or ""),
        Font = THEME.FontBody,
        TextSize = 13,
        TextColor3 = THEME.TextDim,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextWrapped = true,
    }, self.Frame)
    local control = {}
    function control.SetText(value) label.Text = tostring(value) end
    return control
end

function Section:Paragraph(options)
    options = options or {}
    local frame = new("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = THEME.SurfaceHigh,
        BorderSizePixel = 0,
        LayoutOrder = nextOrder(self),
    }, self.Frame)
    corner(frame, 7)
    new("UIPadding", {
        PaddingTop = UDim.new(0, 8),
        PaddingBottom = UDim.new(0, 8),
        PaddingLeft = UDim.new(0, 10),
        PaddingRight = UDim.new(0, 10),
    }, frame)
    new("UIListLayout", {Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder}, frame)
    local title = new("TextLabel", {
        Size = UDim2.new(1, 0, 0, 16),
        BackgroundTransparency = 1,
        LayoutOrder = 1,
        Text = tostring(options.Title or ""),
        Font = THEME.Font,
        TextSize = 13,
        TextColor3 = THEME.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, frame)
    local body = new("TextLabel", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        LayoutOrder = 2,
        Text = tostring(options.Text or ""),
        Font = THEME.FontBody,
        TextSize = 12,
        TextColor3 = THEME.TextDim,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
    }, frame)
    local control = {}
    function control.SetTitle(value) title.Text = tostring(value) end
    function control.SetText(value) body.Text = tostring(value) end
    return control
end

return CentuDox
