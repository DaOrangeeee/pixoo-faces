#!/bin/sh
# Runs the tests from the project folder in Git Bash.  tests/all.sh build | logic | windows | alone   (no word: all of them)
C="/c/Windows/Microsoft.NET/Framework64/v4.0.30319/csc.exe"; PS="powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File"
want() { [ -z "$1" ] || [ "$1" = "$2" ]; }
mkdir -p build
if want "$1" build; then
  $PS tools/package.ps1 -Out build/release < /dev/null || exit 1
  mkdir -p build/stage && cp "build/release/Pixoo Faces/Pixoo Faces.exe" build/stage/
  $PS build.ps1 -Folder build/next -Version 9.9.9 < /dev/null || exit 1
  MSYS2_ARG_CONV_EXCL='*' $C /nologo /out:build\\filehost.exe tests\\FileHost.cs || exit 1
  MSYS2_ARG_CONV_EXCL='*' $C /nologo /out:build\\fakehost.exe /r:System.Web.Extensions.dll tests\\FakePixoo.cs tests\\FakeHost.cs || exit 1
  MSYS2_ARG_CONV_EXCL='*' $C /nologo /out:build\\communityhost.exe /r:System.Web.Extensions.dll tests\\FakeCommunity.cs tests\\CommunityHost.cs || exit 1
fi
bad=0
show() { for f in "$@"; do echo "== $f"; grep -v "^PASS" "build/$f.txt" | tail -n 12; grep -q "PASSED\|passed" "build/$f.txt" || bad=1; done; }
if want "$1" logic; then        # no windows
  timeout 110 sh tests/run-engine-tests.sh > build/t-engine.txt 2>&1 &
  timeout 110 sh tests/run-gallery-tests.sh > build/t-gallery.txt 2>&1 &
  timeout 110 sh tests/run-maker-tests.sh engine > build/t-maker.txt 2>&1 &
  timeout 110 sh tests/run-community-tests.sh > build/t-community.txt 2>&1 &
  wait; show t-engine t-gallery t-maker t-community
  command -v python > /dev/null && { timeout 110 python tests/faces_test.py > build/t-faces.txt 2>&1; timeout 290 python tests/face_styles.py > build/t-styles.txt 2>&1; show t-faces t-styles; }
fi
if want "$1" windows; then      # these can share the screen
  for x in window default lost buttons; do timeout 90 $PS tests/app-tests.ps1 -Part $x < /dev/null > build/t-$x.txt 2>&1 & done
  timeout 100 $PS tests/update-tests.ps1 < /dev/null > build/t-update.txt 2>&1 &
  wait; show t-window t-default t-lost t-buttons t-update
fi
if want "$1" alone; then        # menus close when another window takes the focus
  for x in menus extras; do timeout 60 $PS tests/app-tests.ps1 -Part $x < /dev/null > build/t-$x.txt 2>&1; done; show t-menus t-extras
  timeout 100 $PS tests/gallery-ui.ps1 < /dev/null > build/t-getfaces.txt 2>&1; timeout 110 $PS tests/community-ui.ps1 < /dev/null > build/t-accounts.txt 2>&1; timeout 100 $PS tests/shots.ps1 < /dev/null > build/t-shots.txt 2>&1; show t-getfaces t-accounts t-shots
fi
[ $bad = 0 ] && echo "ALL PASSED" || { echo "SOMETHING FAILED"; exit 1; }
