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
  final pw.Font cairoExtraBold;
  final pw.Font outfitRegular;
  final pw.Font outfitBold;
  final pw.Font outfitExtraBold;

  const _PdfFonts({
    required this.cairoRegular,
    required this.cairoBold,
    required this.cairoExtraBold,
    required this.outfitRegular,
    required this.outfitBold,
    required this.outfitExtraBold,
  });
}

class PdfExpenseExporter {
  // Exact palette matching the interactive preview & PDF specification
  static final _brandBlue = PdfColor.fromInt(0xFF0B57D0);
  static final _textPrimary = PdfColor.fromInt(0xFF1A1C22);
  static final _textSecondary = PdfColor.fromInt(0xFF5F6368);
  static final _dividerColor = PdfColor.fromInt(0xFFE5EAF2);
  static final _softBg = PdfColor.fromInt(0xFFF3F6FC);
  static final _totalBg = PdfColor.fromInt(0xFFEEF3FB);
  static final _totalLineColor = PdfColor.fromInt(0xFFBDC5D4);
  static final _incomeGreen = PdfColor.fromInt(0xFF146C2E);
  static final _expenseRed = PdfColor.fromInt(0xFFB3261E);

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

  static PdfColor _solidColor(int argb) {
    final c = PdfColor.fromInt(argb);
    return PdfColor(c.red, c.green, c.blue);
  }

  static String _formatExportTimestamp(DateTime dt) {
    final datePart = DateFormat('yyyy/MM/dd', 'en_US').format(dt);
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final hh = hour12.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour < 12 ? 'AM' : 'PM';
    return '$datePart - $hh:$mm $period';
  }

  static String formatMonthLabel(int year, int month, {required bool isArabic}) {
    if (isArabic) {
      return '${_arabicMonths[month - 1]} $year';
    }
    return DateFormat('MMMM yyyy', 'en_US').format(DateTime(year, month));
  }

  static pw.Widget _numericText(
    String text, {
    required pw.Font font,
    required pw.Font fallbackFont,
    required double fontSize,
    required PdfColor color,
  }) {
    return pw.Directionality(
      textDirection: pw.TextDirection.ltr,
      child: pw.Text(
        text,
        style: pw.TextStyle(
          font: font,
          fontFallback: [fallbackFont],
          fontSize: fontSize,
          color: color,
        ),
      ),
    );
  }

  static pw.Widget _currencyWidget({
    required double amount,
    required String currencySymbol,
    required double fontSize,
    required PdfColor color,
    required pw.Font numberFont,
    required pw.Font symbolFont,
  }) {
    final safe = amount.abs() < 0.005 ? 0.0 : amount;
    final formatted = NumberFormat('#,##0.00', 'en_US').format(safe.abs());
    final sign = safe < 0 ? '-' : '';
    return pw.Row(
      mainAxisSize: pw.MainAxisSize.min,
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Directionality(
          textDirection: pw.TextDirection.ltr,
          child: pw.Text(
            '$sign$formatted',
            style: pw.TextStyle(
              font: numberFont,
              fontFallback: [symbolFont],
              fontSize: fontSize,
              color: color,
            ),
          ),
        ),
        pw.SizedBox(width: 3),
        pw.Text(
          currencySymbol,
          style: pw.TextStyle(
            font: symbolFont,
            fontSize: fontSize,
            color: color,
          ),
        ),
      ],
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
        colorValue: cat?.color.value ?? 0xFF5F6368,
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
    final cairoExtraBoldData =
        await rootBundle.load('assets/fonts/Cairo-ExtraBold.ttf');
    final outfitRegularData =
        await rootBundle.load('assets/fonts/Outfit-Regular.ttf');
    final outfitBoldData =
        await rootBundle.load('assets/fonts/Outfit-Bold.ttf');
    final outfitExtraBoldData =
        await rootBundle.load('assets/fonts/Outfit-ExtraBold.ttf');

    return _PdfFonts(
      cairoRegular: pw.Font.ttf(cairoRegularData),
      cairoBold: pw.Font.ttf(cairoBoldData),
      cairoExtraBold: pw.Font.ttf(cairoExtraBoldData),
      outfitRegular: pw.Font.ttf(outfitRegularData),
      outfitBold: pw.Font.ttf(outfitBoldData),
      outfitExtraBold: pw.Font.ttf(outfitExtraBoldData),
    );
  }

  static Future<Uint8List> generateSingleMonthPdf({
    required PdfMonthReportData report,
    required String currencySymbol,
    required bool isArabic,
  }) async {
    final fonts = await _loadFonts();
    final pdf = pw.Document(
      theme: pw.ThemeData.withFont(
        base: fonts.cairoRegular,
        bold: fonts.cairoBold,
      ),
    );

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
    final pdf = pw.Document(
      theme: pw.ThemeData.withFont(
        base: fonts.cairoRegular,
        bold: fonts.cairoBold,
      ),
    );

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
      exportedAt: DateTime.now(),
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
      theme: pw.ThemeData.withFont(
        base: fonts.cairoRegular,
        bold: fonts.cairoBold,
      ),
      buildBackground: (context) => pw.FullPage(
        ignoreMargins: true,
        child: pw.Container(color: PdfColors.white),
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
    final tableRows = <pw.TableRow>[
      pw.TableRow(
        repeat: true,
        children: [_buildCategoryTableHeader(isArabic, fonts)],
      ),
      if (report.categories.isEmpty)
        pw.TableRow(
          children: [
            _buildEmptyState(
              isArabic
                  ? 'لا توجد مصروفات مسجلة خلال هذا الشهر'
                  : 'No expenses recorded during this month',
              fonts,
            ),
          ],
        )
      else
        ...report.categories.map(
          (item) => pw.TableRow(
            children: [
              _buildCategoryTableRow(item, currencySymbol, isArabic, fonts),
            ],
          ),
        ),
    ];

    pdf.addPage(
      pw.MultiPage(
        pageTheme: _whitePageTheme(isArabic, fonts),
        maxPages: 100,
        footer: (context) => _buildFooter(context, isArabic, fonts),
        build: (context) => [
          _buildDocumentHeader(
            title: isArabic
                ? 'تقرير المصروفات — ${report.periodLabel}'
                : 'Expense Report — ${report.periodLabel}',
            exportedAt: report.exportedAt,
            isArabic: isArabic,
            fonts: fonts,
          ),
          _buildSummaryCards(
            totalIncome: report.totalIncome,
            totalExpense: report.totalExpense,
            remaining: report.remaining,
            currencySymbol: currencySymbol,
            isArabic: isArabic,
            fonts: fonts,
          ),
          pw.SizedBox(height: 12),
          pw.Table(
            columnWidths: const {0: pw.FlexColumnWidth(1)},
            children: tableRows,
          ),
          pw.SizedBox(height: 6),
          _buildMonthTotalRow(
            totalExpense: report.totalExpense,
            hasCategories: report.categories.isNotEmpty,
            currencySymbol: currencySymbol,
            isArabic: isArabic,
            fonts: fonts,
          ),
        ],
      ),
    );
  }

  static void _addAllMonthsSummaryPage({
    required pw.Document pdf,
    required List<PdfMonthReportData> months,
    required DateTime exportedAt,
    required String currencySymbol,
    required bool isArabic,
    required _PdfFonts fonts,
  }) {
    // Tabular summary per month ONLY — strictly no summing across months.
    final tableRows = <pw.TableRow>[
      pw.TableRow(
        repeat: true,
        children: [_buildAllMonthsTableHeader(isArabic, fonts)],
      ),
      if (months.isEmpty)
        pw.TableRow(
          children: [
            _buildEmptyState(
              isArabic
                  ? 'لا توجد معاملات مسجلة بعد'
                  : 'No transactions recorded yet',
              fonts,
            ),
          ],
        )
      else
        ...months.map(
          (monthData) => pw.TableRow(
            children: [
              _buildSummaryMonthRow(monthData, currencySymbol, isArabic, fonts),
            ],
          ),
        ),
    ];

    pdf.addPage(
      pw.MultiPage(
        pageTheme: _whitePageTheme(isArabic, fonts),
        maxPages: 100,
        footer: (context) => _buildFooter(context, isArabic, fonts),
        build: (context) => [
          _buildDocumentHeader(
            title: isArabic ? 'ملخص الشهور' : 'Months Summary',
            exportedAt: exportedAt,
            isArabic: isArabic,
            fonts: fonts,
          ),
          pw.Table(
            columnWidths: const {0: pw.FlexColumnWidth(1)},
            children: tableRows,
          ),
        ],
      ),
    );
  }

  // ── Document UI Components (Faithful to Preview) ───────────────────────────

  static pw.Widget _buildDocumentHeader({
    required String title,
    required DateTime exportedAt,
    required bool isArabic,
    required _PdfFonts fonts,
  }) {
    final timestamp = _formatExportTimestamp(exportedAt);

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        _numericText(
          'Nabih Wallet',
          font: fonts.outfitExtraBold,
          fallbackFont: fonts.cairoBold,
          fontSize: 12,
          color: _brandBlue,
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          title,
          style: pw.TextStyle(
            font: fonts.cairoExtraBold,
            fontSize: 15,
            color: _textPrimary,
          ),
        ),
        pw.SizedBox(height: 3),
        pw.Row(
          mainAxisSize: pw.MainAxisSize.min,
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Text(
              isArabic ? 'تم التصدير في ' : 'Exported on ',
              style: pw.TextStyle(
                font: fonts.cairoRegular,
                fontSize: 9,
                color: _textSecondary,
              ),
            ),
            _numericText(
              timestamp,
              font: fonts.outfitRegular,
              fallbackFont: fonts.cairoRegular,
              fontSize: 9,
              color: _textSecondary,
            ),
          ],
        ),
        pw.SizedBox(height: 10),
        pw.Container(height: 1, color: _dividerColor),
        pw.SizedBox(height: 12),
      ],
    );
  }

  static pw.Widget _buildSummaryCards({
    required double totalIncome,
    required double totalExpense,
    required double remaining,
    required String currencySymbol,
    required bool isArabic,
    required _PdfFonts fonts,
  }) {
    pw.Widget card({
      required String label,
      required double value,
      required PdfColor valueColor,
    }) {
      return pw.Expanded(
        child: pw.Container(
          padding: const pw.EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: pw.BoxDecoration(
            color: _softBg,
            borderRadius: pw.BorderRadius.circular(8),
          ),
          child: pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Text(
                label,
                style: pw.TextStyle(
                  font: fonts.cairoRegular,
                  fontSize: 9,
                  color: _textSecondary,
                ),
              ),
              pw.SizedBox(height: 3),
              _currencyWidget(
                amount: value,
                currencySymbol: currencySymbol,
                fontSize: 10,
                color: valueColor,
                numberFont: fonts.outfitExtraBold,
                symbolFont: fonts.cairoBold,
              ),
            ],
          ),
        ),
      );
    }

    return pw.Row(
      children: [
        card(
          label: isArabic ? 'الدخل' : 'Income',
          value: totalIncome,
          valueColor: _incomeGreen,
        ),
        pw.SizedBox(width: 8),
        card(
          label: isArabic ? 'المصروف' : 'Expense',
          value: totalExpense,
          valueColor: _expenseRed,
        ),
        pw.SizedBox(width: 8),
        card(
          label: isArabic ? 'المتبقي' : 'Remaining',
          value: remaining,
          valueColor: _brandBlue,
        ),
      ],
    );
  }

  static pw.Widget _buildCategoryTableHeader(bool isArabic, _PdfFonts fonts) {
    final endAlign = isArabic ? pw.TextAlign.left : pw.TextAlign.right;
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: pw.BoxDecoration(
        color: _softBg,
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Row(
        children: [
          pw.Expanded(
            flex: 50,
            child: pw.Text(
              isArabic ? 'الفئة' : 'Category',
              style: pw.TextStyle(
                font: fonts.cairoBold,
                fontSize: 10,
                color: _textSecondary,
              ),
            ),
          ),
          pw.Expanded(
            flex: 20,
            child: pw.Text(
              isArabic ? 'النسبة' : 'Share',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                font: fonts.cairoBold,
                fontSize: 10,
                color: _textSecondary,
              ),
            ),
          ),
          pw.Expanded(
            flex: 30,
            child: pw.Text(
              isArabic ? 'المبلغ' : 'Amount',
              textAlign: endAlign,
              style: pw.TextStyle(
                font: fonts.cairoBold,
                fontSize: 10,
                color: _textSecondary,
              ),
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
    _PdfFonts fonts,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: _dividerColor, width: 0.8),
        ),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Expanded(
            flex: 50,
            child: pw.Row(
              children: [
                pw.Container(
                  width: 8,
                  height: 8,
                  decoration: pw.BoxDecoration(
                    color: _solidColor(item.colorValue),
                    shape: pw.BoxShape.circle,
                  ),
                ),
                pw.SizedBox(width: 7),
                pw.Expanded(
                  child: pw.Text(
                    item.categoryName,
                    style: pw.TextStyle(
                      font: fonts.cairoBold,
                      fontSize: 10,
                      color: _textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          pw.Expanded(
            flex: 20,
            child: pw.Center(
              child: _numericText(
                '${item.percentage.toStringAsFixed(1)}%',
                font: fonts.outfitRegular,
                fallbackFont: fonts.cairoRegular,
                fontSize: 10,
                color: _textSecondary,
              ),
            ),
          ),
          pw.Expanded(
            flex: 30,
            child: pw.Align(
              alignment: isArabic
                  ? pw.Alignment.centerLeft
                  : pw.Alignment.centerRight,
              child: _currencyWidget(
                amount: item.totalAmount,
                currencySymbol: currencySymbol,
                fontSize: 10,
                color: _textPrimary,
                numberFont: fonts.outfitBold,
                symbolFont: fonts.cairoBold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildMonthTotalRow({
    required double totalExpense,
    required bool hasCategories,
    required String currencySymbol,
    required bool isArabic,
    required _PdfFonts fonts,
  }) {
    return pw.Column(
      children: [
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: pw.BoxDecoration(
            color: _totalBg,
            borderRadius: pw.BorderRadius.circular(6),
          ),
          child: pw.Row(
            children: [
              pw.Expanded(
                flex: 50,
                child: pw.Text(
                  isArabic ? 'الإجمالي' : 'Total',
                  style: pw.TextStyle(
                    font: fonts.cairoExtraBold,
                    fontSize: 10.5,
                    color: _textPrimary,
                  ),
                ),
              ),
              pw.Expanded(
                flex: 20,
                child: pw.Center(
                  child: _numericText(
                    hasCategories ? '100%' : '0%',
                    font: fonts.outfitExtraBold,
                    fallbackFont: fonts.cairoBold,
                    fontSize: 10.5,
                    color: _brandBlue,
                  ),
                ),
              ),
              pw.Expanded(
                flex: 30,
                child: pw.Align(
                  alignment: isArabic
                      ? pw.Alignment.centerLeft
                      : pw.Alignment.centerRight,
                  child: _currencyWidget(
                    amount: totalExpense,
                    currencySymbol: currencySymbol,
                    fontSize: 10.5,
                    color: _textPrimary,
                    numberFont: fonts.outfitExtraBold,
                    symbolFont: fonts.cairoExtraBold,
                  ),
                ),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 4),
        pw.Container(height: 1.5, color: _totalLineColor),
      ],
    );
  }

  static pw.Widget _buildAllMonthsTableHeader(bool isArabic, _PdfFonts fonts) {
    final endAlign = isArabic ? pw.TextAlign.left : pw.TextAlign.right;
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: pw.BoxDecoration(
        color: _softBg,
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Row(
        children: [
          pw.Expanded(
            flex: 28,
            child: pw.Text(
              isArabic ? 'الشهر' : 'Month',
              style: pw.TextStyle(
                font: fonts.cairoBold,
                fontSize: 10,
                color: _textSecondary,
              ),
            ),
          ),
          pw.Expanded(
            flex: 24,
            child: pw.Text(
              isArabic ? 'الدخل' : 'Income',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                font: fonts.cairoBold,
                fontSize: 10,
                color: _textSecondary,
              ),
            ),
          ),
          pw.Expanded(
            flex: 24,
            child: pw.Text(
              isArabic ? 'المصروف' : 'Expense',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                font: fonts.cairoBold,
                fontSize: 10,
                color: _textSecondary,
              ),
            ),
          ),
          pw.Expanded(
            flex: 24,
            child: pw.Text(
              isArabic ? 'المتبقي' : 'Remaining',
              textAlign: endAlign,
              style: pw.TextStyle(
                font: fonts.cairoBold,
                fontSize: 10,
                color: _textSecondary,
              ),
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
    _PdfFonts fonts,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: _dividerColor, width: 0.8),
        ),
      ),
      child: pw.Row(
        children: [
          pw.Expanded(
            flex: 28,
            child: pw.Text(
              monthData.periodLabel,
              style: pw.TextStyle(
                font: fonts.cairoBold,
                fontSize: 10,
                color: _textPrimary,
              ),
            ),
          ),
          pw.Expanded(
            flex: 24,
            child: pw.Center(
              child: _currencyWidget(
                amount: monthData.totalIncome,
                currencySymbol: currencySymbol,
                fontSize: 9.5,
                color: _incomeGreen,
                numberFont: fonts.outfitBold,
                symbolFont: fonts.cairoBold,
              ),
            ),
          ),
          pw.Expanded(
            flex: 24,
            child: pw.Center(
              child: _currencyWidget(
                amount: monthData.totalExpense,
                currencySymbol: currencySymbol,
                fontSize: 9.5,
                color: _expenseRed,
                numberFont: fonts.outfitBold,
                symbolFont: fonts.cairoBold,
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
                fontSize: 9.5,
                color: _brandBlue,
                numberFont: fonts.outfitBold,
                symbolFont: fonts.cairoBold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildEmptyState(String message, _PdfFonts fonts) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 20, horizontal: 12),
      decoration: pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: _dividerColor, width: 0.8),
        ),
      ),
      child: pw.Center(
        child: pw.Text(
          message,
          style: pw.TextStyle(
            font: fonts.cairoRegular,
            fontSize: 10,
            color: _textSecondary,
          ),
        ),
      ),
    );
  }

  static pw.Widget _buildFooter(
    pw.Context context,
    bool isArabic,
    _PdfFonts fonts,
  ) {
    return pw.Column(
      children: [
        pw.Container(height: 0.8, color: _dividerColor),
        pw.SizedBox(height: 6),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              isArabic
                  ? 'أُنشئ تلقائياً عبر تطبيق Nabih Wallet'
                  : 'Generated automatically by Nabih Wallet',
              style: pw.TextStyle(
                font: fonts.cairoRegular,
                fontSize: 8,
                color: _textSecondary,
              ),
            ),
            pw.Row(
              mainAxisSize: pw.MainAxisSize.min,
              children: [
                pw.Text(
                  isArabic ? 'صفحة ' : 'Page ',
                  style: pw.TextStyle(
                    font: fonts.cairoRegular,
                    fontSize: 8,
                    color: _textSecondary,
                  ),
                ),
                _numericText(
                  '${context.pageNumber}',
                  font: fonts.outfitRegular,
                  fallbackFont: fonts.cairoRegular,
                  fontSize: 8,
                  color: _textSecondary,
                ),
                pw.Text(
                  isArabic ? ' من ' : ' of ',
                  style: pw.TextStyle(
                    font: fonts.cairoRegular,
                    fontSize: 8,
                    color: _textSecondary,
                  ),
                ),
                _numericText(
                  '${context.pagesCount}',
                  font: fonts.outfitRegular,
                  fallbackFont: fonts.cairoRegular,
                  fontSize: 8,
                  color: _textSecondary,
                ),
              ],
            ),
          ],
        ),
      ],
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
      subject: isArabic
          ? 'تقرير مصروفات Nabih Wallet'
          : 'Nabih Wallet Expense Report',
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

    if (!outputPath.startsWith('content://')) {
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
