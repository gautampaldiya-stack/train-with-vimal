@echo off
rem Flutter web DEBUG on Windows (Probid 2 Dec). Debug mode loads ~1900 small JS files; Flutter asks Chrome for
rem 1000 at once, Chrome answers net::ERR_INSUFFICIENT_RESOURCES and the retries print
rem "was previously defined but DDC is not currently executing a hot reload". LUCI_CONTEXT makes Flutter load
rem 100 at a time (its CI setting), so the console stays clean. Run from the app folder:  tool\web_debug.bat
set LUCI_CONTEXT=1
flutter run -d chrome --dart-define=API_URL=http://localhost:8000 --dart-define-from-file=firebase.json %*
