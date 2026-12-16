package com.example.backend.report;

import com.example.backend.user.CurrentUser;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.media.Content;
import io.swagger.v3.oas.annotations.media.Schema;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.CacheControl;
import org.springframework.http.ContentDisposition;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.io.IOException;
import java.security.Principal;
import java.time.LocalDate;

@RestController
@RequestMapping("/api/v1/reports")
@Tag(name = "Reports", description = "Thống kê thu chi và xuất báo cáo")
public class ReportController {
    private static final String CSV = "text/csv;charset=UTF-8";

    private final CurrentUser currentUser;
    private final ReportService reports;

    ReportController(CurrentUser currentUser, ReportService reports) {
        this.currentUser = currentUser;
        this.reports = reports;
    }

    @GetMapping("/summary")
    @Operation(summary = "Tổng thu, chi, số dư và dòng tiền theo tháng")
    public ReportService.Summary summary(Principal principal,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to) {
        return reports.summary(currentUser.requireId(principal), from, to);
    }

    @GetMapping("/by-category")
    @Operation(summary = "Tổng tiền và tỷ lệ theo danh mục của biểu đồ")
    public ReportService.CategoryBreakdown byCategory(Principal principal,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
            @RequestParam(defaultValue = "EXPENSE") ReportFilter.Type type) {
        return reports.byCategory(currentUser.requireId(principal), from, to, type);
    }

    @GetMapping(value = "/export.csv", produces = CSV)
    @Operation(summary = "Tải chi tiết giao dịch dưới dạng CSV UTF-8")
    @ApiResponse(responseCode = "200", description = "File CSV",
            content = @Content(mediaType = CSV, schema = @Schema(type = "string", format = "binary")))
    public ResponseEntity<byte[]> csv(Principal principal,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
            @RequestParam(required = false) ReportFilter.Type type,
            @RequestParam(required = false) Integer categoryId) {
        var report = reports.details(currentUser.requireId(principal), from, to, type, categoryId);
        return download(report.filter(), "csv", MediaType.parseMediaType(CSV), CsvReport.write(report));
    }

    @GetMapping(value = "/export.pdf", produces = MediaType.APPLICATION_PDF_VALUE)
    @Operation(summary = "Tải báo cáo tổng hợp và bảng giao dịch dưới dạng PDF")
    @ApiResponse(responseCode = "200", description = "File PDF", content = @Content(
            mediaType = MediaType.APPLICATION_PDF_VALUE, schema = @Schema(type = "string", format = "binary")))
    public ResponseEntity<byte[]> pdf(Principal principal,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
            @RequestParam(required = false) ReportFilter.Type type,
            @RequestParam(required = false) Integer categoryId) throws IOException {
        var report = reports.details(currentUser.requireId(principal), from, to, type, categoryId);
        return download(report.filter(), "pdf", MediaType.APPLICATION_PDF, PdfReport.write(report));
    }

    private ResponseEntity<byte[]> download(ReportFilter filter, String extension, MediaType mediaType, byte[] file) {
        String filename = "bao-cao-" + filter.from() + "-" + filter.to() + "." + extension;
        return ResponseEntity.ok()
                .contentType(mediaType)
                .cacheControl(CacheControl.noStore())
                .header(HttpHeaders.CONTENT_DISPOSITION, ContentDisposition.attachment().filename(filename).build().toString())
                .body(file);
    }
}
