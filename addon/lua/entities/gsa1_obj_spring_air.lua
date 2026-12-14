-- G-SA1 Air Spring (1.0.0-beta2, lane b2-o-gsa1; sadc docs/research/gsa1_100_plan.md 3.4, gsa1_100_set.md 3.5): the game's air spring (SET type 10, SPRINGB, objexec 8C065EE4), in the air where you aim, turned like the entity:
-- it throws the character along its axis and takes the controls away for its No-control steps.
-- Its NetworkVars come from feat/sh_objects.lua's O.ROWS / O.CLASS_VARS (entities/gsa1_base.lua); the module
-- (feature "objects" 4) hands it to libsa1 as a SET record, and the game's own code runs it in each character's world.
-- Hidden from the spawn menu while the module cannot run its type (feat/cl_objects.lua O.Availability).
AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "gsa1_base"
ENT.PrintName = "Air Spring"
ENT.Author = "G-SA1"
ENT.Information = "The game's air spring: it throws your character along its line (No-control steps, Add Y speed in Edit Properties)"
ENT.Category = "G-SA1"
ENT.Spawnable = true
ENT.Editable = true
ENT.GSA1Object = true
ENT.ScriptedEntityType = "gsa1_object"
-- the spawn icon until feat/cl_objicons.lua draws the real object from the disc (no drawn picture ships for 1.0's classes)
ENT.IconOverride = "icon16/arrow_up.png"
