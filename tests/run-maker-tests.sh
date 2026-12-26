#!/bin/sh
# Builds the face maker by itself and tests it. Run from the project folder in Git Bash. Add "engine" to skip the window.
CSC=/c/Windows/Microsoft.NET/Framework64/v4.0.30319/csc.exe; WPF='C:\Windows\Microsoft.NET\Framework64\v4.0.30319\WPF'
export MSYS2_ARG_CONV_EXCL='*'
mkdir -p build/maker-agent
$CSC /nologo /warn:4 '/out:build\maker-agent\makertests.exe' /r:System.Drawing.dll 'src\FaceImage.cs' 'src\SafeFile.cs' 'src\Maker\*.cs' 'tests\MakerTests.cs' || exit 1
build/maker-agent/makertests.exe || exit 1
[ "$1" = engine ] && exit 0
# named like the app, because the window's looks refer to that program
$CSC /nologo /warn:4 /target:winexe '/out:build\maker-agent\Pixoo Faces.exe' '/win32manifest:assets\app.manifest' '/resource:src\App\MainWindow.xaml,MainWindow.xaml' '/resource:src\App\Maker\Maker.xaml,Maker.xaml' \
  "/r:$WPF\\PresentationCore.dll" "/r:$WPF\\PresentationFramework.dll" "/r:$WPF\\WindowsBase.dll" "/r:$WPF\\UIAutomationTypes.dll" "/r:$WPF\\UIAutomationProvider.dll" /r:System.Xaml.dll /r:System.Drawing.dll \
  'src\FaceImage.cs' 'src\SafeFile.cs' 'src\Log.cs' 'src\App\Shell.cs' 'src\App\Visuals.cs' 'src\Maker\*.cs' 'src\App\Maker\*.cs' 'tests\MakerHost.cs' || exit 1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/maker-ui.ps1 | grep -v 'PASS obeyed' > build/maker-agent/ui.txt; cat build/maker-agent/ui.txt; grep -q 'PASS no crashes' build/maker-agent/ui.txt
