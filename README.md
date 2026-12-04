# 轻记 — 宣传主页

> 支付之后，轻轻一记。

极简静态宣传页，提供 Android 安装包下载与 B站介绍视频播放，零构建依赖，可直接通过 GitHub Pages 部署。

## 配置说明

打开 `index.html`，修改顶部 `SITE_CONFIG` 即可更新：

- `version`：版本号（当前 `0.28.32`）
- `apkSize`：安装包大小显示
- `downloadUrl`：APK 下载地址（默认指向 `./downloads/qingji-0.28.32.apk`，也可替换为 GitHub Releases 直链）
- `bilibiliVideo`：B站视频 BV 号或完整链接（当前 `BV1Wpak6gEKF`）
- `githubUrl`：GitHub 仓库链接

## 目录结构

```text
.
├── index.html
├── styles.css
├── assets/
│   ├── favicon.svg
│   └── poster.png
└── downloads/
    └── qingji-0.28.32.apk
```
