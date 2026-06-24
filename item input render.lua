local ViewportItemRenderer = {}

function ViewportItemRenderer.Render(viewportFrame: ViewportFrame, model: Model)
    viewportFrame:ClearAllChildren()

    local clone = model:Clone()
    clone.Parent = viewportFrame

    if not clone.PrimaryPart then
        local primary = clone:FindFirstChildWhichIsA("BasePart")
        if not primary then return nil end
        clone.PrimaryPart = primary
    end

    local cf = clone:GetModelCFrame()
    local center = cf.Position
    for _, part in ipairs(clone:GetDescendants()) do
        if part:IsA("BasePart") then
            part.CFrame = part.CFrame - center
        end
    end

    local size = clone:GetExtentsSize()
    local maxSize = math.max(size.X, size.Y, size.Z)

    local camera = Instance.new("Camera")
    camera.Parent = viewportFrame
    viewportFrame.CurrentCamera = camera

    local cameraPos = Vector3.new(maxSize * 1.5, 0, 0)
    local target = Vector3.new(0, 0, 0)
    camera.CFrame = CFrame.lookAt(cameraPos, target)

    return clone
end

return ViewportItemRenderer
