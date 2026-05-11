import Foundation
import PDFKit
import UIKit

/// Generates PDF documents for clinic-ready health summaries
final class PDFExporter: PDFExportProtocol {
    static let shared = PDFExporter()

    private init() {}

    // MARK: - Page Layout Constants

    private enum Layout {
        static let pageWidth: CGFloat = 595 // A4
        static let pageHeight: CGFloat = 842 // A4
        static let margin: CGFloat = 50
        static let contentWidth: CGFloat = pageWidth - 2 * margin
        static let lineHeight: CGFloat = 20
        static let titleFontSize: CGFloat = 24
        static let headingFontSize: CGFloat = 16
        static let bodyFontSize: CGFloat = 11
        static let smallFontSize: CGFloat = 9
    }

    // MARK: - Export Health Summary

    func export(summary: HealthSummary) async throws -> Data {
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(
            x: 0, y: 0,
            width: Layout.pageWidth,
            height: Layout.pageHeight
        ))

        let data = renderer.pdfData { context in
            // Page 1: Header + Body States + Anomalies
            context.beginPage()
            var yOffset = renderHeader(summary: summary, drawAt: Layout.margin)

            yOffset = renderBodyStates(summary: summary, drawAt: yOffset + Layout.lineHeight * 2)
            yOffset = renderAnomalySummary(summary: summary, drawAt: yOffset + Layout.lineHeight * 2)

            // Check if we need a new page for trends
            if yOffset > Layout.pageHeight - 250 {
                context.beginPage()
                yOffset = Layout.margin
            } else {
                yOffset += Layout.lineHeight * 2
            }

            // Page 1 or 2: Trend Analysis
            yOffset = renderTrendAnalyses(summary: summary, drawAt: yOffset)

            // New page: Medical Records Timeline
            context.beginPage()
            yOffset = renderMedicalRecords(summary: summary, drawAt: Layout.margin)

            // New page: Timeline
            if yOffset > Layout.pageHeight - 200 {
                context.beginPage()
                yOffset = Layout.margin
            } else {
                yOffset += Layout.lineHeight
            }
            yOffset = renderTimeline(summary: summary, drawAt: yOffset)

            // Footer on last page
            renderDisclaimer(summary: summary, drawAt: Layout.pageHeight - 60)
        }

        return data
    }

    func export(records: [MedicalRecord]) async throws -> Data {
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(
            x: 0, y: 0,
            width: Layout.pageWidth,
            height: Layout.pageHeight
        ))

        let data = renderer.pdfData { context in
            context.beginPage()
            var yOffset = Layout.margin

            // Title
            drawText("医疗记录导出", fontSize: Layout.titleFontSize, isBold: true, atY: &yOffset)
            drawText("导出时间：\(Date().formatted("yyyy-MM-dd HH:mm"))", fontSize: Layout.smallFontSize, atY: &yOffset)

            yOffset += Layout.lineHeight

            for record in records {
                if yOffset > Layout.pageHeight - 100 {
                    context.beginPage()
                    yOffset = Layout.margin
                }

                drawText("\(record.examinationDate.formatted("yyyy-MM-dd")) | \(record.hospitalName ?? "未知医院")",
                         fontSize: Layout.headingFontSize, isBold: true, atY: &yOffset)
                drawText("类型：\(record.examinationType ?? "未分类")", fontSize: Layout.bodyFontSize, atY: &yOffset)

                if let conclusion = record.doctorConclusion {
                    drawText("结论：\(conclusion)", fontSize: Layout.bodyFontSize, atY: &yOffset)
                }

                if record.indicators.isNotEmpty {
                    drawText("检查指标：", fontSize: Layout.bodyFontSize, atY: &yOffset)
                    for indicator in record.indicators {
                        let abnormal = indicator.isAbnormal ? " ⚠️" : ""
                        drawText("  • \(indicator.name): \(indicator.formattedValue)  (参考范围: \(indicator.referenceRange ?? "未提供"))\(abnormal)",
                                 fontSize: Layout.smallFontSize, atY: &yOffset)
                    }
                }

                yOffset += Layout.lineHeight / 2
            }

            renderDisclaimerSimple(drawAt: Layout.pageHeight - 40)
        }

        return data
    }

    // MARK: - Rendering Sections

    private func renderHeader(summary: HealthSummary, drawAt y: CGFloat) -> CGFloat {
        var yOffset = y

        drawText("就医健康摘要", fontSize: Layout.titleFontSize, isBold: true, atY: &yOffset)

        let subtitle = "生成日期：\(summary.generatedDate.formatted("yyyy-MM-dd HH:mm")) | 仅供医生参考"
        drawText(subtitle, fontSize: Layout.smallFontSize, isBold: false, atY: &yOffset)

        yOffset += Layout.lineHeight / 2

        // Patient info
        if let name = summary.profile.name {
            drawText("姓名：\(name)", fontSize: Layout.bodyFontSize, atY: &yOffset)
        }
        drawText("年龄：\(summary.profile.age?.description ?? "未知")  |  " +
                 "性别：\(summary.profile.biologicalSex?.rawValue ?? "未知")  |  " +
                 "血型：\(summary.profile.bloodType?.rawValue ?? "未知")",
                 fontSize: Layout.bodyFontSize, atY: &yOffset)

        if let bmi = summary.profile.bmi {
            drawText("BMI：\(bmi.formattedDecimal1)", fontSize: Layout.bodyFontSize, atY: &yOffset)
        }

        if summary.profile.medicalHistory.isNotEmpty {
            drawText("既往病史：\(summary.profile.medicalHistory.joined(separator: "、"))",
                     fontSize: Layout.bodyFontSize, atY: &yOffset)
        }
        if summary.profile.allergies.isNotEmpty {
            drawText("过敏史：\(summary.profile.allergies.joined(separator: "、"))",
                     fontSize: Layout.bodyFontSize, atY: &yOffset)
        }

        return yOffset
    }

    private func renderBodyStates(summary: HealthSummary, drawAt y: CGFloat) -> CGFloat {
        var yOffset = y

        drawText("■ 当前身体状态", fontSize: Layout.headingFontSize, isBold: true, atY: &yOffset)
        yOffset += Layout.lineHeight / 3

        for state in summary.recentBodyStates {
            let indicator = "●"
            drawText("\(indicator) \(state.type.displayName)：\(state.level.displayName) — \(state.summary)",
                     fontSize: Layout.bodyFontSize, atY: &yOffset)

            if state.contributingFactors.isNotEmpty {
                for factor in state.contributingFactors.prefix(2) {
                    drawText("      ↳ \(factor)", fontSize: Layout.smallFontSize, atY: &yOffset)
                }
            }
        }

        return yOffset
    }

    private func renderAnomalySummary(summary: HealthSummary, drawAt y: CGFloat) -> CGFloat {
        var yOffset = y

        drawText("■ 异常指标摘要", fontSize: Layout.headingFontSize, isBold: true, atY: &yOffset)
        drawText(summary.anomalySummary, fontSize: Layout.bodyFontSize, atY: &yOffset)

        return yOffset
    }

    private func renderTrendAnalyses(summary: HealthSummary, drawAt y: CGFloat) -> CGFloat {
        var yOffset = y

        drawText("■ 健康趋势分析", fontSize: Layout.headingFontSize, isBold: true, atY: &yOffset)
        yOffset += Layout.lineHeight / 3

        for analysis in summary.trendAnalyses.prefix(6) {
            let trendSymbol = trendIcon(for: analysis.trend)
            drawText("\(analysis.metricType.displayName)：均值 \(analysis.average.formattedDecimal1) \(analysis.metricType.unit) | " +
                     "趋势 \(analysis.trend.displayName) (\(analysis.summaryText))",
                     fontSize: Layout.bodyFontSize, atY: &yOffset)

            if analysis.anomalies.isNotEmpty {
                for anomaly in analysis.anomalies.prefix(2) {
                    drawText("      ↳ 异常：\(anomaly.date.formatted("MM-dd")) \(anomaly.severity.rawValue)",
                             fontSize: Layout.smallFontSize, atY: &yOffset)
                }
            }
        }

        return yOffset
    }

    private func renderMedicalRecords(summary: HealthSummary, drawAt y: CGFloat) -> CGFloat {
        var yOffset = y

        drawText("■ 历史病例摘要（近一年）", fontSize: Layout.headingFontSize, isBold: true, atY: &yOffset)
        yOffset += Layout.lineHeight / 3

        let records = summary.recentRecords.sorted { $0.examinationDate > $1.examinationDate }
        for record in records.prefix(10) {
            drawText("\(record.examinationDate.formatted("yyyy-MM-dd")) | \(record.hospitalName ?? "未知") | \(record.examinationType ?? "未分类")",
                     fontSize: Layout.bodyFontSize, atY: &yOffset)
        }

        return yOffset
    }

    private func renderTimeline(summary: HealthSummary, drawAt y: CGFloat) -> CGFloat {
        var yOffset = y

        drawText("■ 健康时间线", fontSize: Layout.headingFontSize, isBold: true, atY: &yOffset)
        yOffset += Layout.lineHeight / 3

        for event in summary.timeline.prefix(15) {
            let importanceIcon = event.importance.rawValue <= 2 ? "⚠️ " : "   "
            drawText("\(importanceIcon)\(event.date.formatted("yyyy-MM-dd")) | [\(event.category.rawValue)] \(event.title)",
                     fontSize: Layout.bodyFontSize, atY: &yOffset)
        }

        return yOffset
    }

    private func renderDisclaimer(summary: HealthSummary, drawAt y: CGFloat) {
        var yOffset = y

        // Divider line
        let dividerPath = UIBezierPath()
        dividerPath.move(to: CGPoint(x: Layout.margin, y: yOffset))
        dividerPath.addLine(to: CGPoint(x: Layout.pageWidth - Layout.margin, y: yOffset))
        UIColor.lightGray.setStroke()
        dividerPath.stroke()

        yOffset += 10

        // Disclaimer text with word wrapping
        let disclaimer = summary.disclaimerText
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.alignment = .center

        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: Layout.smallFontSize - 1),
            .foregroundColor: UIColor.gray,
            .paragraphStyle: paragraphStyle
        ]

        let attributedText = NSAttributedString(string: disclaimer, attributes: attributes)
        let rect = CGRect(
            x: Layout.margin,
            y: yOffset,
            width: Layout.contentWidth,
            height: 40
        )
        attributedText.draw(in: rect)
    }

    private func renderDisclaimerSimple(drawAt y: CGFloat) {
        var yOffset = y
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.alignment = .center

        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: Layout.smallFontSize - 1),
            .foregroundColor: UIColor.gray,
            .paragraphStyle: paragraphStyle
        ]

        let text = "本摘要由健康档案 App 生成，不构成医疗建议。请咨询专业医生。"
        let attributedText = NSAttributedString(string: text, attributes: attributes)
        let rect = CGRect(x: Layout.margin, y: yOffset, width: Layout.contentWidth, height: 20)
        attributedText.draw(in: rect)
    }
}

// MARK: - PDF Text Drawing Helpers

extension PDFExporter {
    private func drawText(
        _ text: String,
        fontSize: CGFloat,
        isBold: Bool = false,
        atY yOffset: inout CGFloat
    ) {
        let font = isBold
            ? UIFont.boldSystemFont(ofSize: fontSize)
            : UIFont.systemFont(ofSize: fontSize)

        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineBreakMode = .byWordWrapping

        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: UIColor.black,
            .paragraphStyle: paragraphStyle
        ]

        let attributedText = NSAttributedString(string: text, attributes: attributes)
        let rect = CGRect(
            x: Layout.margin,
            y: yOffset,
            width: Layout.contentWidth,
            height: Layout.lineHeight * 2
        )
        attributedText.draw(in: rect)

        // Calculate actual height
        let size = attributedText.boundingRect(
            with: CGSize(width: Layout.contentWidth, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            context: nil
        )

        yOffset += max(size.height + 4, Layout.lineHeight)
    }
}
