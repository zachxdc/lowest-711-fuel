import SwiftUI
import CoreLocation

struct ContentView: View {
    @StateObject private var locationService = LocationService()
    @StateObject private var fuelPriceService = FuelPriceService()
    
    @State private var isLoading = false
    @State private var statusMessage = "准备获取最低油价..."
    @State private var u91Price: FuelPrice?
    @State private var u98Price: FuelPrice?
    @State private var u91Coordinates: (latitude: Double, longitude: Double)?
    @State private var u98Coordinates: (latitude: Double, longitude: Double)?
    
    var body: some View {
        VStack(spacing: 20) {
            Text("VIC最低711油价定位")
                .font(.largeTitle)
                .fontWeight(.bold)
                .padding()
            
            if isLoading {
                ProgressView()
                    .scaleEffect(1.5)
            }
            
            Text(statusMessage)
                .font(.body)
                .multilineTextAlignment(.center)
                .padding()
            
            if let u91 = u91Price {
                VStack(alignment: .leading, spacing: 10) {
                    Text("找到最低 U91 价格")
                        .font(.headline)
                    
                    Text("价格: $\(String(format: "%.1f", u91.price))")
                        .font(.title2)
                        .foregroundColor(.blue)
                    
                    Text("地点: \(u91.name)")
                    Text("区域: \(u91.suburb), \(u91.state) \(u91.postcode)")
                }
                .padding()
                .background(Color.blue.opacity(0.1))
                .cornerRadius(10)
            }
            
            if let u98 = u98Price {
                VStack(alignment: .leading, spacing: 10) {
                    Text("找到最低 U98 价格")
                        .font(.headline)
                    
                    Text("价格: $\(String(format: "%.1f", u98.price))")
                        .font(.title2)
                        .foregroundColor(.green)
                    
                    Text("地点: \(u98.name)")
                    Text("区域: \(u98.suburb), \(u98.state) \(u98.postcode)")
                }
                .padding()
                .background(Color.green.opacity(0.1))
                .cornerRadius(10)
            }
            
            if let u91Coords = u91Coordinates {
                VStack(alignment: .leading, spacing: 5) {
                    Text("U91 坐标")
                        .font(.headline)
                        .foregroundColor(.blue)
                    Text("\(String(format: "%.6f", u91Coords.latitude)), \(String(format: "%.6f", u91Coords.longitude))")
                        .font(.caption)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.blue.opacity(0.1))
                .cornerRadius(10)
                .padding(.horizontal)
            }
            
            if let u98Coords = u98Coordinates {
                VStack(alignment: .leading, spacing: 5) {
                    Text("U98 坐标")
                        .font(.headline)
                        .foregroundColor(.green)
                    Text("\(String(format: "%.6f", u98Coords.latitude)), \(String(format: "%.6f", u98Coords.longitude))")
                        .font(.caption)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.green.opacity(0.1))
                .cornerRadius(10)
                .padding(.horizontal)
            }
            
            if let location = locationService.currentLocation {
                VStack(alignment: .leading, spacing: 5) {
                    Text("当前定位")
                        .font(.headline)
                        .foregroundColor(.orange)
                    Text("\(String(format: "%.6f", location.coordinate.latitude)), \(String(format: "%.6f", location.coordinate.longitude))")
                        .font(.caption)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.orange.opacity(0.1))
                .cornerRadius(10)
                .padding(.horizontal)
            }
            
            VStack(spacing: 10) {
                Text("使用说明")
                    .font(.headline)
                    .padding(.top)
                
                Text("1. 应用自动获取最低 U91 和 U98 油价坐标")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text("2. GPX 文件已自动更新")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text("3. 首次配置：在 Xcode Scheme 中")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text("   选择 Lowest711Location.gpx")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding()
            .background(Color.yellow.opacity(0.1))
            .cornerRadius(10)
            .padding(.horizontal)
            
            Button(action: {
                Task {
                    await fetchAndSetLocation()
                }
            }) {
                Text("刷新油价信息")
                    .font(.headline)
                    .foregroundColor(.white)
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(isLoading ? Color.gray : Color.blue)
                    .cornerRadius(10)
            }
            .disabled(isLoading)
            .padding(.horizontal)
        }
        .padding()
        .task {
            locationService.requestAuthorization()
            await fetchAndSetLocation()
        }
    }
    
    private func fetchAndSetLocation() async {
        isLoading = true
        statusMessage = "正在获取 U91 和 U98 油价数据..."
        
        do {
            async let u91PriceTask = fuelPriceService.fetchLowestU91Price()
            async let u98PriceTask = fuelPriceService.fetchLowestU98Price()
            
            let (u91PriceResult, u98PriceResult) = try await (u91PriceTask, u98PriceTask)
            
            var u91Coords: (latitude: Double, longitude: Double)?
            var u98Coords: (latitude: Double, longitude: Double)?
            
            if let u91 = u91PriceResult {
                statusMessage = "正在获取 U91 坐标信息..."
                u91Coords = try await fuelPriceService.getCoordinates(
                    for: u91.suburb,
                    state: u91.state,
                    postcode: u91.postcode
                )
            }
            
            if let u98 = u98PriceResult {
                statusMessage = "正在获取 U98 坐标信息..."
                u98Coords = try await fuelPriceService.getCoordinates(
                    for: u98.suburb,
                    state: u98.state,
                    postcode: u98.postcode
                )
            }
            
            await MainActor.run {
                u91Price = u91PriceResult
                u98Price = u98PriceResult
                u91Coordinates = u91Coords
                u98Coordinates = u98Coords
            }
            
            statusMessage = "正在更新 GPX 文件..."
            
            let gpxPath = fuelPriceService.updateGPXFile(
                u91Price: u91PriceResult,
                u91Coords: u91Coords,
                u98Price: u98PriceResult,
                u98Coords: u98Coords
            )
            
            await MainActor.run {
                var message = "✅ 定位信息已更新！\n"
                if let u91 = u91PriceResult, let u91Coord = u91Coords {
                    message += "U91: \(u91.suburb) - \(String(format: "%.6f", u91Coord.latitude)), \(String(format: "%.6f", u91Coord.longitude))\n"
                }
                if let u98 = u98PriceResult, let u98Coord = u98Coords {
                    message += "U98: \(u98.suburb) - \(String(format: "%.6f", u98Coord.latitude)), \(String(format: "%.6f", u98Coord.longitude))\n"
                }
                if let path = gpxPath {
                    message += "\nGPX 文件: \(path)"
                } else {
                    message += "\n⚠️ GPX 文件保存失败，请查看控制台"
                }
                statusMessage = message
                
                locationService.startUpdatingLocation()
                isLoading = false
            }
            
        } catch {
            statusMessage = "错误: \(error.localizedDescription)\n\n请检查网络连接"
            isLoading = false
        }
    }
}

#Preview {
    ContentView()
}

