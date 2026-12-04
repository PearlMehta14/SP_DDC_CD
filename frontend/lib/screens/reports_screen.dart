import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:excel/excel.dart' hide Border;
import 'package:excel/excel.dart' as ex;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../services/api_service.dart';
import '../services/product_order_service.dart';
import 'stock_screen.dart';
import '../utils/date_formatter.dart';
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  static String formatKarat(int? karat, int? cent) {
    if (karat == null || cent == null) return '-';
    return '$karat.${cent.toString().padLeft(2, '0')} KT';
  }

  static double? parseKarat(dynamic karat, dynamic cent) {
    final k = karat is int ? karat : int.tryParse(karat?.toString() ?? '');
    final c = cent is int ? cent : int.tryParse(cent?.toString() ?? '');
    if (k == null || c == null) return null;
    return k.toDouble() + c.toDouble() / 100.0;
  }

  static double? computeRejectionTotalPrize(Map<dynamic, dynamic> r) {
    final soldWeight = parseKarat(r['sold_karat'], r['sold_cent']);
    final soldPrice = double.tryParse(r['sold_price']?.toString() ?? '');
    if (soldWeight != null && soldPrice != null) {
      return soldWeight * soldPrice;
    }
    final existing = r['total_price'];
    if (existing != null && existing.toString().trim().isNotEmpty) {
      return double.tryParse(existing.toString());
    }
    return null;
  }

  static pw.Document buildReportPdf({
    required String reportType,
    required String selectedCategory,
    required String selectedStockType,
    required String selectedProduct,
    required List<dynamic> records,
    required Map<String, dynamic>? summary,
    pw.MemoryImage? logoImage,
    DateTime? generationTime,
  }) {
    String asciiOnly(String input) {
      return input.replaceAll(RegExp(r'[^\x00-\x7F]'), '');
    }

    final pdf = pw.Document();
    final reportTitle = reportType == 'STOCK' ? 'STOCK REPORT' : 'REJECTION REPORT';
    final generatedDateTime = AppDateFormatter.formatDateTime(generationTime ?? DateTime.now());

    final tableHeaders = reportType == 'STOCK'
        ? ['CATEGORY', 'TYPE', 'PRODUCT TAG', 'KARAT', 'PRICE/KT', 'FINAL TOTAL']
        : ['CATEGORY', 'TYPE', 'PRODUCT TAG', 'SOLD', 'SOLD PRICE', 'TOTAL PRIZE', 'BUYER', 'DATE'];

    final tableData = records.map((r) {
      if (reportType == 'STOCK') {
        return [
          asciiOnly(r['stock_category']?.toString() ?? ''),
          asciiOnly(r['stock_type']?.toString() ?? ''),
          asciiOnly(r['product_tag']?.toString() ?? ''),
          asciiOnly(formatKarat(r['karat'] as int?, r['cent'] as int?)),
          asciiOnly(r['current_price_per_karat']?.toString() ?? ''),
          asciiOnly(r['base_total_amount']?.toString() ?? ''),
        ];
      } else {
        final dateStr = r['rejection_date'] != null ? AppDateFormatter.formatDateOnly(r['rejection_date']) : '';
        final totalPrize = computeRejectionTotalPrize(r as Map<dynamic, dynamic>);
        return [
          asciiOnly(r['stock_category']?.toString() ?? ''),
          asciiOnly(r['stock_type']?.toString() ?? ''),
          asciiOnly(r['product_tag']?.toString() ?? ''),
          asciiOnly(formatKarat(r['sold_karat'] as int?, r['sold_cent'] as int?)),
          asciiOnly(r['sold_price']?.toString() ?? ''),
          asciiOnly(totalPrize != null ? totalPrize.toStringAsFixed(2) : ''),
          asciiOnly(r['buyer']?.toString() ?? ''),
          asciiOnly(dateStr),
        ];
      }
    }).toList();

    final isStock = reportType == 'STOCK';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        footer: (pw.Context context) {
          return pw.Container(
            alignment: pw.Alignment.centerRight,
            margin: const pw.EdgeInsets.only(top: 6),
            child: pw.Text(
              'Page ${context.pageNumber} of ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
            ),
          );
        },
        build: (pw.Context context) {
          return [
            // Company Header — first page only
            pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 6),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              'DDC DIAMONDS   |   CD STAR   |   SP IMPEX',
                              style: pw.TextStyle(
                                fontSize: 13,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfColors.black,
                              ),
                            ),
                            pw.SizedBox(height: 3),
                            pw.Text(
                              reportTitle,
                              style: pw.TextStyle(
                                fontSize: 11,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfColors.black,
                              ),
                            ),
                            pw.SizedBox(height: 3),
                            pw.Text(
                              asciiOnly('Filters: Category: $selectedCategory | Type: ${selectedCategory == 'EXTRA' ? 'N/A' : selectedStockType} | Product: $selectedProduct'),
                              style: const pw.TextStyle(fontSize: 8, color: PdfColors.black),
                            ),
                            pw.SizedBox(height: 2),
                            pw.Text(
                              'Generated: $generatedDateTime',
                              style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
                            ),
                          ],
                        ),
                      ),
                      if (logoImage != null)
                        pw.Container(
                          height: 36,
                          width: 70,
                          alignment: pw.Alignment.topRight,
                          child: pw.Image(logoImage, fit: pw.BoxFit.contain),
                        ),
                    ],
                  ),
                  pw.SizedBox(height: 5),
                  pw.Divider(thickness: 0.5, color: PdfColors.grey500),
                ],
              ),
            ),

            // Compact records table
            pw.TableHelper.fromTextArray(
              headers: tableHeaders,
              data: tableData,
              columnWidths: isStock
                  ? const {
                      0: pw.FlexColumnWidth(1.2),
                      1: pw.FlexColumnWidth(0.8),
                      2: pw.FlexColumnWidth(1.8),
                      3: pw.FlexColumnWidth(1.2),
                      4: pw.FlexColumnWidth(1.3),
                      5: pw.FlexColumnWidth(1.5),
                    }
                  : const {
                      0: pw.FlexColumnWidth(1.0),
                      1: pw.FlexColumnWidth(0.6),
                      2: pw.FlexColumnWidth(1.4),
                      3: pw.FlexColumnWidth(1.1),
                      4: pw.FlexColumnWidth(1.1),
                      5: pw.FlexColumnWidth(1.1),
                      6: pw.FlexColumnWidth(1.4),
                      7: pw.FlexColumnWidth(1.1),
                    },
              cellAlignments: isStock
                  ? const {
                      0: pw.Alignment.centerLeft,
                      1: pw.Alignment.center,
                      2: pw.Alignment.centerLeft,
                      3: pw.Alignment.centerRight,
                      4: pw.Alignment.centerRight,
                      5: pw.Alignment.centerRight,
                    }
                  : const {
                      0: pw.Alignment.centerLeft,
                      1: pw.Alignment.center,
                      2: pw.Alignment.centerLeft,
                      3: pw.Alignment.centerRight,
                      4: pw.Alignment.centerRight,
                      5: pw.Alignment.centerRight,
                      6: pw.Alignment.centerLeft,
                      7: pw.Alignment.center,
                    },
              headerAlignments: isStock
                  ? const {
                      0: pw.Alignment.centerLeft,
                      1: pw.Alignment.center,
                      2: pw.Alignment.centerLeft,
                      3: pw.Alignment.centerRight,
                      4: pw.Alignment.centerRight,
                      5: pw.Alignment.centerRight,
                    }
                  : const {
                      0: pw.Alignment.centerLeft,
                      1: pw.Alignment.center,
                      2: pw.Alignment.centerLeft,
                      3: pw.Alignment.centerRight,
                      4: pw.Alignment.centerRight,
                      5: pw.Alignment.centerRight,
                      6: pw.Alignment.centerLeft,
                      7: pw.Alignment.center,
                    },
              border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8, color: PdfColors.black),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
              headerPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3.5),
              cellStyle: const pw.TextStyle(fontSize: 7.5, color: PdfColors.black),
              cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            ),

            // Compact Report Totals section immediately following table
            if (summary != null) ...[
              pw.SizedBox(height: 6),
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey100,
                  border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('REPORT TOTALS', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8, color: PdfColors.black)),
                    pw.Text('Records: ${summary['total_records'] ?? 0}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8, color: PdfColors.black)),
                    if (isStock) ...[
                      pw.Text('Total Karat: ${summary['total_karat'] ?? 0} KT', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8, color: PdfColors.black)),
                      pw.Text(asciiOnly('Total Value: Rs ${summary['total_value'] ?? 0}'), style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8, color: PdfColors.black)),
                    ] else ...[
                      pw.Text('Total Sold: ${summary['total_sold_karat'] ?? 0} KT', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8, color: PdfColors.black)),
                      pw.Text(asciiOnly('Total Sold Value: Rs ${summary['total_sold_value'] ?? 0}'), style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8, color: PdfColors.black)),
                    ],
                  ],
                ),
              ),
            ],
          ];
        },
      ),
    );

    return pdf;
  }

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> with AutomaticKeepAliveClientMixin {
  String _reportType = 'STOCK'; // STOCK or REJECTION
  String _selectedCategory = 'ALL';
  String _selectedStockType = 'ALL';
  String _selectedProduct = 'ALL';
  
  bool _isLoading = false;
  bool _hasLoadedOnce = false;
  String? _error;
  
  Map<String, dynamic>? _summary;
  List<dynamic> _records = [];
  
  final List<String> _products = ['ALL', 'Hava VVS', 'Air VVS', 'Orn VVS', 'Coll VVS', 'Q1', 'Q2', 'Q3'];
  final List<String> _categories = ['ALL', 'NEW', 'OLD', 'EXTRA'];
  final List<String> _stockTypes = ['ALL', '-2', '+2'];

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadReports();
    apiService.stockRefreshTrigger.addListener(_onRefreshTrigger);
  }

  void _onRefreshTrigger() {
    if (mounted) {
      _loadReports(silent: true);
    }
  }

  @override
  void dispose() {
    apiService.stockRefreshTrigger.removeListener(_onRefreshTrigger);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Auto-refresh silently every time the tab becomes active after the first load.
    // This ensures newly added/updated stocks always appear without a full spinner.
    if (_hasLoadedOnce) {
      _loadReports(silent: true);
    }
  }
  
  Future<void> _loadReports({bool silent = false}) async {
    final showFullLoading = !silent && _records.isEmpty && _summary == null;
    if (showFullLoading) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    _hasLoadedOnce = true;

    try {
      final response = _reportType == 'STOCK' 
          ? await apiService.getStockReport(
              stockCategory: _selectedCategory,
              stockType: _selectedStockType,
              productTag: _selectedProduct,
            )
          : await apiService.getRejectionReport(
              stockCategory: _selectedCategory,
              stockType: _selectedStockType,
              productTag: _selectedProduct,
            );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (mounted) {
          setState(() {
            _summary = data['summary'];
            List<dynamic> fetchedRecords = data['records'];
            
            // Sort by default stock sequence
            fetchedRecords.sort((a, b) {
              final catA = a['stock_category']?.toString();
              final catB = b['stock_category']?.toString();
              
              int catOrder(String? c) => c == 'NEW' ? 0 : (c == 'OLD' ? 1 : (c == 'EXTRA' ? 2 : 3));
              final catCmp = catOrder(catA).compareTo(catOrder(catB));
              if (catCmp != 0) return catCmp;
              
              final typeA = a['stock_type']?.toString();
              final typeB = b['stock_type']?.toString();
              int typeOrder(String? t) => t == '-2' ? 0 : (t == '+2' ? 1 : 2);
              final typeCmp = typeOrder(typeA).compareTo(typeOrder(typeB));
              if (typeCmp != 0) return typeCmp;
              
                int tagOrder(String? cat, String? type, String? tag) {
                  if (tag == null) return 999;
                  if (cat == 'NEW') {
                    if (type == '-2') return productOrderService.minus2Products.indexOf(tag) != -1 ? productOrderService.minus2Products.indexOf(tag) : 999;
                    if (type == '+2') return productOrderService.plus2Products.indexOf(tag) != -1 ? productOrderService.plus2Products.indexOf(tag) : 999;
                  } else if (cat == 'OLD') {
                    if (type == '-2') return productOrderService.oldMinus2Products.indexOf(tag) != -1 ? productOrderService.oldMinus2Products.indexOf(tag) : 999;
                    if (type == '+2') return productOrderService.oldPlus2Products.indexOf(tag) != -1 ? productOrderService.oldPlus2Products.indexOf(tag) : 999;
                  } else if (cat == 'EXTRA') {
                    return productOrderService.extraProducts.indexOf(tag) != -1 ? productOrderService.extraProducts.indexOf(tag) : 999;
                  }
                  return 999;
                }
              
              final tagA = a['product_tag']?.toString();
              final tagB = b['product_tag']?.toString();
              
              final tagIdxA = tagOrder(catA, typeA, tagA);
              final tagIdxB = tagOrder(catB, typeB, tagB);
              
              if (tagIdxA != tagIdxB) return tagIdxA.compareTo(tagIdxB);
              
              return (tagA ?? '').compareTo(tagB ?? '');
            });
            
            _records = fetchedRecords;
            _isLoading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _error = jsonDecode(response.body)['detail'] ?? 'Failed to load reports';
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  String _formatKarat(int? karat, int? cent) => ReportsScreen.formatKarat(karat, cent);
  
  double? _parseKarat(dynamic k, dynamic c) => ReportsScreen.parseKarat(k, c);
  
  String _getFileName(String ext) {
    final prefix = _reportType == 'STOCK' ? 'DDC_Stock_Report' : 'DDC_Rejection_Report';
    final timestamp = DateFormat('yyyy-MM-dd_HH-mm').format(AppDateFormatter.nowIST());
    return '${prefix}_$timestamp.$ext';
  }

  Future<void> _exportToExcel() async {
    if (_records.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("No records to export.")));
      return;
    }
    
    try {
      final excel = Excel.createExcel();
      final sheet = excel['Report'];
      excel.setDefaultSheet('Report');
      
      final headerStyle = CellStyle(
        bold: true,
        backgroundColorHex: ex.ExcelColor.fromHexString('#C5A059'),
        fontColorHex: ex.ExcelColor.fromHexString('#FFFFFF'),
      );
      
      final numberFormat = NumFormat.custom(formatCode: '0.00');
      final karatStyle = CellStyle(numberFormat: numberFormat);
      
      // STOCK report: 6 columns
      // REJECTION report: 8 columns
      final List<String> headers = _reportType == 'STOCK' 
          ? ['CATEGORY', 'TYPE', 'PRODUCT TAG', 'KARAT', 'PRICE/KT', 'FINAL TOTAL']
          : ['CATEGORY', 'TYPE', 'PRODUCT TAG', 'SOLD', 'SOLD PRICE', 'TOTAL PRIZE', 'BUYER', 'DATE'];
          
      sheet.appendRow(headers.map((e) => TextCellValue(e)).toList());
      
      for (int i = 0; i < headers.length; i++) {
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0)).cellStyle = headerStyle;
      }
      
      // Running totals for STOCK and REJECTION report total rows
      double totalKarat = 0;
      double totalPrice = 0;
      double totalFinal = 0;
      double totalSoldKarat = 0;
      double totalRejectionPrize = 0;

      for (int rowIndex = 0; rowIndex < _records.length; rowIndex++) {
        final r = _records[rowIndex];
        final actualRow = rowIndex + 1;
        
        if (_reportType == 'STOCK') {
          sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: actualRow)).value = TextCellValue(r['stock_category'] ?? '');
          
          final typeStr = r['stock_type'];
          if (typeStr == '-2') {
            sheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: actualRow)).value = IntCellValue(-2);
          } else if (typeStr == '+2') {
            sheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: actualRow)).value = IntCellValue(2);
          } else {
            sheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: actualRow)).value = TextCellValue(typeStr ?? '');
          }
          
          sheet.cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: actualRow)).value = TextCellValue(r['product_tag']);
          
          // col 3: KARAT
          final karatVal = _parseKarat(r['karat'], r['cent']);
          final cellKarat = sheet.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: actualRow));
          if (karatVal != null) {
            cellKarat.value = DoubleCellValue(karatVal);
            cellKarat.cellStyle = karatStyle;
            totalKarat += karatVal;
          }
          
          // col 4: PRICE/KT
          final priceStr = r['current_price_per_karat'];
          if (priceStr != null) {
            final pv = double.tryParse(priceStr.toString()) ?? 0.0;
            sheet.cell(CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: actualRow)).value = DoubleCellValue(pv);
            totalPrice += pv;
          }
          
          // col 5: FINAL TOTAL
          final totalStr = r['base_total_amount'];
          if (totalStr != null) {
            final tv = double.tryParse(totalStr.toString()) ?? 0.0;
            sheet.cell(CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: actualRow)).value = DoubleCellValue(tv);
            totalFinal += tv;
          }
          
        } else {
          // REJECTION REPORT
          sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: actualRow)).value = TextCellValue(r['stock_category'] ?? '');
          
          final typeStr = r['stock_type'];
          if (typeStr == '-2') {
            sheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: actualRow)).value = IntCellValue(-2);
          } else if (typeStr == '+2') {
            sheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: actualRow)).value = IntCellValue(2);
          } else {
            sheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: actualRow)).value = TextCellValue(typeStr ?? '');
          }
          
          sheet.cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: actualRow)).value = TextCellValue(r['product_tag']);
          
          final soldVal = _parseKarat(r['sold_karat'], r['sold_cent']);
          final cellSold = sheet.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: actualRow));
          if (soldVal != null) {
            cellSold.value = DoubleCellValue(soldVal);
            cellSold.cellStyle = karatStyle;
            totalSoldKarat += soldVal;
          }
          
          final soldPrice = r['sold_price'];
          if (soldPrice != null) {
            sheet.cell(CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: actualRow)).value = DoubleCellValue(double.tryParse(soldPrice.toString()) ?? 0.0);
          }
          
          final totalPrizeVal = ReportsScreen.computeRejectionTotalPrize(r as Map<dynamic, dynamic>);
          final cellTotalPrize = sheet.cell(CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: actualRow));
          if (totalPrizeVal != null) {
            cellTotalPrize.value = DoubleCellValue(totalPrizeVal);
            cellTotalPrize.cellStyle = karatStyle;
            totalRejectionPrize += totalPrizeVal;
          }
          
          sheet.cell(CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: actualRow)).value = TextCellValue(r['buyer'] ?? '');
          
          final dateStr = r['rejection_date'];
          if (dateStr != null) {
             sheet.cell(CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: actualRow)).value = TextCellValue(AppDateFormatter.formatDateOnly(dateStr));
          }
        }
      }

      // --- TOTAL ROW ---
      final totalRowStyle = CellStyle(
        bold: true,
        backgroundColorHex: ex.ExcelColor.fromHexString('#F5ECD0'),
      );
      final totalRowNumberStyle = CellStyle(
        bold: true,
        backgroundColorHex: ex.ExcelColor.fromHexString('#F5ECD0'),
        numberFormat: numberFormat,
      );
      final totalRow = _records.length + 1;
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: totalRow)).value = TextCellValue('TOTAL');
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: totalRow)).cellStyle = totalRowStyle;
      if (_reportType == 'STOCK') {
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: totalRow)).value = DoubleCellValue(totalKarat);
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: totalRow)).cellStyle = totalRowStyle;
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: totalRow)).value = DoubleCellValue(totalPrice);
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: totalRow)).cellStyle = totalRowStyle;
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: totalRow)).value = DoubleCellValue(totalFinal);
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: totalRow)).cellStyle = totalRowStyle;
      } else {
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: totalRow)).value = DoubleCellValue(totalSoldKarat);
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: totalRow)).cellStyle = totalRowNumberStyle;
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: totalRow)).value = DoubleCellValue(totalRejectionPrize);
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: totalRow)).cellStyle = totalRowNumberStyle;
      }
      
      final bytes = excel.encode();
      if (bytes != null) {
        final dir = await getTemporaryDirectory();
        final file = File('${dir.path}/${_getFileName('xlsx')}');
        await file.writeAsBytes(bytes);
        
        // ignore: deprecated_member_use
        await Share.shareXFiles([XFile(file.path, mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet')]);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Excel export failed: $e")));
      }
    }
  }

  Future<void> _exportToPDF() async {
    if (_records.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("No records to export.")));
      return;
    }
    
    try {
      // Load logo
      pw.MemoryImage? logoImage;
      try {
        final ByteData bytes = await rootBundle.load('assets/images/logo_bgremoved.png');
        logoImage = pw.MemoryImage(bytes.buffer.asUint8List());
      } catch (e) {
        debugPrint("Could not load logo: $e");
      }
      
      final pdf = ReportsScreen.buildReportPdf(
        reportType: _reportType,
        selectedCategory: _selectedCategory,
        selectedStockType: _selectedStockType,
        selectedProduct: _selectedProduct,
        records: _records,
        summary: _summary,
        logoImage: logoImage,
      );

      final bytes = await pdf.save();
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/${_getFileName('pdf')}');
      await file.writeAsBytes(bytes);
      // ignore: deprecated_member_use
      await Share.shareXFiles([XFile(file.path, mimeType: 'application/pdf')]);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("PDF export failed: $e")));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAF8),
      appBar: AppBar(
        title: const Text('REPORTS', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.5)),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF1A1A1A),
        elevation: 0,
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Color(0xFFC5A059)),
            onPressed: () => _loadReports(),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(color: const Color(0xFFE5E5E5), height: 1.0),
        ),
      ),
      body: Column(
        children: [
          // Toggle Report Type
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () {
                      if (_reportType != 'STOCK') {
                        setState(() => _reportType = 'STOCK');
                        _loadReports();
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: _reportType == 'STOCK' ? const Color(0xFF1A1A1A) : Colors.grey.shade200,
                        borderRadius: const BorderRadius.horizontal(left: Radius.circular(8)),
                      ),
                      alignment: Alignment.center,
                      child: Text('STOCK REPORT', style: TextStyle(fontWeight: FontWeight.bold, color: _reportType == 'STOCK' ? Colors.white : Colors.black54)),
                    ),
                  ),
                ),
                Expanded(
                  child: InkWell(
                    onTap: () {
                      if (_reportType != 'REJECTION') {
                        setState(() => _reportType = 'REJECTION');
                        _loadReports();
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: _reportType == 'REJECTION' ? const Color(0xFF1A1A1A) : Colors.grey.shade200,
                        borderRadius: const BorderRadius.horizontal(right: Radius.circular(8)),
                      ),
                      alignment: Alignment.center,
                      child: Text('REJECTION REPORT', style: TextStyle(fontWeight: FontWeight.bold, color: _reportType == 'REJECTION' ? Colors.white : Colors.black54)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          
          // Filters
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: Colors.white,
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    decoration: InputDecoration(isDense: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)), contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12), labelText: 'Category', labelStyle: const TextStyle(fontSize: 12)),
                    value: _selectedCategory,
                    items: _categories.map((e) => DropdownMenuItem(value: e, child: Text(e, style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis))).toList(),
                    onChanged: (v) { 
                      setState(() {
                        _selectedCategory = v!;
                      });
                      _loadReports();
                    },
                  )
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    decoration: InputDecoration(isDense: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)), contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12), labelText: 'Type', labelStyle: const TextStyle(fontSize: 12)),
                    value: _selectedCategory == 'EXTRA' ? 'ALL' : _selectedStockType,
                    items: _stockTypes.map((e) => DropdownMenuItem(value: e, child: Text(e, style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis))).toList(),
                    onChanged: _selectedCategory == 'EXTRA' ? null : (v) { 
                      setState(() => _selectedStockType = v!); 
                      _loadReports(); 
                    },
                  )
                ),
              ],
            ),
          ),
          
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      _selectedCategory = 'ALL';
                      _selectedStockType = 'ALL';
                      _selectedProduct = 'ALL';
                    });
                    _loadReports();
                  },
                  icon: const Icon(Icons.refresh, size: 16, color: Colors.grey),
                  label: const Text('RESET FILTERS', style: TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.bold)),
                ),
                Row(
                  children: [
                    ElevatedButton.icon(
                      onPressed: _records.isEmpty ? null : _exportToPDF,
                      icon: const Icon(Icons.picture_as_pdf, size: 14),
                      label: const Text('PDF', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red.shade600, 
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: _records.isEmpty ? null : _exportToExcel,
                      icon: const Icon(Icons.table_chart, size: 14),
                      label: const Text('EXCEL', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade600, 
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                      ),
                    ),
                  ],
                )
              ],
            ),
          ),
          
          // Summary KPIs
          if (_summary != null)
            Container(
              color: Colors.white,
              width: double.infinity,
              padding: const EdgeInsets.only(left: 16, right: 16, bottom: 16),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF9F9F9),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE5E5E5))
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildSummaryItem('TOTAL RECORDS', _summary!['total_records'].toString()),
                    if (_reportType == 'STOCK') ...[
                      _buildSummaryItem('TOTAL KARAT', '${_summary!['total_karat']} KT'),
                      _buildSummaryItem('TOTAL VALUE', 'Rs ${_summary!['total_value']}'),
                    ] else ...[
                      _buildSummaryItem('TOTAL SOLD', '${_summary!['total_sold_karat']} KT'),
                      _buildSummaryItem('TOTAL SOLD VALUE', 'Rs ${_summary!['total_sold_value']}'),
                    ]
                  ],
                ),
              ),
            ),
            
          // Table
          Expanded(
            child: _isLoading
              ? const Center(child: CircularProgressIndicator(color: Color(0xFFC5A059)))
              : _error != null
                ? Center(child: Text(_error!, style: const TextStyle(color: Colors.red)))
                : _records.isEmpty
                  ? Center(child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.insert_chart_outlined, size: 48, color: Colors.grey.shade300),
                        const SizedBox(height: 16),
                        Text('No records found.', style: TextStyle(color: Colors.grey.shade500, fontWeight: FontWeight.bold)),
                      ],
                    ))
                  : Container(
                      width: double.infinity,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        border: Border(top: BorderSide(color: Color(0xFFE5E5E5)))
                      ),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.vertical,
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            return SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(minWidth: constraints.maxWidth),
                                child: DataTable(
                            headingRowColor: WidgetStateProperty.all(const Color(0xFFF5F5F5)),
                            headingTextStyle: const TextStyle(color: Color(0xFF1A1A1A), fontWeight: FontWeight.bold, fontSize: 11, letterSpacing: 0.5),
                            dataTextStyle: const TextStyle(fontSize: 12, color: Colors.black87),
                            columnSpacing: 24,
                            horizontalMargin: 16,
                            columns: _reportType == 'STOCK'
                                ? const [
                                    DataColumn(label: Text('CATEGORY')),
                                    DataColumn(label: Text('TYPE')),
                                    DataColumn(label: Text('PRODUCT TAG')),
                                    DataColumn(label: Text('KARAT')),
                                    DataColumn(label: Text('PRICE/KT')),
                                    DataColumn(label: Text('FINAL TOTAL')),
                                  ]
                                : const [
                                    DataColumn(label: Text('CATEGORY')),
                                    DataColumn(label: Text('TYPE')),
                                    DataColumn(label: Text('PRODUCT TAG')),
                                    DataColumn(label: Text('SOLD KT')),
                                    DataColumn(label: Text('SOLD PRICE')),
                                    DataColumn(label: Text('TOTAL PRIZE')),
                                    DataColumn(label: Text('BUYER')),
                                    DataColumn(label: Text('DATE')),
                                  ],
                            rows: [
                              ..._records.map((r) {
                                if (_reportType == 'STOCK') {
                                  return DataRow(
                                    cells: [
                                      DataCell(Text(r['stock_category'] ?? '')),
                                      DataCell(Text(r['stock_type'] ?? '')),
                                      DataCell(Text(r['product_tag'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold))),
                                      DataCell(Text(_formatKarat(r['karat'], r['cent']))),
                                      DataCell(Text(r['current_price_per_karat'] ?? '')),
                                      DataCell(Text(r['base_total_amount'] ?? '')),
                                    ]
                                  );
                                } else {
                                  final dateStr = r['rejection_date'] != null ? AppDateFormatter.formatDateOnly(r['rejection_date']) : '';
                                  final totalPrizeVal = ReportsScreen.computeRejectionTotalPrize(r as Map<dynamic, dynamic>);
                                  return DataRow(
                                    cells: [
                                      DataCell(Text(r['stock_category'] ?? '')),
                                      DataCell(Text(r['stock_type'] ?? '')),
                                      DataCell(Text(r['product_tag'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold))),
                                      DataCell(Text(_formatKarat(r['sold_karat'], r['sold_cent']))),
                                      DataCell(Text(r['sold_price'] ?? '')),
                                      DataCell(Text(totalPrizeVal != null ? totalPrizeVal.toStringAsFixed(2) : '')),
                                      DataCell(Text(r['buyer'] ?? '')),
                                      DataCell(Text(dateStr, style: const TextStyle(color: Colors.grey))),
                                    ]
                                  );
                                }
                              }),
                              if (_reportType != 'STOCK' && _records.isNotEmpty)
                                _buildRejectionTotalDataRow(),
                            ],
                            ),
                          ),
                        );
                      }
                    ),
                  ),
                ),
      )
        ],
      ),
    );
  }
  
  DataRow _buildRejectionTotalDataRow() {
    double totalSoldKt = 0;
    double totalPrize = 0;
    for (final r in _records) {
      final soldKt = _parseKarat(r['sold_karat'], r['sold_cent']);
      if (soldKt != null) totalSoldKt += soldKt;
      final prize = ReportsScreen.computeRejectionTotalPrize(r as Map<dynamic, dynamic>);
      if (prize != null) totalPrize += prize;
    }
    return DataRow(
      color: WidgetStateProperty.all(const Color(0xFFF9F9F9)),
      cells: [
        const DataCell(Text('TOTAL', style: TextStyle(fontWeight: FontWeight.bold))),
        const DataCell(Text('')),
        const DataCell(Text('')),
        DataCell(Text('${totalSoldKt.toStringAsFixed(2)} KT', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFC5A059)))),
        const DataCell(Text('')),
        DataCell(Text(totalPrize.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFC5A059)))),
        const DataCell(Text('')),
        const DataCell(Text('')),
      ],
    );
  }

  Widget _buildSummaryItem(String label, String value) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 0.5)),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFFC5A059))),
      ],
    );
  }
}
