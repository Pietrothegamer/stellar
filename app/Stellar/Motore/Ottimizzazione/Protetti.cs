using System;
using System.Collections.Generic;

namespace Stellar;

// Processi che Stellar non chiude, non rallenta e non tocca mai
public static class Protetti
{
    static readonly HashSet<string> Nomi = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
    {
        "explorer", "dwm", "csrss", "winlogon", "wininit", "lsass", "services", "smss", "svchost", "system", "idle",
        "registry", "fontdrvhost", "sihost", "ctfmon", "taskhostw", "audiodg", "searchhost", "startmenuexperiencehost",
        "shellexperiencehost", "runtimebroker", "securityhealthservice", "msmpeng", "nissrv", "spoolsv", "conhost",
        "stellar", "powershell", "pwsh", "wscript", "steam", "steamwebhelper", "steamservice", "eadesktop", "eabackgroundservice",
        "epicgameslauncher", "epicwebhelper", "galaxyclient", "xboxpcapp", "gamingservices", "gamingservicesnet",
        "easyanticheat", "easyanticheat_eos", "beservice", "vgc", "vgtray", "javelin", "nvcontainer", "nvdisplay.container",
        "amdrsserv", "radeonsoftware",
        "mpdefendercoreservice", "mpcmdrun", "smartscreen", "securityhealthsystray", "sgrmbroker", "lsaiso", "wudfhost", "dllhost",
        "searchindexer", "searchapp", "searchprotocolhost", "searchfilterhost", "textinputhost", "applicationframehost", "lockapp",
        "logonui", "userinit", "unsecapp", "wmiprvse", "dashost", "tiworker", "trustedinstaller", "wuauclt", "mousocoreworker",
        "memory compression", "secure system", "igfxem", "igfxhk", "igfxtray", "igfxcuiservice",
        // touchpad: Synaptics, Elan, Alps, Asus
        "syntpenh", "syntphelper", "syntpenhservice", "syntplpr", "etdctrl", "etdctrlhelper", "etdservice", "etdtouch", "etdgesture",
        "apoint", "apntex", "apmsgfwd", "hidfind", "hidmonitorsvc", "asustpcenter", "asustploader", "asustphelper", "asusptpservice",
        // tastiera, mouse e tasti funzione: Logitech, Razer, Corsair, SteelSeries, Lenovo, HP
        "lcore", "lghub", "lghub_agent", "lghub_system_tray", "lghub_updater", "logioptions", "logioptionsmgr", "logioptionsplus", "logioptionsplus_agent",
        "razer synapse service", "razer synapse service process", "rzsdkservice", "razercentralservice", "razer synapse 3", "razerappengine", "icue", "corsair.service",
        "steelseriesengine", "steelseriesgg", "tposd", "tphkload", "tphkmgr", "tpnumlkd", "shtctky", "hotkeyserviceuwp", "lenovoutilityservice",
        // audio: Realtek, Nahimic, Waves, Dolby, Conexant, Sonar, Voicemeeter
        "rtkngui64", "ravcpl64", "ravbg64", "rthdvcpl", "rtkauduservice64", "rtkaudioservice64", "rtkbtmanserv", "nahimicservice", "nahimicsvc32", "nahimicsvc64", "nahimic3",
        "wavessvc64", "wavessyssvc64", "maxxaudiopro", "dolbydax2api", "dolbydax2desktopui", "dax3api", "cxaudmsg64", "cxutilsvc", "smartaudio3", "sa3",
        "steelseriessonar", "voicemeeter", "voicemeeterpro", "voicemeeter8",
    };

    static readonly HashSet<string> Barriere = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
    { "easyanticheat", "easyanticheat_eos", "beservice", "bedaisy", "vgc", "vgtray", "javelin", "faceit", "eac_launcher" };

    public static bool Contiene(string nome) => Nomi.Contains(nome);
    public static bool AntiCheat(string nome) => Barriere.Contains(nome);
}
