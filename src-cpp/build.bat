@echo off
echo Setting up MSVC C++ Build Environment...
call "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvarsall.bat" x64

echo Compiling main.cpp...
cl.exe /O2 /MT /EHsc /DUNICODE /D_UNICODE main.cpp /I"webview2_sdk\build\native\include" /link /OUT:tooooools.exe webview2_sdk\build\native\x64\WebView2Loader.dll.lib

if %ERRORLEVEL% NEQ 0 (
    echo Compilation FAILED!
    exit /b %ERRORLEVEL%
)

echo Copying WebView2Loader.dll...
copy /Y webview2_sdk\build\native\x64\WebView2Loader.dll .

echo Build Successful! tooooools.exe is ready.
