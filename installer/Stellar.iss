; Installer di Stellar Launcher, creato con Inno Setup 6 (https://jrsoftware.org).
; Installa solo per l'utente attuale, senza permessi di amministratore. Non avvia comandi nascosti.
; Si crea con installer\costruisci.ps1, che passa la versione e l'elenco dei file presi da update.json.
#ifndef Versione
  #error Usa installer\costruisci.ps1
#endif

[Setup]
AppId=StellarLauncher
AppName=Stellar Launcher
; senza AppVersion: Stellar si aggiorna da solo e in "App installate" resterebbe un numero vecchio
AppVerName=Stellar Launcher
AppPublisher=Stellar
AppPublisherURL=https://stellarlauncherapp.github.io
AppSupportURL=https://github.com/Pietrothegamer/stellar
VersionInfoVersion={#Versione}
VersionInfoProductTextVersion={#Versione}
VersionInfoDescription=Installer di Stellar Launcher
PrivilegesRequired=lowest
MinVersion=10.0
; serve per usare il wscript a 64 bit
ArchitecturesInstallIn64BitMode=x64compatible
DefaultDirName={localappdata}\Programs\StellarLauncher
DisableDirPage=yes
DisableProgramGroupPage=yes
UsePreviousAppDir=no
; Stellar tiene questo mutex finche' e' aperto: installer e disinstallatore chiedono di chiuderlo
AppMutex=Local\StellarLauncher3
CloseApplications=no
OutputDir=..\dist
OutputBaseFilename=Stellar_{#Versione}
SetupIconFile=..\Stellar.ico
UninstallDisplayIcon={app}\Stellar.ico
UninstallDisplayName=Stellar Launcher
WizardStyle=modern dark
WizardSmallImageFile=..\Stellar_Logo.png

[Languages]
Name: it; MessagesFile: "compiler:Languages\Italian.isl"
Name: en; MessagesFile: "compiler:Default.isl"

[CustomMessages]
it.InUso=Un file di Stellar è usato da un altro programma:%n%1%nChiudilo e riprova. La versione di prima non è stata cambiata.
en.InUso=A Stellar file is in use by another program:%n%1%nClose it and try again. The previous version has not been changed.
it.Dati=Vuoi cancellare anche libreria, ore di gioco e impostazioni?%n%nCon No le ritrovi se reinstalli Stellar.
en.Dati=Do you also want to delete your library, play time and settings?%n%nChoose No to find them again if you reinstall Stellar.

[Tasks]
Name: desktop; Description: "{cm:CreateDesktopIcon}"

[InstallDelete]
; disinstallatore delle versioni fino alla 3.6.1
Type: files; Name: "{app}\Disinstalla_Stellar.exe"

[Files]
#sub UnFile
Source: "..\{#FileRead(Elenco)}"; DestDir: "{app}"; Flags: ignoreversion
#endsub
#define Elenco
#for {Elenco = FileOpen(FileElenco); !FileEof(Elenco); ""} UnFile
#expr FileClose(Elenco)
Source: "..\LICENSE"; DestDir: "{app}"; DestName: "LICENSE.txt"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\Stellar Launcher"; Filename: "{sys}\wscript.exe"; Parameters: """{app}\Avvia_Stellar.vbs"""; WorkingDir: "{app}"; IconFilename: "{app}\Stellar.ico"; Comment: "Stellar Launcher"; AppUserModelID: "Pietrothegamer.StellarLauncher"
Name: "{autodesktop}\Stellar Launcher"; Filename: "{sys}\wscript.exe"; Parameters: """{app}\Avvia_Stellar.vbs"""; WorkingDir: "{app}"; IconFilename: "{app}\Stellar.ico"; Comment: "Stellar Launcher"; AppUserModelID: "Pietrothegamer.StellarLauncher"; Tasks: desktop

[Registry]
; voce in "App installate" delle versioni fino alla 3.6.1
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Uninstall\StellarLauncher"; ValueType: none; Flags: deletekey dontcreatekey
; avvio con Windows, se acceso dalle impostazioni di Stellar: si toglie solo disinstallando
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: none; ValueName: "StellarLauncher"; Flags: uninsdeletevalue dontcreatekey

[Run]
Filename: "{sys}\wscript.exe"; Parameters: """{app}\Avvia_Stellar.vbs"""; WorkingDir: "{app}"; Description: "{cm:LaunchProgram,Stellar Launcher}"; Flags: postinstall nowait skipifsilent

[UninstallDelete]
; versioni precedenti salvate dagli aggiornamenti
Type: filesandordirs; Name: "{app}\backup"
Type: dirifempty; Name: "{app}"

[Code]
// Se un file e' bloccato mi fermo prima di cambiare qualcosa
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  R: TFindRec;
  S: TFileStream;
begin
  Result := '';
  if FindFirst(ExpandConstant('{app}\*'), R) then
  try
    repeat
      if R.Attributes and FILE_ATTRIBUTE_DIRECTORY = 0 then
      try
        S := TFileStream.Create(ExpandConstant('{app}\') + R.Name, fmOpenReadWrite or fmShareExclusive);
        S.Free;
      except
        Result := FmtMessage(CustomMessage('InUso'), [R.Name]);
      end;
    until (Result <> '') or not FindNext(R);
  finally
    FindClose(R);
  end;
end;

procedure CurUninstallStepChanged(Passo: TUninstallStep);
var
  D: String;
begin
  D := ExpandConstant('{userappdata}\StellarLauncher');
  if (Passo = usPostUninstall) and not UninstallSilent and DirExists(D) then
    if MsgBox(CustomMessage('Dati'), mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES then
      DelTree(D, True, True, True);
end;
