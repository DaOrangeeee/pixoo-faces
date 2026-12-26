#!/bin/sh
# Usage: tests/run-engine-tests.sh ["test name"]   (from the project folder, in Git Bash)
MSYS2_ARG_CONV_EXCL='*' /c/Windows/Microsoft.NET/Framework64/v4.0.30319/csc.exe /nologo /warn:4 /out:build\\enginetests.exe /r:System.Drawing.dll /r:System.Web.Extensions.dll /r:System.Security.dll /r:System.IO.Compression.dll src\\KeyStore.cs src\\FaceSetting.cs src\\FaceImage.cs src\\ScreenColor.cs src\\PixooLink.cs src\\Log.cs src\\SafeFile.cs src\\ScriptProcess.cs src\\ScriptRunner.cs src\\FaceStore.cs src\\Settings.cs src\\Controller.cs tests\\FakePixoo.cs tests\\EngineTests.cs || exit 1
GIFS="${GIFS:-faces/art}" build/enginetests.exe "$@"
