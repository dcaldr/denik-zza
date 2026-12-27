; Inno Setup Script pro aplikaci Deník ZZA
; Dokumentace: https://jrsoftware.org/ishelp/

#define MyAppName "Deník ZZA"
#define MyAppPublisher "Dan Caldr"
#define MyAppURL "https://github.com/dcaldr/denik-zza"
#define MyAppSupportURL "https://github.com/dcaldr/denik-zza/issues"
#define MyAppUpdatesURL "https://github.com/dcaldr/denik-zza/releases"
#define MyAppExeName "denik_zza.exe"
#define MyAppBuildDir "..\..\build\windows\x64\runner\Release"
#define MyAppIcon "..\runner\resources\app_icon.ico"

; Automatické načtení verze:
; Pokud není MyAppVersion definována přes parametr /DMyAppVersion=...,
; načte se přímo ze záhlaví zkompilovaného denik_zza.exe pomocí GetFileVersion
#ifndef MyAppVersion
  #define MyAppVersion GetFileVersion(MyAppBuildDir + "\" + MyAppExeName)
#endif

[Setup]
; Unikátní identifikátor aplikace sjednocený s Android applicationId
AppId=com.github.dcaldr.denik_zza
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
AppSupportURL={#MyAppSupportURL}
AppUpdatesURL={#MyAppUpdatesURL}

; Instalace do nativního 64bitového Program Files
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

DefaultDirName={autopf}\{#MyAppName}
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
AllowNoIcons=yes
OutputDir=..\..\build\installer
OutputBaseFilename=DenikZZA_Setup_v{#MyAppVersion}
SetupIconFile={#MyAppIcon}
UninstallDisplayIcon={app}\{#MyAppExeName}
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern

; DŮLEŽITÉ: Bezpečnost dat má přednost před agresivitou!
; ZDE NIKDY NENASTAVOVAT CloseApplications=force!
; Uživatel může mít v Deníku ZZA rozepsaný zdravotnický záznam.
; Nastavení 'yes' využívá Windows Restart Manager a v případě potřeby slušně vyzve uživatele
; k uložení rozpracované práce a zavření aplikace.
CloseApplications=yes
CloseApplicationsFilter={#MyAppExeName}
RestartApplications=yes

[Languages]
Name: "czech"; MessagesFile: "compiler:Languages\Czech.isl"

[Tasks]
; Ikona na ploše je ve výchozím stavu ZAPNUTÁ (checkedonce), uživatel ji může v GUI odškrtnout
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: checkedonce

[Files]
; Zkopírování všech vygenerovaných souborů z Flutter release složky
Source: "{#MyAppBuildDir}\{#MyAppExeName}"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#MyAppBuildDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs; Excludes: "*.msix,*.pdb,*.exp,*.lib"

[Icons]
; Zástupce v nabídce Start (vždy)
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; IconFilename: "{app}\{#MyAppExeName}"
Name: "{group}\{cm:UninstallProgram,{#MyAppName}}"; Filename: "{uninstallexe}"
; Zástupce na ploše (řízený taskem desktopicon, by default zapnutý)
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; IconFilename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
; Volitelná možnost spustit aplikaci po dokončení instalace
Description: "{cm:LaunchProgram,{#MyAppName}}"; Filename: "{app}\{#MyAppExeName}"; Flags: nowait postinstall skipifsilent

[Code]
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  UserDataPath: string;
begin
  if CurUninstallStep = usPostUninstall then
  begin
    UserDataPath := ExpandConstant('{userdocs}\{#MyAppName}');
    if DirExists(UserDataPath) then
    begin
      // DŮLEŽITÉ: Bezpečnost dat má přednost! Výchozí volba je "Ne" (ponechat data).
      // Uživatel je dotázán na smazání složky v Dokumentech pouze při interaktivní odinstalaci.
      if SuppressibleMsgBox(
        'Přejete si smazat také zdravotnické záznamy a data Deníku ZZA uložená ve složce Dokumenty?' + #13#10 + #13#10 +
        'Zvolte "Ne", pokud si přejete data ponechat pro budoucí použití či zálohu.',
        mbConfirmation, MB_YESNO or MB_DEFBUTTON2, IDNO) = IDYES then
      begin
        DelTree(UserDataPath, True, True, True);
      end;
    end;
  end;
end;
