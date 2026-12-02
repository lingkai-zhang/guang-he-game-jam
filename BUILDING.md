# Windows 构建

构建产物不提交到 Git，因为 Windows 游戏 exe 可能超过 GitHub 的单文件 100 MiB 限制。

使用 Godot 4.7 导出 `Windows Desktop`，必须关闭“嵌入 PCK”，让 exe 与 pck 分开：

```text
E:\GodotProjects\guang-he-builds\<版本>\TurningBox.exe
E:\GodotProjects\guang-he-builds\<版本>\TurningBox.pck
```

发布或试玩时必须将 exe 和 pck 放在同一目录。

建议将这两个文件一起上传到 GitHub Releases，而不是提交到仓库。源码分支保持不包含 `builds/`。
`.gitignore` 已忽略 `builds/`，发布前仍应检查 `git status` 和文件大小。
