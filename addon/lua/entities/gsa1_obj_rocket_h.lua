-- G-SA1 Rocket (1.0.0-beta2, lane b2-o-state; sadc docs/research/gsa1_100_plan.md 3.4, gsa1_100_set.md 3.5): the game's rocket that flies along (SET type 21 Rocket H; armed: type 23 Rocket HS, the
-- Armed box, which launches only while its switch is on). Grab it and it flies you to its target, a point relative to it
-- (Tools > G-SA1 > Link: click it, then a place), so a moved rocket moves its target. E-102 and Big have no ride in the
-- game (their request handlers have no case 20, plan 3.4 R100.11): it flies off without them.
-- Its NetworkVars come from feat/sh_objects.lua's O.ROWS / O.CLASS_VARS (entities/gsa1_base.lua); the module
-- (feature "objects" 4) hands it to libsa1 as a SET record, and the game's own code runs it in each character's world.
-- Hidden from the spawn menu while the module cannot run its type (feat/cl_objects.lua O.Availability).
AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "gsa1_base"
ENT.PrintName = "Rocket"
ENT.Author = "G-SA1"
ENT.Information = "The game's rocket: grab it and it flies you to its target (Tools > G-SA1 > Link: click it, then a place). It cannot carry E-102 or Big: the game has no ride for them, so it flies off without you"
ENT.Category = "G-SA1"
ENT.Spawnable = true
ENT.Editable = true
ENT.GSA1Object = true
ENT.ScriptedEntityType = "gsa1_object"
-- the spawn icon until feat/cl_objicons.lua draws the real object from the disc (no drawn picture ships for 1.0's classes)
ENT.IconOverride = "icon16/lightning.png"