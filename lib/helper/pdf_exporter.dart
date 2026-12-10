import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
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

class PdfExpenseExporter {
  static final _darkSurface = PdfColor.fromInt(0xFF181C24);
  static final _darkPill = PdfColor.fromInt(0xFF282F3D);
  static final _darkMuted = PdfColor.fromInt(0xFFB4BCCB);

  static final _surfaceLow = PdfColor.fromInt(0xFFF6F7F9);
  static final _surfaceContainer = PdfColor.fromInt(0xFFECEFF3);
  static final _borderSoft = PdfColor.fromInt(0xFFE3E7EE);

  static final _textPrimary = PdfColor.fromInt(0xFF14171F);
  static final _textSecondary = PdfColor.fromInt(0xFF636B7A);

  static final _incomeGreen = PdfColor.fromInt(0xFF15803D);
  static final _incomeBg = PdfColor.fromInt(0xFFECFDF5);
  static final _expenseRed = PdfColor.fromInt(0xFFB91C1C);
  static final _expenseBg = PdfColor.fromInt(0xFFFEF2F2);
  static final _neutralBlue = PdfColor.fromInt(0xFF1D4ED8);
  static final _neutralBlueBg = PdfColor.fromInt(0xFFEFF6FF);
  static final _amberWarn = PdfColor.fromInt(0xFFB45309);

  static const _nabihLogoSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">
  <circle cx="50" cy="50" r="38" fill="none" stroke="#FFFFFF" stroke-width="7.5"/>
  <path d="M 33.8 84.4 L 33.8 38 A 4.8 4.8 0 0 1 42.9 35.8 L 57.1 64.2 A 4.8 4.8 0 0 0 66.2 62 L 66.2 15.6"
        fill="none" stroke="#FFFFFF" stroke-width="7.5" stroke-linecap="butt" stroke-linejoin="round"/>
</svg>
''';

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

  static PdfColor _blendWithWhite(int argb, double strength) {
    final c = PdfColor.fromInt(argb);
    final r = 1.0 - (1.0 - c.red) * strength;
    final g = 1.0 - (1.0 - c.green) * strength;
    final b = 1.0 - (1.0 - c.blue) * strength;
    return PdfColor(r, g, b);
  }

  static String formatMonthLabel(int year, int month, {required bool isArabic}) {
    if (isArabic) {
      return '${_arabicMonths[month - 1]} $year';
    }
    return DateFormat('MMMM yyyy', 'en_US').format(DateTime(year, month));
  }

  static String formatCurrency(double amount, String currencySymbol) {
    final safe = amount.abs() < 0.005 ? 0.0 : amount;
    final formatted = NumberFormat('#,##0.00', 'en_US').format(safe.abs());
    final sign = safe < 0 ? '-' : '';
    return '$sign$formatted $currencySymbol';
  }

  static List<DateTime> getAvailableMonths(List<Transaction> transactions) {
    final monthKeys = <String, DateTime>{};
    for (final t in transactions) {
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
        .where((c) => c.name.toLowerCase() == 'transfer')
        .map((c) => c.id)
        .toSet();

    final monthTransactions = transactions.where(
      (t) =>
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
        colorValue: cat?.color.value ?? 0xFF64748B,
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

  static Future<(pw.Font regular, pw.Font bold)> _loadFonts() async {
    try {
      final regData = await rootBundle.load('assets/fonts/Cairo-Regular.ttf');
      final boldData = await rootBundle.load('assets/fonts/Cairo-Bold.ttf');
      return (pw.Font.ttf(regData), pw.Font.ttf(boldData));
    } catch (_) {
      final regular = await PdfGoogleFonts.cairoRegular();
      final bold = await PdfGoogleFonts.cairoBold();
      return (regular, bold);
    }
  }

  static Future<Uint8List> generateSingleMonthPdf({
    required PdfMonthReportData report,
    required String currencySymbol,
    required bool isArabic,
  }) async {
    final (regularFont, boldFont) = await _loadFonts();
    final pdf = pw.Document(
      theme: pw.ThemeData.withFont(base: regularFont, bold: boldFont),
    );

    _addMonthPages(
      pdf: pdf,
      report: report,
      currencySymbol: currencySymbol,
      isArabic: isArabic,
    );

    return pdf.save();
  }

  static Future<Uint8List> generateAllMonthsPdf({
    required List<PdfMonthReportData> months,
    required String currencySymbol,
    required bool isArabic,
  }) async {
    final (regularFont, boldFont) = await _loadFonts();
    final pdf = pw.Document(
      theme: pw.ThemeData.withFont(base: regularFont, bold: boldFont),
    );

    for (final monthReport in months) {
      _addMonthPages(
        pdf: pdf,
        report: monthReport,
        currencySymbol: currencySymbol,
        isArabic: isArabic,
      );
    }

    _addAllMonthsSummaryPage(
      pdf: pdf,
      months: months,
      exportedAt: DateTime.now(),
      currencySymbol: currencySymbol,
      isArabic: isArabic,
    );

    return pdf.save();
  }

  // ── Page Builders ──────────────────────────────────────────────────────────

  static void _addMonthPages({
    required pw.Document pdf,
    required PdfMonthReportData report,
    required String currencySymbol,
    required bool isArabic,
  }) {
    final dir = isArabic ? pw.TextDirection.rtl : pw.TextDirection.ltr;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: dir,
        maxPages: 100,
        margin: const pw.EdgeInsets.fromLTRB(30, 30, 30, 38),
        header: (context) {
          if (context.pageNumber == 1) return pw.SizedBox();
          return pw.Container(
            margin: const pw.EdgeInsets.only(bottom: 12),
            padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: pw.BoxDecoration(
              color: _surfaceLow,
              borderRadius: pw.BorderRadius.circular(12),
              border: pw.Border.all(color: _borderSoft, width: 0.8),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Nabih Wallet',
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                    color: _textPrimary,
                  ),
                ),
                pw.Text(
                  isArabic
                      ? 'تابع تقرير المصروفات • ${report.periodLabel}'
                      : 'Expense Report Cont. • ${report.periodLabel}',
                  style: pw.TextStyle(fontSize: 9.5, color: _textSecondary),
                ),
              ],
            ),
          );
        },
        footer: (context) => _buildFooter(context, isArabic),
        build: (context) => [
          _buildHeroHeader(
            title: isArabic ? 'تقرير المصروفات' : 'Expense Report',
            periodBadge: report.periodLabel,
            exportedAt: report.exportedAt,
            metaTag: isArabic
                ? '${report.totalTransactions} معاملة'
                : '${report.totalTransactions} transactions',
            isArabic: isArabic,
          ),
          pw.SizedBox(height: 14),
          _buildSummaryStrip(
            totalIncome: report.totalIncome,
            totalExpense: report.totalExpense,
            remaining: report.remaining,
            currencySymbol: currencySymbol,
            isArabic: isArabic,
          ),
          pw.SizedBox(height: 10),
          _buildSpendingOverviewBar(
            totalIncome: report.totalIncome,
            totalExpense: report.totalExpense,
            categoryCount: report.categories.length,
            isArabic: isArabic,
          ),
          pw.SizedBox(height: 18),
          _buildSectionHeader(
            title: isArabic ? 'المصروفات حسب الفئة' : 'SPENDING BY CATEGORY',
            trailing: isArabic
                ? '${report.categories.length} فئة'
                : '${report.categories.length} categories',
          ),
          pw.SizedBox(height: 8),
          if (report.categories.isEmpty)
            _buildEmptyCard(
              isArabic
                  ? 'لا توجد مصروفات مسجلة في هذا الشهر'
                  : 'No expenses recorded in this month',
            )
          else
            ...report.categories.map(
              (item) => _buildCategoryCard(item, currencySymbol, isArabic),
            ),
          pw.SizedBox(height: 8),
          _buildMonthTotalCard(
            totalExpense: report.totalExpense,
            expenseCount: report.expenseCount,
            hasCategories: report.categories.isNotEmpty,
            currencySymbol: currencySymbol,
            isArabic: isArabic,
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
  }) {
    final dir = isArabic ? pw.TextDirection.rtl : pw.TextDirection.ltr;
    final totalIncome = months.fold<double>(0, (s, m) => s + m.totalIncome);
    final totalExpense = months.fold<double>(0, (s, m) => s + m.totalExpense);
    final totalRemaining = totalIncome - totalExpense;
    final avgExpense = months.isNotEmpty ? totalExpense / months.length : 0.0;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: dir,
        maxPages: 100,
        margin: const pw.EdgeInsets.fromLTRB(30, 30, 30, 38),
        footer: (context) => _buildFooter(context, isArabic),
        build: (context) => [
          _buildHeroHeader(
            title: isArabic ? 'ملخص جميع الشهور' : 'All Months Summary',
            periodBadge: isArabic
                ? '${months.length} شهر'
                : '${months.length} Months',
            exportedAt: exportedAt,
            metaTag: isArabic
                ? 'متوسط المصروف: ${formatCurrency(avgExpense, currencySymbol)}'
                : 'Monthly Avg: ${formatCurrency(avgExpense, currencySymbol)}',
            isArabic: isArabic,
          ),
          pw.SizedBox(height: 14),
          _buildSummaryStrip(
            totalIncome: totalIncome,
            totalExpense: totalExpense,
            remaining: totalRemaining,
            currencySymbol: currencySymbol,
            isArabic: isArabic,
          ),
          pw.SizedBox(height: 18),
          _buildSectionHeader(
            title: isArabic ? 'المقارنة الشهرية' : 'MONTHLY BREAKDOWN',
            trailing: isArabic
                ? '${months.length} فترات'
                : '${months.length} periods',
          ),
          pw.SizedBox(height: 8),
          _buildAllMonthsTableHeader(isArabic),
          pw.SizedBox(height: 6),
          if (months.isEmpty)
            _buildEmptyCard(
              isArabic
                  ? 'لا توجد معاملات مسجلة بعد'
                  : 'No transactions recorded yet',
            )
          else ...[
            ...months.asMap().entries.map(
              (entry) => _buildSummaryMonthRow(
                entry.value,
                currencySymbol,
                isArabic,
                isEven: entry.key.isEven,
              ),
            ),
            pw.SizedBox(height: 10),
            _buildAllMonthsGrandTotalCard(
              totalIncome: totalIncome,
              totalExpense: totalExpense,
              totalRemaining: totalRemaining,
              currencySymbol: currencySymbol,
              isArabic: isArabic,
            ),
          ],
        ],
      ),
    );
  }

  // ── UI Components Matching Nabih Wallet App ────────────────────────────────

  static pw.Widget _buildWalletEmblem() {
    return pw.Container(
      width: 38,
      height: 38,
      padding: const pw.EdgeInsets.all(5),
      decoration: pw.BoxDecoration(
        gradient: pw.LinearGradient(
          colors: [
            PdfColor.fromInt(0xFF1A6BFF),
            PdfColor.fromInt(0xFF062375),
          ],
          begin: pw.Alignment.topCenter,
          end: pw.Alignment.bottomCenter,
        ),
        borderRadius: pw.BorderRadius.circular(11),
      ),
      child: pw.SvgImage(svg: _nabihLogoSvg),
    );
  }

  static pw.Widget _buildHeroHeader({
    required String title,
    required String periodBadge,
    required DateTime exportedAt,
    required String metaTag,
    required bool isArabic,
  }) {
    final dateStr = DateFormat(
      'yyyy/MM/dd  •  hh:mm a',
      'en_US',
    ).format(exportedAt);

    return pw.Container(
      padding: const pw.EdgeInsets.all(18),
      decoration: pw.BoxDecoration(
        color: _darkSurface,
        borderRadius: pw.BorderRadius.circular(18),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Row(
                children: [
                  _buildWalletEmblem(),
                  pw.SizedBox(width: 10),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Nabih Wallet',
                        style: pw.TextStyle(
                          fontSize: 10,
                          fontWeight: pw.FontWeight.bold,
                          color: _darkMuted,
                        ),
                      ),
                      pw.Text(
                        title,
                        style: pw.TextStyle(
                          fontSize: 15.5,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.white,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: pw.BoxDecoration(
                  color: _darkPill,
                  borderRadius: pw.BorderRadius.circular(20),
                  border: pw.Border.all(
                    color: PdfColor.fromInt(0xFF3E4759),
                    width: 0.8,
                  ),
                ),
                child: pw.Text(
                  periodBadge,
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.white,
                  ),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 12),
          pw.Container(height: 0.6, color: _darkPill),
          pw.SizedBox(height: 8),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                isArabic ? 'تم التصدير: $dateStr' : 'Exported: $dateStr',
                style: pw.TextStyle(fontSize: 8.5, color: _darkMuted),
              ),
              pw.Text(
                metaTag,
                style: pw.TextStyle(
                  fontSize: 8.5,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildSummaryStrip({
    required double totalIncome,
    required double totalExpense,
    required double remaining,
    required String currencySymbol,
    required bool isArabic,
  }) {
    final isNegative = remaining < -0.004;
    final remColor = isNegative
        ? _expenseRed
        : remaining > 0.004
        ? _neutralBlue
        : _textPrimary;
    final remBg = isNegative
        ? _expenseBg
        : remaining > 0.004
        ? _neutralBlueBg
        : _surfaceLow;

    pw.Widget metricCard({
      required String label,
      required double value,
      required PdfColor accent,
      required PdfColor bg,
    }) {
      return pw.Expanded(
        child: pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: pw.BoxDecoration(
            color: bg,
            borderRadius: pw.BorderRadius.circular(14),
            border: pw.Border.all(color: _borderSoft, width: 0.6),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                children: [
                  pw.Container(
                    width: 7,
                    height: 7,
                    decoration: pw.BoxDecoration(
                      color: accent,
                      shape: pw.BoxShape.circle,
                    ),
                  ),
                  pw.SizedBox(width: 5),
                  pw.Text(
                    label,
                    style: pw.TextStyle(
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                      color: _textSecondary,
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 6),
              pw.Text(
                formatCurrency(value, currencySymbol),
                style: pw.TextStyle(
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                  color: accent,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return pw.Row(
      children: [
        metricCard(
          label: isArabic ? 'الدخل' : 'Income',
          value: totalIncome,
          accent: _incomeGreen,
          bg: _incomeBg,
        ),
        pw.SizedBox(width: 8),
        metricCard(
          label: isArabic ? 'المصروف' : 'Expense',
          value: totalExpense,
          accent: _expenseRed,
          bg: _expenseBg,
        ),
        pw.SizedBox(width: 8),
        metricCard(
          label: isArabic ? 'المتبقي' : 'Remaining',
          value: remaining,
          accent: remColor,
          bg: remBg,
        ),
      ],
    );
  }

  static pw.Widget _buildSpendingOverviewBar({
    required double totalIncome,
    required double totalExpense,
    required int categoryCount,
    required bool isArabic,
  }) {
    final hasIncome = totalIncome > 0;
    final ratio = hasIncome ? (totalExpense / totalIncome) : 0.0;
    final pctText = '${(ratio * 100).toStringAsFixed(1)}%';
    final barColor = ratio > 1.0
        ? _expenseRed
        : ratio > 0.75
        ? _amberWarn
        : _incomeGreen;

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: pw.BoxDecoration(
        color: _surfaceLow,
        borderRadius: pw.BorderRadius.circular(14),
        border: pw.Border.all(color: _borderSoft, width: 0.7),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                hasIncome
                    ? (isArabic
                          ? 'نسبة المصروف من الدخل'
                          : 'Expense to Income Ratio')
                    : (isArabic
                          ? 'توزيع المصروفات على الفئات'
                          : 'Expenses Distribution'),
                style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                  color: _textSecondary,
                ),
              ),
              pw.Text(
                hasIncome
                    ? pctText
                    : (isArabic
                          ? '$categoryCount فئات نشطة'
                          : '$categoryCount active categories'),
                style: pw.TextStyle(
                  fontSize: 9.5,
                  fontWeight: pw.FontWeight.bold,
                  color: hasIncome ? barColor : _textPrimary,
                ),
              ),
            ],
          ),
          if (hasIncome) ...[
            pw.SizedBox(height: 6),
            _buildProgressBar(
              ratio: ratio,
              color: barColor,
              trackColor: _surfaceContainer,
              height: 6,
            ),
          ],
        ],
      ),
    );
  }

  static pw.Widget _buildSectionHeader({
    required String title,
    required String trailing,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: _textSecondary,
            ),
          ),
          pw.Text(
            trailing,
            style: pw.TextStyle(fontSize: 9, color: _textSecondary),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildCategoryCard(
    PdfCategoryExpenseSummary item,
    String currencySymbol,
    bool isArabic,
  ) {
    final solid = _solidColor(item.colorValue);
    final pastelBg = _blendWithWhite(item.colorValue, 0.14);
    final endAlign = isArabic ? pw.TextAlign.left : pw.TextAlign.right;

    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 7),
      padding: const pw.EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: pw.BoxDecoration(
        color: _surfaceLow,
        borderRadius: pw.BorderRadius.circular(13),
        border: pw.Border.all(color: _borderSoft, width: 0.7),
      ),
      child: pw.Column(
        children: [
          pw.Row(
            children: [
              pw.Container(
                width: 28,
                height: 28,
                decoration: pw.BoxDecoration(
                  color: pastelBg,
                  borderRadius: pw.BorderRadius.circular(9),
                ),
                child: pw.Center(
                  child: pw.Container(
                    width: 10,
                    height: 10,
                    decoration: pw.BoxDecoration(
                      color: solid,
                      shape: pw.BoxShape.circle,
                    ),
                  ),
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Expanded(
                flex: 48,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      item.categoryName,
                      style: pw.TextStyle(
                        fontSize: 10.5,
                        fontWeight: pw.FontWeight.bold,
                        color: _textPrimary,
                      ),
                    ),
                    if (item.transactionCount > 0)
                      pw.Text(
                        isArabic
                            ? '${item.transactionCount} معاملة'
                            : '${item.transactionCount} txn${item.transactionCount == 1 ? '' : 's'}',
                        style: pw.TextStyle(
                          fontSize: 8,
                          color: _textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: pw.BoxDecoration(
                  color: pastelBg,
                  borderRadius: pw.BorderRadius.circular(10),
                ),
                child: pw.Text(
                  '${item.percentage.toStringAsFixed(1)}%',
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: solid,
                  ),
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Expanded(
                flex: 32,
                child: pw.Text(
                  formatCurrency(item.totalAmount, currencySymbol),
                  textAlign: endAlign,
                  style: pw.TextStyle(
                    fontSize: 10.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _textPrimary,
                  ),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 7),
          _buildProgressBar(
            ratio: item.percentage / 100.0,
            color: solid,
            trackColor: _surfaceContainer,
            height: 4.5,
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildMonthTotalCard({
    required double totalExpense,
    required int expenseCount,
    required bool hasCategories,
    required String currencySymbol,
    required bool isArabic,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: pw.BoxDecoration(
        color: _darkSurface,
        borderRadius: pw.BorderRadius.circular(14),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                isArabic ? 'إجمالي المصروفات' : 'Total Expenses',
                style: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                ),
              ),
              if (expenseCount > 0)
                pw.Text(
                  isArabic
                      ? '$expenseCount عملية صرف • ${hasCategories ? '100%' : '0%'}'
                      : '$expenseCount expenses • ${hasCategories ? '100%' : '0%'}',
                  style: pw.TextStyle(fontSize: 8.5, color: _darkMuted),
                ),
            ],
          ),
          pw.Text(
            formatCurrency(totalExpense, currencySymbol),
            style: pw.TextStyle(
              fontSize: 13,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildAllMonthsTableHeader(bool isArabic) {
    final endAlign = isArabic ? pw.TextAlign.left : pw.TextAlign.right;
    return pw.Container(
      decoration: pw.BoxDecoration(
        color: _surfaceContainer,
        borderRadius: pw.BorderRadius.circular(10),
      ),
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: pw.Row(
        children: [
          pw.Expanded(
            flex: 24,
            child: pw.Text(
              isArabic ? 'الشهر' : 'Month',
              style: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
                color: _textSecondary,
              ),
            ),
          ),
          pw.Expanded(
            flex: 25,
            child: pw.Text(
              isArabic ? 'الدخل' : 'Income',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
                color: _textSecondary,
              ),
            ),
          ),
          pw.Expanded(
            flex: 25,
            child: pw.Text(
              isArabic ? 'المصروف' : 'Expense',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
                color: _textSecondary,
              ),
            ),
          ),
          pw.Expanded(
            flex: 26,
            child: pw.Text(
              isArabic ? 'المتبقي' : 'Remaining',
              textAlign: endAlign,
              style: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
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
    bool isArabic, {
    required bool isEven,
  }) {
    final endAlign = isArabic ? pw.TextAlign.left : pw.TextAlign.right;
    final remColor = monthData.remaining < -0.004
        ? _expenseRed
        : monthData.remaining > 0.004
        ? _incomeGreen
        : _textPrimary;

    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 5),
      decoration: pw.BoxDecoration(
        color: isEven ? _surfaceLow : PdfColors.white,
        borderRadius: pw.BorderRadius.circular(10),
        border: pw.Border.all(color: _borderSoft, width: 0.6),
      ),
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      child: pw.Row(
        children: [
          pw.Expanded(
            flex: 24,
            child: pw.Text(
              monthData.periodLabel,
              style: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
                color: _textPrimary,
              ),
            ),
          ),
          pw.Expanded(
            flex: 25,
            child: pw.Text(
              formatCurrency(monthData.totalIncome, currencySymbol),
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
                color: _incomeGreen,
              ),
            ),
          ),
          pw.Expanded(
            flex: 25,
            child: pw.Text(
              formatCurrency(monthData.totalExpense, currencySymbol),
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
                color: _textPrimary,
              ),
            ),
          ),
          pw.Expanded(
            flex: 26,
            child: pw.Text(
              formatCurrency(monthData.remaining, currencySymbol),
              textAlign: endAlign,
              style: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
                color: remColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildAllMonthsGrandTotalCard({
    required double totalIncome,
    required double totalExpense,
    required double totalRemaining,
    required String currencySymbol,
    required bool isArabic,
  }) {
    final endAlign = isArabic ? pw.TextAlign.left : pw.TextAlign.right;
    final remColor = totalRemaining < -0.004
        ? PdfColor.fromInt(0xFFFCA5A5)
        : totalRemaining > 0.004
        ? PdfColor.fromInt(0xFF86EFAC)
        : PdfColors.white;

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: pw.BoxDecoration(
        color: _darkSurface,
        borderRadius: pw.BorderRadius.circular(13),
      ),
      child: pw.Row(
        children: [
          pw.Expanded(
            flex: 24,
            child: pw.Text(
              isArabic ? 'الإجمالي الكلي' : 'Grand Total',
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
            ),
          ),
          pw.Expanded(
            flex: 25,
            child: pw.Text(
              formatCurrency(totalIncome, currencySymbol),
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfColor.fromInt(0xFF86EFAC),
              ),
            ),
          ),
          pw.Expanded(
            flex: 25,
            child: pw.Text(
              formatCurrency(totalExpense, currencySymbol),
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
            ),
          ),
          pw.Expanded(
            flex: 26,
            child: pw.Text(
              formatCurrency(totalRemaining, currencySymbol),
              textAlign: endAlign,
              style: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
                color: remColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildProgressBar({
    required double ratio,
    required PdfColor color,
    required PdfColor trackColor,
    double height = 5,
  }) {
    final clamped = ratio.clamp(0.0, 1.0);
    final filled = (clamped * 1000).round();
    final remaining = 1000 - filled;

    return pw.Container(
      height: height,
      decoration: pw.BoxDecoration(
        color: trackColor,
        borderRadius: pw.BorderRadius.circular(height / 2),
      ),
      child: pw.Row(
        children: [
          if (filled > 0)
            pw.Expanded(
              flex: filled,
              child: pw.Container(
                height: height,
                decoration: pw.BoxDecoration(
                  color: color,
                  borderRadius: pw.BorderRadius.circular(height / 2),
                ),
              ),
            ),
          if (remaining > 0) pw.Expanded(flex: remaining, child: pw.SizedBox()),
        ],
      ),
    );
  }

  static pw.Widget _buildEmptyCard(String message) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 28, horizontal: 16),
      decoration: pw.BoxDecoration(
        color: _surfaceLow,
        borderRadius: pw.BorderRadius.circular(14),
        border: pw.Border.all(color: _borderSoft, width: 0.7),
      ),
      child: pw.Center(
        child: pw.Text(
          message,
          style: pw.TextStyle(fontSize: 10.5, color: _textSecondary),
        ),
      ),
    );
  }

  static pw.Widget _buildFooter(pw.Context context, bool isArabic) {
    return pw.Column(
      children: [
        pw.Container(height: 0.7, color: _borderSoft),
        pw.SizedBox(height: 6),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              isArabic
                  ? 'أُنشئ تلقائياً عبر تطبيق Nabih Wallet'
                  : 'Generated automatically by Nabih Wallet',
              style: pw.TextStyle(fontSize: 8.5, color: _textSecondary),
            ),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 2,
              ),
              decoration: pw.BoxDecoration(
                color: _surfaceLow,
                borderRadius: pw.BorderRadius.circular(10),
              ),
              child: pw.Text(
                isArabic
                    ? 'صفحة ${context.pageNumber} من ${context.pagesCount}'
                    : 'Page ${context.pageNumber} of ${context.pagesCount}',
                style: pw.TextStyle(
                  fontSize: 8,
                  fontWeight: pw.FontWeight.bold,
                  color: _textSecondary,
                ),
              ),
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
    final safeName = fileName.endsWith('.pdf') ? fileName : '$fileName.pdf';
    final outputPath = await FilePicker.platform.saveFile(
      dialogTitle: 'Save PDF Report',
      fileName: safeName,
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      bytes: bytes,
    );
    if (outputPath == null) return false;
    final file = File(outputPath);
    if (!await file.exists() || await file.length() == 0) {
      await file.writeAsBytes(bytes, flush: true);
    }
    return true;
  }
}