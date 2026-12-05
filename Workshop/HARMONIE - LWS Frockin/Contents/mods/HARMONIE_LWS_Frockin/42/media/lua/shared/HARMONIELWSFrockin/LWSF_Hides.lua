--[[
    HARMONIE - LWS: Frockin -- our fashion slots hide Frockin Backstage!'s own
    body locations too (LWS 1.4.0 LWS.addHides). Frockin puts some clothes on
    locations of its own (FcknSpldr:JacketShort, :JacketOpen, :BathRobeCoat,
    :SweaterShort, :SweaterHatShort, :Belt_Low, :LeftLeg, :RightLeg); without
    a hide rule a real Frockin item there (another volume this add-on does
    not convert yet, an item a player still wears for the 10 s until it is
    converted) would poke through a fashion piece of that slot. Frockin
    Backstage! calls BodyLocations.reset(), so LWS re-applies the rules at
    OnGameBoot, OnGameStart and OnServerStarted and logs any it cannot find.
]]--

require "HARMONIELifeWithStyle/LWS_BodyLocations"
require "HARMONIELWSFrockin/LWSF_Data"

if LWS and LWS.addHides and LWSF and LWSF.HIDES then
    local n = 0
    for slot, names in pairs(LWSF.HIDES) do
        n = n + (LWS.addHides(slot, names, "HARMONIE_LWS_Frockin") or 0)
    end
    LWS.log("Frockin", "%d Frockin Backstage! body locations hidden by our slots", n)
else
    print("[HARMONIE_LWS][Frockin] LWS.addHides missing (Life With Style older than 1.4.0?) -- Frockin's own body locations are not hidden")
end
