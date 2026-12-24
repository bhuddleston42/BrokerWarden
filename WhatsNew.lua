-- Generated from CHANGELOG.md by tools/release-notes.cjs --write.
local addon, ns = ...
local notes = {
    {"version", "0.4.2"},
    {"heading", "New"},
    {"item", "Open What's New in settings to read recent changes in game."},
    {"version", "0.4.1"},
    {"item", "Fit paired readouts in narrow docks. Preserve coin icons, button sizes and drag targets while fitting long captions."},
}
function ns.ShowWhatsNew()
    LibStub("StewardProfiles-1.0"):ShowNews(addon, "Broker Steward", notes)
end
