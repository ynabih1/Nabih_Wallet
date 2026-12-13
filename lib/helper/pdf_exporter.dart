import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:wallet/model.dart';

enum PdfExportScope { selectedMonth, allMonths }

class PdfCategoryExpenseSummary {
  final String categoryId;
  final String categoryName;
  final int colorValue;
  final double totalAmount;
  final double percentage;
  final int transactionCount;

  const PdfCategoryExpenseSummary({
    required this.categoryId,
    required this.categoryName,
    required this.colorValue,
    required this.totalAmount,
    required this.percentage,
    this.transactionCount = 0,
  });
}

class PdfMonthReportData {
  final int year;
  final int month;
  final String periodLabel;
  final DateTime exportedAt;
  final double totalIncome;
  final double totalExpense;
  final double remaining;
  final int expenseCount;
  final int incomeCount;
  final List<PdfCategoryExpenseSummary> categories;

  const PdfMonthReportData({
    required this.year,
    required this.month,
    required this.periodLabel,
    required this.exportedAt,
    required this.totalIncome,
    required this.totalExpense,
    required this.remaining,
    required this.categories,
    this.expenseCount = 0,
    this.incomeCount = 0,
  });

  int get totalTransactions => expenseCount + incomeCount;
}

class _PdfFonts {
  final pw.Font cairoRegular;
  final pw.Font cairoBold;
  final pw.Font outfitRegular;
  final pw.Font outfitSemiBold;
  final pw.Font outfitBold;

  const _PdfFonts({
    required this.cairoRegular,
    required this.cairoBold,
    required this.outfitRegular,
    required this.outfitSemiBold,
    required this.outfitBold,
  });

  List<pw.Font> get cairoFallback => [cairoRegular, cairoBold];
}

class PdfExpenseExporter {
  // Neutral Material 3 PDF palette matching the new Nabih Wallet design
  static final _pageBg = PdfColor.fromInt(0xFFFFFFFF);
  static final _textPrimary = PdfColor.fromInt(0xFF1B1B1C);
  static final _textSecondary = PdfColor.fromInt(0xFF5D5F5F);
  static final _softBg = PdfColor.fromInt(0xFFF4F3F3);
  static final _totalBg = PdfColor.fromInt(0xFFEBE9E9);
  static final _dividerColor = PdfColor.fromInt(0xFFE5E2E2);
  static final _summaryDividerColor = PdfColor.fromInt(0xFFDCDADA);
  static final _rowDividerColor = PdfColor.fromInt(0xFFECEAEA);
  static final _incomeGreen = PdfColor.fromInt(0xFF16A34A);
  static final _expenseRed = PdfColor.fromInt(0xFFDC2626);

  static const _arabicMonths = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  static String _monthNameOnly(int month, {required bool isArabic}) {
    if (isArabic) {
      return _arabicMonths[month - 1];
    }
    return DateFormat('MMMM', 'en_US').format(DateTime(2026, month));
  }

  static String formatMonthLabel(int year, int month, {required bool isArabic}) {
    return '${_monthNameOnly(month, isArabic: isArabic)} $year';
  }

  static bool _containsArabic(String text) =>
      RegExp(r'[\u0600-\u06FF]').hasMatch(text);

  static pw.ThemeData _buildPdfTheme(_PdfFonts fonts) {
    return pw.ThemeData.withFont(
      base: fonts.cairoRegular,
      bold: fonts.cairoBold,
      fontFallback: fonts.cairoFallback,
    );
  }

  static pw.TextStyle _cairoStyle(
    _PdfFonts fonts, {
    required double fontSize,
    required PdfColor color,
    bool bold = false,
  }) {
    return pw.TextStyle(
      font: bold ? fonts.cairoBold : fonts.cairoRegular,
      fontBold: fonts.cairoBold,
      fontFallback: fonts.cairoFallback,
      fontSize: fontSize,
      color: color,
    );
  }

  static pw.Widget _numericText(
    String text, {
    required pw.Font font,
    required _PdfFonts fonts,
    required double fontSize,
    required PdfColor color,
  }) {
    return pw.Directionality(
      textDirection: pw.TextDirection.ltr,
      child: pw.Text(
        text,
        style: pw.TextStyle(
          font: font,
          fontFallback: fonts.cairoFallback,
          fontSize: fontSize,
          color: color,
        ),
      ),
    );
  }

  static pw.Widget _monthYearWidget({
    required int year,
    required int month,
    required bool isArabic,
    required double fontSize,
    required PdfColor color,
    required _PdfFonts fonts,
    double spacing = 5,
  }) {
    final monthName = _monthNameOnly(month, isArabic: isArabic);
    return pw.Row(
      mainAxisSize: pw.MainAxisSize.min,
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Text(
          monthName,
          style: _cairoStyle(
            fonts,
            fontSize: fontSize,
            color: color,
            bold: true,
          ),
        ),
        pw.SizedBox(width: spacing),
        _numericText(
          '$year',
          font: fonts.outfitBold,
          fonts: fonts,
          fontSize: fontSize,
          color: color,
        ),
      ],
    );
  }

  static pw.Widget _currencyWidget({
    required double amount,
    required String currencySymbol,
    required double fontSize,
    required PdfColor color,
    required pw.Font numberFont,
    required _PdfFonts fonts,
  }) {
    final safe = amount.abs() < 0.005 ? 0.0 : amount;
    final formatted = NumberFormat('#,##0.00', 'en_US').format(safe.abs());
    final sign = safe < 0 ? '-' : '';
    final symbolIsRtl = _containsArabic(currencySymbol);

    return pw.Directionality(
      textDirection: pw.TextDirection.ltr,
      child: pw.Row(
        mainAxisSize: pw.MainAxisSize.min,
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Text(
            '$sign$formatted',
            style: pw.TextStyle(
              font: numberFont,
              fontFallback: fonts.cairoFallback,
              fontSize: fontSize,
              color: color,
            ),
          ),
          pw.SizedBox(width: 3.5),
          pw.Directionality(
            textDirection:
                symbolIsRtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
            child: pw.Text(
              currencySymbol,
              style: _cairoStyle(
                fonts,
                fontSize: fontSize * 0.82,
                color: color,
                bold: true,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static List<DateTime> getAvailableMonths(List<Transaction> transactions) {
    final monthKeys = <String, DateTime>{};
    for (final t in transactions) {
      if (t.isLegacyTransfer) continue;
      final key = '${t.date.year}-${t.date.month}';
      monthKeys[key] = DateTime(t.date.year, t.date.month);
    }
    final now = DateTime.now();
    monthKeys['${now.year}-${now.month}'] = DateTime(now.year, now.month);

    final list = monthKeys.values.toList()..sort((a, b) => b.compareTo(a));
    return list;
  }

  static PdfMonthReportData buildMonthReport({
    required int year,
    required int month,
    required List<Transaction> transactions,
    required List<Category> categories,
    required bool isArabic,
  }) {
    final transferIds = categories
        .where((c) => c.name.trim().toLowerCase() == 'transfer')
        .map((c) => c.id)
        .toSet();

    final monthTransactions = transactions.where(
      (t) =>
          !t.isLegacyTransfer &&
          t.date.year == year &&
          t.date.month == month &&
          !transferIds.contains(t.categoryId),
    );

    double totalIncome = 0;
    double totalExpense = 0;
    int incomeCount = 0;
    int expenseCount = 0;
    final categoryTotals = <String, double>{};
    final categoryCounts = <String, int>{};

    for (final t in monthTransactions) {
      if (t.isIncome) {
        totalIncome += t.amount;
        incomeCount++;
      } else {
        totalExpense += t.amount;
        expenseCount++;
        categoryTotals[t.categoryId] =
            (categoryTotals[t.categoryId] ?? 0) + t.amount;
        categoryCounts[t.categoryId] = (categoryCounts[t.categoryId] ?? 0) + 1;
      }
    }

    final catMap = {for (final c in categories) c.id: c};
    final summaries = categoryTotals.entries.map((entry) {
      final cat = catMap[entry.key];
      final pct = totalExpense > 0 ? (entry.value / totalExpense) * 100.0 : 0.0;
      return PdfCategoryExpenseSummary(
        categoryId: entry.key,
        categoryName: cat?.name ?? (isArabic ? 'غير مصنف' : 'Unknown'),
        colorValue: cat?.color.value ?? 0xFF5D5F5F,
        totalAmount: entry.value,
        percentage: pct,
        transactionCount: categoryCounts[entry.key] ?? 0,
      );
    }).toList()
      ..sort((a, b) => b.totalAmount.compareTo(a.totalAmount));

    return PdfMonthReportData(
      year: year,
      month: month,
      periodLabel: formatMonthLabel(year, month, isArabic: isArabic),
      exportedAt: DateTime.now(),
      totalIncome: totalIncome,
      totalExpense: totalExpense,
      remaining: totalIncome - totalExpense,
      expenseCount: expenseCount,
      incomeCount: incomeCount,
      categories: summaries,
    );
  }

  static List<PdfMonthReportData> buildAllMonthsReports({
    required List<Transaction> transactions,
    required List<Category> categories,
    required bool isArabic,
  }) {
    final months = getAvailableMonths(transactions)
      ..sort((a, b) => a.compareTo(b));

    return months
        .map(
          (m) => buildMonthReport(
            year: m.year,
            month: m.month,
            transactions: transactions,
            categories: categories,
            isArabic: isArabic,
          ),
        )
        .where((r) => r.totalIncome > 0 || r.totalExpense > 0)
        .toList();
  }

  static Future<_PdfFonts> _loadFonts() async {
    final cairoRegularData =
        await rootBundle.load('assets/fonts/Cairo-Regular.ttf');
    final cairoBoldData = await rootBundle.load('assets/fonts/Cairo-Bold.ttf');
    final outfitRegularData =
        await rootBundle.load('assets/fonts/Outfit-Regular.ttf');
    final outfitSemiBoldData =
        await rootBundle.load('assets/fonts/Outfit-SemiBold.ttf');
    final outfitBoldData =
        await rootBundle.load('assets/fonts/Outfit-Bold.ttf');

    return _PdfFonts(
      cairoRegular: pw.Font.ttf(cairoRegularData),
      cairoBold: pw.Font.ttf(cairoBoldData),
      outfitRegular: pw.Font.ttf(outfitRegularData),
      outfitSemiBold: pw.Font.ttf(outfitSemiBoldData),
      outfitBold: pw.Font.ttf(outfitBoldData),
    );
  }

  static Future<Uint8List> generateSingleMonthPdf({
    required PdfMonthReportData report,
    required String currencySymbol,
    required bool isArabic,
  }) async {
    final fonts = await _loadFonts();
    final pdf = pw.Document(theme: _buildPdfTheme(fonts));

    _addMonthPages(
      pdf: pdf,
      report: report,
      currencySymbol: currencySymbol,
      isArabic: isArabic,
      fonts: fonts,
    );

    return pdf.save();
  }

  static Future<Uint8List> generateAllMonthsPdf({
    required List<PdfMonthReportData> months,
    required String currencySymbol,
    required bool isArabic,
  }) async {
    final fonts = await _loadFonts();
    final pdf = pw.Document(theme: _buildPdfTheme(fonts));

    for (final monthReport in months) {
      _addMonthPages(
        pdf: pdf,
        report: monthReport,
        currencySymbol: currencySymbol,
        isArabic: isArabic,
        fonts: fonts,
      );
    }

    _addAllMonthsSummaryPage(
      pdf: pdf,
      months: months,
      currencySymbol: currencySymbol,
      isArabic: isArabic,
      fonts: fonts,
    );

    return pdf.save();
  }

  // ── Page Builders ──────────────────────────────────────────────────────────

  static pw.PageTheme _whitePageTheme(bool isArabic, _PdfFonts fonts) {
    return pw.PageTheme(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      textDirection: isArabic ? pw.TextDirection.rtl : pw.TextDirection.ltr,
      theme: _buildPdfTheme(fonts),
      buildBackground: (context) => pw.FullPage(
        ignoreMargins: true,
        child: pw.Container(color: _pageBg),
      ),
    );
  }

  static void _addMonthPages({
    required pw.Document pdf,
    required PdfMonthReportData report,
    required String currencySymbol,
    required bool isArabic,
    required _PdfFonts fonts,
  }) {
    final hasCategories = report.categories.isNotEmpty;

    final tableRows = <pw.TableRow>[
      pw.TableRow(
        repeat: true,
        children: [_buildCategoryTableHeader(isArabic, fonts)],
      ),
      if (!hasCategories)
        pw.TableRow(
          children: [
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 10),
              child: _buildEmptyState(
                isArabic
                    ? 'لا توجد مصروفات مسجلة في هذا الشهر'
                    : 'No expenses recorded in this month',
                fonts,
              ),
            ),
          ],
        )
      else
        ...report.categories.asMap().entries.map((entry) {
          final isLast = entry.key == report.categories.length - 1;
          return pw.TableRow(
            children: [
              _buildCategoryTableRow(
                entry.value,
                currencySymbol,
                isArabic,
                fonts,
                showDivider: !isLast,
              ),
            ],
          );
        }),
    ];

    pdf.addPage(
      pw.MultiPage(
        pageTheme: _whitePageTheme(isArabic, fonts),
        maxPages: 100,
        footer: (context) => _buildFooter(context, fonts),
        build: (context) => [
          _buildHeaderWrapper(
            child: _monthYearWidget(
              year: report.year,
              month: report.month,
              isArabic: isArabic,
              fontSize: 20,
              color: _textPrimary,
              fonts: fonts,
              spacing: 6,
            ),
          ),
          _buildSummaryCard(
            totalIncome: report.totalIncome,
            totalExpense: report.totalExpense,
            remaining: report.remaining,
            currencySymbol: currencySymbol,
            isArabic: isArabic,
            fonts: fonts,
          ),
          pw.SizedBox(height: 20),
          pw.Table(
            columnWidths: const {0: pw.FlexColumnWidth(1)},
            children: tableRows,
          ),
          if (hasCategories) ...[
            pw.SizedBox(height: 10),
            _buildMonthTotalStrip(
              totalExpense: report.totalExpense,
              currencySymbol: currencySymbol,
              isArabic: isArabic,
              fonts: fonts,
            ),
          ],
        ],
      ),
    );
  }

  static void _addAllMonthsSummaryPage({
    required pw.Document pdf,
    required List<PdfMonthReportData> months,
    required String currencySymbol,
    required bool isArabic,
    required _PdfFonts fonts,
  }) {
    final totalIncome = months.fold<double>(0, (s, m) => s + m.totalIncome);
    final totalExpense = months.fold<double>(0, (s, m) => s + m.totalExpense);
    final totalRemaining = totalIncome - totalExpense;
    final hasMonths = months.isNotEmpty;

    final tableRows = <pw.TableRow>[
      pw.TableRow(
        repeat: true,
        children: [_buildAllMonthsTableHeader(isArabic, fonts)],
      ),
      if (!hasMonths)
        pw.TableRow(
          children: [
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 10),
              child: _buildEmptyState(
                isArabic
                    ? 'لا توجد معاملات مسجلة بعد'
                    : 'No transactions recorded yet',
                fonts,
              ),
            ),
          ],
        )
      else
        ...months.asMap().entries.map((entry) {
          final isLast = entry.key == months.length - 1;
          return pw.TableRow(
            children: [
              _buildSummaryMonthRow(
                entry.value,
                currencySymbol,
                isArabic,
                fonts,
                showDivider: !isLast,
              ),
            ],
          );
        }),
    ];

    pdf.addPage(
      pw.MultiPage(
        pageTheme: _whitePageTheme(isArabic, fonts),
        maxPages: 100,
        footer: (context) => _buildFooter(context, fonts),
        build: (context) => [
          _buildHeaderWrapper(
            child: pw.Text(
              isArabic ? 'ملخص جميع الشهور' : 'All Months Summary',
              style: _cairoStyle(
                fonts,
                fontSize: 20,
                color: _textPrimary,
                bold: true,
              ),
            ),
          ),
          _buildSummaryCard(
            totalIncome: totalIncome,
            totalExpense: totalExpense,
            remaining: totalRemaining,
            currencySymbol: currencySymbol,
            isArabic: isArabic,
            fonts: fonts,
          ),
          pw.SizedBox(height: 20),
          pw.Table(
            columnWidths: const {0: pw.FlexColumnWidth(1)},
            children: tableRows,
          ),
          if (hasMonths) ...[
            pw.SizedBox(height: 10),
            _buildAllMonthsGrandTotalStrip(
              totalIncome: totalIncome,
              totalExpense: totalExpense,
              totalRemaining: totalRemaining,
              currencySymbol: currencySymbol,
              isArabic: isArabic,
              fonts: fonts,
            ),
          ],
        ],
      ),
    );
  }

  // ── Document UI Components ─────────────────────────────────────────────────

  static pw.Widget _buildHeaderWrapper({required pw.Widget child}) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        child,
        pw.SizedBox(height: 10),
        pw.Container(height: 0.8, color: _dividerColor),
        pw.SizedBox(height: 16),
      ],
    );
  }

  static pw.Widget _buildSummaryCard({
    required double totalIncome,
    required double totalExpense,
    required double remaining,
    required String currencySymbol,
    required bool isArabic,
    required _PdfFonts fonts,
  }) {
    final remainingColor = remaining < -0.004 ? _expenseRed : _textPrimary;

    pw.Widget column({
      required String label,
      required double value,
      required PdfColor valueColor,
    }) {
      return pw.Expanded(
        child: pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6),
          child: pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Text(
                label,
                style: _cairoStyle(
                  fonts,
                  fontSize: 9.5,
                  color: _textSecondary,
                ),
              ),
              pw.SizedBox(height: 4),
              _currencyWidget(
                amount: value,
                currencySymbol: currencySymbol,
                fontSize: 13.5,
                color: valueColor,
                numberFont: fonts.outfitBold,
                fonts: fonts,
              ),
            ],
          ),
        ),
      );
    }

    pw.Widget verticalDivider() => pw.Container(
          width: 0.75,
          height: 32,
          color: _summaryDividerColor,
        );

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      decoration: pw.BoxDecoration(
        color: _softBg,
        borderRadius: pw.BorderRadius.circular(16),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          column(
            label: isArabic ? 'الدخل' : 'Income',
            value: totalIncome,
            valueColor: _incomeGreen,
          ),
          verticalDivider(),
          column(
            label: isArabic ? 'المصروف' : 'Expense',
            value: totalExpense,
            valueColor: _expenseRed,
          ),
          verticalDivider(),
          column(
            label: isArabic ? 'المتبقي' : 'Remaining',
            value: remaining,
            valueColor: remainingColor,
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildCategoryTableHeader(bool isArabic, _PdfFonts fonts) {
    final endAlign = isArabic ? pw.TextAlign.left : pw.TextAlign.right;
    final headerStyle = _cairoStyle(
      fonts,
      fontSize: 9,
      color: _textSecondary,
      bold: true,
    );

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 14),
      decoration: pw.BoxDecoration(
        color: _softBg,
        borderRadius: pw.BorderRadius.circular(10),
      ),
      child: pw.Row(
        children: [
          pw.Expanded(
            flex: 52,
            child: pw.Text(
              isArabic ? 'الفئة' : 'Category',
              style: headerStyle,
            ),
          ),
          pw.Expanded(
            flex: 20,
            child: pw.Text(
              isArabic ? 'النسبة' : 'Share',
              textAlign: pw.TextAlign.center,
              style: headerStyle,
            ),
          ),
          pw.Expanded(
            flex: 28,
            child: pw.Text(
              isArabic ? 'المبلغ' : 'Amount',
              textAlign: endAlign,
              style: headerStyle,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildCategoryTableRow(
    PdfCategoryExpenseSummary item,
    String currencySymbol,
    bool isArabic,
    _PdfFonts fonts, {
    required bool showDivider,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 10, horizontal: 14),
      decoration: pw.BoxDecoration(
        color: _pageBg,
        border: showDivider
            ? pw.Border(
                bottom: pw.BorderSide(color: _rowDividerColor, width: 0.6),
              )
            : null,
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Expanded(
            flex: 52,
            child: pw.Text(
              item.categoryName,
              style: _cairoStyle(
                fonts,
                fontSize: 10.5,
                color: _textPrimary,
                bold: true,
              ),
            ),
          ),
          pw.Expanded(
            flex: 20,
            child: pw.Center(
              child: _numericText(
                '${item.percentage.toStringAsFixed(1)}%',
                font: fonts.outfitSemiBold,
                fonts: fonts,
                fontSize: 10,
                color: _textSecondary,
              ),
            ),
          ),
          pw.Expanded(
            flex: 28,
            child: pw.Align(
              alignment: isArabic
                  ? pw.Alignment.centerLeft
                  : pw.Alignment.centerRight,
              child: _currencyWidget(
                amount: item.totalAmount,
                currencySymbol: currencySymbol,
                fontSize: 10.5,
                color: _textPrimary,
                numberFont: fonts.outfitBold,
                fonts: fonts,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildMonthTotalStrip({
    required double totalExpense,
    required String currencySymbol,
    required bool isArabic,
    required _PdfFonts fonts,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 10, horizontal: 14),
      decoration: pw.BoxDecoration(
        color: _totalBg,
        borderRadius: pw.BorderRadius.circular(12),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Expanded(
            flex: 52,
            child: pw.Text(
              isArabic ? 'الإجمالي' : 'Total',
              style: _cairoStyle(
                fonts,
                fontSize: 10.5,
                color: _textPrimary,
                bold: true,
              ),
            ),
          ),
          pw.Expanded(
            flex: 20,
            child: pw.Center(
              child: _numericText(
                '100%',
                font: fonts.outfitBold,
                fonts: fonts,
                fontSize: 10,
                color: _textSecondary,
              ),
            ),
          ),
          pw.Expanded(
            flex: 28,
            child: pw.Align(
              alignment: isArabic
                  ? pw.Alignment.centerLeft
                  : pw.Alignment.centerRight,
              child: _currencyWidget(
                amount: totalExpense,
                currencySymbol: currencySymbol,
                fontSize: 11,
                color: _textPrimary,
                numberFont: fonts.outfitBold,
                fonts: fonts,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildAllMonthsTableHeader(bool isArabic, _PdfFonts fonts) {
    final endAlign = isArabic ? pw.TextAlign.left : pw.TextAlign.right;
    final headerStyle = _cairoStyle(
      fonts,
      fontSize: 9,
      color: _textSecondary,
      bold: true,
    );

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 14),
      decoration: pw.BoxDecoration(
        color: _softBg,
        borderRadius: pw.BorderRadius.circular(10),
      ),
      child: pw.Row(
        children: [
          pw.Expanded(
            flex: 28,
            child: pw.Text(
              isArabic ? 'الشهر' : 'Month',
              style: headerStyle,
            ),
          ),
          pw.Expanded(
            flex: 24,
            child: pw.Text(
              isArabic ? 'الدخل' : 'Income',
              textAlign: pw.TextAlign.center,
              style: headerStyle,
            ),
          ),
          pw.Expanded(
            flex: 24,
            child: pw.Text(
              isArabic ? 'المصروف' : 'Expense',
              textAlign: pw.TextAlign.center,
              style: headerStyle,
            ),
          ),
          pw.Expanded(
            flex: 24,
            child: pw.Text(
              isArabic ? 'المتبقي' : 'Remaining',
              textAlign: endAlign,
              style: headerStyle,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildSummaryMonthRow(
    PdfMonthReportData monthData,
    String currencySymbol,
    bool isArabic,
    _PdfFonts fonts, {
    required bool showDivider,
  }) {
    final remColor = monthData.remaining < -0.004 ? _expenseRed : _textPrimary;

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 10, horizontal: 14),
      decoration: pw.BoxDecoration(
        color: _pageBg,
        border: showDivider
            ? pw.Border(
                bottom: pw.BorderSide(color: _rowDividerColor, width: 0.6),
              )
            : null,
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Expanded(
            flex: 28,
            child: _monthYearWidget(
              year: monthData.year,
              month: monthData.month,
              isArabic: isArabic,
              fontSize: 10,
              color: _textPrimary,
              fonts: fonts,
              spacing: 4,
            ),
          ),
          pw.Expanded(
            flex: 24,
            child: pw.Center(
              child: _currencyWidget(
                amount: monthData.totalIncome,
                currencySymbol: currencySymbol,
                fontSize: 10,
                color: _incomeGreen,
                numberFont: fonts.outfitBold,
                fonts: fonts,
              ),
            ),
          ),
          pw.Expanded(
            flex: 24,
            child: pw.Center(
              child: _currencyWidget(
                amount: monthData.totalExpense,
                currencySymbol: currencySymbol,
                fontSize: 10,
                color: _expenseRed,
                numberFont: fonts.outfitBold,
                fonts: fonts,
              ),
            ),
          ),
          pw.Expanded(
            flex: 24,
            child: pw.Align(
              alignment: isArabic
                  ? pw.Alignment.centerLeft
                  : pw.Alignment.centerRight,
              child: _currencyWidget(
                amount: monthData.remaining,
                currencySymbol: currencySymbol,
                fontSize: 10,
                color: remColor,
                numberFont: fonts.outfitBold,
                fonts: fonts,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildAllMonthsGrandTotalStrip({
    required double totalIncome,
    required double totalExpense,
    required double totalRemaining,
    required String currencySymbol,
    required bool isArabic,
    required _PdfFonts fonts,
  }) {
    final remColor = totalRemaining < -0.004 ? _expenseRed : _textPrimary;

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 10, horizontal: 14),
      decoration: pw.BoxDecoration(
        color: _totalBg,
        borderRadius: pw.BorderRadius.circular(12),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Expanded(
            flex: 28,
            child: pw.Text(
              isArabic ? 'الإجمالي الكلي' : 'Grand Total',
              style: _cairoStyle(
                fonts,
                fontSize: 10,
                color: _textPrimary,
                bold: true,
              ),
            ),
          ),
          pw.Expanded(
            flex: 24,
            child: pw.Center(
              child: _currencyWidget(
                amount: totalIncome,
                currencySymbol: currencySymbol,
                fontSize: 10,
                color: _incomeGreen,
                numberFont: fonts.outfitBold,
                fonts: fonts,
              ),
            ),
          ),
          pw.Expanded(
            flex: 24,
            child: pw.Center(
              child: _currencyWidget(
                amount: totalExpense,
                currencySymbol: currencySymbol,
                fontSize: 10,
                color: _expenseRed,
                numberFont: fonts.outfitBold,
                fonts: fonts,
              ),
            ),
          ),
          pw.Expanded(
            flex: 24,
            child: pw.Align(
              alignment: isArabic
                  ? pw.Alignment.centerLeft
                  : pw.Alignment.centerRight,
              child: _currencyWidget(
                amount: totalRemaining,
                currencySymbol: currencySymbol,
                fontSize: 10,
                color: remColor,
                numberFont: fonts.outfitBold,
                fonts: fonts,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildEmptyState(String message, _PdfFonts fonts) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 20, horizontal: 16),
      decoration: pw.BoxDecoration(
        color: _softBg,
        borderRadius: pw.BorderRadius.circular(12),
      ),
      child: pw.Center(
        child: pw.Text(
          message,
          style: _cairoStyle(
            fonts,
            fontSize: 10,
            color: _textSecondary,
          ),
        ),
      ),
    );
  }

  static pw.Widget _buildFooter(pw.Context context, _PdfFonts fonts) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 12),
      child: pw.Column(
        children: [
          pw.Container(height: 0.6, color: _dividerColor),
          pw.SizedBox(height: 8),
          pw.Center(
            child: _numericText(
              '${context.pageNumber} / ${context.pagesCount}',
              font: fonts.outfitRegular,
              fonts: fonts,
              fontSize: 9,
              color: _textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  // ── File / Share Helpers ───────────────────────────────────────────────────

  static Future<File> writeToCacheFile({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final dir = await getTemporaryDirectory();
    final reportsDir = Directory('${dir.path}/reports');
    if (!await reportsDir.exists()) {
      await reportsDir.create(recursive: true);
    }
    final safeName = fileName.endsWith('.pdf') ? fileName : '$fileName.pdf';
    final file = File('${reportsDir.path}/$safeName');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  static Future<void> sharePdf({
    required Uint8List bytes,
    required String fileName,
    required bool isArabic,
  }) async {
    final file = await writeToCacheFile(bytes: bytes, fileName: fileName);
    if (!await file.exists() || await file.length() == 0) {
      throw Exception('Failed to prepare PDF file for sharing');
    }
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/pdf')],
      subject: isArabic ? 'تقرير المصروفات' : 'Expense Report',
    );
  }

  static Future<bool> savePdf({
    required Uint8List bytes,
    required String fileName,
  }) async {
    if (bytes.isEmpty) return false;
    final safeName = fileName.endsWith('.pdf') ? fileName : '$fileName.pdf';
    final outputPath = await FilePicker.platform.saveFile(
      dialogTitle: 'Save PDF Report',
      fileName: safeName,
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      bytes: bytes,
    );
    if (outputPath == null || outputPath.trim().isEmpty) return false;

    if (!Platform.isAndroid && !Platform.isIOS) {
      final file = File(outputPath);
      if (!await file.exists() || await file.length() == 0) {
        await file.writeAsBytes(bytes, flush: true);
      }
      if (!await file.exists() || await file.length() == 0) {
        return false;
      }
    }
    return true;
  }
}
