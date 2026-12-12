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
  static final _brandBlue = PdfColor.fromInt(0xFF1456D1);
  static final _brandDeep = PdfColor.fromInt(0xFF07287A);
  static final _brandSoft = PdfColor.fromInt(0xFFEEF4FF);
  static final _brandBorder = PdfColor.fromInt(0xFFCFE0FF);

  static final _pageCard = PdfColor.fromInt(0xFFFFFFFF);
  static final _surfaceSubtle = PdfColor.fromInt(0xFFF8FAFC);
  static final _surfaceHeader = PdfColor.fromInt(0xFFF1F5F9);
  static final _borderLight = PdfColor.fromInt(0xFFE2E8F0);
  static final _trackGray = PdfColor.fromInt(0xFFE9EEF5);

  static final _textPrimary = PdfColor.fromInt(0xFF0F172A);
  static final _textSecondary = PdfColor.fromInt(0xFF64748B);

  static final _incomeGreen = PdfColor.fromInt(0xFF15803D);
  static final _incomeSoft = PdfColor.fromInt(0xFFECFDF5);
  static final _expenseRed = PdfColor.fromInt(0xFFDC2626);
  static final _expenseSoft = PdfColor.fromInt(0xFFFEF2F2);
  static final _amberWarn = PdfColor.fromInt(0xFFD97706);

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

  static String _arCount(
    int n,
    String one,
    String two,
    String few,
    String many,
  ) {
    if (n == 0) return '0 $many';
    if (n == 1) return one;
    if (n == 2) return two;
    if (n >= 3 && n <= 10) return '$n $few';
    return '$n $many';
  }

  static String _formatExportTimestamp(DateTime dt, bool isArabic) {
    final datePart = DateFormat('yyyy/MM/dd', 'en_US').format(dt);
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final hh = hour12.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    if (isArabic) {
      final period = dt.hour < 12 ? 'ص' : 'م';
      return '$datePart  |  $hh:$mm $period';
    }
    final period = dt.hour < 12 ? 'AM' : 'PM';
    return '$datePart  |  $hh:$mm $period';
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

  static pw.Widget _ltrText(String text, pw.TextStyle style) {
    return pw.Directionality(
      textDirection: pw.TextDirection.ltr,
      child: pw.Text(text, style: style),
    );
  }

  static pw.Widget _currencyWidget(
    double amount,
    String currencySymbol,
    pw.TextStyle style, {
    bool signedPositive = false,
  }) {
    final safe = amount.abs() < 0.005 ? 0.0 : amount;
    final formatted = NumberFormat('#,##0.00', 'en_US').format(safe.abs());
    final sign = safe < 0
        ? '-'
        : (signedPositive && safe > 0 ? '+' : '');
    return pw.Row(
      mainAxisSize: pw.MainAxisSize.min,
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Directionality(
          textDirection: pw.TextDirection.ltr,
          child: pw.Text('$sign$formatted', style: style),
        ),
        pw.SizedBox(width: 4),
        pw.Text(currencySymbol, style: style),
      ],
    );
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
    int? firstPageOfThisMonth;

    final txSummary = isArabic
        ? _arCount(
            report.totalTransactions,
            'معاملة واحدة',
            'معاملتان',
            'معاملات',
            'معاملة',
          )
        : '${report.totalTransactions} transaction${report.totalTransactions == 1 ? '' : 's'}';
    final catSummary = isArabic
        ? _arCount(
            report.categories.length,
            'فئة واحدة',
            'فئتان',
            'فئات',
            'فئة',
          )
        : '${report.categories.length} categor${report.categories.length == 1 ? 'y' : 'ies'}';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: dir,
        maxPages: 100,
        margin: const pw.EdgeInsets.fromLTRB(28, 24, 28, 32),
        header: (context) {
          firstPageOfThisMonth ??= context.pageNumber;
          if (context.pageNumber == firstPageOfThisMonth) {
            return pw.SizedBox();
          }
          return pw.Container(
            margin: const pw.EdgeInsets.only(bottom: 10),
            padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: pw.BoxDecoration(
              color: _surfaceSubtle,
              borderRadius: pw.BorderRadius.circular(10),
              border: pw.Border.all(color: _borderLight, width: 0.8),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Nabih Wallet',
                  style: pw.TextStyle(
                    fontSize: 9.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _brandBlue,
                  ),
                ),
                pw.Text(
                  isArabic
                      ? 'تابع تقرير المصروفات — ${report.periodLabel}'
                      : 'Expense Report Cont. — ${report.periodLabel}',
                  style: pw.TextStyle(fontSize: 9, color: _textSecondary),
                ),
              ],
            ),
          );
        },
        footer: (context) => _buildFooter(context, isArabic),
        build: (context) => [
          _buildExecutiveHeader(
            title: isArabic ? 'تقرير المصروفات' : 'Monthly Expense Report',
            periodLabel: report.periodLabel,
            exportedAt: report.exportedAt,
            metaTag: txSummary,
            isArabic: isArabic,
          ),
          pw.SizedBox(height: 12),
          _buildKpiCards(
            totalIncome: report.totalIncome,
            totalExpense: report.totalExpense,
            remaining: report.remaining,
            currencySymbol: currencySymbol,
            isArabic: isArabic,
          ),
          if (report.categories.isNotEmpty) ...[
            pw.SizedBox(height: 10),
            _buildStackedCategoryDistribution(
              categories: report.categories,
              totalIncome: report.totalIncome,
              totalExpense: report.totalExpense,
              isArabic: isArabic,
            ),
          ],
          pw.SizedBox(height: 14),
          _buildSectionTitle(
            title: isArabic ? 'تفصيل المصروفات حسب الفئة' : 'EXPENSES BY CATEGORY',
            badge: catSummary,
          ),
          pw.SizedBox(height: 6),
          _buildCategoryTableHeader(isArabic),
          if (report.categories.isEmpty)
            _buildEmptyState(
              isArabic
                  ? 'لا توجد مصروفات مسجلة خلال هذا الشهر'
                  : 'No expenses recorded during this month',
            )
          else
            ...report.categories.asMap().entries.map(
              (entry) => _buildCategoryTableRow(
                entry.value,
                currencySymbol,
                isArabic,
                isZebra: entry.key.isOdd,
              ),
            ),
          pw.SizedBox(height: 8),
          _buildMonthTotalFooter(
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
    final monthsCountLabel = isArabic
        ? _arCount(months.length, 'شهر واحد', 'شهران', 'أشهر', 'شهراً')
        : '${months.length} Month${months.length == 1 ? '' : 's'}';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: dir,
        maxPages: 100,
        margin: const pw.EdgeInsets.fromLTRB(28, 24, 28, 32),
        footer: (context) => _buildFooter(context, isArabic),
        build: (context) => [
          _buildExecutiveHeader(
            title: isArabic ? 'الملخص الشامل للشهور' : 'All Months Financial Summary',
            periodLabel: monthsCountLabel,
            exportedAt: exportedAt,
            metaTag: isArabic
                ? 'متوسط الصرف: ${formatCurrency(avgExpense, currencySymbol)}'
                : 'Monthly Avg: ${formatCurrency(avgExpense, currencySymbol)}',
            isArabic: isArabic,
          ),
          pw.SizedBox(height: 12),
          _buildKpiCards(
            totalIncome: totalIncome,
            totalExpense: totalExpense,
            remaining: totalRemaining,
            currencySymbol: currencySymbol,
            isArabic: isArabic,
          ),
          pw.SizedBox(height: 14),
          _buildSectionTitle(
            title: isArabic ? 'جدول المقارنة الشهرية' : 'MONTHLY COMPARISON',
            badge: monthsCountLabel,
          ),
          pw.SizedBox(height: 6),
          _buildAllMonthsTableHeader(isArabic),
          if (months.isEmpty)
            _buildEmptyState(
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
                isZebra: entry.key.isOdd,
              ),
            ),
            pw.SizedBox(height: 8),
            _buildAllMonthsGrandTotalRow(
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

  // ── Executive Light Banking UI Components ──────────────────────────────────

  static pw.Widget _buildNabihEmblem() {
    return pw.Container(
      width: 38,
      height: 38,
      padding: const pw.EdgeInsets.all(5.5),
      decoration: pw.BoxDecoration(
        gradient: pw.LinearGradient(
          colors: [_brandBlue, _brandDeep],
          begin: pw.Alignment.topCenter,
          end: pw.Alignment.bottomCenter,
        ),
        borderRadius: pw.BorderRadius.circular(11),
      ),
      child: pw.SvgImage(svg: _nabihLogoSvg),
    );
  }

  static pw.Widget _buildExecutiveHeader({
    required String title,
    required String periodLabel,
    required DateTime exportedAt,
    required String metaTag,
    required bool isArabic,
  }) {
    final formattedTime = _formatExportTimestamp(exportedAt, isArabic);

    return pw.Container(
      padding: const pw.EdgeInsets.all(13),
      decoration: pw.BoxDecoration(
        color: _surfaceSubtle,
        borderRadius: pw.BorderRadius.circular(14),
        border: pw.Border.all(color: _borderLight, width: 0.9),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Expanded(
                child: pw.Row(
                  children: [
                    _buildNabihEmblem(),
                    pw.SizedBox(width: 10),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'Nabih Wallet',
                            style: pw.TextStyle(
                              fontSize: 9.5,
                              fontWeight: pw.FontWeight.bold,
                              color: _brandBlue,
                            ),
                          ),
                          pw.Text(
                            title,
                            style: pw.TextStyle(
                              fontSize: 14,
                              fontWeight: pw.FontWeight.bold,
                              color: _textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 5,
                ),
                decoration: pw.BoxDecoration(
                  color: _brandSoft,
                  borderRadius: pw.BorderRadius.circular(18),
                  border: pw.Border.all(color: _brandBorder, width: 0.9),
                ),
                child: pw.Text(
                  periodLabel,
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                    color: _brandBlue,
                  ),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 9),
          pw.Container(height: 0.7, color: _borderLight),
          pw.SizedBox(height: 6),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                isArabic
                    ? 'تاريخ التصدير: $formattedTime'
                    : 'Exported: $formattedTime',
                style: pw.TextStyle(fontSize: 8.5, color: _textSecondary),
              ),
              pw.Text(
                metaTag,
                style: pw.TextStyle(
                  fontSize: 8.5,
                  fontWeight: pw.FontWeight.bold,
                  color: _textPrimary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildKpiCards({
    required double totalIncome,
    required double totalExpense,
    required double remaining,
    required String currencySymbol,
    required bool isArabic,
  }) {
    final isNeg = remaining < -0.004;
    final remColor = isNeg
        ? _expenseRed
        : remaining > 0.004
        ? _brandBlue
        : _textPrimary;

    pw.Widget card({
      required String label,
      required double value,
      required PdfColor accent,
      required PdfColor tintBg,
    }) {
      return pw.Expanded(
        child: pw.Container(
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            color: _pageCard,
            borderRadius: pw.BorderRadius.circular(12),
            border: pw.Border.all(color: _borderLight, width: 0.8),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    label,
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                      color: _textSecondary,
                    ),
                  ),
                  pw.Container(
                    width: 22,
                    height: 3.5,
                    decoration: pw.BoxDecoration(
                      color: accent,
                      borderRadius: pw.BorderRadius.circular(2),
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 6),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                decoration: pw.BoxDecoration(
                  color: tintBg,
                  borderRadius: pw.BorderRadius.circular(7),
                ),
                child: _currencyWidget(
                  value,
                  currencySymbol,
                  pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return pw.Row(
      children: [
        card(
          label: isArabic ? 'إجمالي الدخل' : 'Total Income',
          value: totalIncome,
          accent: _incomeGreen,
          tintBg: _incomeSoft,
        ),
        pw.SizedBox(width: 8),
        card(
          label: isArabic ? 'إجمالي المصروف' : 'Total Expense',
          value: totalExpense,
          accent: _expenseRed,
          tintBg: _expenseSoft,
        ),
        pw.SizedBox(width: 8),
        card(
          label: isArabic ? 'الصافي المتبقي' : 'Net Remaining',
          value: remaining,
          accent: remColor,
          tintBg: isNeg ? _expenseSoft : _brandSoft,
        ),
      ],
    );
  }

  static pw.Widget _buildStackedCategoryDistribution({
    required List<PdfCategoryExpenseSummary> categories,
    required double totalIncome,
    required double totalExpense,
    required bool isArabic,
  }) {
    final hasIncome = totalIncome > 0;
    final spendRatio = hasIncome ? (totalExpense / totalIncome) * 100.0 : null;
    final ratioColor = spendRatio == null
        ? _brandBlue
        : spendRatio > 100
        ? _expenseRed
        : spendRatio > 75
        ? _amberWarn
        : _incomeGreen;

    final visible = categories.where((c) => c.percentage > 0).toList();

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: pw.BoxDecoration(
        color: _surfaceSubtle,
        borderRadius: pw.BorderRadius.circular(11),
        border: pw.Border.all(color: _borderLight, width: 0.8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                isArabic ? 'التوزيع النسبي للفئات' : 'Category Distribution',
                style: pw.TextStyle(
                  fontSize: 8.8,
                  fontWeight: pw.FontWeight.bold,
                  color: _textSecondary,
                ),
              ),
              if (spendRatio != null)
                pw.Row(
                  mainAxisSize: pw.MainAxisSize.min,
                  children: [
                    pw.Text(
                      isArabic ? 'نسبة الصرف من الدخل: ' : 'Spent of income: ',
                      style: pw.TextStyle(fontSize: 8.3, color: _textSecondary),
                    ),
                    _ltrText(
                      '${spendRatio.toStringAsFixed(1)}%',
                      pw.TextStyle(
                        fontSize: 8.8,
                        fontWeight: pw.FontWeight.bold,
                        color: ratioColor,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          pw.SizedBox(height: 6),
          if (visible.isNotEmpty)
            pw.Row(
              children: visible.asMap().entries.map((entry) {
                final item = entry.value;
                final flexVal = (item.percentage * 10).round().clamp(24, 1000);
                return pw.Expanded(
                  flex: flexVal,
                  child: pw.Container(
                    height: 7,
                    margin: pw.EdgeInsets.only(
                      left: entry.key == visible.length - 1 ? 0 : 2,
                    ),
                    decoration: pw.BoxDecoration(
                      color: _solidColor(item.colorValue),
                      borderRadius: pw.BorderRadius.circular(3.5),
                    ),
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  static pw.Widget _buildSectionTitle({
    required String title,
    required String badge,
  }) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          title,
          style: pw.TextStyle(
            fontSize: 10,
            fontWeight: pw.FontWeight.bold,
            color: _textPrimary,
          ),
        ),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 9, vertical: 2.5),
          decoration: pw.BoxDecoration(
            color: _surfaceHeader,
            borderRadius: pw.BorderRadius.circular(10),
          ),
          child: pw.Text(
            badge,
            style: pw.TextStyle(
              fontSize: 8.2,
              fontWeight: pw.FontWeight.bold,
              color: _textSecondary,
            ),
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildCategoryTableHeader(bool isArabic) {
    final endAlign = isArabic ? pw.TextAlign.left : pw.TextAlign.right;
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: pw.BoxDecoration(
        color: _surfaceHeader,
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Row(
        children: [
          pw.Expanded(
            flex: 42,
            child: pw.Text(
              isArabic ? 'الفئة' : 'Category',
              style: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: _textSecondary,
              ),
            ),
          ),
          pw.Expanded(
            flex: 32,
            child: pw.Text(
              isArabic ? 'النسبة' : 'Share',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: _textSecondary,
              ),
            ),
          ),
          pw.Expanded(
            flex: 26,
            child: pw.Text(
              isArabic ? 'المبلغ' : 'Amount',
              textAlign: endAlign,
              style: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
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
    bool isArabic, {
    required bool isZebra,
  }) {
    final solid = _solidColor(item.colorValue);
    final pastel = _blendWithWhite(item.colorValue, 0.14);
    final countText = isArabic
        ? _arCount(
            item.transactionCount,
            'معاملة واحدة',
            'معاملتان',
            'معاملات',
            'معاملة',
          )
        : '${item.transactionCount} txn${item.transactionCount == 1 ? '' : 's'}';

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 6.5),
      decoration: pw.BoxDecoration(
        color: isZebra ? _surfaceSubtle : _pageCard,
        border: pw.Border(
          bottom: pw.BorderSide(color: _borderLight, width: 0.6),
        ),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Expanded(
            flex: 42,
            child: pw.Row(
              children: [
                pw.Container(
                  width: 22,
                  height: 22,
                  decoration: pw.BoxDecoration(
                    color: pastel,
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Center(
                    child: pw.Container(
                      width: 7,
                      height: 7,
                      decoration: pw.BoxDecoration(
                        color: solid,
                        shape: pw.BoxShape.circle,
                      ),
                    ),
                  ),
                ),
                pw.SizedBox(width: 8),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        item.categoryName,
                        style: pw.TextStyle(
                          fontSize: 9.8,
                          fontWeight: pw.FontWeight.bold,
                          color: _textPrimary,
                        ),
                      ),
                      if (item.transactionCount > 0)
                        pw.Text(
                          countText,
                          style: pw.TextStyle(
                            fontSize: 7.5,
                            color: _textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          pw.Expanded(
            flex: 32,
            child: pw.Row(
              children: [
                pw.Expanded(
                  child: _buildProgressBar(
                    ratio: item.percentage / 100.0,
                    color: solid,
                    trackColor: _trackGray,
                    height: 5,
                  ),
                ),
                pw.SizedBox(width: 8),
                pw.Container(
                  width: 38,
                  alignment: pw.Alignment.center,
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  decoration: pw.BoxDecoration(
                    color: pastel,
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: _ltrText(
                    '${item.percentage.toStringAsFixed(1)}%',
                    pw.TextStyle(
                      fontSize: 8.3,
                      fontWeight: pw.FontWeight.bold,
                      color: solid,
                    ),
                  ),
                ),
              ],
            ),
          ),
          pw.Expanded(
            flex: 26,
            child: pw.Align(
              alignment: isArabic
                  ? pw.Alignment.centerLeft
                  : pw.Alignment.centerRight,
              child: _currencyWidget(
                item.totalAmount,
                currencySymbol,
                pw.TextStyle(
                  fontSize: 9.8,
                  fontWeight: pw.FontWeight.bold,
                  color: _textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildMonthTotalFooter({
    required double totalExpense,
    required int expenseCount,
    required bool hasCategories,
    required String currencySymbol,
    required bool isArabic,
  }) {
    final countStr = isArabic
        ? _arCount(expenseCount, 'عملية واحدة', 'عمليتان', 'عمليات', 'عملية')
        : '$expenseCount expense${expenseCount == 1 ? '' : 's'}';

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: pw.BoxDecoration(
        color: _brandSoft,
        borderRadius: pw.BorderRadius.circular(11),
        border: pw.Border.all(color: _brandBorder, width: 1),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Row(
            children: [
              pw.Text(
                isArabic ? 'إجمالي المصروفات' : 'Total Expenses',
                style: pw.TextStyle(
                  fontSize: 10.5,
                  fontWeight: pw.FontWeight.bold,
                  color: _brandDeep,
                ),
              ),
              pw.SizedBox(width: 8),
              pw.Text(
                '($countStr)',
                style: pw.TextStyle(fontSize: 8.8, color: _textSecondary),
              ),
            ],
          ),
          pw.Row(
            children: [
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 7,
                  vertical: 2,
                ),
                decoration: pw.BoxDecoration(
                  color: _pageCard,
                  borderRadius: pw.BorderRadius.circular(6),
                ),
                child: _ltrText(
                  hasCategories ? '100%' : '0%',
                  pw.TextStyle(
                    fontSize: 8.8,
                    fontWeight: pw.FontWeight.bold,
                    color: _brandBlue,
                  ),
                ),
              ),
              pw.SizedBox(width: 12),
              _currencyWidget(
                totalExpense,
                currencySymbol,
                pw.TextStyle(
                  fontSize: 11.5,
                  fontWeight: pw.FontWeight.bold,
                  color: _brandDeep,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildAllMonthsTableHeader(bool isArabic) {
    final endAlign = isArabic ? pw.TextAlign.left : pw.TextAlign.right;
    return pw.Container(
      decoration: pw.BoxDecoration(
        color: _surfaceHeader,
        borderRadius: pw.BorderRadius.circular(8),
      ),
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      child: pw.Row(
        children: [
          pw.Expanded(
            flex: 25,
            child: pw.Text(
              isArabic ? 'الشهر' : 'Month',
              style: pw.TextStyle(
                fontSize: 9,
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
                fontSize: 9,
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
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: _textSecondary,
              ),
            ),
          ),
          pw.Expanded(
            flex: 25,
            child: pw.Text(
              isArabic ? 'المتبقي' : 'Remaining',
              textAlign: endAlign,
              style: pw.TextStyle(
                fontSize: 9,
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
    required bool isZebra,
  }) {
    final remColor = monthData.remaining < -0.004
        ? _expenseRed
        : monthData.remaining > 0.004
        ? _incomeGreen
        : _textPrimary;

    return pw.Container(
      decoration: pw.BoxDecoration(
        color: isZebra ? _surfaceSubtle : _pageCard,
        border: pw.Border(
          bottom: pw.BorderSide(color: _borderLight, width: 0.6),
        ),
      ),
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: pw.Row(
        children: [
          pw.Expanded(
            flex: 25,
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
            child: pw.Center(
              child: _currencyWidget(
                monthData.totalIncome,
                currencySymbol,
                pw.TextStyle(
                  fontSize: 9.2,
                  fontWeight: pw.FontWeight.bold,
                  color: _incomeGreen,
                ),
              ),
            ),
          ),
          pw.Expanded(
            flex: 25,
            child: pw.Center(
              child: _currencyWidget(
                monthData.totalExpense,
                currencySymbol,
                pw.TextStyle(
                  fontSize: 9.2,
                  fontWeight: pw.FontWeight.bold,
                  color: _textPrimary,
                ),
              ),
            ),
          ),
          pw.Expanded(
            flex: 25,
            child: pw.Align(
              alignment: isArabic
                  ? pw.Alignment.centerLeft
                  : pw.Alignment.centerRight,
              child: _currencyWidget(
                monthData.remaining,
                currencySymbol,
                pw.TextStyle(
                  fontSize: 9.2,
                  fontWeight: pw.FontWeight.bold,
                  color: remColor,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildAllMonthsGrandTotalRow({
    required double totalIncome,
    required double totalExpense,
    required double totalRemaining,
    required String currencySymbol,
    required bool isArabic,
  }) {
    final remColor = totalRemaining < -0.004
        ? _expenseRed
        : totalRemaining > 0.004
        ? _incomeGreen
        : _brandDeep;

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: pw.BoxDecoration(
        color: _brandSoft,
        borderRadius: pw.BorderRadius.circular(11),
        border: pw.Border.all(color: _brandBorder, width: 1),
      ),
      child: pw.Row(
        children: [
          pw.Expanded(
            flex: 25,
            child: pw.Text(
              isArabic ? 'الإجمالي الكلي' : 'Grand Total',
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
                color: _brandDeep,
              ),
            ),
          ),
          pw.Expanded(
            flex: 25,
            child: pw.Center(
              child: _currencyWidget(
                totalIncome,
                currencySymbol,
                pw.TextStyle(
                  fontSize: 9.5,
                  fontWeight: pw.FontWeight.bold,
                  color: _incomeGreen,
                ),
              ),
            ),
          ),
          pw.Expanded(
            flex: 25,
            child: pw.Center(
              child: _currencyWidget(
                totalExpense,
                currencySymbol,
                pw.TextStyle(
                  fontSize: 9.5,
                  fontWeight: pw.FontWeight.bold,
                  color: _brandDeep,
                ),
              ),
            ),
          ),
          pw.Expanded(
            flex: 25,
            child: pw.Align(
              alignment: isArabic
                  ? pw.Alignment.centerLeft
                  : pw.Alignment.centerRight,
              child: _currencyWidget(
                totalRemaining,
                currencySymbol,
                pw.TextStyle(
                  fontSize: 9.5,
                  fontWeight: pw.FontWeight.bold,
                  color: remColor,
                ),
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
    final rawFilled = (clamped * 1000).round();
    // Ensure small non-zero bars are wide enough to avoid PDF arc artifacting
    final filled = rawFilled == 0 ? 0 : rawFilled.clamp(35, 1000);
    final remaining = 1000 - filled;

    return pw.Container(
      height: height,
      decoration: pw.BoxDecoration(
        color: trackColor,
        borderRadius: pw.BorderRadius.circular(2),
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
                  borderRadius: pw.BorderRadius.circular(2),
                ),
              ),
            ),
          if (remaining > 0) pw.Expanded(flex: remaining, child: pw.SizedBox()),
        ],
      ),
    );
  }

  static pw.Widget _buildEmptyState(String message) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      decoration: pw.BoxDecoration(
        color: _surfaceSubtle,
        border: pw.Border(
          bottom: pw.BorderSide(color: _borderLight, width: 0.7),
        ),
      ),
      child: pw.Center(
        child: pw.Text(
          message,
          style: pw.TextStyle(fontSize: 10, color: _textSecondary),
        ),
      ),
    );
  }

  static pw.Widget _buildFooter(pw.Context context, bool isArabic) {
    return pw.Column(
      children: [
        pw.Container(height: 0.7, color: _borderLight),
        pw.SizedBox(height: 5),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              isArabic
                  ? 'تم الإنشاء تلقائياً عبر تطبيق Nabih Wallet'
                  : 'Generated automatically by Nabih Wallet',
              style: pw.TextStyle(fontSize: 8.3, color: _textSecondary),
            ),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 2,
              ),
              decoration: pw.BoxDecoration(
                color: _surfaceHeader,
                borderRadius: pw.BorderRadius.circular(8),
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
    if (!Platform.isAndroid && !Platform.isIOS) {
      final file = File(outputPath);
      if (!await file.exists() || await file.length() == 0) {
        await file.writeAsBytes(bytes, flush: true);
      }
    }
    return true;
  }
}
