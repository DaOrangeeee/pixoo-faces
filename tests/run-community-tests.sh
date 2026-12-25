#!/bin/sh
# From the project folder, in Git Bash.
mkdir -p build/community
MSYS2_ARG_CONV_EXCL='*' /c/Windows/Microsoft.NET/Framework64/v4.0.30319/csc.exe /nologo /warn:4 /out:build\\community\\tests.exe /r:System.Drawing.dll /r:System.Web.Extensions.dll /r:System.Security.dll /r:System.IO.Compression.dll src\\*.cs tests\\FakeCommunity.cs tests\\CommunityTests.cs || exit 1
build/community/tests.exe
