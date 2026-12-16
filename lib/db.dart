// RuangKopi Admin - lapisan database (SQLite). Semua aturan data (alur status, poin, voucher) ada di sini
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'main.dart';

// Pesan error yang aman ditampilkan langsung ke admin
class AppErr implements Exception {
  final String msg;
  AppErr(this.msg);
  @override
  String toString() => msg;
}

// Alur status reservasi yang diizinkan (Selesai & Dibatalkan = final)
const alurStatus = <String, List<String>>{
  'Menunggu': ['Dikonfirmasi', 'Dibatalkan'],
  'Dikonfirmasi': ['Selesai', 'Dibatalkan'],
  'Selesai': [],
  'Dibatalkan': [],
};

class DB {
  static late Database d;

  static Future<void> init() async {
    if (kIsWeb) databaseFactory = databaseFactoryFfiWebNoWebWorker;
    final path = kIsWeb ? 'ruangkopi.db' : '${await getDatabasesPath()}/ruangkopi.db';
    d = await openDatabase(path, version: 3, onCreate: (db, v) async {
      await db.execute('CREATE TABLE meja(id INTEGER PRIMARY KEY AUTOINCREMENT,nama TEXT,kapasitas INTEGER,area TEXT)');
      await db.execute('CREATE TABLE reservasi(id INTEGER PRIMARY KEY AUTOINCREMENT,nama TEXT,telp TEXT,meja_id INTEGER,tanggal TEXT,jam TEXT,tamu INTEGER,catatan TEXT,status TEXT,FOREIGN KEY(meja_id) REFERENCES meja(id))');
      const area = ['Indoor', 'Indoor', 'Indoor', 'Indoor', 'Outdoor', 'Outdoor', 'VIP', 'VIP'];
      const kap = [2, 2, 4, 4, 4, 6, 6, 8];
      for (var i = 0; i < 8; i++) {
        await db.insert('meja', {'nama': 'Meja ${i + 1}', 'kapasitas': kap[i], 'area': area[i]});
      }
      await _up(db, 1, 3);
    }, onUpgrade: _up);
  }

  // Migrasi: v1->v2 (foto meja, transaksi), v2->v3 (admin, pelanggan, poin per pelanggan, voucher, meja aktif)
  static Future<void> _up(Database db, int o, int n) async {
    if (o < 2) {
      await db.execute('ALTER TABLE meja ADD COLUMN foto TEXT');
      await db.execute('CREATE TABLE transaksi(id INTEGER PRIMARY KEY AUTOINCREMENT,tanggal TEXT,ket TEXT,total INTEGER,poin INTEGER)');
    }
    if (o < 3) {
      await db.execute('ALTER TABLE meja ADD COLUMN aktif INTEGER NOT NULL DEFAULT 1');
      await db.execute('CREATE TABLE admin(id INTEGER PRIMARY KEY AUTOINCREMENT,nama TEXT NOT NULL,username TEXT NOT NULL UNIQUE,telp TEXT,salt TEXT NOT NULL,hash TEXT NOT NULL,dibuat TEXT)');
      await db.execute('CREATE TABLE pelanggan(id INTEGER PRIMARY KEY AUTOINCREMENT,nama TEXT NOT NULL,telp TEXT NOT NULL UNIQUE,dibuat TEXT)');
      await db.execute('ALTER TABLE transaksi ADD COLUMN pelanggan_id INTEGER');
      await db.execute('ALTER TABLE transaksi ADD COLUMN reservasi_id INTEGER');
      await db.execute("ALTER TABLE transaksi ADD COLUMN jenis TEXT NOT NULL DEFAULT 'pembelian'");
      await db.execute('CREATE TABLE voucher(id INTEGER PRIMARY KEY AUTOINCREMENT,kode TEXT NOT NULL UNIQUE,pelanggan_id INTEGER NOT NULL,reward TEXT NOT NULL,poin INTEGER NOT NULL,status TEXT NOT NULL,tanggal TEXT,tgl_pakai TEXT)');
      // Data lama: poin dulu satu saldo untuk semua orang -> dipecah per pelanggan berdasarkan reservasi
      await db.execute("UPDATE transaksi SET jenis = CASE WHEN poin < 0 THEN 'tukar' WHEN total = 0 AND poin > 0 THEN 'bonus' ELSE 'pembelian' END");
      await db.execute("INSERT OR IGNORE INTO pelanggan(nama,telp,dibuat) SELECT MAX(nama), telp, MIN(tanggal) FROM reservasi WHERE telp IS NOT NULL AND telp != '' GROUP BY telp");
      await db.execute("UPDATE transaksi SET reservasi_id = CAST(substr(ket, instr(ket,'#')+1) AS INTEGER) WHERE jenis='bonus' AND ket LIKE 'Bonus reservasi selesai #%'");
      await db.execute('UPDATE transaksi SET pelanggan_id = (SELECT p.id FROM reservasi r JOIN pelanggan p ON p.telp=r.telp WHERE r.id = transaksi.reservasi_id) WHERE reservasi_id IS NOT NULL');
      final orphan = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM transaksi WHERE pelanggan_id IS NULL')) ?? 0;
      if (orphan > 0) {
        final id = await db.insert('pelanggan', {'nama': 'Data Lama (tanpa pelanggan)', 'telp': 'lama', 'dibuat': ymd(DateTime.now())});
        await db.execute('UPDATE transaksi SET pelanggan_id=? WHERE pelanggan_id IS NULL', [id]);
      }
    }
  }

  static Future<int> _n(String sql, [List<Object?>? a]) async => Sqflite.firstIntValue(await d.rawQuery(sql, a)) ?? 0;

  // ---------- Admin ----------
  static Future<int> adminCount() => _n('SELECT COUNT(*) FROM admin');
  static Future<Map<String, dynamic>?> adminByUsername(String u) async {
    final r = await d.query('admin', where: 'username=?', whereArgs: [u.trim().toLowerCase()]);
    return r.isEmpty ? null : r.first;
  }

  static Future<Map<String, dynamic>?> adminById(int id) async {
    final r = await d.query('admin', where: 'id=?', whereArgs: [id]);
    return r.isEmpty ? null : r.first;
  }

  static Future<int> addAdmin(String nama, String user, String telp, String salt, String hash) =>
      d.insert('admin', {'nama': nama.trim(), 'username': user.trim().toLowerCase(), 'telp': telp, 'salt': salt, 'hash': hash, 'dibuat': ymd(DateTime.now())});
  static Future<void> updateAdmin(int id, String nama, String telp) => d.update('admin', {'nama': nama.trim(), 'telp': telp}, where: 'id=?', whereArgs: [id]);
  static Future<void> setPw(int id, String salt, String hash) => d.update('admin', {'salt': salt, 'hash': hash}, where: 'id=?', whereArgs: [id]);

  // ---------- Meja ----------
  static Future<List<Map<String, dynamic>>> meja() => d.query('meja', orderBy: 'id');
  static Future<void> mejaSimpan(int? id, Map<String, Object?> v) async {
    if (id == null) {
      await d.insert('meja', {...v, 'aktif': 1});
    } else {
      await d.update('meja', v, where: 'id=?', whereArgs: [id]);
    }
  }

  static Future<void> mejaHapus(int id) async {
    if (await _n('SELECT COUNT(*) FROM reservasi WHERE meja_id=?', [id]) > 0) {
      throw AppErr('Meja ini punya riwayat reservasi, jadi tidak bisa dihapus. Nonaktifkan saja.');
    }
    await d.delete('meja', where: 'id=?', whereArgs: [id]);
  }

  static Future<void> setFoto(int id, String b) => d.update('meja', {'foto': b}, where: 'id=?', whereArgs: [id]);

  // ---------- Reservasi ----------
  static const _sel = 'SELECT r.*,m.nama AS meja,m.kapasitas AS kap,m.area AS area,m.foto AS foto FROM reservasi r JOIN meja m ON m.id=r.meja_id';

  static Future<List<Map<String, dynamic>>> all(String q) {
    final dq = q.replaceAll(RegExp(r'\D'), '');
    final tq = dq.isEmpty ? q : (dq.startsWith('0') ? '62${dq.substring(1)}' : dq);
    return d.rawQuery('$_sel WHERE r.nama LIKE ? OR m.nama LIKE ? OR r.telp LIKE ? ORDER BY r.tanggal DESC,r.jam DESC', ['%$q%', '%$q%', '%$tq%']);
  }

  static Future<Map<String, dynamic>?> byId(int id) async {
    final r = await d.rawQuery('$_sel WHERE r.id=?', [id]);
    return r.isEmpty ? null : r.first;
  }

  static Future<Map<String, dynamic>?> aktifDi(int mid, String t, String j) async {
    final r = await d.rawQuery("$_sel WHERE r.meja_id=? AND r.tanggal=? AND r.jam=? AND r.status IN ('Menunggu','Dikonfirmasi') LIMIT 1", [mid, t, j]);
    return r.isEmpty ? null : r.first;
  }

  static Future<List<Map<String, dynamic>>> menunggu(String today) =>
      d.rawQuery("$_sel WHERE r.status='Menunggu' AND r.tanggal>=? ORDER BY r.tanggal,r.jam", [today]);
  static Future<List<Map<String, dynamic>>> jadwal(String t) =>
      d.rawQuery("$_sel WHERE r.tanggal=? AND r.status!='Dibatalkan' ORDER BY r.jam", [t]);

  static Future<bool> booked(int mid, String t, String j, {int? ex}) async =>
      await _n("SELECT COUNT(*) FROM reservasi WHERE meja_id=? AND tanggal=? AND jam=? AND status IN ('Menunggu','Dikonfirmasi') AND id!=?", [mid, t, j, ex ?? -1]) > 0;
  static Future<Set<int>> bookedSet(String t, String j) async =>
      (await d.rawQuery("SELECT meja_id FROM reservasi WHERE tanggal=? AND jam=? AND status IN ('Menunggu','Dikonfirmasi')", [t, j])).map((e) => e['meja_id'] as int).toSet();

  static Future<int> insert(Map<String, Object?> r) => d.insert('reservasi', r);
  static Future<void> update(int id, Map<String, Object?> r) => d.update('reservasi', r, where: 'id=?', whereArgs: [id]);
  static Future<void> delete(int id) => d.delete('reservasi', where: 'id=?', whereArgs: [id]);

  // Ubah status sesuai alur. Mengembalikan poin bonus yang diberikan (0 bila tidak ada)
  static Future<int> setStatus(int id, String s) => d.transaction((txn) async {
        final rs = await txn.rawQuery('SELECT * FROM reservasi WHERE id=?', [id]);
        if (rs.isEmpty) throw AppErr('Reservasi tidak ditemukan');
        final r = rs.first;
        final now = r['status'] as String;
        if (!(alurStatus[now] ?? const <String>[]).contains(s)) throw AppErr('Status "$now" tidak bisa diubah ke "$s"');
        await txn.update('reservasi', {'status': s}, where: 'id=?', whereArgs: [id]);
        if (s == 'Selesai') return await _bonus(txn, r);
        return 0;
      });

  static Future<Map<String, int>> stats(String today) async => {
        'hariIni': await _n("SELECT COUNT(*) FROM reservasi WHERE tanggal=? AND status!='Dibatalkan'", [today]),
        'menunggu': await _n("SELECT COUNT(*) FROM reservasi WHERE status='Menunggu' AND tanggal>=?", [today]),
        'mejaAktif': await _n('SELECT COUNT(*) FROM meja WHERE aktif=1'),
        'poin': await _n('SELECT COALESCE(SUM(poin),0) FROM transaksi'),
      };

  // ---------- Pelanggan & poin ----------
  static Future<int> _upsert(DatabaseExecutor x, String nama, String telp) async {
    final t = waNum(telp);
    final f = await x.query('pelanggan', where: 'telp=?', whereArgs: [t]);
    if (f.isNotEmpty) return f.first['id'] as int;
    return x.insert('pelanggan', {'nama': nama.trim().isEmpty ? t : nama.trim(), 'telp': t, 'dibuat': ymd(DateTime.now())});
  }

  static Future<int> pelangganUpsert(String nama, String telp) => _upsert(d, nama, telp);

  static Future<List<Map<String, dynamic>>> pelanggan(String q) {
    final dq = q.replaceAll(RegExp(r'\D'), '');
    final tq = dq.isEmpty ? q : (dq.startsWith('0') ? '62${dq.substring(1)}' : dq);
    return d.rawQuery(
        "SELECT p.*, COALESCE(SUM(t.poin),0) AS saldo, COALESCE(SUM(CASE WHEN t.jenis NOT IN ('tukar','refund') THEN t.poin END),0) AS seumur "
        'FROM pelanggan p LEFT JOIN transaksi t ON t.pelanggan_id=p.id WHERE p.nama LIKE ? OR p.telp LIKE ? GROUP BY p.id ORDER BY saldo DESC, p.nama',
        ['%$q%', '%$tq%']);
  }

  static Future<Map<String, dynamic>?> pelangganById(int id) async {
    final r = await d.query('pelanggan', where: 'id=?', whereArgs: [id]);
    return r.isEmpty ? null : r.first;
  }

  static Future<Map<String, dynamic>?> pelangganByTelp(String telp) async {
    final r = await d.query('pelanggan', where: 'telp=?', whereArgs: [waNum(telp)]);
    return r.isEmpty ? null : r.first;
  }

  // s = saldo poin sekarang, e = total poin diperoleh seumur hidup (dasar level/tier; tukar reward tidak menurunkan level)
  static Future<Map<String, int>> saldo(int pid, [DatabaseExecutor? x]) async {
    final r = (await (x ?? d).rawQuery(
            "SELECT COALESCE(SUM(poin),0) AS s, COALESCE(SUM(CASE WHEN jenis NOT IN ('tukar','refund') THEN poin END),0) AS e FROM transaksi WHERE pelanggan_id=?", [pid]))
        .first;
    return {'s': (r['s'] as num).toInt(), 'e': (r['e'] as num).toInt()};
  }

  static Future<List<Map<String, dynamic>>> trx(int pid) => d.query('transaksi', where: 'pelanggan_id=?', whereArgs: [pid], orderBy: 'id DESC');

  static Future<int> _bonus(DatabaseExecutor x, Map r) async {
    final ada = await x.query('transaksi', where: "reservasi_id=? AND jenis='bonus'", whereArgs: [r['id']]);
    if (ada.isNotEmpty) return 0;
    final pid = await _upsert(x, '${r['nama']}', '${r['telp']}');
    await x.insert('transaksi', {'tanggal': ymd(DateTime.now()), 'ket': 'Bonus reservasi selesai #${r['id']}', 'total': 0, 'poin': poinBonus, 'pelanggan_id': pid, 'reservasi_id': r['id'], 'jenis': 'bonus'});
    return poinBonus;
  }

  static Future<int> beli(int pid, String ket, int total) async {
    final p = total ~/ rpPerPoin;
    if (p <= 0) throw AppErr('Minimal pembelian ${rp(rpPerPoin)} untuk mendapat 1 poin');
    await d.insert('transaksi', {'tanggal': ymd(DateTime.now()), 'ket': ket, 'total': total, 'poin': p, 'pelanggan_id': pid, 'jenis': 'pembelian'});
    return p;
  }

  static Future<void> koreksi(int pid, int poin, String alasan) => d.transaction((txn) async {
        if (poin == 0) throw AppErr('Jumlah poin tidak boleh 0');
        final s = (await saldo(pid, txn))['s']!;
        if (s + poin < 0) throw AppErr('Saldo poin pelanggan hanya $s, tidak bisa dikurangi $poin');
        await txn.insert('transaksi', {'tanggal': ymd(DateTime.now()), 'ket': 'Koreksi: $alasan', 'total': 0, 'poin': poin, 'pelanggan_id': pid, 'jenis': 'koreksi'});
      });

  static String _kode() {
    const ch = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    return 'RK-${List.generate(6, (_) => ch[r.nextInt(ch.length)]).join()}';
  }

  // Tukar reward: cek saldo & potong poin & buat voucher dalam satu transaksi (anti double-tap)
  static Future<String> tukar(int pid, String reward, int biaya) => d.transaction((txn) async {
        final s = (await saldo(pid, txn))['s']!;
        if (s < biaya) throw AppErr('Poin belum cukup (punya $s, butuh $biaya)');
        var kode = _kode();
        while ((await txn.query('voucher', where: 'kode=?', whereArgs: [kode])).isNotEmpty) {
          kode = _kode();
        }
        await txn.insert('voucher', {'kode': kode, 'pelanggan_id': pid, 'reward': reward, 'poin': biaya, 'status': 'Aktif', 'tanggal': ymd(DateTime.now())});
        await txn.insert('transaksi', {'tanggal': ymd(DateTime.now()), 'ket': 'Tukar $reward • $kode', 'total': 0, 'poin': -biaya, 'pelanggan_id': pid, 'jenis': 'tukar'});
        return kode;
      });

  static Future<List<Map<String, dynamic>>> vouchers(int pid) => d.query('voucher', where: 'pelanggan_id=?', whereArgs: [pid], orderBy: 'id DESC');

  static Future<void> voucherPakai(int id) async {
    final n = await d.update('voucher', {'status': 'Terpakai', 'tgl_pakai': ymd(DateTime.now())}, where: "id=? AND status='Aktif'", whereArgs: [id]);
    if (n == 0) throw AppErr('Voucher sudah tidak aktif');
  }

  // Batalkan voucher aktif -> poin dikembalikan ke pelanggan
  static Future<void> voucherBatal(int id) => d.transaction((txn) async {
        final v = await txn.query('voucher', where: 'id=?', whereArgs: [id]);
        if (v.isEmpty || v.first['status'] != 'Aktif') throw AppErr('Voucher sudah tidak aktif');
        await txn.update('voucher', {'status': 'Dibatalkan'}, where: 'id=?', whereArgs: [id]);
        await txn.insert('transaksi', {'tanggal': ymd(DateTime.now()), 'ket': 'Refund voucher ${v.first['kode']}', 'total': 0, 'poin': v.first['poin'], 'pelanggan_id': v.first['pelanggan_id'], 'jenis': 'refund'});
      });

  static Future<Map<String, int>> ringkasPoin() async => {
        'pelanggan': await _n('SELECT COUNT(*) FROM pelanggan'),
        'beredar': await _n('SELECT COALESCE(SUM(poin),0) FROM transaksi'),
        'voucher': await _n("SELECT COUNT(*) FROM voucher WHERE status='Aktif'"),
      };
}
