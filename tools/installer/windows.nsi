; Karton shahar Windows installer (per user, no admin rights needed).
; makensis -DVERSION=0.11 -DSOURCE=build/windows/KartonShahar.exe -DOUTFILE=... tools/installer/windows.nsi
Unicode true
!include "MUI2.nsh"

!ifndef VERSION
  !define VERSION "0.0"
!endif
Name "Karton shahar ${VERSION}"
OutFile "${OUTFILE}"
InstallDir "$LOCALAPPDATA\Programs\Karton Shahar"
InstallDirRegKey HKCU "Software\KartonShahar" "InstallDir"
RequestExecutionLevel user
SetCompressor /SOLID lzma
BrandingText "Karton shahar ${VERSION}"

!define MUI_ICON "icon.ico"
!define MUI_UNICON "icon.ico"
!define MUI_ABORTWARNING
!define MUI_FINISHPAGE_RUN "$INSTDIR\KartonShahar.exe"
!define MUI_FINISHPAGE_RUN_TEXT "Karton shaharni ishga tushirish"
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "Uzbek"

!define UNINSTALL_KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\KartonShahar"

Section "Karton shahar"
  SetOutPath "$INSTDIR"
  ; An update replaces the game; settings live in %APPDATA%\Godot and stay.
  File "/oname=KartonShahar.exe" "${SOURCE}"
  ; Left by the in-game updater (scripts/updater.gd) when the old game could not delete it yet.
  Delete "$INSTDIR\KartonShahar.exe.old"
  File "icon.ico"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateDirectory "$SMPROGRAMS\Karton Shahar"
  CreateShortcut "$SMPROGRAMS\Karton Shahar\Karton shahar.lnk" "$INSTDIR\KartonShahar.exe" "" "$INSTDIR\icon.ico"
  CreateShortcut "$SMPROGRAMS\Karton Shahar\O'chirish.lnk" "$INSTDIR\Uninstall.exe"
  CreateShortcut "$DESKTOP\Karton shahar.lnk" "$INSTDIR\KartonShahar.exe" "" "$INSTDIR\icon.ico"
  WriteRegStr HKCU "Software\KartonShahar" "InstallDir" "$INSTDIR"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayName" "Karton shahar"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "Publisher" "Karton shahar"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayIcon" "$INSTDIR\icon.ico"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegDWORD HKCU "${UNINSTALL_KEY}" "NoModify" 1
  WriteRegDWORD HKCU "${UNINSTALL_KEY}" "NoRepair" 1
SectionEnd

Section "Uninstall"
  Delete "$INSTDIR\KartonShahar.exe"
  Delete "$INSTDIR\KartonShahar.exe.old"
  Delete "$INSTDIR\icon.ico"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  Delete "$SMPROGRAMS\Karton Shahar\Karton shahar.lnk"
  Delete "$SMPROGRAMS\Karton Shahar\O'chirish.lnk"
  RMDir "$SMPROGRAMS\Karton Shahar"
  Delete "$DESKTOP\Karton shahar.lnk"
  DeleteRegKey HKCU "${UNINSTALL_KEY}"
  DeleteRegKey HKCU "Software\KartonShahar"
  ; Downloaded updates go; settings and the profile picture (same folder) stay.
  RMDir /r "$APPDATA\Godot\app_userdata\Karton Shahar\update"
SectionEnd
