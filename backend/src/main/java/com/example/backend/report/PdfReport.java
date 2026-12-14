package com.example.backend.report;

import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.pdmodel.PDPage;
import org.apache.pdfbox.pdmodel.PDPageContentStream;
import org.apache.pdfbox.pdmodel.common.PDRectangle;
import org.apache.pdfbox.pdmodel.font.PDType0Font;
import org.springframework.core.io.ClassPathResource;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.math.BigDecimal;
import java.text.NumberFormat;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

final class PdfReport {
    private static final float MARGIN = 42;
    private static final float TYPE_X = 144;
    private static final float CATEGORY_X = 206;
    private static final float RIGHT = PDRectangle.A4.getWidth() - MARGIN;
    private static final float CATEGORY_WIDTH = RIGHT - CATEGORY_X - 126;
    private static final float ROW_TEXT_SIZE = 10;
    private static final float LINE_HEIGHT = 14;
    private static final String TITLE = "Báo cáo thu chi";

    private PdfReport() {}

    static byte[] write(ReportService.Details report) throws IOException {
        try (var document = new PDDocument();
             var fontFile = new ClassPathResource("fonts/NotoSans-Regular.ttf").getInputStream();
             var output = new ByteArrayOutputStream()) {
            PDType0Font font = PDType0Font.load(document, fontFile);
            document.getDocumentInformation().setTitle(TITLE);
            NumberFormat money = NumberFormat.getNumberInstance(Locale.forLanguageTag("vi-VN"));
            money.setMaximumFractionDigits(2);
            var rows = report.transactions();
            int index = 0;
            int pageNumber = 1;
            do {
                var page = new PDPage(PDRectangle.A4);
                document.addPage(page);
                try (var content = new PDPageContentStream(document, page)) {
                    float y = header(content, font, report, money, pageNumber);
                    if (rows.isEmpty()) {
                        text(content, font, ROW_TEXT_SIZE, MARGIN, y, "Không có giao dịch trong kỳ.");
                    }
                    while (index < rows.size()) {
                        var row = rows.get(index);
                        List<String> categoryLines = wrap(font, displayable(font, row.category()));
                        float rowHeight = categoryLines.size() * LINE_HEIGHT + 8;
                        if (y - rowHeight < MARGIN + 16) {
                            break;
                        }
                        text(content, font, ROW_TEXT_SIZE, MARGIN, y, row.date().toString());
                        text(content, font, ROW_TEXT_SIZE, TYPE_X, y,
                                row.type() == ReportFilter.Type.INCOME ? "Thu" : "Chi");
                        for (int line = 0; line < categoryLines.size(); line++) {
                            text(content, font, ROW_TEXT_SIZE, CATEGORY_X, y - line * LINE_HEIGHT, categoryLines.get(line));
                        }
                        rightAligned(content, font, ROW_TEXT_SIZE, y, money.format(row.amount()));
                        y -= rowHeight;
                        rule(content, y + 10, 0.88f);
                        index++;
                    }
                }
                pageNumber++;
            } while (index < rows.size());
            document.save(output);
            return output.toByteArray();
        }
    }

    private static float header(PDPageContentStream content, PDType0Font font, ReportService.Details report,
                                NumberFormat money, int pageNumber) throws IOException {
        float y = PDRectangle.A4.getHeight() - MARGIN;
        text(content, font, 22, MARGIN, y, TITLE);
        text(content, font, 11, MARGIN, y - 24, "Kỳ báo cáo: " + report.filter().from() + " đến " + report.filter().to());
        text(content, font, 9, MARGIN, MARGIN - 10, "Trang " + pageNumber);
        y -= 49;
        if (pageNumber == 1) {
            BigDecimal income = BigDecimal.ZERO;
            BigDecimal expense = BigDecimal.ZERO;
            for (var row : report.transactions()) {
                if (row.type() == ReportFilter.Type.INCOME) {
                    income = income.add(row.amount());
                } else {
                    expense = expense.add(row.amount());
                }
            }
            text(content, font, 11, MARGIN, y, "Tổng thu: " + money.format(income) + " " + report.currency());
            text(content, font, 11, CATEGORY_X + 40, y, "Tổng chi: " + money.format(expense) + " " + report.currency());
            y -= 25;
        }
        text(content, font, ROW_TEXT_SIZE, MARGIN, y, "Ngày");
        text(content, font, ROW_TEXT_SIZE, TYPE_X, y, "Loại");
        text(content, font, ROW_TEXT_SIZE, CATEGORY_X, y, "Danh mục");
        rightAligned(content, font, ROW_TEXT_SIZE, y, "Số tiền (" + report.currency() + ")");
        rule(content, y - 7, 0.4f);
        return y - 23;
    }

    private static String displayable(PDType0Font font, String name) throws IOException {
        String text = name.replaceAll("[\\p{Cc}\\p{Cf}\\p{Zl}\\p{Zp}]", " ");
        try {
            font.encode(text);
            return text;
        } catch (IllegalArgumentException unsupportedGlyph) {
            StringBuilder safe = new StringBuilder(text.length());
            for (int offset = 0; offset < text.length();) {
                int codePoint = text.codePointAt(offset);
                String glyph = Character.toString(codePoint);
                try {
                    font.encode(glyph);
                    safe.append(glyph);
                } catch (IllegalArgumentException e) {
                    safe.append('?');
                }
                offset += Character.charCount(codePoint);
            }
            return safe.toString();
        }
    }

    private static List<String> wrap(PDType0Font font, String value) throws IOException {
        List<String> lines = new ArrayList<>();
        StringBuilder line = new StringBuilder();
        float width = 0;
        for (int offset = 0; offset < value.length();) {
            int codePoint = value.codePointAt(offset);
            String glyph = Character.toString(codePoint);
            float glyphWidth = font.getStringWidth(glyph) * ROW_TEXT_SIZE / 1000;
            if (!line.isEmpty() && width + glyphWidth > CATEGORY_WIDTH) {
                lines.add(line.toString());
                line.setLength(0);
                width = 0;
            }
            line.append(glyph);
            width += glyphWidth;
            offset += Character.charCount(codePoint);
        }
        lines.add(line.toString());
        return lines;
    }

    private static void rightAligned(PDPageContentStream content, PDType0Font font, float size, float y,
                                     String value) throws IOException {
        text(content, font, size, RIGHT - font.getStringWidth(value) * size / 1000, y, value);
    }

    private static void text(PDPageContentStream content, PDType0Font font, float size, float x, float y,
                             String value) throws IOException {
        content.beginText();
        content.setFont(font, size);
        content.newLineAtOffset(x, y);
        content.showText(value);
        content.endText();
    }

    private static void rule(PDPageContentStream content, float y, float gray) throws IOException {
        content.setStrokingColor(gray);
        content.setLineWidth(0.5f);
        content.moveTo(MARGIN, y);
        content.lineTo(RIGHT, y);
        content.stroke();
    }
}
