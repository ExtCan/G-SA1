-- G-SA1 Jump Panel (1.0.0-beta2, lane b2-o-gsa1; sadc docs/research/gsa1_100_plan.md 3.4, gsa1_100_set.md 3.5): the game's jump panel (SET type 13, O JPanel, objexec 8C05EB76). Panels fly the character in the order of their
-- Panel number (0 first); a world without a panel 0 its kind runs makes no panel at all (set 10.4). E-102 and Big
-- do not use them, as in the game.
-- Its NetworkVars come from feat/sh_objects.lua's O.ROWS / O.CLASS_VARS (entities/gsa1_base.lua); the module
-- (feature "objects" 4) hands it to libsa1 as a SET record, and the game's own code runs it in each character's world.
-- Hidden from the spawn menu while the module cannot run its type (feat/cl_objects.lua O.Availability).
AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "gsa1_base"
ENT.PrintName = "Jump Panel"
ENT.Author = "G-SA1"
ENT.Information = "The game's jump panel: jump onto panel 0 and fly from panel to panel (Panel number in Edit Properties)"
ENT.Category = "G-SA1"
ENT.Spawnable = true
ENT.Editable = true
ENT.GSA1Object = true
ENT.ScriptedEntityType = "gsa1_object"
-- the spawn icon until feat/cl_objicons.lua draws the real object from the disc (no drawn picture ships for 1.0's classes)
ENT.IconOverride = "icon16/arrow_turn_right.png"
