--!strict
local Players = game:GetService("Players")
local player = Players.LocalPlayer
assert(player)
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
local versionInfoGui = playerGui:WaitForChild("VersionInfoGui") :: ScreenGui
local versionLabel = versionInfoGui:WaitForChild("TextLabel") :: TextLabel

versionLabel.Text = `V-{game.PlaceVersion}`

print(game.PlaceVersion)
