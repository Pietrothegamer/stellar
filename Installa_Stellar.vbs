' Installa Stellar Launcher: doppio clic su questo file.
' Copia il programma in %LOCALAPPDATA%\Programs\StellarLauncher e crea l'icona
' sul desktop e nel menu Start. I dati (libreria, ore, impostazioni) non vengono toccati.
Option Explicit
Dim sh, fso, src, dest, files, f, lnk, desktop, startMenu
Set sh  = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")

src  = fso.GetParentFolderName(WScript.ScriptFullName)
dest = sh.ExpandEnvironmentStrings("%LOCALAPPDATA%") & "\Programs\StellarLauncher"

files = Array("Stellar_Launcher.ps1", "Stellar_Core.ps1", "Stellar_UI.ps1", "Avvia_Stellar.vbs", "Stellar_Logo.png", "Stellar.ico", "update.json", "stellar_online.json")
For Each f In files
  If Not fso.FileExists(src & "\" & f) Then
    MsgBox "Manca il file " & f & " nella cartella:" & vbCrLf & src & vbCrLf & vbCrLf & _
           "Estrai tutto lo ZIP prima di installare.", vbExclamation, "Stellar Launcher"
    WScript.Quit 1
  End If
Next

If Not fso.FolderExists(sh.ExpandEnvironmentStrings("%LOCALAPPDATA%") & "\Programs") Then fso.CreateFolder sh.ExpandEnvironmentStrings("%LOCALAPPDATA%") & "\Programs"
If Not fso.FolderExists(dest) Then fso.CreateFolder dest
If LCase(src) <> LCase(dest) Then
  For Each f In files
    fso.CopyFile src & "\" & f, dest & "\" & f, True
  Next
End If

' Toglie il blocco "file scaricato da Internet", cosi' Windows non chiede conferma a ogni avvio
sh.Run "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -Command ""Get-ChildItem -LiteralPath '" & dest & "' | Unblock-File""", 0, True

desktop   = sh.SpecialFolders("Desktop")
startMenu = sh.SpecialFolders("Programs")
For Each lnk In Array(desktop & "\Stellar Launcher.lnk", startMenu & "\Stellar Launcher.lnk")
  With sh.CreateShortcut(lnk)
    .TargetPath       = sh.ExpandEnvironmentStrings("%WINDIR%") & "\System32\wscript.exe"
    .Arguments        = """" & dest & "\Avvia_Stellar.vbs"""
    .WorkingDirectory = dest
    .IconLocation     = dest & "\Stellar.ico, 0"
    .Description      = "Stellar Launcher"
    .Save
  End With
Next

If MsgBox("Stellar Launcher installato!" & vbCrLf & vbCrLf & _
          "Trovi l'icona sul desktop e nel menu Start." & vbCrLf & _
          "I tuoi giochi, le ore e le impostazioni restano quelli di prima." & vbCrLf & _
          "Da ora si aggiorna da solo quando lo apri." & vbCrLf & vbCrLf & _
          "Lo apro adesso?", vbYesNo + vbInformation, "Stellar Launcher") = vbYes Then
  sh.Run """" & sh.ExpandEnvironmentStrings("%WINDIR%") & "\System32\wscript.exe"" """ & dest & "\Avvia_Stellar.vbs""", 1, False
End If
