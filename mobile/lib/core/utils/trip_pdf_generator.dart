import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../models/trip.dart';
import 'date_formatter.dart';
import 'report_formatter.dart';

class TripPdfGenerator {
  TripPdfGenerator._();

  static Future<Uint8List?> _tryDownloadBytes(String? url) async {
    if (url == null || url.isEmpty) return null;
    try {
      final resp = await Dio().get<List<int>>(
        url,
        options: Options(responseType: ResponseType.bytes),
      );
      if (resp.data != null && resp.data!.isNotEmpty) {
        return Uint8List.fromList(resp.data!);
      }
    } catch (_) {
      // Skip image if offline or unreachable.
    }
    return null;
  }

  static Future<File> generateTripPdf(
    Trip trip, {
    bool includePhotos = true,
  }) async {
    final doc = pw.Document();

    Uint8List? exitBytes;
    Uint8List? entryBytes;
    final slipImages = <({String label, Uint8List bytes})>[];

    if (includePhotos) {
      exitBytes = await _tryDownloadBytes(trip.exitPhotoUrl);
      entryBytes = await _tryDownloadBytes(trip.entryPhotoUrl);
      for (final slip in trip.attachments.take(4)) {
        final b = await _tryDownloadBytes(slip.photoUrl);
        if (b != null) slipImages.add((label: slip.label, bytes: b));
      }
    }

    final distance = TripReportFormatter.computeTotalDistance(trip);
    final fuelUsed = TripReportFormatter.computeFuelUsed(trip);
    final avg = trip.manualAverage ?? trip.suggestedAverage;

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (ctx) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Container(
                padding: const pw.EdgeInsets.all(14),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#0F172A'),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'FLEETREPORT — TRIP REPORT',
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    pw.Text(
                      trip.status,
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 14),
              pw.Text(
                'Driver: ${trip.driverName} (${trip.driverCode})',
                style: const pw.TextStyle(
                    fontWeight: pw.FontWeight.bold, fontSize: 12),
              ),
              pw.Text(
                'Vehicle: ${trip.vehicleRegistration} • ${trip.vehicleName}',
                style: const pw.TextStyle(fontSize: 11),
              ),
              pw.Text(
                'Route: Company -> ${trip.routeStops.join(' -> ')}${trip.isCompleted ? ' -> Company' : ''}',
                style: const pw.TextStyle(fontSize: 11),
              ),
              pw.SizedBox(height: 8),
              pw.Text(
                'Departure: ${IstDateFormatter.formatDateTime(trip.exitAt)}',
                style: const pw.TextStyle(fontSize: 10),
              ),
              if (trip.entryAt != null)
                pw.Text(
                  'Arrival: ${IstDateFormatter.formatDateTime(trip.entryAt)}',
                  style: const pw.TextStyle(fontSize: 10),
                ),
              pw.SizedBox(height: 10),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'Distance: ${distance != null ? '${TripReportFormatter.formatNumber(distance)} km' : '-'}',
                    style: const pw.TextStyle(
                        fontWeight: pw.FontWeight.bold, fontSize: 11),
                  ),
                  pw.Text(
                    'Fuel Used: ${fuelUsed != null ? '${TripReportFormatter.formatNumber(fuelUsed)} L' : '-'}',
                    style: const pw.TextStyle(
                        fontWeight: pw.FontWeight.bold, fontSize: 11),
                  ),
                  pw.Text(
                    'Avg: ${avg != null ? '${avg.toStringAsFixed(1)} km/L' : '-'}',
                    style: const pw.TextStyle(
                        fontWeight: pw.FontWeight.bold, fontSize: 11),
                  ),
                ],
              ),
              if (includePhotos &&
                  (exitBytes != null ||
                      entryBytes != null ||
                      slipImages.isNotEmpty)) ...[
                pw.SizedBox(height: 14),
                pw.Text(
                  'Photographs',
                  style: const pw.TextStyle(
                      fontWeight: pw.FontWeight.bold, fontSize: 12),
                ),
                pw.SizedBox(height: 8),
                pw.Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    if (exitBytes != null)
                      _pdfPhotoBox('Exit Meter', exitBytes),
                    if (entryBytes != null)
                      _pdfPhotoBox('Entry Meter', entryBytes),
                    for (final s in slipImages) _pdfPhotoBox(s.label, s.bytes),
                  ],
                ),
              ],
              pw.Spacer(),
              pw.Divider(),
              pw.Text(
                'Generated by FleetReport • ${IstDateFormatter.formatDateTime(DateTime.now())}',
                style:
                    const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
              ),
            ],
          );
        },
      ),
    );

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/fleetreport_${trip.id}.pdf');
    await file.writeAsBytes(await doc.save());
    return file;
  }

  static pw.Widget _pdfPhotoBox(String title, Uint8List bytes) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(title, style: const pw.TextStyle(fontSize: 9)),
        pw.SizedBox(height: 3),
        pw.Image(pw.MemoryImage(bytes),
            width: 150, height: 105, fit: pw.BoxFit.cover),
      ],
    );
  }
}
