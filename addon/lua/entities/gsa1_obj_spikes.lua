-- G-SA1 Spikes (1.0.0-beta2, lane b2-o-state; sadc docs/research/gsa1_100_plan.md 3.4, gsa1_100_set.md 3.5): the game's spikes (SET type 18, O TOGE, objexec 8C0682A0): they hurt and scatter your rings; X and Z number
-- make the field (at most 16 x 16), its orientation a raw rotation word.
-- Its NetworkVars come from feat/sh_objects.lua's O.ROWS / O.CLASS_VARS (entities/gsa1_base.lua); the module
-- (feature "objects" 4) hands it to libsa1 as a SET record, and the game's own code runs it in each character's world.
-- Hidden from the spawn menu while the module cannot run its type (feat/cl_objects.lua O.Availability).
AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "gsa1_base"
ENT.PrintName = "Spikes"
ENT.Author = "G-SA1"
ENT.Information = "The game's spikes: they hurt and scatter your rings (X number, Z number and Orientation in Edit Properties)"
ENT.Category = "G-SA1"
ENT.Spawnable = true
ENT.Editable = true
ENT.GSA1Object = true
ENT.ScriptedEntityType = "gsa1_object"
-- the spawn icon until feat/cl_objicons.lua draws the real object from the disc (no drawn picture ships for 1.0's classes)
ENT.IconOverride = "icon16/error.png"