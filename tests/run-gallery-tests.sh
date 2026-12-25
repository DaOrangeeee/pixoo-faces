#!/bin/sh
# Usage: tests/run-gallery-tests.sh ["test name"]   (from the project folder, in Git Bash)
mkdir -p build/gallery-agent
MSYS2_ARG_CONV_EXCL='*' /c/Windows/Microsoft.NET/Framework64/v4.0.30319/csc.exe /nologo /warn:4 /out:build\\gallery-agent\\gallerytests.exe /r:System.Drawing.dll /r:System.Web.Extensions.dll /r:System.Security.dll /r:System.IO.Compression.dll src\\*.cs tests\\GalleryTests.cs || exit 1
GIFS="${GIFS:-faces/art}" build/gallery-agent/gallerytests.exe "$@"
