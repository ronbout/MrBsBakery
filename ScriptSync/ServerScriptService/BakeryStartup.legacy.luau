--!strict
local Progress = require(script.Parent.BakeryProgress)
local Equipment = require(script.Parent.BakeryEquipment)
local Orders = require(script.Parent.BakeryOrders)

Progress.start()
local connections = Orders.start()
Equipment.start(connections)
