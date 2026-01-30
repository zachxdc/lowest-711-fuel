#!/bin/bash

# 脚本用于重命名项目从 lowest-u98-price 到 Lowest711Fuel

set -e

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OLD_PROJECT_DIR="$PROJECT_ROOT"
NEW_PROJECT_DIR="$(dirname "$PROJECT_ROOT")/Lowest711Fuel"

echo "📦 开始重命名项目..."
echo "   当前目录: $OLD_PROJECT_DIR"
echo "   目标目录: $NEW_PROJECT_DIR"

if [ -d "$NEW_PROJECT_DIR" ]; then
    echo "❌ 错误：目标目录已存在: $NEW_PROJECT_DIR"
    exit 1
fi

cd "$OLD_PROJECT_DIR"

# 重命名源代码文件夹
if [ -d "LowestU98Price" ]; then
    echo "📁 重命名源代码文件夹: LowestU98Price -> Lowest711Fuel"
    mv "LowestU98Price" "Lowest711Fuel"
fi

# 重命名 Xcode 项目文件
if [ -d "LowestU98Price.xcodeproj" ]; then
    echo "📁 重命名 Xcode 项目: LowestU98Price.xcodeproj -> Lowest711Fuel.xcodeproj"
    mv "LowestU98Price.xcodeproj" "Lowest711Fuel.xcodeproj"
    
    # 重命名 scheme 文件
    if [ -f "Lowest711Fuel.xcodeproj/xcshareddata/xcschemes/LowestU98Price.xcscheme" ]; then
        echo "📄 重命名 scheme 文件"
        mv "Lowest711Fuel.xcodeproj/xcshareddata/xcschemes/LowestU98Price.xcscheme" \
           "Lowest711Fuel.xcodeproj/xcshareddata/xcschemes/Lowest711Fuel.xcscheme"
    fi
fi

# 重命名项目根目录
cd "$(dirname "$OLD_PROJECT_DIR")"
if [ -d "$(basename "$OLD_PROJECT_DIR")" ]; then
    echo "📁 重命名项目根目录: $(basename "$OLD_PROJECT_DIR") -> Lowest711Fuel"
    mv "$(basename "$OLD_PROJECT_DIR")" "Lowest711Fuel"
fi

echo ""
echo "✅ 项目重命名完成！"
echo ""
echo "📋 下一步操作："
echo "   1. 在 Xcode 中打开新项目: $NEW_PROJECT_DIR/Lowest711Fuel.xcodeproj"
echo "   2. 如果 Xcode 提示文件引用问题，请："
echo "      - 右键点击项目中的文件"
echo "      - 选择 'Show in Finder'"
echo "      - 在 Xcode 中删除引用（Delete）"
echo "      - 重新添加文件（Add Files to...）"
echo "   3. 清理并重新构建项目（⌘+Shift+K，然后 ⌘+B）"
echo ""
