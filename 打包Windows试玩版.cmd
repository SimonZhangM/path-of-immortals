@echo off
chcp 65001 >nul
setlocal
echo 正在制作 Windows 试玩包，请等待窗口显示成品路径。
python.exe "%~dp0tools\packaging\build_windows.py" "%~dp0..\Godot_v4.7.2-stable_win64.exe" %*
set "build_result=%errorlevel%"
if not "%build_result%"=="0" echo 打包失败，请查看上方错误及 builds\windows-local\logs 中的日志。
pause
exit /b %build_result%
