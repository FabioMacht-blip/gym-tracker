import ImageIO
import UIKit
import Vision

/// Was auf einem Essens-Foto erkannt wurde. Alles läuft auf dem Gerät (Apple Vision), nichts wird hochgeladen.
struct FoodPhotoResult: Equatable {
    var label: ParsedLabel?
    var guesses: [FoodGuess]
    var productName: String?
    /// Die Bilderkennung sieht Essen, weiß aber nicht genau, was.
    var seesFood: Bool
    var rows: [String]
    var topClasses: [String]

    static let empty = FoodPhotoResult(label: nil, guesses: [], productName: nil, seesFood: false, rows: [], topClasses: [])
}

enum FoodPhotoAnalyzer {
    /// 1. Text lesen (Nährwerttabelle), 2. Bild einordnen (Gericht/Obst/…). Beides auf dem Gerät.
    static func analyze(_ image: UIImage) async -> FoodPhotoResult {
        guard let cgImage = image.cgImage else { return .empty }
        let orientation = CGImagePropertyOrientation(image.imageOrientation)
        return await Task.detached(priority: .userInitiated) {
            let boxes = FoodPhotoAnalyzer.recognizeText(cgImage, orientation: orientation)
            let classes = FoodPhotoAnalyzer.classify(cgImage, orientation: orientation)
            let rows = TextLayout.rows(boxes)
            return FoodPhotoResult(
                label: NutritionLabelParser.parse(rows: rows),
                guesses: FoodPhotoMatcher.guesses(classes),
                productName: TextLayout.productName(boxes),
                seesFood: FoodPhotoMatcher.seesFood(classes),
                rows: rows,
                topClasses: classes.prefix(5).map { "\($0.identifier) \(Int($0.confidence * 100)) %" }
            )
        }.value
    }

    static func recognizeText(_ image: CGImage, orientation: CGImagePropertyOrientation) -> [TextBox] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        let supported = (try? request.supportedRecognitionLanguages()) ?? []
        let wanted = ["de-DE", "en-US"].filter { supported.contains($0) }
        if !wanted.isEmpty { request.recognitionLanguages = wanted }
        let handler = VNImageRequestHandler(cgImage: image, orientation: orientation, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return []
        }
        return (request.results ?? []).compactMap { observation in
            guard let text = observation.topCandidates(1).first?.string else { return nil }
            let box = observation.boundingBox
            return TextBox(text: text, x: box.minX, y: box.minY, width: box.width, height: box.height)
        }
    }

    static func classify(_ image: CGImage, orientation: CGImagePropertyOrientation) -> [(identifier: String, confidence: Double)] {
        let request = VNClassifyImageRequest()
        let handler = VNImageRequestHandler(cgImage: image, orientation: orientation, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return []
        }
        return (request.results ?? [])
            .filter { $0.confidence >= 0.05 }
            .sorted { $0.confidence > $1.confidence }
            .map { (identifier: $0.identifier, confidence: Double($0.confidence)) }
    }

    /// Alle Bildklassen, die Vision kennt (für Tests der Zuordnung).
    static func knownClasses() -> [String] {
        (try? VNClassifyImageRequest().supportedIdentifiers()) ?? []
    }
}

extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .upMirrored: self = .upMirrored
        case .down: self = .down
        case .downMirrored: self = .downMirrored
        case .left: self = .left
        case .leftMirrored: self = .leftMirrored
        case .right: self = .right
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}

// MARK: - Beispiel-Etikett (Screenshots, Tests)

enum SampleLabel {
    static let rows: [(String, String)] = [
        ("Nährwerte", "pro 100 g"),
        ("Brennwert", "1590 kJ / 380 kcal"),
        ("Fett", "9,0 g"),
        ("davon gesättigte Fettsäuren", "1,8 g"),
        ("Kohlenhydrate", "58 g"),
        ("davon Zucker", "21 g"),
        ("Eiweiß", "12 g"),
        ("Salz", "0,4 g")
    ]

    /// Zeichnet eine Nährwerttabelle wie auf einer Verpackung (für Demo-Screenshots und den OCR-Test).
    static func image(title: String = "Hafer Riegel", serving: String = "1 Riegel = 45 g") -> UIImage {
        let size = CGSize(width: 640, height: 560)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            let titleFont = UIFont.systemFont(ofSize: 44, weight: .black)
            let font = UIFont.systemFont(ofSize: 26, weight: .medium)
            let bold = UIFont.systemFont(ofSize: 26, weight: .bold)
            (title as NSString).draw(at: CGPoint(x: 36, y: 28), withAttributes: [.font: titleFont, .foregroundColor: UIColor.black])
            var y: CGFloat = 112
            for (index, row) in rows.enumerated() {
                let attributes: [NSAttributedString.Key: Any] = [.font: index == 0 ? bold : font, .foregroundColor: UIColor.black]
                (row.0 as NSString).draw(at: CGPoint(x: 36, y: y), withAttributes: attributes)
                (row.1 as NSString).draw(at: CGPoint(x: 400, y: y), withAttributes: attributes)
                UIColor(white: 0.75, alpha: 1).setFill()
                context.fill(CGRect(x: 36, y: y + 40, width: size.width - 72, height: 1.5))
                y += 48
            }
            (serving as NSString).draw(at: CGPoint(x: 36, y: y + 8), withAttributes: [.font: font, .foregroundColor: UIColor.darkGray])
        }
    }
}
