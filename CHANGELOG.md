# Changelog

## 0.2.0 — 2026-11-26

首个对外的正式版本（内容 = 当前本机在用的皮肤）。

- 液体玻璃：输入框 15px 模糊 / 对话框 46px、菜单 38px，浅色与深色各一套材质。
- 加号菜单改用近实底纸面，打开时冻结背后的会话滚动。
- 锁住文档层滚动（`html, body { overflow: hidden }`），修掉触控板一滑整页跟着弹的问题。
- 预览图压缩到 1280px / 约 100 KB，README 重写为市场版。
- 打包信息补齐：`dsh.bundle` + `dsh.client`、LICENSE、`icon-180.png`、keywords。
- 新增 `scripts/publish.sh`：一条命令建仓库、推送、设置 topics、发 Release、提 PR。

## 0.1.0 — 2026-11-25

- 本地首版：纸感画布、墨色文字、松绿强调色、宋体标题。
