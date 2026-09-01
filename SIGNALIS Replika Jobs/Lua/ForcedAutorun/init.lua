Replika = {
    Path = table.pack(...)[1]
}

if SERVER or not Game.IsMultiplayer then
    dofile(Replika.Path .. "/Lua/Scripts/sv_init.lua")
end

if CLIENT then
    dofile(Replika.Path .. "/Lua/Scripts/cl_init.lua")
end