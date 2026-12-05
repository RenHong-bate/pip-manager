📦 Pip Manager (Windows)
告别 C 盘爆满，终结 Python 虚拟环境混乱！
一个专为 Windows 打造的轻量级 Python 第三方库集中管理工具。

🤔 解决的痛点
作为 Python 开发者，你是否遇到过以下问题？

C 盘告急：每次 pip install 默认都装在 C 盘，几十个 G 的第三方库让系统盘不堪重负。


环境散落：每个项目建一个虚拟环境（.venv），换个电脑就要重新配置，既占空间又难管理。


配置繁琐：每次打开终端都要手动敲命令激活环境，忘记激活就会装错位置。


Pip Manager 采用 “集中仓库” 的理念。你可以指定一个位于非系统盘（如 E:\Pipwarehouse\venv）的独立虚拟环境作为“总仓库”，让所有项目共享它。工具提供纯字符交互菜单，无需记忆复杂的命令，即可完成包的安装、卸载、查看，甚至一键接管 PyCharm 的项目配置。


✨ 核心特性
🖥️ 极简交互菜单：告别敲命令，输入数字即可进行全功能管理。


📦 集中仓库管理：把第三方库统一装到非 C 盘（如 E 盘），随用随取。


🔄 自动/手动切换：一键开启终端自动激活，或手动切换全局/仓库环境。


🔗 IDE 快速接管：内置 PyCharm 项目配置修改功能（免去手动找设置）。


🚀 纯原生，零依赖：全原生 PowerShell 编写，绿色单文件，不依赖任何第三方运行时。


🚀 快速开始

1. 下载源码
将本仓库克隆到本地，或直接下载 ZIP 并解压到一个文件夹（例如 E:\Pipwarehouse\pipManager）。
必须包含以下三个文件：

        pip-manager.ps1 (核心脚本)
        
        pip-manager.bat (启动器)
        
        pip-manager.config.json (路径配置文件)

2. 一键启动
双击运行 pip-manager.bat 即可看到管理菜单。
(注：如果遇到 PowerShell 执行策略拦截，请右键 pip-manager.bat -> 以管理员身份运行，或在 PowerShell 中执行 Set-ExecutionPolicy RemoteSigned -Scope CurrentUser)

3. 初始化设置
输入 7，在弹出的系统文件夹选择框中，选择一个你想要的集中仓库路径（如 E:\Pipwarehouse\venv）。

如果该文件夹还未创建环境，脚本会提示你自动生成（选择 Y）。

输入 1 即可开始安装你需要的包（如 streamlit numpy pandas）。

🛠️ 如何在 IDE 中使用？（重要！）
由于各类 IDE（如 PyCharm、VS Code）都有自己的环境绑定机制，脚本无法全自动跨平台配置，请务必在 IDE 中手动绑定一次（只需设置一次，永久生效）。

💡 PyCharm 配置指南
打开 PyCharm，进入 File -> Settings -> Project: 你的项目名 -> Python Interpreter。

点击下拉框 -> Add Interpreter -> Add Local Interpreter。

选择 Virtualenv Environment -> Existing。

将解释器路径指向你的集中仓库：E:\Pipwarehouse\venv\Scripts\python.exe。

点击 OK 保存。配置完成后，PyCharm 底部终端会自动带上 (venv)。

💡 VS Code 配置指南
按下 Ctrl+Shift+P 打开命令面板，输入 Python: Select Interpreter。

选择“输入解释器路径（Enter interpreter path...）”。

填入你的集中仓库路径：E:\Pipwarehouse\venv\Scripts\python.exe。

  📖 菜单功能一览
  
  序号	功能名称	说明
  
        1	Install package	支持空格分隔批量安装，支持装入仓库或自定义 target 目录。
        
        2	List installed packages	自动将包分为“基础包”和“第三方包”分类显示。
        
        3	Uninstall a package	支持输入序号、包名或 all 批量卸载。
        
        4	Show package locations	快速查看第三方库在当前环境中的绝对安装路径。
        
        5	Toggle auto-activate	开关终端的自动激活功能（修改 PowerShell Profile）。
        
        6	Show current environment	查看当前的环境状态、解释器路径及包大小占用。
        
        7	Set / change repo path	弹窗修改集中仓库的路径并保存到 config.json。
        
        8	View auto-activate config	查看当前配置文件所在的物理路径和详细配置。
        
        9	Reset to initial setup	分级清理（仅关闭自动激活 / 删除配置 / 彻底删除环境）。
        
        10	Auto-fix PyCharm project	强行修改项目内 .idea 配置文件，一键绑定 PyCharm 环境。
  

⚠️ 注意事项 & 常见问题

杀毒软件报毒？

仓库附带的 build-exe.ps1 可将脚本打包为 exe，但 Windows Defender 或 360 极有可能将未经签名的脚本封装 EXE 报毒。建议普通用户直接双击 .bat 文件运行，不要去打包 EXE。

使用了功能 10 后 PyCharm 仍提示未配置？

PyCharm 的全局 SDK 注册表受系统保护。如果功能 10 修改后不生效，只需在 PyCharm 的设置里，手动将解释器指向 venv 的 python.exe 一次即可永久解决。

终端前面没有 (venv)？
如果你开启了“自动激活（功能 5）”，需要关闭当前终端，重新打开一个新终端才会生效。如果是 PyCharm 内部终端没生效，请检查 IDE 的 Terminal 设置是否勾选了 Activate virtualenv。

👨‍💻 开发者 / 进阶用法

更改默认路径：直接编辑 pip-manager.config.json 文件，修改 "VenvDir" 的路径即可。

导出/备份依赖：

直接使用仓库环境导出：E:\Pipwarehouse\venv\Scripts\python.exe -m pip freeze > requirements.txt

打包为单文件 EXE：

运行 powershell -NoProfile -ExecutionPolicy Bypass -File .\build-exe.ps1，会在当前目录生成 PipManager.exe 并在桌面创建快捷方式。

因为作者也是一个小白，所以所有文件都是ai编写得，作者主要负责测试和提需求，可能有很多bug。

