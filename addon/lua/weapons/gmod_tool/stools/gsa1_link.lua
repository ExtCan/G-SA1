-- G-SA1 Link tool (Tools > G-SA1 > Link; 1.0.0-beta2, lane b2-o-state; sadc docs/research/gsa1_100_plan.md 3.5,
-- gsa1_100_set.md 11.3): the one thing the game's objects need that cannot be done by hand.
--   * click a Rocket, then a place: its target (a point relative to the rocket, so a rocket moved with the Physics Gun or
--     pasted moves its target with it; feat/sh_objects.lua's row "rel");
--   * click a Switch, then a listener (a Switch Ring Line, either, another switch, or a rocket, which becomes armed by it):
--     the switch's ID; the switch stays chosen, so several listeners can be clicked one after the other;
--   * click Jump Panels in the order you fly them: 0, 1, 2 ... (a chain holds ten: the game turns 10 and up into 0, so the
--     tool warns at the tenth and takes no more).
-- Each click that changes something is one undo block ("Undone G-SA1 link"). Right-click or reload: start over. The rules
-- are feat/sh_objstate.lua's S.LinkClick (tests/feat_link_test.lua).
TOOL.Category = "G-SA1"
TOOL.Name = "#tool.gsa1_link.name"
TOOL.Command = nil
TOOL.ConfigName = ""
TOOL.Information = {
    { name = "left" },
    { name = "right" },
    { name = "reload" },
}

if CLIENT and language and language.Add then
    language.Add("tool.gsa1_link.name", "Link")
    language.Add("tool.gsa1_link.desc", "Aim a rocket, give a switch's listeners its ID, put jump panels in order")
    language.Add("tool.gsa1_link.left", "A rocket, then a place / a switch, then a listener / jump panels in order")
    language.Add("tool.gsa1_link.right", "Start over")
    language.Add("tool.gsa1_link.reload", "Start over")
    language.Add("Undone_gsa1_link", "Undone G-SA1 link")
end

local function S() return GSA1 and GSA1.ObjState end

-- the tool's own choice (one tool object per player)
function TOOL:GSA1State()
    self.gsa1Link = self.gsa1Link or {}
    return self.gsa1Link
end

local function say(ply, msg)
    if IsValid(ply) and ply.ChatPrint then ply:ChatPrint("G-SA1 Link: " .. tostring(msg)) end
end

-- the entity a click hit, if it is a G-SA1 object (else nil: a place in the world)
local function hit_object(tr)
    local ent = tr and tr.Entity
    if not (ent and IsValid(ent)) then return nil end
    if ent.GSA1Object ~= true then return nil end
    return ent
end

function TOOL:LeftClick(tr)
    if CLIENT then return true end
    local OS = S()
    if not (OS and OS.LinkClick) then return false end
    local ply = self:GetOwner()
    local msg, changes = OS.LinkClick(self:GSA1State(), hit_object(tr), tr and tr.HitPos)
    if changes and #changes > 0 and undo then
        undo.Create("gsa1_link")
        undo.AddFunction(function(tab, list) OS.LinkUndo(list) end, changes)
        undo.SetCustomUndoText("Undone G-SA1 link")
        undo.SetPlayer(ply)
        undo.Finish()
    end
    say(ply, msg)
    return true
end

function TOOL:RightClick(tr)
    if CLIENT then return true end
    local OS = S()
    if OS and OS.LinkReset then OS.LinkReset(self:GSA1State()) end
    say(self:GetOwner(), "start over: click a rocket, a switch or a jump panel")
    return true
end

function TOOL:Reload(tr)
    return self:RightClick(tr)
end

function TOOL.BuildCPanel(panel)
    panel:Help("Click a Rocket, then a place: the rocket flies you there (the target moves with the rocket).")
    panel:Help("Click a Switch, then a Switch Ring Line, a rocket or another switch: they take the switch's ID (a rocket "
        .. "becomes armed: it launches only while the switch is on; armed rockets read IDs 0 to 15). Click more listeners, "
        .. "then right-click.")
    panel:Help("Click Jump Panels in the order you fly them: they are numbered 0, 1, 2 ... A chain holds 10 panels; jump "
        .. "onto panel 0 to fly the chain.")
    panel:Help("Each click is one undo. Right-click or reload: start over.")
end
