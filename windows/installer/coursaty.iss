; Coursaty (كورساتي) Windows installer — Inno Setup 6.
; Build it with tool\build_windows_installer.ps1, which builds the app,
; prepares the files and passes AppVersion / SourceDir / OutputDir here.
;
; ⚠️ Never change AppId: Windows uses it to recognise the installed app, so a
; new installer updates it in place instead of installing a second copy.
; ⚠️ The app's data (session, downloads, notes and their key) lives in
; %APPDATA%\Coursaty, outside the install folder: installing, updating and
; uninstalling never touch it.

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#ifndef SourceDir
  #define SourceDir "..\..\build\windows\installer\staging"
#endif
#ifndef OutputDir
  #define OutputDir "..\..\build\windows\installer"
#endif

#define AppName "كورساتي"
#define AppExe "Coursaty.exe"

[Setup]
AppId={{4B7550D8-A3D6-43F7-9EBC-D1150B2623F3}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher=Coursaty
VersionInfoVersion={#AppVersion}
VersionInfoProductName=Coursaty
VersionInfoDescription=Coursaty Setup
; Per user, no administrator needed (students' and teachers' own PCs);
; the first page lets someone with admin rights install for everyone.
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
DefaultDirName={autopf}\Coursaty
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
UsePreviousAppDir=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#AppExe}
UninstallDisplayName={#AppName}
OutputDir={#OutputDir}
OutputBaseFilename=Coursaty-Setup-{#AppVersion}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
; An open app is closed before its files are replaced (update while running).
CloseApplications=yes
RestartApplications=no

[Languages]
#if FileExists(CompilerPath + "Languages\Arabic.isl")
Name: "arabic"; MessagesFile: "compiler:Languages\Arabic.isl"
#endif
Name: "english"; MessagesFile: "compiler:Default.isl"

[CustomMessages]
arabic.DesktopIcon=إنشاء اختصار على سطح المكتب
arabic.LaunchApp=تشغيل كورساتي
english.DesktopIcon=Create a desktop shortcut
english.LaunchApp=Launch Coursaty

[Tasks]
Name: "desktopicon"; Description: "{cm:DesktopIcon}"

[InstallDelete]
; Files of an older version that the new one no longer ships.
Type: filesandordirs; Name: "{app}\data"

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExe}"; Description: "{cm:LaunchApp}"; Flags: nowait postinstall skipifsilent
