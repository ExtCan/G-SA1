-- G-SA1 Switch (1.0.0-beta2, lane b2-o-state; sadc docs/research/gsa1_100_plan.md 3.4, gsa1_100_set.md 3.5): the game's switch (SET type 15, O SWITCH, objexec 8C067480). Stand on it: it clicks; a Switch Ring Line
-- or an armed rocket with the same Switch ID listens (Tools > G-SA1 > Link). Its flags are shared through the server
-- (feat/*_objstate.lua, gsa1_sv_set_switch_shared).
-- Its NetworkVars come from feat/sh_objects.lua's O.ROWS / O.CLASS_VARS (entities/gsa1_base.lua); the module
-- (feature "objects" 4) hands it to libsa1 as a SET record, and the game's own code runs it in each character's world.
-- Hidden from the spawn menu while the module cannot run its type (feat/cl_objects.lua O.Availability).
AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "gsa1_base"
ENT.PrintName = "Switch"
ENT.Author = "G-SA1"
ENT.Information = "The game's switch: stand on it; a Switch Ring Line or an armed rocket with the same Switch ID listens (Kind, Switch ID and Timer in Edit Properties; Tools > G-SA1 > Link)"
ENT.Category = "G-SA1"
ENT.Spawnable = true
ENT.Editable = true
ENT.GSA1Object = true
ENT.ScriptedEntityType = "gsa1_object"
-- the spawn icon until feat/cl_objicons.lua draws the real object from the disc (no drawn picture ships for 1.0's classes)
ENT.IconOverride = "icon16/control_play.png"