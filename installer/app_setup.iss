; Script generated for Windows Installer (Inno Setup 6.x)
; Defaults are configured for term_template and can be overridden via ISCC /D flags
; (e.g., installer\build_installer.ps1 reads name/version from pubspec.yaml automatically).

#ifndef MyAppName
  #define MyAppName "Term Template"
#endif
#ifndef MyAppVersion
  #define MyAppVersion "0.2.1"
#endif
#ifndef MyAppPublisher
  #define MyAppPublisher "Thountech"
#endif
#ifndef MyAppExeName
  #define MyAppExeName "term_template.exe"
#endif
#ifndef MyAppOutputBaseFilename
  #define MyAppOutputBaseFilename "term_template_Setup_v" + MyAppVersion
#endif

[Setup]
; NOTE: The value of AppId uniquely identifies this application.
; Generate a new GUID when creating a new application from this template.
AppId={{2A39E8E3-AC9D-4F5C-9880-22F063A5ABB3}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppName} {#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={autopf}\{#MyAppName}
UninstallDisplayIcon={app}\{#MyAppExeName}
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
OutputDir=.
OutputBaseFilename={#MyAppOutputBaseFilename}
SetupIconFile=..\windows\runner\resources\app_icon.ico
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "korean"; MessagesFile: "compiler:Languages\Korean.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "..\build\windows\x64\runner\Release\{#MyAppExeName}"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; IconFilename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; IconFilename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#StringChange(MyAppName, '&', '&&')}}"; Flags: nowait postinstall skipifsilent
