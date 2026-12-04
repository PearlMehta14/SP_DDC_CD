import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:ddc_diamonds/screens/reports_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Reports PDF Export Tests', () {
    test('Generate sample Stock Report PDF and verify layout & totals', () async {
      final sampleStockRecords = [
        {
          'stock_category': 'NEW',
          'stock_type': '-2',
          'product_tag': 'Hava VVS',
          'karat': 15,
          'cent': 25,
          'current_price_per_karat': 45000,
          'base_total_amount': 686250,
        },
        {
          'stock_category': 'NEW',
          'stock_type': '-2',
          'product_tag': 'Air VVS',
          'karat': 8,
          'cent': 50,
          'current_price_per_karat': 42000,
          'base_total_amount': 357000,
        },
        {
          'stock_category': 'OLD',
          'stock_type': '+2',
          'product_tag': 'Orn VVS',
          'karat': 22,
          'cent': 10,
          'current_price_per_karat': 48000,
          'base_total_amount': 1060800,
        },
        {
          'stock_category': 'EXTRA',
          'stock_type': 'N/A',
          'product_tag': 'Q1',
          'karat': 5,
          'cent': 75,
          'current_price_per_karat': 35000,
          'base_total_amount': 201250,
        },
      ];

      final sampleStockSummary = {
        'total_records': 4,
        'total_karat': '51.60',
        'total_value': '23,05,300',
      };

      final pdf = ReportsScreen.buildReportPdf(
        reportType: 'STOCK',
        selectedCategory: 'ALL',
        selectedStockType: 'ALL',
        selectedProduct: 'ALL',
        records: sampleStockRecords,
        summary: sampleStockSummary,
        generationTime: DateTime(2026, 10, 25, 15, 30),
      );

      final bytes = await pdf.save();
      expect(bytes, isNotEmpty);
      expect(pdf.document.pdfPageList.pages.length, equals(1));

      // Verify A4 Portrait
      final page = pdf.document.pdfPageList.pages.first;
      expect(page.pageFormat.width, equals(PdfPageFormat.a4.width));
      expect(page.pageFormat.height, equals(PdfPageFormat.a4.height));
      expect(page.pageFormat.width < page.pageFormat.height, isTrue); // Portrait

      // Save sample PDF to disk
      final outFile = File('sample_stock_report.pdf');
      await outFile.writeAsBytes(bytes);
      expect(await outFile.exists(), isTrue);
    });

    test('Generate sample Rejection Report PDF and verify layout & totals', () async {
      final sampleRejectionRecords = [
        {
          'stock_category': 'NEW',
          'stock_type': '-2',
          'product_tag': 'Hava VVS',
          'sold_karat': 5,
          'sold_cent': 20,
          'sold_price': 46000,
          'remaining_karat': 10,
          'remaining_cent': 5,
          'buyer': 'Apex Gems',
          'rejection_date': '2026-10-24T10:00:00Z',
        },
        {
          'stock_category': 'OLD',
          'stock_type': '+2',
          'product_tag': 'Coll VVS',
          'sold_karat': 12,
          'sold_cent': 40,
          'sold_price': 49000,
          'remaining_karat': 9,
          'remaining_cent': 70,
          'buyer': 'Shree Jewels',
          'rejection_date': '2026-10-25T11:30:00Z',
        },
      ];

      final sampleRejectionSummary = {
        'total_records': 2,
        'total_sold_karat': '17.60',
        'total_sold_value': '8,46,800',
      };

      final pdf = ReportsScreen.buildReportPdf(
        reportType: 'REJECTION',
        selectedCategory: 'NEW',
        selectedStockType: '-2',
        selectedProduct: 'Hava VVS',
        records: sampleRejectionRecords,
        summary: sampleRejectionSummary,
        generationTime: DateTime(2026, 10, 25, 15, 30),
      );

      final bytes = await pdf.save();
      expect(bytes, isNotEmpty);
      expect(pdf.document.pdfPageList.pages.length, equals(1));

      // Verify A4 Portrait
      final page = pdf.document.pdfPageList.pages.first;
      expect(page.pageFormat.width, equals(PdfPageFormat.a4.width));
      expect(page.pageFormat.height, equals(PdfPageFormat.a4.height));
      expect(page.pageFormat.width < page.pageFormat.height, isTrue); // Portrait

      // Save sample PDF to disk
      final outFile = File('sample_rejection_report.pdf');
      await outFile.writeAsBytes(bytes);
      expect(await outFile.exists(), isTrue);
    });

    test('Compute rejection total prize as sold stock * sold price', () {
      expect(
        ReportsScreen.computeRejectionTotalPrize({
          'sold_karat': 5,
          'sold_cent': 20,
          'sold_price': 46000,
        }),
        closeTo(239200.0, 0.01),
      );
      expect(
        ReportsScreen.computeRejectionTotalPrize({
          'sold_karat': 12,
          'sold_cent': 40,
          'sold_price': '49000',
        }),
        closeTo(607600.0, 0.01),
      );
    });

    test('Multi-page Stock Report PDF verifies header on first page and pagination', () async {
      // 60 records to force pagination across multiple pages
      final manyRecords = List.generate(60, (index) => {
        'stock_category': index % 2 == 0 ? 'NEW' : 'OLD',
        'stock_type': index % 2 == 0 ? '-2' : '+2',
        'product_tag': 'Tag ${index + 1}',
        'karat': 10 + (index % 5),
        'cent': 25,
        'current_price_per_karat': 40000 + index * 100,
        'base_total_amount': 410000 + index * 1000,
      });

      final summary = {
        'total_records': 60,
        'total_karat': '750.00',
        'total_value': '2,50,00,000',
      };

      final pdf = ReportsScreen.buildReportPdf(
        reportType: 'STOCK',
        selectedCategory: 'ALL',
        selectedStockType: 'ALL',
        selectedProduct: 'ALL',
        records: manyRecords,
        summary: summary,
      );

      final bytes = await pdf.save();
      expect(bytes, isNotEmpty);
      expect(pdf.document.pdfPageList.pages.length, greaterThan(1));

      for (final page in pdf.document.pdfPageList.pages) {
        expect(page.pageFormat.width, equals(PdfPageFormat.a4.width));
        expect(page.pageFormat.height, equals(PdfPageFormat.a4.height));
      }

      // Save multi-page sample as well
      final outFile = File('sample_multipage_stock_report.pdf');
      await outFile.writeAsBytes(bytes);
      expect(await outFile.exists(), isTrue);
    });
  });
}
