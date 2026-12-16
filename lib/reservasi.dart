// Reservasi: daftar + filter, form booking (tambah/ubah), detail + alur status, pilih pelanggan
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'db.dart';
import 'loyalty.dart';
import 'main.dart';
import 'print.dart';
import 'ui.dart';
import 'widgets.dart';

// Pesan WhatsApp ke pelanggan sesuai status reservasi
String waPesan(Map r, String s) {
  final info = '#${r['id']} (${r['meja']}, ${idn(r['tanggal'])} jam ${r['jam']}, ${r['tamu']} tamu)';
  switch (s) {
    case 'Dikonfirmasi':
      return 'Halo ${r['nama']}, reservasi RuangKopi $info sudah KAMI KONFIRMASI ✅\nLokasi: $cafeLocationName\n$cafeMaps\nSampai jumpa! ☕';
    case 'Dibatalkan':
      return 'Halo ${r['nama']}, mohon maaf reservasi RuangKopi $info kami batalkan. Silakan hubungi kami untuk jadwal lain 🙏';
    case 'Selesai':
      return 'Halo ${r['nama']}, terima kasih sudah berkunjung ke RuangKopi! Kamu mendapat +$poinBonus poin untuk reservasi $info ☕';
    default:
      return 'Halo ${r['nama']}, reservasi RuangKopi $info sedang kami proses. Mohon tunggu konfirmasi dari kami ya.';
  }
}

Future<void> kabariWa(BuildContext c, Map r, String s) =>
    open(c, 'https://wa.me/${waNum(r['telp'].toString())}?text=${Uri.encodeComponent(waPesan(r, s))}');

// ---- Daftar reservasi (Read + Search + filter status) ----
class ReservasiTab extends StatefulWidget {
  const ReservasiTab({super.key});
  @override
  State<ReservasiTab> createState() => _RT();
}

class _RT extends State<ReservasiTab> {
  String q = '', fil = 'Semua';
  late Future<List<Map<String, dynamic>>> f = DB.all('');
  void reload() => setState(() => f = DB.all(q));

  Future<List<Map<String, dynamic>>> _terfilter() async =>
      (await DB.all(q)).where((r) => fil == 'Semua' || r['status'] == fil).toList();

  @override
  Widget build(BuildContext c) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        child: Column(children: [
          Row(children: [
            Expanded(child: TextField(
                decoration: const InputDecoration(hintText: 'Cari nama / no. WA / meja', prefixIcon: Icon(Icons.search)),
                onChanged: (v) {
                  q = v;
                  reload();
                })),
            IconButton(
              tooltip: 'Salin CSV',
              icon: const Icon(Icons.download, color: gold),
              onPressed: () async {
                final l = await _terfilter();
                await Clipboard.setData(ClipboardData(text: csv(l)));
                Snd.play('success');
                if (c.mounted) toast(c, 'CSV (${l.length} data) disalin ke clipboard');
              },
            ),
            IconButton(
              tooltip: 'Cetak rekap (PDF)',
              icon: const Icon(Icons.print, color: gold),
              onPressed: () async {
                Snd.play('click');
                final l = await _terfilter();
                if (c.mounted) await cetakCsvPdf(c, l);
              },
            ),
          ]),
          SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
            for (final s in ['Semua', ...statuses])
              Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(s), selected: fil == s, selectedColor: gold,
                  labelStyle: TextStyle(color: fil == s ? maroon : cream), onSelected: (_) => setState(() => fil = s)))
          ])),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: f,
              builder: (_, s) {
                if (!s.hasData) return const Center(child: CircularProgressIndicator());
                final l = s.data!.where((r) => fil == 'Semua' || r['status'] == fil).toList();
                if (l.isEmpty) return const Center(child: Text('Belum ada reservasi'));
                return ListView.builder(
                  itemCount: l.length,
                  itemBuilder: (_, i) {
                    final r = l[i];
                    return Pop(i, Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(14),
                        leading: const Icon(Icons.event_seat, color: gold, size: 32),
                        title: Text('${r['meja']} • ${r['nama']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text('${idn(r['tanggal'])} • ${r['jam']} • ${r['tamu']} tamu'),
                        trailing: statusChip(r['status']),
                        onTap: () async {
                          Snd.play('click');
                          await Navigator.push(c, route(DetailScreen(id: r['id'])));
                          reload();
                        },
                      ),
                    ));
                  },
                );
              },
            ),
          ),
        ]),
      );
}

// ---- Pilih pelanggan yang sudah terdaftar (untuk isi otomatis form) ----
Future<Map<String, dynamic>?> pilihPelanggan(BuildContext c) => showModalBottomSheet<Map<String, dynamic>>(
      context: c,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _PelangganSheet(),
    );

class _PelangganSheet extends StatefulWidget {
  const _PelangganSheet();
  @override
  State<_PelangganSheet> createState() => _PS();
}

class _PS extends State<_PelangganSheet> {
  String q = '';
  late Future<List<Map<String, dynamic>>> f = DB.pelanggan('');
  @override
  Widget build(BuildContext c) => Container(
        height: MediaQuery.of(c).size.height * .7,
        padding: EdgeInsets.fromLTRB(16, 14, 16, MediaQuery.of(c).viewInsets.bottom + 12),
        decoration: const BoxDecoration(color: maroonL, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        child: Column(children: [
          Container(width: 42, height: 4, margin: const EdgeInsets.only(bottom: 12), decoration: BoxDecoration(color: cream.withValues(alpha: .35), borderRadius: BorderRadius.circular(99))),
          TextField(
            decoration: const InputDecoration(hintText: 'Cari nama / no. WA pelanggan', prefixIcon: Icon(Icons.search)),
            onChanged: (v) => setState(() {
              q = v;
              f = DB.pelanggan(q);
            }),
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: f,
              builder: (_, s) {
                if (!s.hasData) return const Center(child: CircularProgressIndicator());
                final l = s.data!.where((p) => p['telp'] != 'lama').toList();
                if (l.isEmpty) return const Center(child: Text('Belum ada pelanggan'));
                return ListView.builder(
                  itemCount: l.length,
                  itemBuilder: (_, i) => ListTile(
                    leading: const Icon(Icons.person, color: gold),
                    title: Text('${l[i]['nama']}'),
                    subtitle: Text(telpTampil('${l[i]['telp']}')),
                    onTap: () => Navigator.pop(c, l[i]),
                  ),
                );
              },
            ),
          ),
        ]),
      );
}

// ---- Form booking (Create & Update) dengan validasi ----
class BookingScreen extends StatefulWidget {
  final Map<String, dynamic> meja;
  final String tanggal, jam;
  final Map<String, dynamic>? edit;
  const BookingScreen({super.key, required this.meja, required this.tanggal, required this.jam, this.edit});
  @override
  State<BookingScreen> createState() => _BS();
}

class _BS extends State<BookingScreen> {
  final k = GlobalKey<FormState>();
  late final e = widget.edit;
  late final n = TextEditingController(text: e?['nama'] ?? '');
  late final t = TextEditingController(text: e == null ? '' : telpLokal('${e!['telp']}'));
  late final cat = TextEditingController(text: e?['catatan'] ?? '');
  late String tanggal = widget.tanggal, jam = widget.jam;
  late int tamu = e?['tamu'] ?? 2;
  bool busy = false;
  int get kap => widget.meja['kapasitas'] as int;

  Future<void> save() async {
    final mid = widget.meja['id'] as int;
    String? err;
    if (!k.currentState!.validate()) {
      err = 'Periksa kembali isian form';
    } else if (tamu > kap) {
      err = 'Melebihi kapasitas meja ($kap)';
    } else if (isPast(tanggal, jam)) {
      err = 'Slot waktu ini sudah lewat';
    } else if (await DB.booked(mid, tanggal, jam, ex: e?['id'])) {
      err = 'Meja sudah dipesan pada tanggal & jam ini';
    }
    if (err != null) {
      Snd.play('error');
      if (mounted) toast(context, err);
      return;
    }
    setState(() => busy = true);
    final r = {'nama': n.text.trim(), 'telp': waNum(t.text), 'meja_id': mid, 'tanggal': tanggal, 'jam': jam, 'tamu': tamu, 'catatan': cat.text.trim()};
    await DB.pelangganUpsert(n.text, t.text); // otomatis terdaftar sebagai pelanggan (untuk poin)
    if (e == null) {
      await DB.insert({...r, 'status': 'Menunggu'});
    } else {
      await DB.update(e!['id'], r);
    }
    Snd.play('success');
    if (mounted) {
      toast(context, e == null ? 'Reservasi dicatat 🎉' : 'Reservasi diperbarui');
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
        appBar: AppBar(title: Text(e == null ? 'Reservasi ${widget.meja['nama']}' : 'Ubah Reservasi')),
        body: Form(
          key: k,
          child: ListView(padding: const EdgeInsets.all(20), children: [
            Pop(0, Row(children: [
              Hero(tag: 'meja${widget.meja['id']}', child: MejaImg(widget.meja, s: 84)),
              const SizedBox(width: 12),
              Expanded(child: Text('${widget.meja['nama']} • ${widget.meja['area']} • maks $kap orang', style: const TextStyle(fontSize: 15))),
            ])),
            const SizedBox(height: 16),
            Pop(1, TextFormField(
                controller: n,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: 'Nama pelanggan',
                  prefixIcon: const Icon(Icons.person),
                  suffixIcon: IconButton(
                    tooltip: 'Pilih pelanggan terdaftar',
                    icon: const Icon(Icons.contacts, color: gold),
                    onPressed: () async {
                      final p = await pilihPelanggan(c);
                      if (p != null) {
                        n.text = '${p['nama']}';
                        t.text = telpLokal('${p['telp']}');
                      }
                    },
                  ),
                ),
                validator: (v) => (v == null || v.trim().length < 3) ? 'Minimal 3 karakter' : null)),
            const SizedBox(height: 12),
            Pop(2, TextFormField(controller: t, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'No. WhatsApp pelanggan', prefixIcon: Icon(Icons.phone)),
                validator: (v) => validWa(v ?? '') ? null : 'Format: 08xxxxxxxxxx (nomor WhatsApp aktif)')),
            const SizedBox(height: 12),
            Pop(3, OutlinedButton.icon(
              icon: const Icon(Icons.calendar_month),
              label: Text(idn(tanggal)),
              onPressed: () async {
                final d = await showDatePicker(context: c, initialDate: DateTime.parse(tanggal).isBefore(DateTime.now()) ? DateTime.now() : DateTime.parse(tanggal), firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 90)));
                if (d != null) setState(() => tanggal = ymd(d));
              },
            )),
            const SizedBox(height: 8),
            Pop(4, Wrap(spacing: 8, children: [
              for (final s in slots)
                ChoiceChip(label: Text(s), selected: jam == s, selectedColor: gold, labelStyle: TextStyle(color: jam == s ? maroon : cream),
                    onSelected: (_) {
                      Snd.play('click');
                      setState(() => jam = s);
                    })
            ])),
            const SizedBox(height: 12),
            Pop(5, Row(children: [
              const Text('Jumlah tamu', style: TextStyle(fontSize: 16)),
              const Spacer(),
              IconButton(onPressed: tamu > 1 ? () => setState(() => tamu--) : null, icon: const Icon(Icons.remove_circle_outline)),
              AnimatedSwitcher(duration: const Duration(milliseconds: 200), child: Text('$tamu', key: ValueKey(tamu), style: const TextStyle(fontSize: 22, color: gold))),
              IconButton(onPressed: tamu < kap ? () => setState(() => tamu++) : null, icon: const Icon(Icons.add_circle_outline)),
            ])),
            Pop(6, TextFormField(controller: cat, maxLines: 2, decoration: const InputDecoration(labelText: 'Catatan (opsional)', prefixIcon: Icon(Icons.edit_note)))),
            const SizedBox(height: 20),
            Pop(7, FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: busy ? null : save, icon: const Icon(Icons.check), label: Text(e == null ? 'Simpan Reservasi' : 'Simpan Perubahan'))),
          ]),
        ),
      );
}

// ---- Detail: alur status, kabari WA, struk, ubah, hapus ----
class DetailScreen extends StatefulWidget {
  final int id;
  const DetailScreen({super.key, required this.id});
  @override
  State<DetailScreen> createState() => _DS();
}

class _DS extends State<DetailScreen> {
  late Future<List<dynamic>> f = _load();
  Future<List<dynamic>> _load() async {
    final r = await DB.byId(widget.id);
    Map<String, dynamic>? p;
    Map<String, int>? sd;
    if (r != null) {
      p = await DB.pelangganByTelp('${r['telp']}');
      if (p != null) sd = await DB.saldo(p['id'] as int);
    }
    return [r, p, sd];
  }

  void reload() => setState(() => f = _load());

  Future<void> _ubah(Map<String, dynamic> r, String s) async {
    if (s == 'Dibatalkan' && !await konfirmasi(context, 'Batalkan reservasi?', 'Reservasi #${r['id']} atas nama ${r['nama']} akan dibatalkan dan tidak bisa dipulihkan.', ya: 'Batalkan')) return;
    try {
      final bonus = await DB.setStatus(r['id'], s);
      Snd.play(s == 'Dibatalkan' ? 'error' : 'success');
      if (mounted) toast(context, 'Status → $s${bonus > 0 ? ' • pelanggan dapat +$bonus poin' : ''}');
    } catch (e) {
      Snd.play('error');
      if (mounted) toast(context, '$e');
    }
    reload();
  }

  @override
  Widget build(BuildContext c) => FutureBuilder<List<dynamic>>(
        future: f,
        builder: (_, snap) {
          if (!snap.hasData) return Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));
          final Map<String, dynamic>? r = snap.data![0];
          if (r == null) return Scaffold(appBar: AppBar(), body: const Center(child: Text('Reservasi tidak ditemukan')));
          final Map<String, dynamic>? p = snap.data![1];
          final Map<String, int>? sd = snap.data![2];
          final next = alurStatus[r['status']] ?? const <String>[];
          Widget row(IconData i, String t) => Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(children: [Icon(i, color: gold, size: 20), const SizedBox(width: 12), Expanded(child: Text(t))]));
          return Scaffold(
            appBar: AppBar(title: Text('Reservasi #${r['id']}')),
            body: ListView(padding: const EdgeInsets.all(20), children: [
              Pop(0, Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [Expanded(child: Text(r['meja'], style: serif(30, c: gold))), statusChip(r['status'])]),
                const SizedBox(height: 8),
                row(Icons.person, r['nama']),
                row(Icons.phone, telpTampil(r['telp'].toString())),
                row(Icons.calendar_month, '${idn(r['tanggal'])} • ${r['jam']}'),
                row(Icons.groups, '${r['tamu']} tamu'),
                if (p != null && sd != null) row(Icons.stars, 'Poin pelanggan: ${sd['s']} (${tierOf(sd['e']!).nama})'),
                if ((r['catatan'] ?? '').toString().isNotEmpty) row(Icons.notes, r['catatan']),
              ])))),
              const SizedBox(height: 8),
              if (next.isEmpty)
                Card(child: Padding(padding: const EdgeInsets.all(14), child: Row(children: [
                  const Icon(Icons.lock_outline, color: gold),
                  const SizedBox(width: 12),
                  Expanded(child: Text('Status ${r['status']} sudah final dan tidak bisa diubah lagi.')),
                ])))
              else ...[
                Text('Tindakan', style: serif(22, c: gold)),
                const SizedBox(height: 8),
                Row(children: [
                  for (final s in next)
                    Expanded(child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: s == 'Dibatalkan'
                          ? OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFD9667A), minimumSize: const Size.fromHeight(48)),
                              onPressed: () => _ubah(r, s),
                              icon: const Icon(Icons.cancel), label: const Text('Batalkan'))
                          : FilledButton.icon(
                              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48), backgroundColor: stCol[s], foregroundColor: Colors.black87),
                              onPressed: () => _ubah(r, s),
                              icon: Icon(s == 'Selesai' ? Icons.task_alt : Icons.check_circle),
                              label: Text(s == 'Selesai' ? 'Selesai (+$poinBonus poin)' : 'Konfirmasi')),
                    )),
                ]),
              ],
              const SizedBox(height: 16),
              Wrap(spacing: 10, runSpacing: 10, children: [
                FilledButton.tonalIcon(icon: const Icon(Icons.chat), label: const Text('Kabari via WA'), onPressed: () {
                  Snd.play('click');
                  kabariWa(c, r, r['status']);
                }),
                FilledButton.tonalIcon(icon: const Icon(Icons.map), label: const Text('Lokasi'), onPressed: () {
                  Snd.play('click');
                  open(c, cafeMaps);
                }),
                FilledButton.tonalIcon(icon: const Icon(Icons.receipt_long), label: const Text('Struk'), onPressed: () {
                  Snd.play('click');
                  showDialog(context: c, builder: (dlgCtx) => AlertDialog(
                    backgroundColor: maroonL,
                    content: SelectableText(struk(r), style: const TextStyle(fontFamily: 'monospace')),
                    actions: [
                      TextButton(onPressed: () async {
                        Navigator.pop(dlgCtx);
                        if (c.mounted) await cetakStrukPdf(c, r);
                      }, child: const Text('Cetak')),
                      TextButton(onPressed: () => Clipboard.setData(ClipboardData(text: struk(r))).then((_) => Navigator.pop(dlgCtx)), child: const Text('Salin')),
                      TextButton(onPressed: () => Navigator.pop(dlgCtx), child: const Text('Tutup')),
                    ],
                  ));
                }),
                if (r['status'] == 'Menunggu' || r['status'] == 'Dikonfirmasi')
                  FilledButton.icon(icon: const Icon(Icons.edit), label: const Text('Ubah'), onPressed: () async {
                    Snd.play('click');
                    await Navigator.push(c, route(BookingScreen(meja: {'id': r['meja_id'], 'nama': r['meja'], 'kapasitas': r['kap'], 'foto': r['foto'], 'area': r['area']}, tanggal: r['tanggal'], jam: r['jam'], edit: r)));
                    reload();
                  }),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFD9667A)),
                  icon: const Icon(Icons.delete), label: const Text('Hapus'),
                  onPressed: () async {
                    if (await konfirmasi(c, 'Hapus reservasi?', r['status'] == 'Selesai' ? 'Data dihapus permanen. Poin bonus yang sudah diberikan tetap tersimpan.' : 'Data akan dihapus permanen.', ya: 'Hapus')) {
                      await DB.delete(r['id']);
                      Snd.play('error');
                      if (c.mounted) Navigator.pop(c);
                    }
                  },
                ),
              ]),
            ]),
          );
        },
      );
}
