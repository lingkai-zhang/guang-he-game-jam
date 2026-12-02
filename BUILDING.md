# Windows 构建

构建产物不提交到 Git，因为 Windows 游戏 exe 超过 GitHub 的单文件 100 MiB 限制。

使用 Godot 4.7 导出 `Windows Desktop`：

```text
builds/windows/TurningBox.exe
builds/windows/TurningBox.pck
```

发布或试玩时必须将 exe 和 pck 放在同一目录。

建议将这两个文件上传到 GitHub Releases，而不是提交到仓库。源码分支保持不包含 `builds/`。
