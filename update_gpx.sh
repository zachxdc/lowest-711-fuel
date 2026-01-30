#!/bin/bash

# 脚本用于从 iOS 模拟器的 Documents 目录复制 GPX 文件到项目目录

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GPX_FILE="$PROJECT_DIR/Lowest711Fuel/Lowest711Location.gpx"

# 查找 iOS 模拟器的 Documents 目录
SIMULATOR_DATA_DIR="$HOME/Library/Developer/CoreSimulator/Devices"

if [ ! -d "$SIMULATOR_DATA_DIR" ]; then
    echo "❌ 未找到 iOS 模拟器数据目录"
    exit 1
fi

# 查找最新的模拟器设备
LATEST_DEVICE=$(ls -t "$SIMULATOR_DATA_DIR" | grep -E "^[0-9A-F-]+$" | head -1)

if [ -z "$LATEST_DEVICE" ]; then
    echo "❌ 未找到 iOS 模拟器设备"
    exit 1
fi

DEVICE_DIR="$SIMULATOR_DATA_DIR/$LATEST_DEVICE"
echo "📱 找到模拟器设备: $LATEST_DEVICE"

# 查找应用的数据目录
APP_DATA_DIR=$(find "$DEVICE_DIR/data/Containers/Data/Application" -name "Lowest711Location.gpx" 2>/dev/null | head -1 | xargs dirname)

if [ -z "$APP_DATA_DIR" ]; then
    echo "⚠️ 未找到应用数据目录，可能应用还未运行过"
    echo "   请先运行应用一次，然后再运行此脚本"
    exit 1
fi

SOURCE_GPX="$APP_DATA_DIR/Lowest711Location.gpx"

if [ ! -f "$SOURCE_GPX" ]; then
    echo "❌ 未找到 GPX 文件: $SOURCE_GPX"
    exit 1
fi

echo "📄 找到 GPX 文件: $SOURCE_GPX"
echo "📋 目标文件: $GPX_FILE"

# 复制文件
cp "$SOURCE_GPX" "$GPX_FILE"

if [ $? -eq 0 ]; then
    echo "✅ GPX 文件已成功更新到项目目录"
    echo "   文件: $GPX_FILE"
else
    echo "❌ 复制文件失败"
    exit 1
fi
