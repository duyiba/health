import Foundation
import Vision
import VisionKit
import UIKit

/// On-device OCR service using Apple Vision framework
final class OCRService: OCRServiceProtocol {
    static let shared = OCRService()

    private init() {}

    // MARK: - Image OCR

    func recognizeText(from imageData: Data) async throws -> OCRResult {
        guard let image = UIImage(data: imageData)?.cgImage else {
            throw OCRError.invalidImageData
        }

        return try await performOCR(on: image)
    }

    // MARK: - PDF OCR

    func recognizeTextFromPDF(_ pdfData: Data) async throws -> [OCRResult] {
        guard let provider = CGDataProvider(data: pdfData as CFData),
              let pdf = CGPDFDocument(provider) else {
            throw OCRError.invalidPDFData
        }

        var results: [OCRResult] = []

        for pageNumber in 1...pdf.numberOfPages {
            guard let page = pdf.page(at: pageNumber) else { continue }

            let pageRect = page.getBoxRect(.mediaBox)
            let renderer = UIGraphicsImageRenderer(size: pageRect.size)
            let image = renderer.image { ctx in
                UIColor.white.set()
                ctx.fill(pageRect)
                ctx.cgContext.translateBy(x: 0, y: pageRect.size.height)
                ctx.cgContext.scaleBy(x: 1.0, y: -1.0)
                ctx.cgContext.drawPDFPage(page)
            }

            if let cgImage = image.cgImage {
                let result = try await performOCR(on: cgImage)
                results.append(result)
            }
        }

        return results
    }

    // MARK: - OCR Engine

    private func performOCR(on cgImage: CGImage) async throws -> OCRResult {
        return try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if let error = error {
                    continuation.resume(throwing: OCRError.recognitionFailed(error))
                    return
                }

                guard let observations = request.results as? [VNRecognizedTextObservation] else {
                    continuation.resume(throwing: OCRError.noTextFound)
                    return
                }

                let lines: [OCRLine] = observations.compactMap { observation in
                    guard let topCandidate = observation.topCandidates(1).first else {
                        return nil
                    }
                    return OCRLine(
                        text: topCandidate.string,
                        confidence: Float(topCandidate.confidence),
                        boundingBox: observation.boundingBox
                    )
                }

                let rawText = lines.map(\.text).joined(separator: "\n")
                let avgConfidence = lines.isEmpty ? 0 : lines.map(\.confidence).reduce(0, +) / Float(lines.count)

                let result = OCRResult(
                    rawText: rawText,
                    confidence: avgConfidence,
                    lines: lines
                )

                continuation.resume(returning: result)
            }

            // Configure for medical/Chinese text
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.recognitionLanguages = ["zh-Hans", "zh-Hant", "en-US"]
            request.minimumTextHeight = 0.01 // 1% of image height

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])

            do {
                try handler.perform([request])
            } catch {
                continuation.resume(throwing: OCRError.recognitionFailed(error))
            }
        }
    }
}

// MARK: - VisionKit Document Scanner

extension OCRService {
    /// Returns a VNDocumentCameraViewController for scanning documents
    @MainActor
    static func makeDocumentScanner(delegate: VNDocumentCameraViewControllerDelegate) -> VNDocumentCameraViewController {
        let scanner = VNDocumentCameraViewController()
        scanner.delegate = delegate
        return scanner
    }
}

enum OCRError: LocalizedError {
    case invalidImageData
    case invalidPDFData
    case recognitionFailed(Error)
    case noTextFound

    var errorDescription: String? {
        switch self {
        case .invalidImageData:
            return "无法读取图片数据"
        case .invalidPDFData:
            return "无法读取PDF文件"
        case .recognitionFailed(let error):
            return "文字识别失败：\(error.localizedDescription)"
        case .noTextFound:
            return "未识别到文字内容"
        }
    }
}
