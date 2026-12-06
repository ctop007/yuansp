#!/usr/bin/env swift

import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

// MARK: - 基础路径与常量定义

/// 获取脚本所在仓库根目录
func resolveRepoRoot() -> URL {
    let scriptPath = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL
    // 兼容从任意工作目录调用：优先通过脚本所在路径 app/tool/generate_icons.swift 向上定位两级
    let candidateRoot = scriptPath
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
    if FileManager.default.fileExists(atPath: candidateRoot.appendingPathComponent("app/pubspec.yaml").path) {
        return candidateRoot
    }
    return URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
}

/// 写实提示并保证目录存在
func ensureDirectory(_ url: URL) throws {
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
}

/// 统一 sRGB 色彩空间
let srgbColorSpace: CGColorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

// MARK: - 图像读写与绘制工具

/// 从磁盘读取 PNG/JPEG 图像
func loadCGImage(from url: URL) -> CGImage {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
        fputs("错误：无法读取源图标文件 -> \(url.path)\n", stderr)
        exit(1)
    }
    return image
}

/// 将 CGImage 编码为 PNG 二进制数据
func encodePNGData(from image: CGImage) -> Data {
    let data = NSMutableData()
    guard let destination = CGImageDestinationCreateWithData(
        data as CFMutableData,
        UTType.png.identifier as CFString,
        1,
        nil
    ) else {
        fputs("错误：无法创建 PNG 编码器\n", stderr)
        exit(1)
    }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else {
        fputs("错误：PNG 编码输出失败\n", stderr)
        exit(1)
    }
    return data as Data
}

/// 将 CGImage 保存为 PNG 文件
func savePNG(_ image: CGImage, to url: URL) throws {
    try ensureDirectory(url.deletingLastPathComponent())
    let data = encodePNGData(from: image)
    try data.write(to: url, options: .atomic)
}

/// 创建指定尺寸与透明度模式的 sRGB 位图画布
func makeBitmapContext(width: Int, height: Int, hasAlpha: Bool) -> CGContext {
    let alphaInfo: CGImageAlphaInfo = hasAlpha ? .premultipliedLast : .noneSkipLast
    guard let ctx = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: srgbColorSpace,
        bitmapInfo: alphaInfo.rawValue
    ) else {
        fputs("错误：无法创建 \(width)x\(height) 位图上下文\n", stderr)
        exit(1)
    }
    ctx.interpolationQuality = .high
    if hasAlpha {
        ctx.clear(CGRect(x: 0, y: 0, width: width, height: height))
    }
    return ctx
}

/// 使用高质量插值缩放图像（支持保留或剥离 Alpha 通道）
func resizeImage(_ image: CGImage, size: Int, hasAlpha: Bool) -> CGImage {
    let ctx = makeBitmapContext(width: size, height: size, hasAlpha: hasAlpha)
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
    guard let result = ctx.makeImage() else {
        fputs("错误：缩放生成 \(size)x\(size) 图像失败\n", stderr)
        exit(1)
    }
    return result
}

/// 生成苹果连续超椭圆圆角矩形路径（p = 4.8 对应约 22.4% 等效圆角曲率，过渡平滑无突变）
func makeSquirclePath(in rect: CGRect, power: CGFloat = 4.8, steps: Int = 720) -> CGPath {
    let path = CGMutablePath()
    let cx = rect.midX
    let cy = rect.midY
    let rx = rect.width * 0.5
    let ry = rect.height * 0.5
    let invExp = 2.0 / power

    for i in 0..<steps {
        let theta = (CGFloat(i) / CGFloat(steps)) * (.pi * 2.0)
        let cosT = cos(theta)
        let sinT = sin(theta)
        let xSign: CGFloat = cosT >= 0 ? 1.0 : -1.0
        let ySign: CGFloat = sinT >= 0 ? 1.0 : -1.0
        let x = cx + rx * xSign * pow(abs(cosT), invExp)
        let y = cy + ry * ySign * pow(abs(sinT), invExp)
        if i == 0 {
            path.move(to: CGPoint(x: x, y: y))
        } else {
            path.addLine(to: CGPoint(x: x, y: y))
        }
    }
    path.closeSubpath()
    return path
}

/// 生成带圆角裁切、底部柔和投影与顶部微弱内高光描边的透明底图标母版
func renderFramedMaster(
    source: CGImage,
    canvasSize: Int = 1024,
    contentRect: CGRect,
    isCircle: Bool,
    shadowOffsetY: CGFloat,
    shadowBlur: CGFloat,
    shadowAlpha: CGFloat,
    topHighlightAlpha: CGFloat,
    bottomHighlightAlpha: CGFloat,
    strokeWidth: CGFloat = 2.0
) -> CGImage {
    let ctx = makeBitmapContext(width: canvasSize, height: canvasSize, hasAlpha: true)
    let clipPath: CGPath = isCircle
        ? CGPath(ellipseIn: contentRect, transform: nil)
        : makeSquirclePath(in: contentRect)

    // 先在图形底层绘制柔和向下投影
    ctx.saveGState()
    if shadowAlpha > 0 && shadowBlur > 0 {
        let shadowColor = CGColor(
            colorSpace: srgbColorSpace,
            components: [0.0, 0.0, 0.0, shadowAlpha]
        )!
        ctx.setShadow(offset: CGSize(width: 0, height: shadowOffsetY), blur: shadowBlur, color: shadowColor)
    }
    ctx.setFillColor(CGColor(colorSpace: srgbColorSpace, components: [0.04, 0.05, 0.09, 1.0])!)
    ctx.addPath(clipPath)
    ctx.fillPath()
    ctx.restoreGState()

    // 裁切至超椭圆或正圆区域并满铺绘制主图
    ctx.saveGState()
    ctx.addPath(clipPath)
    ctx.clip()
    ctx.draw(source, in: contentRect)

    // 叠加克制的顶部至底部内边缘高光环，提升暗色图标在深色壁纸或 Dock 上的边界精致度
    if strokeWidth > 0 && (topHighlightAlpha > 0 || bottomHighlightAlpha > 0) {
        ctx.saveGState()
        ctx.addPath(clipPath)
        // 外半侧将被外层 clip 裁剪，实际可见宽度恰好为 strokeWidth
        ctx.setLineWidth(strokeWidth * 2.0)
        ctx.replacePathWithStrokedPath()
        ctx.clip()

        let gradColors = [
            CGColor(colorSpace: srgbColorSpace, components: [1.0, 1.0, 1.0, topHighlightAlpha])!,
            CGColor(colorSpace: srgbColorSpace, components: [1.0, 1.0, 1.0, bottomHighlightAlpha])!,
        ] as CFArray
        if let gradient = CGGradient(colorsSpace: srgbColorSpace, colors: gradColors, locations: [0.0, 1.0]) {
            ctx.drawLinearGradient(
                gradient,
                start: CGPoint(x: contentRect.midX, y: contentRect.maxY),
                end: CGPoint(x: contentRect.midX, y: contentRect.minY),
                options: []
            )
        }
        ctx.restoreGState()
    }
    ctx.restoreGState()

    guard let result = ctx.makeImage() else {
        fputs("错误：渲染带边框图标母版失败\n", stderr)
        exit(1)
    }
    return result
}

// MARK: - Android 自适应前景与单色剪影抠图

/// 三次平滑阶跃函数
func smoothstep(_ edge0: Double, _ edge1: Double, _ x: Double) -> Double {
    let t = max(0.0, min(1.0, (x - edge0) / (edge1 - edge0)))
    return t * t * (3.0 - 2.0 * t)
}

/// 从原图精准抠取播放三角（含主白块与右下拉丝钛银切角），返回着色前景图与纯白单色剪影图
func extractPlayMarkImages(
    from source: CGImage,
    lowThreshold: Double = 92.0,
    highThreshold: Double = 136.0
) -> (colorCutout: CGImage, monochromeCutout: CGImage) {
    let w = source.width
    let h = source.height
    var srcBytes = [UInt8](repeating: 0, count: w * h * 4)

    guard let readCtx = CGContext(
        data: &srcBytes,
        width: w,
        height: h,
        bitsPerComponent: 8,
        bytesPerRow: w * 4,
        space: srgbColorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        fputs("错误：无法读取原图像素缓冲区\n", stderr)
        exit(1)
    }
    readCtx.draw(source, in: CGRect(x: 0, y: 0, width: w, height: h))

    // 按源画布比例定义主体安全包围盒（基准为 1254x1254 下的 [360..895, 350..920]）
    let sx = Double(w) / 1254.0
    let sy = Double(h) / 1254.0
    let boxMinX = Int(floor(360.0 * sx))
    let boxMaxX = Int(ceil(895.0 * sx))
    let boxMinY = Int(floor(350.0 * sy))
    let boxMaxY = Int(ceil(920.0 * sy))

    // 逐行采样左右边缘纯净背景的平均 RGB，适应纵向深海渐变底色
    var rowBgR = [Double](repeating: 0, count: h)
    var rowBgG = [Double](repeating: 0, count: h)
    var rowBgB = [Double](repeating: 0, count: h)
    var rowBgLum = [Double](repeating: 0, count: h)

    let leftStart = min(max(0, Int(round(10.0 * sx))), w - 1)
    let leftEnd = min(max(leftStart, Int(round(50.0 * sx))), w - 1)
    let rightStart = max(0, w - 1 - Int(round(50.0 * sx)))
    let rightEnd = max(rightStart, w - 1 - Int(round(10.0 * sx)))

    for y in 0..<h {
        var sumR = 0.0, sumG = 0.0, sumB = 0.0, count = 0.0
        for x in leftStart...leftEnd {
            let idx = (y * w + x) * 4
            sumR += Double(srcBytes[idx])
            sumG += Double(srcBytes[idx + 1])
            sumB += Double(srcBytes[idx + 2])
            count += 1.0
        }
        for x in rightStart...rightEnd {
            let idx = (y * w + x) * 4
            sumR += Double(srcBytes[idx])
            sumG += Double(srcBytes[idx + 1])
            sumB += Double(srcBytes[idx + 2])
            count += 1.0
        }
        let r = sumR / max(count, 1.0)
        let g = sumG / max(count, 1.0)
        let b = sumB / max(count, 1.0)
        rowBgR[y] = r
        rowBgG[y] = g
        rowBgB[y] = b
        rowBgLum[y] = r * 0.299 + g * 0.587 + b * 0.114
    }

    var colorOut = [UInt8](repeating: 0, count: w * h * 4)
    var monoOut = [UInt8](repeating: 0, count: w * h * 4)

    for y in 0..<h {
        if y < boxMinY || y > boxMaxY { continue }
        let bgR = rowBgR[y]
        let bgG = rowBgG[y]
        let bgB = rowBgB[y]
        let bgLum = rowBgLum[y]

        for x in boxMinX...boxMaxX {
            let idx = (y * w + x) * 4
            let r = Double(srcBytes[idx])
            let g = Double(srcBytes[idx + 1])
            let b = Double(srcBytes[idx + 2])
            let lum = r * 0.299 + g * 0.587 + b * 0.114

            guard lum > bgLum else { continue }
            let dr = r - bgR
            let dg = g - bgG
            let db = b - bgB
            let dist = sqrt(dr * dr + dg * dg + db * db)

            let alpha = smoothstep(lowThreshold, highThreshold, dist)
            guard alpha > 0.002 else { continue }

            // 对半透明边缘像素做背景反混合，去除深色黑边残留并预乘输出
            let denom = max(alpha, 0.08)
            let pureR = max(0.0, min(255.0, (r - (1.0 - alpha) * bgR) / denom))
            let pureG = max(0.0, min(255.0, (g - (1.0 - alpha) * bgG) / denom))
            let pureB = max(0.0, min(255.0, (b - (1.0 - alpha) * bgB) / denom))

            let aByte = UInt8(max(0, min(255, Int(round(alpha * 255.0)))))
            colorOut[idx] = UInt8(max(0, min(255, Int(round(pureR * alpha)))))
            colorOut[idx + 1] = UInt8(max(0, min(255, Int(round(pureG * alpha)))))
            colorOut[idx + 2] = UInt8(max(0, min(255, Int(round(pureB * alpha)))))
            colorOut[idx + 3] = aByte

            monoOut[idx] = aByte
            monoOut[idx + 1] = aByte
            monoOut[idx + 2] = aByte
            monoOut[idx + 3] = aByte
        }
    }

    func buildImage(from buffer: inout [UInt8]) -> CGImage {
        let data = Data(buffer) as CFData
        guard let provider = CGDataProvider(data: data),
              let img = CGImage(
                width: w,
                height: h,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: w * 4,
                space: srgbColorSpace,
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider,
                decode: nil,
                shouldInterpolate: true,
                intent: .defaultIntent
              ) else {
            fputs("错误：构建前景抠图 CGImage 失败\n", stderr)
            exit(1)
        }
        return img
    }

    return (buildImage(from: &colorOut), buildImage(from: &monoOut))
}

// MARK: - Windows / Web ICO 打包器

/// 将多分辨率 RGBA PNG 图像流封装为标准微软 ICO 文件
func writeICO(images: [(size: Int, image: CGImage)], to url: URL) throws {
    try ensureDirectory(url.deletingLastPathComponent())
    let pngChunks = images.map { (size: $0.size, data: encodePNGData(from: $0.image)) }

    var out = Data()
    func appendUInt16LE(_ v: UInt16) {
        var le = v.littleEndian
        withUnsafeBytes(of: &le) { out.append(contentsOf: $0) }
    }
    func appendUInt32LE(_ v: UInt32) {
        var le = v.littleEndian
        withUnsafeBytes(of: &le) { out.append(contentsOf: $0) }
    }

    // ICONDIR 文件头（6 字节）
    appendUInt16LE(0)
    appendUInt16LE(1)
    appendUInt16LE(UInt16(pngChunks.count))

    // 计算首帧图像偏移量 = 文件头 6 字节 + 目录项数量 * 16 字节
    var currentOffset = 6 + pngChunks.count * 16
    for chunk in pngChunks {
        let dimByte: UInt8 = chunk.size >= 256 ? 0 : UInt8(chunk.size)
        out.append(dimByte)          // bWidth
        out.append(dimByte)          // bHeight
        out.append(0)                // bColorCount（真彩色固定为 0）
        out.append(0)                // bReserved
        appendUInt16LE(1)            // wPlanes
        appendUInt16LE(32)           // wBitCount
        appendUInt32LE(UInt32(chunk.data.count))
        appendUInt32LE(UInt32(currentOffset))
        currentOffset += chunk.data.count
    }

    for chunk in pngChunks {
        out.append(chunk.data)
    }

    try out.write(to: url, options: .atomic)
}

// MARK: - 主生成流程

let repoRoot = resolveRepoRoot()
let defaultInputURL = repoRoot.appendingPathComponent("docs/design/icon_proposals_v3_refined/v3_01_rounded_titanium.png")
let inputURL = CommandLine.arguments.count > 1
    ? URL(fileURLWithPath: CommandLine.arguments[1])
    : defaultInputURL

guard FileManager.default.fileExists(atPath: inputURL.path) else {
    fputs("错误：找不到源图标文件 -> \(inputURL.path)\n", stderr)
    exit(1)
}

print("正在加载源图标：\(inputURL.path)")
let sourceImage = loadCGImage(from: inputURL)

do {
    // 1. 生成 1024x1024 纯净无 Alpha 母版图
    let master1024Opaque = resizeImage(sourceImage, size: 1024, hasAlpha: false)
    let masterAssetURL = repoRoot.appendingPathComponent("app/assets/icon/app_icon_1024.png")
    try savePNG(master1024Opaque, to: masterAssetURL)
    print("✓ 母版原图：1 份 -> \(masterAssetURL.path)")

    // 2. 生成 iOS 全套 15 份无透明通道直角满铺图标
    let iosDir = repoRoot.appendingPathComponent("app/ios/Runner/Assets.xcassets/AppIcon.appiconset")
    let iosSpecs: [(filename: String, pixels: Int)] = [
        ("Icon-App-20x20@1x.png", 20),
        ("Icon-App-20x20@2x.png", 40),
        ("Icon-App-20x20@3x.png", 60),
        ("Icon-App-29x29@1x.png", 29),
        ("Icon-App-29x29@2x.png", 58),
        ("Icon-App-29x29@3x.png", 87),
        ("Icon-App-40x40@1x.png", 40),
        ("Icon-App-40x40@2x.png", 80),
        ("Icon-App-40x40@3x.png", 120),
        ("Icon-App-60x60@2x.png", 120),
        ("Icon-App-60x60@3x.png", 180),
        ("Icon-App-76x76@1x.png", 76),
        ("Icon-App-76x76@2x.png", 152),
        ("Icon-App-83.5x83.5@2x.png", 167),
        ("Icon-App-1024x1024@1x.png", 1024),
    ]
    for spec in iosSpecs {
        let resized = resizeImage(sourceImage, size: spec.pixels, hasAlpha: false)
        try savePNG(resized, to: iosDir.appendingPathComponent(spec.filename))
    }
    print("✓ iOS 图标：\(iosSpecs.count) 份 -> \(iosDir.path)")

    // 3. 生成 macOS 全套 7 份透明底连续超椭圆 Dock 规范图标
    let macosDir = repoRoot.appendingPathComponent("app/macos/Runner/Assets.xcassets/AppIcon.appiconset")
    let macosMaster = renderFramedMaster(
        source: sourceImage,
        canvasSize: 1024,
        contentRect: CGRect(x: 100, y: 100, width: 824, height: 824),
        isCircle: false,
        shadowOffsetY: -12,
        shadowBlur: 28,
        shadowAlpha: 0.34,
        topHighlightAlpha: 0.16,
        bottomHighlightAlpha: 0.04,
        strokeWidth: 2.0
    )
    let macosSpecs: [(filename: String, pixels: Int)] = [
        ("app_icon_16.png", 16),
        ("app_icon_32.png", 32),
        ("app_icon_64.png", 64),
        ("app_icon_128.png", 128),
        ("app_icon_256.png", 256),
        ("app_icon_512.png", 512),
        ("app_icon_1024.png", 1024),
    ]
    for spec in macosSpecs {
        let resized = spec.pixels == 1024
            ? macosMaster
            : resizeImage(macosMaster, size: spec.pixels, hasAlpha: true)
        try savePNG(resized, to: macosDir.appendingPathComponent(spec.filename))
    }
    print("✓ macOS 图标：\(macosSpecs.count) 份 -> \(macosDir.path)")

    // 4. 生成 Android 全套 20 份（传统方圆角、传统圆形、Adaptive 前景层与 13+ Monochrome 单色层）
    let androidResDir = repoRoot.appendingPathComponent("app/android/app/src/main/res")
    let androidDensities: [(dir: String, legacySize: Int, adaptiveSize: Int)] = [
        ("mipmap-mdpi", 48, 108),
        ("mipmap-hdpi", 72, 162),
        ("mipmap-xhdpi", 96, 216),
        ("mipmap-xxhdpi", 144, 324),
        ("mipmap-xxxhdpi", 192, 432),
    ]

    let squircle92Rect = CGRect(x: 41, y: 41, width: 942, height: 942)
    let androidLegacyMaster = renderFramedMaster(
        source: sourceImage,
        canvasSize: 1024,
        contentRect: squircle92Rect,
        isCircle: false,
        shadowOffsetY: -10,
        shadowBlur: 22,
        shadowAlpha: 0.30,
        topHighlightAlpha: 0.15,
        bottomHighlightAlpha: 0.04,
        strokeWidth: 2.0
    )
    let androidRoundMaster = renderFramedMaster(
        source: sourceImage,
        canvasSize: 1024,
        contentRect: squircle92Rect,
        isCircle: true,
        shadowOffsetY: -10,
        shadowBlur: 22,
        shadowAlpha: 0.30,
        topHighlightAlpha: 0.15,
        bottomHighlightAlpha: 0.04,
        strokeWidth: 2.0
    )

    let (colorCutout, monoCutout) = extractPlayMarkImages(from: sourceImage)

    // 在 1024x1024 透明前景层上叠加柔和投影，保持 1.0x 原图比例居中定位
    let fgCtx = makeBitmapContext(width: 1024, height: 1024, hasAlpha: true)
    fgCtx.saveGState()
    let fgShadowColor = CGColor(colorSpace: srgbColorSpace, components: [0.0, 0.0, 0.0, 0.45])!
    fgCtx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: fgShadowColor)
    fgCtx.draw(colorCutout, in: CGRect(x: 0, y: 0, width: 1024, height: 1024))
    fgCtx.restoreGState()
    guard let androidFgMaster = fgCtx.makeImage() else {
        fputs("错误：合成 Android 自适应前景母版失败\n", stderr)
        exit(1)
    }

    let monoCtx = makeBitmapContext(width: 1024, height: 1024, hasAlpha: true)
    monoCtx.draw(monoCutout, in: CGRect(x: 0, y: 0, width: 1024, height: 1024))
    guard let androidMonoMaster = monoCtx.makeImage() else {
        fputs("错误：合成 Android 单色剪影母版失败\n", stderr)
        exit(1)
    }

    for density in androidDensities {
        let dirURL = androidResDir.appendingPathComponent(density.dir)
        try savePNG(
            resizeImage(androidLegacyMaster, size: density.legacySize, hasAlpha: true),
            to: dirURL.appendingPathComponent("ic_launcher.png")
        )
        try savePNG(
            resizeImage(androidRoundMaster, size: density.legacySize, hasAlpha: true),
            to: dirURL.appendingPathComponent("ic_launcher_round.png")
        )
        try savePNG(
            resizeImage(androidFgMaster, size: density.adaptiveSize, hasAlpha: true),
            to: dirURL.appendingPathComponent("ic_launcher_foreground.png")
        )
        try savePNG(
            resizeImage(androidMonoMaster, size: density.adaptiveSize, hasAlpha: true),
            to: dirURL.appendingPathComponent("ic_launcher_monochrome.png")
        )
    }
    print("✓ Android 图标：20 份 -> \(androidResDir.path)")

    // 5. 生成 Windows 多分辨率 ICO（16/24 采用 96% 微阴影，32..256 采用 92% 标准超椭圆）
    let smallSquircleMaster = renderFramedMaster(
        source: sourceImage,
        canvasSize: 1024,
        contentRect: CGRect(x: 20, y: 20, width: 984, height: 984),
        isCircle: false,
        shadowOffsetY: -6,
        shadowBlur: 12,
        shadowAlpha: 0.16,
        topHighlightAlpha: 0.18,
        bottomHighlightAlpha: 0.05,
        strokeWidth: 2.0
    )

    let windowsSizes = [16, 24, 32, 48, 64, 128, 256]
    let windowsFrames: [(size: Int, image: CGImage)] = windowsSizes.map { size in
        let master = size <= 24 ? smallSquircleMaster : androidLegacyMaster
        return (size: size, image: resizeImage(master, size: size, hasAlpha: true))
    }
    let windowsIcoURL = repoRoot.appendingPathComponent("app/windows/runner/resources/app_icon.ico")
    try writeICO(images: windowsFrames, to: windowsIcoURL)
    print("✓ Windows ICO（7 帧）：1 份 -> \(windowsIcoURL.path)")

    // 6. 生成 Web 官网与源工坊全套 7 份图标
    let webPublicDir = repoRoot.appendingPathComponent("web/public")
    let webIcoFrames: [(size: Int, image: CGImage)] = [16, 32, 48].map { size in
        let master = size <= 24 ? smallSquircleMaster : androidLegacyMaster
        return (size: size, image: resizeImage(master, size: size, hasAlpha: true))
    }
    try writeICO(images: webIcoFrames, to: webPublicDir.appendingPathComponent("favicon.ico"))
    try savePNG(
        resizeImage(androidLegacyMaster, size: 32, hasAlpha: true),
        to: webPublicDir.appendingPathComponent("favicon-32x32.png")
    )
    try savePNG(
        resizeImage(sourceImage, size: 180, hasAlpha: false),
        to: webPublicDir.appendingPathComponent("apple-touch-icon.png")
    )
    try savePNG(
        resizeImage(androidLegacyMaster, size: 192, hasAlpha: true),
        to: webPublicDir.appendingPathComponent("icons/icon-192.png")
    )
    try savePNG(
        resizeImage(androidLegacyMaster, size: 512, hasAlpha: true),
        to: webPublicDir.appendingPathComponent("icons/icon-512.png")
    )
    try savePNG(
        resizeImage(sourceImage, size: 192, hasAlpha: false),
        to: webPublicDir.appendingPathComponent("icons/icon-maskable-192.png")
    )
    try savePNG(
        resizeImage(sourceImage, size: 512, hasAlpha: false),
        to: webPublicDir.appendingPathComponent("icons/icon-maskable-512.png")
    )
    print("✓ Web 图标：7 份 -> \(webPublicDir.path)")
    print("全部 51 份五端图标资产生成完毕。")
} catch {
    fputs("错误：写出图标资产失败 -> \(error.localizedDescription)\n", stderr)
    exit(1)
}
