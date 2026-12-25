' Avvia Stellar Launcher senza finestra del terminale
' Argomenti: /min = si apre ridotto a icona (avvio con Windows)
Set sh  = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
dir = fso.GetParentFolderName(WScript.ScriptFullName)
extra = ""
For Each a In WScript.Arguments
  If LCase(a) = "/min" Then
    extra = extra & " -Minimized"
  ElseIf LCase(a) = "/restart" Then
    extra = extra & " -Restart"
  End If
Next
cmd = "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & dir & "\Stellar_Launcher.ps1""" & extra
sh.Run cmd, 0, False
