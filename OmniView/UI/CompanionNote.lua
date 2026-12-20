local _,ns=...
-- R4-205/R4-206/R4-207 (owner 20.12.2026): one place for everything OmniView says when it offers the Companion.
-- The link starts the download directly. The honest notice about the Windows warning stands wherever the Companion
-- is offered. Setup uses installation evidence, support and export use the latest observed signal.
local C={}
ns.UI=ns.UI or {}
ns.UI.CompanionNote=C
local TEXT={
    de={CMP_WARN="Windows warnt beim ersten Start? Das ist normal. OmniView ist das Hobbyprojekt einer einzelnen Person, gebaut mit KI. Die Signatur, mit der Windows einem Programm vertraut, kostet Geld, das ich dafür gerade nicht habe. Vielleicht kommt sie später.\nZum Starten: „Weitere Informationen“, dann „Trotzdem ausführen“.\nDu bist unsicher? Lass vorher einen Virenscanner über die Datei laufen. Der Quellcode ist öffentlich, und OmniView funktioniert auch ohne den Companion.",
        CMP_WARN_SHORT="Windows warnt beim ersten Start, weil die Signatur Geld kostet, das ich als Hobbyentwickler nicht habe. „Weitere Informationen“, dann „Trotzdem ausführen“. Unsicher? Vorher mit einem Virenscanner prüfen.",
        CMP_LINK="Download-Link für den Companion",CMP_COPY="Strg+C kopiert den Link. Im Browser eingefügt, startet der Download sofort."},
    en={CMP_WARN="Windows shows a warning at the first start? That is normal. OmniView is the hobby project of a single person, built with AI. The signature that makes Windows trust a program costs money I cannot spare for it right now. Maybe later.\nTo start it: \"More info\", then \"Run anyway\".\nNot sure? Let a virus scanner check the file first. The source code is public, and OmniView also works without the Companion.",
        CMP_WARN_SHORT="Windows warns at the first start because the signature costs money I do not have as a hobby developer. \"More info\", then \"Run anyway\". Not sure? Check the file with a virus scanner first.",
        CMP_LINK="Download link for the Companion",CMP_COPY="Ctrl+C copies the link. Pasted into a browser, the download starts at once."},
}
for lang,t in pairs(TEXT) do for k,v in pairs(t) do ns.Locale.TEXT[lang][k]=v end end
local function T(...) return ns.Locale.get(...) end

-- Installed: it runs, it left a receipt for this game account, or its heartbeat file is there (even when closed).
function C.installed()
    local F=ns.Forecast
    if F and F.companion and F.companion() then return true end
    local d=rawget(_G,"OmniViewSafety")
    return type(ns.CompanionReads)=="table" or type(d)=="table" and type(d.companion)=="table"
end
function C.offer()
    local F=ns.Forecast
    return not (F and F.companionRunning and F.companionRunning())
end
function C.url() return ns.constants.COMPANION_URL end
function C.text(short) return T(short and "CMP_WARN_SHORT" or "CMP_WARN") end
-- The link, selected for copying, with the notice above it.
function C.Show()
    local W=ns.UI.CopyWindow
    if W and W.ShowText then W:ShowText(C.url(),T("CMP_LINK"),T("CMP_COPY").."\n\n"..C.text()) end
end
