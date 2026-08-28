@echo off
REM 在 Windows 本地创建研究课题目录结构
REM 用法: 双击运行，或在 cmd 中执行

set ROOT=C:\Users\xirenqiang\Desktop\漂浮式海上风电研究课题

mkdir "%ROOT%" 2>nul
mkdir "%ROOT%\输入数据\wamit" 2>nul
mkdir "%ROOT%\输入数据\openfast" 2>nul
mkdir "%ROOT%\输入数据\orcaflex" 2>nul
mkdir "%ROOT%\输出结果" 2>nul
mkdir "%ROOT%\Step4_荷载重构模板\matlab" 2>nul
mkdir "%ROOT%\Step4_荷载重构模板\python" 2>nul
mkdir "%ROOT%\参考资料" 2>nul

echo 已创建目录: %ROOT%
echo 请将 Git 仓库中「漂浮式海上风电研究课题」文件夹内容复制到此目录。
pause
