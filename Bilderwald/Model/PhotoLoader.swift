import ImageIO
import UIKit

/// Decodes bundled photos at the size they are shown and crops them around their focus point.
enum PhotoLoader {
    private static let cache = NSCache<NSString, UIImage>()

    /// Returns the photo cropped to `aspectRatio` (width / height) with its long side near `maxPixelSize`.
    static func image(for photo: Photo, aspectRatio: CGFloat, maxPixelSize: CGFloat) -> UIImage? {
        let key = "\(photo.file)|\(aspectRatio)|\(Int(maxPixelSize))" as NSString
        if let cached = cache.object(forKey: key) { return cached }

        guard let url = Bundle.main.url(forResource: photo.file, withExtension: nil),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }

        let zoom = max(CGFloat(photo.zoom ?? 1), 1)
        // Factor 1.5 leaves enough pixels for square crops out of 3:2 photos.
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize * zoom * 1.5,
        ]
        guard let decoded = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }

        let rect = cropRect(
            imageSize: CGSize(width: decoded.width, height: decoded.height),
            aspectRatio: aspectRatio,
            focus: CGPoint(x: photo.focusX, y: photo.focusY),
            zoom: zoom
        )
        guard let cropped = decoded.cropping(to: rect) else { return nil }
        let image = UIImage(cgImage: cropped)
        cache.setObject(image, forKey: key)
        return image
    }

    /// Largest rectangle of the given aspect ratio, shrunk by `zoom`, centred on `focus` and kept inside the image.
    nonisolated static func cropRect(imageSize: CGSize, aspectRatio: CGFloat, focus: CGPoint, zoom: CGFloat) -> CGRect {
        var width = imageSize.width
        var height = imageSize.height
        if width / height > aspectRatio {
            width = height * aspectRatio
        } else {
            height = width / aspectRatio
        }
        width /= zoom
        height /= zoom
        let x = min(max(focus.x * imageSize.width - width / 2, 0), imageSize.width - width)
        let y = min(max(focus.y * imageSize.height - height / 2, 0), imageSize.height - height)
        return CGRect(x: x, y: y, width: width, height: height).integral
    }
}
