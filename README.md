# 最低 711 油价定位 iOS 应用

这个 iOS 应用会在启动时自动从 [projectzerothree.info](https://projectzerothree.info/) 获取 7-Eleven 加油站的最低价格地点（U91 和 U98），并将设备定位设置为该地点。

## 功能特性

- 自动从 projectzerothree.info 获取最新的 7-Eleven 汽油价格数据（U91 和 U98）
- 找到最低价格的加油站地点
- 通过地理编码获取该地点的坐标
- 自动更新 GPX 文件，支持在 Xcode 中设置模拟定位

## 使用方法

### 在 Xcode 中打开项目

1. 双击 `Lowest711Fuel.xcodeproj` 文件在 Xcode 中打开项目
2. 选择目标设备（iOS 模拟器或真机）
3. 点击运行按钮（⌘R）启动应用

### 自动定位配置（推荐）

应用启动时会自动：
1. 获取最低 U91 和 U98 油价地点
2. 获取该地点的坐标
3. 自动更新 `Lowest711Location.gpx` 文件（包含 U91 和 U98 两个定位点）

**配置 Xcode Scheme 以自动使用最新定位：**

1. 在 Xcode 中，点击顶部 Scheme 选择器（项目名称旁边）
2. 选择 `Edit Scheme...`（或按 `⌘<`）
3. 在左侧选择 `Run`
4. 点击 `Options` 标签
5. 在 `Default Location` 下拉菜单中选择 `Lowest711Location.gpx`
6. 点击 `Close` 保存

配置完成后，每次从 Xcode 启动应用时，设备定位会自动设置为最新的最低 711 油价地点！

### 手动设置定位（备选方案）

如果不想使用 GPX 文件，也可以手动设置：

**iOS 模拟器：**
1. 运行应用后，查看界面显示的坐标信息
2. 在模拟器运行时，点击 Xcode 菜单栏的 `Debug` → `Location`
3. 选择 `Custom Location...`
4. 输入应用界面显示的坐标信息
5. 点击 `OK` 确认

**真机：**
真机无法直接修改定位，必须通过 Xcode Scheme 配置使用 GPX 文件。

### 在真机上使用

在真机上，iOS 系统不允许应用直接修改设备定位。你可以：
1. 使用 Xcode 的调试功能设置位置（需要连接 Mac）
2. 使用第三方工具（需要开发者权限）

## 技术实现

- **SwiftUI**: 用户界面框架
- **CoreLocation**: 定位服务
- **URLSession**: 网络请求
- **正则表达式**: 解析 HTML 内容
- **OpenStreetMap Nominatim API**: 地理编码服务

## 注意事项

1. 应用需要网络连接来获取油价数据
2. 定位权限需要在首次运行时授予
3. 模拟定位功能主要在 iOS 模拟器中有效
4. 地理编码服务使用 OpenStreetMap Nominatim API，请遵守其使用条款

## 项目结构

```
Lowest711Fuel/
├── App.swift                 # 应用入口
├── ContentView.swift         # 主界面
├── FuelPriceService.swift    # 油价数据获取服务
├── LocationService.swift     # 定位服务
├── Info.plist               # 应用配置
└── Assets.xcassets          # 资源文件
```

## 系统要求

- iOS 17.0 或更高版本
- Xcode 15.0 或更高版本
- Swift 5.0 或更高版本

