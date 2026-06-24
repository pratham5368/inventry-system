local Module = game.ReplicatedStorage.Module
local UserInputService = game:GetService("UserInputService")
local RemoteEvent = Module.RemoteEvent
local RemoteFunction = Module.RemoteFunction
local AssetConfig = Module.AssetConfig
local SlotList = script.Parent.ScrollContainer.ScrollingFrame
local Slot_Table = {}
local Backpack = script.Parent.Parent.CanvasGroup
local Functions = {}

local player = game.Players.LocalPlayer
local plrGui = player.PlayerGui
local mouse = player:GetMouse()
local mouseConn: RBXScriptConnection = nil
local updateHungerBindable = plrGui:WaitForChild("PlayerStatsGUI"):WaitForChild("UpdateHunger")

local ItemInfo = require(script.ItemInfo)
local ViewportItemRenderer = require(script.ViewportItemRenderer)

local Available_Index = 1

local draggingSlot = nil
local hoveringSlot = nil
local pendingDragSlot = nil
local dragPressId = 0
local justDragged = false
local dragGhost = nil

local CONSUMABLE_ITEMS = {
	["Blueberry"] = 10,
	["Grapes"] = 10,
	["Red Mushroom"] = 10,
	["Carrot"] = 10,
	["Stew"] = 20
}

local DisplayItemFrame = script.Parent.DisplayItemFrame
local aboutText = DisplayItemFrame.AboutText
local statsText = DisplayItemFrame.StatsText
local template = DisplayItemFrame.Template
local itemImage = template.ItemImage
local itemQuantity = template.Quantity
local itemName = template.Text_Title
local quantity = template.Quantity

game.StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack,false)

script.Parent.Parent.Open.MouseButton1Click:Connect(function()
	script.Parent.Visible = not script.Parent.Visible
	if script:FindFirstChild("Click") then
		script.Click:Play()
	end
end)

script.Parent.CloseButton.MouseButton1Click:Connect(function()
	script.Parent.Visible = not script.Parent.Visible
	if script:FindFirstChild("Click") then
		script.Click:Play()
	end
end)

Functions.LinkToBackpack = function(Index,Camera)
	local BackPackTemplate = Backpack.Template:Clone()

	BackPackTemplate.Parent = Backpack
	BackPackTemplate.Text_Title.Visible = false
	BackPackTemplate.Quantity.Visible =false
	BackPackTemplate.Viewport.CurrentCamera = Camera
	BackPackTemplate.Visible = true
	Slot_Table[Index].BackPackInstance = BackPackTemplate
	return BackPackTemplate
end

Functions.Inventory_CreateSlot = function(Index)
	local Slot = SlotList.Template:Clone()
	Slot.Parent = SlotList
	Slot.Text_Title.Visible = false
	Slot.Quantity.Visible =false
	Slot.Visible = true

	local Camera = Instance.new("Camera",workspace)
	Slot.Viewport.CurrentCamera = Camera

	Slot_Table[Index] = {Position =Index,Equipped = false,Slot = Slot,Quantity = 0,Camera =Camera }
	local slotData = Slot_Table[Index]

	Slot.MouseButton1Click:Connect(function()
		if justDragged then return end
		Functions.Handle_Equip(slotData)
	end)
	
	if Index>5 then return Slot_Table[Index] end

	local backpackButton = Functions.LinkToBackpack(Index,Camera)
	backpackButton.MouseButton1Click:Connect(function()
		if justDragged then return end
		Functions.Handle_Equip(slotData)
	end)
	
	return Slot_Table[Index]
end
for i = 1,30 do
	Functions.Inventory_CreateSlot(i)
end

local Currently_Equipped = false
local ToolHandling_signal

local function setSlotStroke(slot, enabled)
	if slot.Slot then
		slot.Slot.stroke.Enabled = enabled
	end

	if slot.BackPackInstance then
		slot.BackPackInstance.stroke.Enabled = enabled
	end
end

local function clearSelectedItemInfo()
	aboutText.Text = ""
	statsText.Text = ""
	itemName.Text = ""
	quantity.Text = ""
	itemImage:ClearAllChildren()
end

Functions.Handle_Equip = function(Slot)
	if not Slot.Tool then return end

	if mouseConn then
		mouseConn:Disconnect()
		mouseConn = nil
	end

	if Currently_Equipped and Currently_Equipped ~= Slot then
		Currently_Equipped.Equipped = false
		setSlotStroke(Currently_Equipped, false)
		RemoteEvent:FireServer("HandleEquip", {false, Currently_Equipped.Tool})
	end

	Slot.Equipped = not Slot.Equipped

	if Slot.Equipped then
		Currently_Equipped = Slot
		setSlotStroke(Slot, true)

		aboutText.Text = ItemInfo[Slot.Tool.Name].AboutText
		statsText.Text = ItemInfo[Slot.Tool.Name].Stats
		itemName.Text = Slot.Tool.Name
		quantity.Text = "x" .. tostring(Slot.Quantity)

		local asset = game.ReplicatedStorage.Module.AssetConfig:FindFirstChild(Slot.Tool.Name)
		if asset then
			local model = asset:FindFirstChildWhichIsA("Model")
			if model then
				ViewportItemRenderer.Render(itemImage, model)
			end
		end

		RemoteEvent:FireServer("HandleEquip", {true, Slot.Tool})

		if CONSUMABLE_ITEMS[Slot.Tool.Name] then
			plrGui.TextPopups.EatTextMain.Visible = true
			mouseConn = mouse.Button1Up:Connect(function()
				local result = updateHungerBindable:Invoke(CONSUMABLE_ITEMS[Slot.Tool.Name])
				if result then
					RemoteEvent:FireServer("HandleConsume", Slot.Tool.Name)
				end
			end)
		else
			plrGui.TextPopups.EatTextMain.Visible = false
		end
	else
		Currently_Equipped = false
		setSlotStroke(Slot, false)
		clearSelectedItemInfo()
		plrGui.TextPopups.EatTextMain.Visible = false
		RemoteEvent:FireServer("HandleEquip", {false, Slot.Tool})
	end
end

Functions.RemoveSlot = function(Slot)
	plrGui.TextPopups.EatTextMain.Visible = false
	if mouseConn then
		mouseConn:Disconnect()
		mouseConn = nil
	end
	
	local Table_Length = #Slot_Table
	for i,v in Slot_Table do
		if i<Slot.Position then continue end
		if i == Slot.Position then
			if Currently_Equipped == v then Currently_Equipped = false end
			
			v.Slot:Destroy()
			if v.BackPackInstance then
				v.BackPackInstance:Destroy()
			end
			continue
		end
		
		if  i-1 <1 then continue end
		v.Position = i-1
		Slot_Table[i-1] = v
		
		if v.Slot.Name == "Log" then
			warn(v)
		end
		if v.Position <6 and not v.BackPackInstance then 
			Functions.LinkToBackpack(v.Position,v.Camera)
		end
		
		if #Slot_Table <16 then
			Functions.Inventory_CreateSlot(#Slot_Table)
		end
	end
	Available_Index -=1
	return true
end

Functions.Deduct = function(Item,Quantity)
	local Slot = Functions.FindItem(Item)
	if not Slot then return false end
	
	--RemoteFunction:InvokeServer("RemoveItem", {Item, 1})

	Slot.Quantity -= Quantity or 1
	Slot.Slot.Quantity.Text = "x"..Slot.Quantity

	if Slot.Position < 6 then
		Slot.BackPackInstance.Quantity.Text = "x"..Slot.Quantity
	end

	if Slot.Quantity < 1 then
		Functions.RemoveSlot(Slot)
	end
	return true
end

-- 

Functions.FindItem = function(ItemName)
	
	for i,v in Slot_Table do
		if v.Slot.Name == ItemName then  return v end
		end
		return false
end

Functions.UpdateSlot = function(Table,Amount)
	
	Table.Quantity += Amount
	Table.Slot.Quantity.Text = "x"..Table.Quantity
	
	if Table.Position <6 then
		Table.BackPackInstance.Quantity.Text= "x".. Table.Quantity
	end
	return true
end

local function refreshSlotVisual(slot)
	local itemName = slot.Tool and slot.Tool.Name or nil

	slot.Slot.stroke.Enabled = slot.Equipped == true
	slot.Slot.Viewport:ClearAllChildren()

	if itemName then
		slot.Slot.Name = itemName
		slot.Slot.Text_Title.Text = itemName
		slot.Slot.Quantity.Text = "x" .. tostring(slot.Quantity)
		slot.Slot.Text_Title.Visible = true
		slot.Slot.Quantity.Visible = true

		local asset = AssetConfig:FindFirstChild(itemName)
		if asset then
			local model = asset:FindFirstChild("Model") or asset:FindFirstChildWhichIsA("Model")
			if model then
				ViewportItemRenderer.Render(slot.Slot.Viewport, model)
			end
		end
	else
		slot.Slot.Name = "Empty"
		slot.Slot.Text_Title.Text = ""
		slot.Slot.Quantity.Text = ""
		slot.Slot.Text_Title.Visible = false
		slot.Slot.Quantity.Visible = false
	end

	if slot.BackPackInstance then
		slot.BackPackInstance.stroke.Enabled = slot.Equipped == true
		slot.BackPackInstance.Viewport:ClearAllChildren()

		if itemName then
			slot.BackPackInstance.Name = itemName
			slot.BackPackInstance.Text_Title.Text = itemName
			slot.BackPackInstance.Quantity.Text = "x" .. tostring(slot.Quantity)
			slot.BackPackInstance.Text_Title.Visible = true
			slot.BackPackInstance.Quantity.Visible = true

			local asset = AssetConfig:FindFirstChild(itemName)
			if asset then
				local model = asset:FindFirstChild("Model") or asset:FindFirstChildWhichIsA("Model")
				if model then
					ViewportItemRenderer.Render(slot.BackPackInstance.Viewport, model)
				end
			end
		else
			slot.BackPackInstance.Name = "Empty"
			slot.BackPackInstance.Text_Title.Text = ""
			slot.BackPackInstance.Quantity.Text = ""
			slot.BackPackInstance.Text_Title.Visible = false
			slot.BackPackInstance.Quantity.Visible = false
		end
	end
end

local function swapSlots(slotA, slotB)
	slotA.Tool, slotB.Tool = slotB.Tool, slotA.Tool
	slotA.Quantity, slotB.Quantity = slotB.Quantity, slotA.Quantity
	slotA.Equipped, slotB.Equipped = slotB.Equipped, slotA.Equipped

	if slotA.Equipped then
		Currently_Equipped = slotA
	elseif slotB.Equipped then
		Currently_Equipped = slotB
	else
		Currently_Equipped = false
	end

	refreshSlotVisual(slotA)
	refreshSlotVisual(slotB)
end

local function setGuiZIndex(gui, zIndex)
	if gui:IsA("GuiObject") then
		gui.ZIndex = zIndex
	end

	for _, child in ipairs(gui:GetChildren()) do
		setGuiZIndex(child, zIndex)
	end
end

local function destroyDragGhost()
	if dragGhost then
		dragGhost:Destroy()
		dragGhost = nil
	end
end

local function updateDragGhostPosition()
	if not dragGhost then return end
	dragGhost.Position = UDim2.fromOffset(mouse.X, mouse.Y)
end

local function createDragGhost(button)
	destroyDragGhost()

	local side = math.max(button.AbsoluteSize.X, button.AbsoluteSize.Y)

	dragGhost = button:Clone()
	dragGhost.Name = "DragGhost"
	dragGhost.Parent = script.Parent.Parent
	dragGhost.AnchorPoint = Vector2.new(0.5, 0.5)
	dragGhost.Size = UDim2.fromOffset(side, side)
	dragGhost.Position = UDim2.fromOffset(mouse.X, mouse.Y)
	dragGhost.BackgroundTransparency = 0.25
	dragGhost.Active = false
	dragGhost.AutoButtonColor = false

	setGuiZIndex(dragGhost, 999)
end

local function saveInventoryOrder()
	local order = {}

	for i, slot in ipairs(Slot_Table) do
		if slot.Tool then
			order[i] = slot.Tool.Name
		else
			order[i] = "Empty"
		end
	end

	RemoteEvent:FireServer("SaveInventoryOrder", order)
end

local function enableDragOnButton(slot, button)
	button.Active = true

	button.MouseEnter:Connect(function()
		hoveringSlot = slot
	end)

	button.MouseLeave:Connect(function()
		if hoveringSlot == slot then
			hoveringSlot = nil
		end
	end)

	button.MouseButton1Down:Connect(function()
		if not slot.Tool then return end

		dragPressId += 1
		local thisPressId = dragPressId
		pendingDragSlot = slot

		task.delay(0.15, function()
			if pendingDragSlot == slot and thisPressId == dragPressId then
				draggingSlot = slot
				createDragGhost(button)
			end
		end)
	end)
end

UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		updateDragGhostPosition()
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end

	dragPressId += 1
	pendingDragSlot = nil

	if not draggingSlot then return end

	if hoveringSlot and hoveringSlot ~= draggingSlot then
		swapSlots(draggingSlot, hoveringSlot)
		saveInventoryOrder()
		justDragged = true
		task.delay(0.15, function()
			justDragged = false
		end)
	end

	draggingSlot = nil
	destroyDragGhost()
end)

for _, slot in Slot_Table do
	enableDragOnButton(slot, slot.Slot)

	if slot.BackPackInstance then
		enableDragOnButton(slot, slot.BackPackInstance)
	end
end

Functions.AddItem = function(Item,Count,Tool)
	Count = tonumber(Count)
	local FindItem = AssetConfig:FindFirstChild(Item)
	local Amount = Count or 1
	if not FindItem then return "Couldn't find "..Item.." in the configuration" end
	
	local Slot
	
	
	local GetItem = Functions.FindItem(Item)
	if GetItem then Functions.UpdateSlot(GetItem,Amount) return end
	
	
	if Slot_Table[Available_Index] then
		Slot = Slot_Table[Available_Index]
	else
		Slot = Functions.Inventory_CreateSlot(Available_Index)
	end
	
	Slot.Slot.Name = Item
	Slot.Slot.Text_Title.Text = Item
	Slot.Quantity = Amount
	Slot.Slot.Quantity.Text= "x"..Slot.Quantity
	Slot.Slot.Text_Title.Visible = true
	Slot.Slot.Quantity.Visible = true
	Slot.Slot.Visible = true
	
	if Tool then
		Tool.Parent = game.Players.LocalPlayer.StarterGear
		Slot.Tool = Tool
	else
		warn("NO TOOL")
		warn(Tool)
	end
	
	ViewportItemRenderer.Render(Slot.Slot.Viewport, FindItem.Model)

	
	if Slot.Position<6 then
		local Backpack_Template = Slot.BackPackInstance
		Backpack_Template.Name = Item
		Backpack_Template.Text_Title.Text = Item
		Backpack_Template.Quantity.Text= "x"..Slot.Quantity
		Backpack_Template.Text_Title.Visible = true
		Backpack_Template.Quantity.Visible = true
		Backpack_Template.Visible = true
		ViewportItemRenderer.Render(Backpack_Template.Viewport, FindItem.Model)

	end
	
	Available_Index+=1
	return true
end


-------

RemoteFunction.OnClientInvoke = function(CMD,ARGS)
	if CMD == "AddItem" then
		return Functions.AddItem(ARGS[1],ARGS[2],ARGS[3])
	elseif CMD == "RemoveItem" then
		
		return Functions.Deduct(ARGS[1],ARGS[2])
	end
end

local function onCharacterAdded(chr: Model)
	local humanoid: Humanoid = chr:WaitForChild("Humanoid")

	humanoid.Died:Once(function()
		if Currently_Equipped then
			Functions.Handle_Equip(Currently_Equipped)
		end
	end)
end

player.CharacterAdded:Connect(onCharacterAdded)
if player.Character then
	onCharacterAdded(player.Character)
end
