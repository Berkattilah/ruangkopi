// Struk & rekap reservasi (teks, CSV, dan cetak PDF)
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'main.dart';

String struk(Map r) => '''=== RUANGKOPI ===
Lokasi       : $cafeLocationName
No Reservasi : #${r['id']}
Nama         : ${r['nama']}
Meja         : ${r['meja']}
Tanggal      : ${idn(r['tanggal'])}
Jam          : ${r['jam']}
Jumlah Tamu  : ${r['tamu']}
Status       : ${r['status']}
-----------------
Terima kasih!''';

String _q(Object? v) => '"${'$v'.replaceAll('"', '""')}"';
String csv(List<Map> l) =>
    'id,nama,telp,meja,tanggal,jam,tamu,status,catatan\n${l.map((r) => '${r['id']},${_q(r['nama'])},${_q(r['telp'])},${_q(r['meja'])},${r['tanggal']},${r['jam']},${r['tamu']},${r['status']},${_q(r['catatan'] ?? '')}').join('\n')}';

Future<void> cetakStrukPdf(BuildContext c, Map r) async {
  try {
    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        build: (context) => pw.Padding(
          padding: const pw.EdgeInsets.all(12),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Center(child: pw.Text('RUANGKOPI', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold))),
              pw.Center(child: pw.Text(cafeLocationName, style: const pw.TextStyle(fontSize: 9))),
              pw.Divider(),
              pw.Text('No Reservasi : #${r['id']}', style: const pw.TextStyle(fontSize: 10)),
              pw.Text('Nama         : ${r['nama']}', style: const pw.TextStyle(fontSize: 10)),
              pw.Text('No. WA       : ${telpTampil(r['telp'].toString())}', style: const pw.TextStyle(fontSize: 10)),
              pw.Text('Meja         : ${r['meja']}', style: const pw.TextStyle(fontSize: 10)),
              pw.Text('Tanggal      : ${idn(r['tanggal'])}', style: const pw.TextStyle(fontSize: 10)),
              pw.Text('Jam          : ${r['jam']}', style: const pw.TextStyle(fontSize: 10)),
              pw.Text('Jumlah Tamu  : ${r['tamu']} orang', style: const pw.TextStyle(fontSize: 10)),
              pw.Text('Status       : ${r['status']}', style: const pw.TextStyle(fontSize: 10)),
              if ((r['catatan'] ?? '').toString().isNotEmpty) pw.Text('Catatan      : ${r['catatan']}', style: const pw.TextStyle(fontSize: 10)),
              pw.Divider(),
              pw.Center(child: pw.Text('Terima kasih atas kunjungan Anda!', style: const pw.TextStyle(fontSize: 9))),
            ],
          ),
        ),
      ),
    );
    await Printing.layoutPdf(onLayout: (format) async => doc.save(), name: 'Struk_RuangKopi_${r['id']}');
  } catch (_) {
    if (c.mounted) toast(c, 'Gagal mencetak struk');
  }
}

Future<void> cetakCsvPdf(BuildContext c, List<Map<String, dynamic>> rows) async {
  if (rows.isEmpty) {
    toast(c, 'Belum ada data untuk dicetak');
    return;
  }
  try {
    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('Rekap Data Reservasi RuangKopi', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
                pw.Text('Lokasi: $cafeLocationName • Dicetak ${idn(ymd(DateTime.now()))} • ${rows.length} data', style: const pw.TextStyle(fontSize: 10)),
              ],
            ),
          ),
          pw.TableHelper.fromTextArray(
            headers: ['ID', 'Nama', 'Telepon', 'Meja', 'Tanggal', 'Jam', 'Tamu', 'Status'],
            data: rows.map((r) => ['${r['id']}', '${r['nama']}', telpTampil('${r['telp']}'), '${r['meja']}', '${r['tanggal']}', '${r['jam']}', '${r['tamu']}', '${r['status']}']).toList(),
            cellStyle: const pw.TextStyle(fontSize: 9),
            headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
          ),
        ],
      ),
    );
    await Printing.layoutPdf(onLayout: (format) async => doc.save(), name: 'Laporan_Reservasi_RuangKopi');
  } catch (_) {
    if (c.mounted) toast(c, 'Gagal mencetak data CSV');
  }
}
