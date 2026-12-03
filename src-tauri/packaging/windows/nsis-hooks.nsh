!macro NSIS_HOOK_POSTINSTALL
  CopyFiles /SILENT "$INSTDIR\libs\*.dll" "$INSTDIR"
  CopyFiles /SILENT "$INSTDIR\resources\libs\*.dll" "$INSTDIR"
!macroend

!macro NSIS_HOOK_PREUNINSTALL
  FindFirst $R0 $R1 "$INSTDIR\libs\*.dll"
  nsis_remove_mysql_dlls:
  StrCmp $R1 "" nsis_remove_mysql_dlls_done
  Delete "$INSTDIR\$R1"
  FindNext $R0 $R1
  Goto nsis_remove_mysql_dlls
  nsis_remove_mysql_dlls_done:
  FindClose $R0

  FindFirst $R0 $R1 "$INSTDIR\resources\libs\*.dll"
  nsis_remove_mysql_resource_dlls:
  StrCmp $R1 "" nsis_remove_mysql_resource_dlls_done
  Delete "$INSTDIR\$R1"
  FindNext $R0 $R1
  Goto nsis_remove_mysql_resource_dlls
  nsis_remove_mysql_resource_dlls_done:
  FindClose $R0
!macroend