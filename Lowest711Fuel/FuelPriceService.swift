import Foundation

struct FuelPrice {
    let fuelType: String
    let price: Double
    let name: String
    let suburb: String
    let state: String
    let postcode: String
}

class FuelPriceService: ObservableObject {
    private let baseURL = "https://projectzerothree.info/"
    
    private func fetchHTML() async throws -> String {
        guard let url = URL(string: baseURL) else {
            throw URLError(.badURL)
        }
        
        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36", forHTTPHeaderField: "User-Agent")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            throw URLError(.badServerResponse)
        }
        
        guard let htmlString = String(data: data, encoding: .utf8) else {
            throw URLError(.cannotDecodeContentData)
        }
        
        return htmlString
    }
    
    func fetchLowestU91Price() async throws -> FuelPrice? {
        let htmlString = try await fetchHTML()
        #if DEBUG
        if htmlString.contains("U91") {
            print("找到 U91 关键词")
        } else {
            print("未找到 U91 关键词，HTML 长度: \(htmlString.count)")
        }
        #endif
        return parseLowestFuelPrice(from: htmlString, fuelType: "U91")
    }
    
    func fetchLowestU98Price() async throws -> FuelPrice? {
        let htmlString = try await fetchHTML()
        #if DEBUG
        if htmlString.contains("U98") {
            print("找到 U98 关键词")
        } else {
            print("未找到 U98 关键词，HTML 长度: \(htmlString.count)")
        }
        #endif
        return parseLowestU98Price(from: htmlString)
    }
    
    private func parseLowestFuelPrice(from html: String, fuelType: String) -> FuelPrice? {
        let vicPrice = parseVICSectionForFuel(html: html, fuelType: fuelType)
        if let vic = vicPrice {
            return vic
        }
        
        var lowestPrice: FuelPrice?
        var lowestPriceValue = Double.infinity
        let fuelTypeString = fuelType
        
        let patternTemplates = [
            #"<tr[^>]*>\s*<td[^>]*>FUEL_TYPE</td>\s*<td[^>]*>(\d+\.\d+)</td>\s*<td[^>]*>([^<]+)</td>\s*<td[^>]*>([^<]+)</td>\s*<td[^>]*>([^<]+)</td>\s*<td[^>]*>(\d+)</td>\s*</tr>"#,
            #"<tr>\s*<td>FUEL_TYPE</td>\s*<td>(\d+\.\d+)</td>\s*<td>([^<]+)</td>\s*<td>([^<]+)</td>\s*<td>([^<]+)</td>\s*<td>(\d+)</td>\s*</tr>"#,
            #"FUEL_TYPE\s*\|\s*(\d+\.\d+)\s*\|\s*([^|]+)\s*\|\s*([^|]+)\s*\|\s*([^|]+)\s*\|\s*(\d+)"#,
            #"\| FUEL_TYPE \| (\d+\.\d+) \| ([^|]+) \| ([^|]+) \| ([^|]+) \| (\d+) \|"#
        ]
        
        for patternTemplate in patternTemplates {
            let pattern = patternTemplate.replacingOccurrences(of: "FUEL_TYPE", with: fuelTypeString)
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]) else {
                continue
            }
            
            let nsString = html as NSString
            let matches = regex.matches(in: html, options: [], range: NSRange(location: 0, length: nsString.length))
            
            for match in matches {
                guard match.numberOfRanges >= 6 else { continue }
                
                let priceRange = match.range(at: 1)
                let nameRange = match.range(at: 2)
                let suburbRange = match.range(at: 3)
                let stateRange = match.range(at: 4)
                let postcodeRange = match.range(at: 5)
                
                guard priceRange.location != NSNotFound,
                      let price = Double(nsString.substring(with: priceRange)),
                      nameRange.location != NSNotFound,
                      suburbRange.location != NSNotFound,
                      stateRange.location != NSNotFound,
                      postcodeRange.location != NSNotFound else {
                    continue
                }
                
                let name = nsString.substring(with: nameRange).trimmingCharacters(in: .whitespacesAndNewlines)
                let suburb = nsString.substring(with: suburbRange).trimmingCharacters(in: .whitespacesAndNewlines)
                let state = nsString.substring(with: stateRange).trimmingCharacters(in: .whitespacesAndNewlines)
                let postcode = nsString.substring(with: postcodeRange).trimmingCharacters(in: .whitespacesAndNewlines)
                
                guard state.uppercased() == "VIC" else {
                    continue
                }
                
                if price < lowestPriceValue {
                    lowestPriceValue = price
                    lowestPrice = FuelPrice(
                        fuelType: fuelTypeString,
                        price: price,
                        name: name,
                        suburb: suburb,
                        state: state,
                        postcode: postcode
                    )
                }
            }
            
            if lowestPrice != nil {
                break
            }
        }
        
        if lowestPrice == nil {
            return parseFromMarkdownTableForFuel(html: html, fuelType: fuelType)
        }
        
        return lowestPrice
    }
    
    private func parseLowestU98Price(from html: String) -> FuelPrice? {
        return parseLowestFuelPrice(from: html, fuelType: "U98")
    }
    
    private func parseVICSectionForFuel(html: String, fuelType: String) -> FuelPrice? {
        let vicPatterns = [
            "Best prices \\(VIC\\):",
            "## Best prices \\(VIC\\):"
        ]
        
        var vicStart: String.Index?
        for pattern in vicPatterns {
            if let range = html.range(of: pattern, options: .regularExpression) {
                vicStart = range.upperBound
                break
            }
        }
        
        guard let start = vicStart else {
            return nil
        }
        
        let vicHTML = String(html[start...])
        let nextSectionPatterns = [
            "Best prices \\(NSW\\):",
            "## Best prices \\(NSW\\):",
            "Best prices \\(QLD\\):",
            "## Best prices \\(QLD\\):",
            "Best prices \\(WA\\):",
            "## Best prices \\(WA\\):"
        ]
        
        var endIndex: String.Index?
        for pattern in nextSectionPatterns {
            if let range = vicHTML.range(of: pattern, options: .regularExpression) {
                endIndex = range.lowerBound
                break
            }
        }
        
        let finalVICHTML: String
        if let end = endIndex {
            finalVICHTML = String(vicHTML[..<end])
        } else {
            finalVICHTML = vicHTML
        }
        
        return parseFuelFromText(html: finalVICHTML, fuelType: fuelType)
    }
    
    private func parseVICSection(html: String) -> FuelPrice? {
        return parseVICSectionForFuel(html: html, fuelType: "U98")
    }
    
    private func parseFromMarkdownTableForFuel(html: String, fuelType: String) -> FuelPrice? {
        let sectionPatterns = [
            "Best prices \\(All\\):",
            "## Best prices \\(All\\):",
            "Best prices.*All"
        ]
        
        var startIndex: String.Index?
        for pattern in sectionPatterns {
            if let range = html.range(of: pattern, options: .regularExpression) {
                startIndex = range.upperBound
                break
            }
        }
        
        guard let start = startIndex else {
            return parseFuelFromText(html: html, fuelType: fuelType)
        }
        
        let remainingHTML = String(html[start...])
        
        let endPatterns = [
            "Best prices \\(VIC\\):",
            "## Best prices \\(VIC\\):",
            "Best prices.*VIC"
        ]
        
        var endIndex: String.Index?
        for pattern in endPatterns {
            if let range = remainingHTML.range(of: pattern, options: .regularExpression) {
                endIndex = range.lowerBound
                break
            }
        }
        
        let sectionHTML: String
        if let end = endIndex {
            sectionHTML = String(remainingHTML[..<end])
        } else {
            sectionHTML = remainingHTML
        }
        
        return parseFuelFromText(html: sectionHTML, fuelType: fuelType)
    }
    
    private func parseFromMarkdownTable(html: String) -> FuelPrice? {
        return parseFromMarkdownTableForFuel(html: html, fuelType: "U98")
    }
    
    private func parseFuelFromText(html: String, fuelType: String) -> FuelPrice? {
        let lines = html.components(separatedBy: .newlines)
        var lowestPrice: FuelPrice?
        var lowestPriceValue = Double.infinity
        let fuelTypeString = fuelType
        
        for line in lines {
            let trimmedLine = line.trimmingCharacters(in: .whitespaces)
            
            guard trimmedLine.contains(fuelTypeString) || trimmedLine.uppercased().contains(fuelTypeString) else {
                continue
            }
            
            let components = trimmedLine.components(separatedBy: "|")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty && !$0.allSatisfy { $0 == "-" } }
            
            guard components.count >= 6 else {
                continue
            }
            
            let fuelTypeInLine = components[0].uppercased()
            guard fuelTypeInLine.contains(fuelTypeString) else {
                continue
            }
            
            guard let price = Double(components[1]) else {
                continue
            }
            
            let name = components[2]
            let suburb = components[3]
            let state = components[4]
            let postcode = components[5]
            
            guard state.uppercased() == "VIC" else {
                continue
            }
            
            if price < lowestPriceValue {
                lowestPriceValue = price
                lowestPrice = FuelPrice(
                    fuelType: fuelTypeString,
                    price: price,
                    name: name,
                    suburb: suburb,
                    state: state,
                    postcode: postcode
                )
            }
        }
        
        return lowestPrice
    }
    
    func getCoordinates(for suburb: String, state: String, postcode: String) async throws -> (latitude: Double, longitude: Double)? {
        let query = "\(suburb), \(state), \(postcode), Australia"
        let encodedQuery = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        
        let geocodingURL = "https://nominatim.openstreetmap.org/search?q=\(encodedQuery)&format=json&limit=1"
        
        guard let url = URL(string: geocodingURL) else {
            throw URLError(.badURL)
        }
        
        var request = URLRequest(url: url)
        request.setValue("Lowest711Fuel/1.0", forHTTPHeaderField: "User-Agent")
        
        let (data, _) = try await URLSession.shared.data(for: request)
        
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]],
              let firstResult = json.first,
              let latString = firstResult["lat"] as? String,
              let lonString = firstResult["lon"] as? String,
              let latitude = Double(latString),
              let longitude = Double(lonString) else {
            return nil
        }
        
        return (latitude: latitude, longitude: longitude)
    }
    
    func updateGPXFile(u91Price: FuelPrice?, u91Coords: (latitude: Double, longitude: Double)?, u98Price: FuelPrice?, u98Coords: (latitude: Double, longitude: Double)?) -> String? {
        var waypoints: [String] = []
        
        if let u91 = u91Price, let u91Coord = u91Coords {
            waypoints.append("""
  <wpt lat="\(u91Coord.latitude)" lon="\(u91Coord.longitude)">
    <name>\(u91.name) - \(u91.suburb) (\(u91.fuelType))</name>
    <desc>最低 \(u91.fuelType) 价格地点 - \(u91.name), \(u91.suburb)</desc>
  </wpt>
""")
        }
        
        if let u98 = u98Price, let u98Coord = u98Coords {
            waypoints.append("""
  <wpt lat="\(u98Coord.latitude)" lon="\(u98Coord.longitude)">
    <name>\(u98.name) - \(u98.suburb) (\(u98.fuelType))</name>
    <desc>最低 \(u98.fuelType) 价格地点 - \(u98.name), \(u98.suburb)</desc>
  </wpt>
""")
        }
        
        guard !waypoints.isEmpty else {
            print("⚠️ 没有有效的价格信息")
            return nil
        }
        
        let gpxContent = """
<?xml version="1.0"?>
<gpx version="1.1" creator="Lowest711Fuel">
\(waypoints.joined(separator: "\n"))
</gpx>
"""
        
        let fileName = "Lowest711Location.gpx"
        var savedPaths: [String] = []
        
        print("🔍 开始更新 GPX 文件...")
        if let u91 = u91Price, let u91Coord = u91Coords {
            print("   U91: lat=\(u91Coord.latitude), lon=\(u91Coord.longitude) - \(u91.suburb), \(u91.name)")
        }
        if let u98 = u98Price, let u98Coord = u98Coords {
            print("   U98: lat=\(u98Coord.latitude), lon=\(u98Coord.longitude) - \(u98.suburb), \(u98.name)")
        }
        
        let projectGPXPath = findProjectGPXFile()
        var projectPathFound = false
        
        print("🔍 findProjectGPXFile() 结果:")
        print("   projectPath: \(projectGPXPath.projectPath?.path ?? "nil")")
        print("   gpxFile: \(projectGPXPath.gpxFile?.path ?? "nil")")
        
        if let gpxFile = projectGPXPath.gpxFile {
            let gpxURL = gpxFile
            print("📁 找到项目 GPX 文件: \(gpxURL.path)")
            
            do {
                if FileManager.default.fileExists(atPath: gpxURL.path) {
                    print("📄 文件已存在，准备覆盖")
                    
                    if !FileManager.default.isWritableFile(atPath: gpxURL.path) {
                        print("⚠️ 文件不可写，尝试修改权限...")
                        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: gpxURL.path)
                    }
                }
                
                try gpxContent.write(to: gpxURL, atomically: true, encoding: .utf8)
                savedPaths.append(gpxURL.path)
                projectPathFound = true
                print("✅ 项目 GPX 文件已成功更新: \(gpxURL.path)")
                
                if FileManager.default.fileExists(atPath: gpxURL.path) {
                    if let content = try? String(contentsOf: gpxURL, encoding: .utf8) {
                        var verified = false
                        if let u91Coord = u91Coords {
                            if content.contains("\(u91Coord.latitude)") && content.contains("\(u91Coord.longitude)") {
                                verified = true
                            }
                        }
                        if let u98Coord = u98Coords {
                            if content.contains("\(u98Coord.latitude)") && content.contains("\(u98Coord.longitude)") {
                                verified = true
                            }
                        }
                        if verified {
                            print("✅ 验证成功：GPX 文件内容已正确更新")
                        } else {
                            print("⚠️ 警告：GPX 文件内容可能未正确更新")
                            print("   文件内容: \(content.prefix(200))")
                        }
                    }
                }
                
            } catch {
                print("❌ 无法更新项目 GPX 文件 \(gpxURL.path)")
                print("   错误: \(error.localizedDescription)")
                if let nsError = error as NSError? {
                    print("   错误域: \(nsError.domain), 错误码: \(nsError.code)")
                }
            }
        } else {
            print("⚠️ findProjectGPXFile() 未找到项目目录，尝试直接路径...")
        }
        
        if !projectPathFound {
            #if os(macOS)
            let userName = NSUserName()
            #else
            let userName = ProcessInfo.processInfo.environment["USER"] ?? 
                          ProcessInfo.processInfo.environment["USERNAME"] ?? 
                          "zchen"
            #endif
            
            let directPaths = [
                "/Users/\(userName)/Documents/GitHub/Lowest711Fuel/Lowest711Fuel/\(fileName)",
                "/Users/\(userName)/Documents/GitHub/Lowest711Fuel/\(fileName)"
            ]
            
            for directPathString in directPaths {
                let directURL = URL(fileURLWithPath: directPathString)
                let directory = directURL.deletingLastPathComponent()
                
                print("🔍 尝试直接路径: \(directURL.path)")
                print("   目录是否存在: \(FileManager.default.fileExists(atPath: directory.path))")
                print("   文件是否存在: \(FileManager.default.fileExists(atPath: directURL.path))")
                
                if FileManager.default.fileExists(atPath: directory.path) {
                    do {
                        if FileManager.default.fileExists(atPath: directURL.path) {
                            if !FileManager.default.isWritableFile(atPath: directURL.path) {
                                print("⚠️ 文件不可写，尝试修改权限...")
                                try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: directURL.path)
                            }
                        }
                        
                        try gpxContent.write(to: directURL, atomically: true, encoding: .utf8)
                        savedPaths.append(directURL.path)
                        projectPathFound = true
                        print("✅ 使用直接路径更新 GPX 文件: \(directURL.path)")
                        break
                    } catch {
                        print("❌ 直接路径失败: \(directURL.path)")
                        print("   错误: \(error.localizedDescription)")
                        if let nsError = error as NSError? {
                            print("   错误域: \(nsError.domain), 错误码: \(nsError.code)")
                        }
                    }
                } else {
                    print("⚠️ 目录不存在: \(directory.path)")
                }
            }
        }
        
        if let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            let gpxURL = documentsPath.appendingPathComponent(fileName)
            do {
                try gpxContent.write(to: gpxURL, atomically: true, encoding: .utf8)
                savedPaths.append(gpxURL.path)
                print("✅ GPX 文件已保存到 Documents: \(gpxURL.path)")
                
                #if !os(macOS)
                let separator = String(repeating: "=", count: 60)
                print("\n" + separator)
                print("📋 GPX 文件内容（请复制到项目目录）:")
                print(separator)
                
                if let u91 = u91Price, let u91Coord = u91Coords {
                    let u91GPX = """
<?xml version="1.0"?>
<gpx version="1.1" creator="Lowest711Fuel">
  <wpt lat="\(u91Coord.latitude)" lon="\(u91Coord.longitude)">
    <name>\(u91.name) - \(u91.suburb) (\(u91.fuelType))</name>
    <desc>最低 \(u91.fuelType) 价格地点 - \(u91.name), \(u91.suburb)</desc>
  </wpt>
</gpx>
"""
                    print("--- U91 ---")
                    print(u91GPX)
                }
                
                if let u98 = u98Price, let u98Coord = u98Coords {
                    let u98GPX = """
<?xml version="1.0"?>
<gpx version="1.1" creator="Lowest711Fuel">
  <wpt lat="\(u98Coord.latitude)" lon="\(u98Coord.longitude)">
    <name>\(u98.name) - \(u98.suburb) (\(u98.fuelType))</name>
    <desc>最低 \(u98.fuelType) 价格地点 - \(u98.name), \(u98.suburb)</desc>
  </wpt>
</gpx>
"""
                    print("--- U98 ---")
                    print(u98GPX)
                }
                
                print(separator)
                print("完整 GPX 文件内容（包含 U91 和 U98）:")
                print(separator)
                print(gpxContent)
                print(separator + "\n")
                print("💡 提示：在 iOS 模拟器/真机上无法直接更新项目目录")
                       print("   请手动复制上面的完整 GPX 内容到项目目录中的 Lowest711Location.gpx 文件")
                print("   或者运行 update_gpx.sh 脚本自动更新\n")
                #endif
            } catch {
                print("⚠️ 保存到 Documents 失败: \(error)")
            }
        }
        
        if savedPaths.isEmpty {
            print("❌ 错误：GPX 文件未能保存到任何位置")
        } else {
            print("✅ GPX 文件已保存到 \(savedPaths.count) 个位置")
        }
        
        return savedPaths.first
    }
    
    private func findProjectGPXFile() -> (projectPath: URL?, gpxFile: URL?) {
        let fileName = "Lowest711Location.gpx"
        
        print("🔍 findProjectGPXFile() 开始查找...")
        
        if let bundlePath = Bundle.main.resourcePath {
            print("   Bundle path: \(bundlePath)")
            var currentPath = URL(fileURLWithPath: bundlePath)
            
            for i in 0..<15 {
                let parentPath = currentPath.deletingLastPathComponent()
                let gpxFile = parentPath.appendingPathComponent("Lowest711Fuel/\(fileName)")
                
                print("   尝试路径 \(i): \(gpxFile.path)")
                
                if FileManager.default.fileExists(atPath: gpxFile.path) {
                    print("   ✅ 找到文件: \(gpxFile.path)")
                    return (parentPath, gpxFile)
                }
                
                if parentPath.pathComponents.count <= 1 {
                    break
                }
                currentPath = parentPath
            }
        }
        
        #if os(macOS)
        let homeDirectory = FileManager.default.homeDirectoryForCurrentUser
        let commonProjectPath = homeDirectory.appendingPathComponent("Documents/GitHub/Lowest711Fuel")
        let gpxFile = commonProjectPath.appendingPathComponent("Lowest711Fuel/\(fileName)")
        print("   尝试 macOS home: \(gpxFile.path)")
        if FileManager.default.fileExists(atPath: gpxFile.path) {
            print("   ✅ 找到文件: \(gpxFile.path)")
            return (commonProjectPath, gpxFile)
        }
        #else
        if let homePath = ProcessInfo.processInfo.environment["HOME"] {
            let commonProjectPath = URL(fileURLWithPath: homePath).appendingPathComponent("Documents/GitHub/Lowest711Fuel")
            let gpxFile = commonProjectPath.appendingPathComponent("Lowest711Fuel/\(fileName)")
            print("   尝试 iOS HOME: \(gpxFile.path)")
            if FileManager.default.fileExists(atPath: gpxFile.path) {
                print("   ✅ 找到文件: \(gpxFile.path)")
                return (commonProjectPath, gpxFile)
            }
        }
        
        let userName = ProcessInfo.processInfo.environment["USER"] ?? 
                      ProcessInfo.processInfo.environment["USERNAME"] ?? 
                      "zchen"
            let directPath = "/Users/\(userName)/Documents/GitHub/Lowest711Fuel/Lowest711Fuel/\(fileName)"
        print("   尝试直接路径: \(directPath)")
        if FileManager.default.fileExists(atPath: directPath) {
            let gpxFile = URL(fileURLWithPath: directPath)
            let projectPath = gpxFile.deletingLastPathComponent().deletingLastPathComponent()
            print("   ✅ 找到文件: \(gpxFile.path)")
            return (projectPath, gpxFile)
        }
        #endif
        
        #if os(macOS)
        let currentWorkingDir = FileManager.default.currentDirectoryPath
        if !currentWorkingDir.isEmpty && currentWorkingDir != "/" {
            let gpxFile = URL(fileURLWithPath: currentWorkingDir).appendingPathComponent("Lowest711Fuel/\(fileName)")
            print("   尝试工作目录: \(gpxFile.path)")
            if FileManager.default.fileExists(atPath: gpxFile.path) {
                print("   ✅ 找到文件: \(gpxFile.path)")
                return (URL(fileURLWithPath: currentWorkingDir), gpxFile)
            }
        }
        #endif
        
        print("   ❌ 未找到项目 GPX 文件")
        return (nil, nil)
    }
    
}

