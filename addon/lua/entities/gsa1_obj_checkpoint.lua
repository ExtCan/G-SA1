-- G-SA1 Checkpoint (1.0.0-beta2, lane b2-o-state; sadc docs/research/gsa1_100_plan.md 3.4, gsa1_100_set.md 3.5): the game's checkpoint (SET type 14, O Save Point, objexec 8C064F40). Touch it: its lamps spin, the
-- game keeps your place and time; after a death you start again here with 0 rings (feat/*_objstate.lua: the store per character,
-- Q menu > Options > G-SA1 > Objects).
-- Its NetworkVars come from feat/sh_objects.lua's O.ROWS / O.CLASS_VARS (entities/gsa1_base.lua); the module
-- (feature "objects" 4) hands it to libsa1 as a SET record, and the game's own code runs it in each character's world.
-- Hidden from the spawn menu while the module cannot run its type (feat/cl_objects.lua O.Availability).
AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "gsa1_base"
ENT.PrintName = "Checkpoint"
ENT.Author = "G-SA1"
ENT.Information = "The game's checkpoint: touch it and its lamps spin; after a death you start again here (Options > G-SA1 > Objects)"
ENT.Category = "G-SA1"
ENT.Spawnable = true
ENT.Editable = true
ENT.GSA1Object = true
ENT.ScriptedEntityType = "gsa1_object"
-- the spawn icon until feat/cl_objicons.lua draws the real object from the disc (no drawn picture ships for 1.0's classes)
ENT.IconOverride = "icon16/flag_green.png"