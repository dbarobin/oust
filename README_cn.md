<div align="center">

<img src="assets/logo/oust-1024.png" width="128" alt="">

# Oust

**请应用出门，一件不留。**

[下载](#安装) · [赞助](https://github.com/sponsors/dbarobin) · [捐赠](https://ko-fi.com/robinwen) · [English](README.md)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/screenshots/review-zh-dark.png">
  <img src="assets/screenshots/review-zh-light.png" width="540" alt="Oust 主窗口：列出应用及其缓存、偏好设置等文件，勾选后即可移到废纸篓">
</picture>

</div>

把应用拖进废纸篓，它的缓存、偏好设置和沙盒容器仍会留在资源库里。换成拖给 Oust，它会找出这些文件，逐一列出大小，再把你勾选的移到废纸篓。

Oust 免费、开源、原生：使用 SwiftUI 与 AppKit 编写，只有几 MB，不含任何第三方代码。

## 功能

- **拖拽卸载**：拖入一个或多个应用，也可以点按选取。窗口随即展开，列出与它们相关的所有文件。
- **应用列表**：查看全部已安装的应用，支持搜索，可按名称、大小或最近使用排序。
- **全部放回**：改主意了？点一下，所有文件回到原位。
- **运行中的应用**：卸载前，Oust 会提供「退出并清除」。
- **明亮与黑暗、简体中文与 English**：跟随系统或自行指定，切换即时生效。

<div align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/screenshots/drop-zh-dark.png">
  <img src="assets/screenshots/drop-zh-light.png" width="360" alt="拖拽卸载">
</picture>
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/screenshots/list-zh-dark.png">
  <img src="assets/screenshots/list-zh-light.png" width="360" alt="应用列表">
</picture>
</div>

## 安装

需要 macOS 14 或更高版本，支持 Apple 芯片和 Intel。从[最新版本](https://github.com/dbarobin/oust/releases/latest)下载 `Oust-x.y.z.dmg`，或使用 Homebrew：

```sh
brew tap dbarobin/oust https://github.com/dbarobin/oust
brew install --cask dbarobin/oust/oust
```

升级时运行 `brew upgrade --cask oust`。

**首次打开**：安装包还没有使用付费的开发者证书签名，macOS 可能会拦截一次。打开「系统设置 → 隐私与安全性」，点击**仍要打开**。

## 如何避免误删

- **不直接删除**：所有文件只会移到废纸篓。
- **只认完整名称**：文件必须与应用的标识符或完整名称相符。「Go」不会匹配到「Google」，`com.google.Chrome` 也不会匹配到 Chrome Canary。
- **共用文件默认不勾选**：如果另一个已安装的应用也在使用某个文件，Oust 会指出是哪一个，由你决定。名称特别短的文件同样如此。
- **不碰 macOS**：系统自带的应用无法卸载。Keynote 等其他 Apple 应用默认受保护，可在设置中关闭。
- **二次检查**：每次移动之前，都有一段独立的代码确认该文件就是应用本体，或直接位于下列目录之中。

<details>
<summary>Oust 会查找的目录</summary>

`~/Library` 中的 Application Support、Preferences（含 ByHost）、Caches、HTTPStorages、Containers、Group Containers、Saved Application State、Logs、WebKit、Cookies、Application Scripts 和 LaunchAgents，以及 `/Library/Application Support`。

</details>

## 使用须知

- **权限**：macOS 可能会询问是否允许 Oust 访问其他应用的数据（用于计算容器大小），以及是否允许它管理其他应用（用于卸载）。
- **完全磁盘访问权限**：macOS 用这项权限保护沙盒应用的容器，而且不会主动询问。请在「系统设置 → 隐私与安全性 → 完全磁盘访问权限」中开启 Oust，然后重新打开它。不开启也可以点击**通过 Finder 移除…**来移走容器。更新后授权可能失效，但开关看起来仍是打开的。Oust 的「设置 → 权限」会显示是否真正生效；点击**去授权…**会清除旧的授权，并在 Finder 中选中 Oust，方便你重新拖入列表。
- **App Store 应用**以及部分由安装器安装的应用归管理员所有，为 Oust 开启任何权限都无法移除，请点击**通过 Finder 移除…**，由 Finder 请求密码。文件仍会进入同一个废纸篓，但 Oust 的「全部放回」不包含它们，请使用 Finder 自带的放回功能。
- **清倒废纸篓之后**，空间才会真正释放。
- **隐私**：没有账号，没有追踪。唯一的网络请求是每天向 GitHub 查询一次最新版本，可以关闭。

## 参与贡献

遇到问题，或发现 Oust 漏掉了文件？欢迎[提交 issue](https://github.com/dbarobin/oust/issues)。想自己构建，请看 [CONTRIBUTING.md](CONTRIBUTING.md)。

## 支持

如果 Oust 帮你省去了翻找资源库的麻烦，欢迎[在 GitHub 上赞助我](https://github.com/sponsors/dbarobin)，或[在 Ko-fi 请我喝杯咖啡](https://ko-fi.com/robinwen)。

## 许可证

[MIT](LICENSE)。Oust 的灵感来自 [AppZapper](https://appzapper.com)，与其并无关联。
