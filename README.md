# CloudreveNext

一款使用 Flutter 开发的 [Cloudreve](https://cloudreve.org/) 网盘客户端，支持 **iOS** 与 **Android** 双平台。基于 Cloudreve **v4 API** 实现文件管理、相册浏览、视频播放、文件分享与自动备份等能力，让用户可以在手机上方便地管理自己的云端存储。

> 应用包名：`cloudreve_flutter`　|　应用显示名：`CloudreveNext`　|　版本：`1.1.1`

---

## ✨ 功能特性

- **服务器配置**：首次使用可自定义 Cloudreve 服务器地址与端口，并支持「测试连接」校验。
- **账号体系**：登录 / 注册 / 找回密码；支持验证码（Captcha）、站点配置探测；登录态失效时自动弹出重新登录提示。
- **文件管理**：
  - 文件列表支持 **网格 / 列表** 两种视图切换
  - 路径面包屑导航、文件夹创建、文件重命名 / 移动 / 复制 / 删除
  - 按类型 **分类浏览**（图片 / 视频 / 音频 / 文档）
  - 批量选择操作（批量移动、复制、删除等）
  - 文件详情查看、缩略图预览
- **文件分享**：创建与查看分享链接、「我的分享」管理、一键分享到系统。
- **文件传输**：
  - 基于会话的 **分片上传**（`api/v4/file/upload`），支持大文件
  - 文件下载与 **下载管理** 界面
- **相册 / 图库**：
  - 照片按时间线（Timeline）分组浏览
  - 图片查看器（支持缩放、左右滑动切换）
  - 视频列表与内置视频播放器
- **文件预览**：文档通过 WebView 进行在线预览。
- **自动备份（后台同步）**：借助 `Workmanager` 周期性（最短 15 分钟）将设备中的照片 / 视频自动上传到云端的 `手机备份-<设备名>/照片`、`/视频` 目录，可在「同步设置」中开关并选择是否包含视频。
- **个人中心**：查看容量使用、头像、存储配额进度条、同步设置等。
- **体验细节**：浅色 / 深色主题（跟随系统）、图片缓存、网络状态感知、登录凭证安全存储。

---

## 🏗️ 技术架构

项目采用 **Clean Architecture（整洁架构）** 分层，并按功能模块（feature）组织代码：

```
lib/
├── app.dart                      # 应用入口、主题、生命周期
├── core/                         # 跨模块公共能力
│   ├── api/                      # Dio 实例、API 端点与常量
│   ├── network/                  # Cookie / 鉴权拦截器、网络信息
│   ├── router/                   # go_router 路由（含底部导航）
│   ├── theme/                    # 浅色 / 深色主题
│   ├── services/                 # 后台同步、设备信息、Cookie 等
│   ├── utils/                    # 日期 / 文件大小 / 类型 格式化
│   ├── widgets/                  # 通用组件（空状态、错误、配额条等）
│   └── errors/                   # 异常与失败类型（fpdart Either）
└── features/                     # 业务功能模块（各自含 data/domain/presentation）
    ├── auth/                     # 登录、注册、找回密码、站点配置
    ├── server_config/            # 服务器地址 / 端口配置
    ├── file_browser/             # 文件浏览、分类、分享
    ├── file_transfer/            # 上传 / 下载任务
    ├── file_preview/             # 文档预览
    ├── gallery/                  # 照片、视频图库与播放
    └── user_profile/             # 个人资料、同步设置
```

每一功能模块统一遵循三层结构：

- **data**：数据源（远程 datasource / 本地 datasource）、模型（model）、仓储实现（repository impl）
- **domain**：实体（entity）、仓储接口（repository）、业务规则
- **presentation**：状态管理（Riverpod provider）、页面（screen）、组件（widget）

### 关键技术选型

| 关注点 | 方案 |
| --- | --- |
| UI 框架 | Flutter（Material Design） |
| 状态管理 | `flutter_riverpod` |
| 路由 | `go_router`（底部导航 `StatefulShellRoute`） |
| 网络请求 | `dio` + 自定义拦截器（Cookie、鉴权 Token、设备 ID） |
| 云端接口 | Cloudreve **v4 REST API**（`/api/v4/...`） |
| 本地数据库 | `drift` + `sqlite3_flutter_libs` |
| 安全存储 | `flutter_secure_storage`（保存访问令牌） |
| 配置存储 | `shared_preferences` |
| 后台任务 | `workmanager`（自动备份同步） |
| 媒体 | `video_player`、`photo_view`、`photo_manager`、`gal` |
| 错误处理 | `fpdart`（`Either` 风格） |

---

## 📋 环境要求

- **Flutter SDK**：`>=3.2.0 <4.0.0`（含 Dart）
- **iOS**：Xcode（用于编译与签名）
- **Android**：Android SDK（API 21+）
- 一台可访问的 **Cloudreve v4** 服务器

---

## 🚀 构建与运行

```bash
# 1. 获取依赖
flutter pub get

# 2. 运行（开发模式）
flutter run

# 3. 构建 Android APK
flutter build apk --release

# 4. 构建 iOS（需在 macOS + Xcode 下执行）
flutter build ios --release
```

> 首次启动应用会进入「服务器配置」页，填入你的 Cloudreve 服务器地址（如 `https://pan.example.com`）与端口，点击「测试连接」通过后再「保存并继续」，即可进入登录 / 注册流程。

### 代码规范检查

```bash
flutter analyze
flutter test
```

---

## 🔄 自动备份说明

自动备份依赖系统后台任务调度（Android 最短 15 分钟、iOS 约 30 分钟触发一次）。使用前请确保：

1. 已在「同步设置」中开启同步开关；
2. 已授予应用 **相册 / 存储读取权限**；
3. 应用处于已登录状态（访问令牌有效）。

备份文件会按 `手机备份-<设备名>/照片` 与 `手机备份-<设备名>/视频` 的目录结构上传至你的 Cloudreve 空间，已上传的文件会被记录以避免重复上传。

---

## 📄 许可证

本项目基于 **MIT License** 开源。详见 [LICENSE](./LICENSE)。

Copyright (c) 2026 jianyongshao01

---

## ⚠️ 免责声明

本项目为第三方 Flutter 客户端，与 Cloudreve 官方无隶属关系。使用本应用所产生的任何数据安全问题或损失，请自行评估风险并谨慎使用。
