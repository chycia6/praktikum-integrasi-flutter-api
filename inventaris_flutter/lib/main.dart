import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

void main() => runApp(const MaterialApp(
  debugShowCheckedModeBanner: false,
  home: BarangPage(),
));

const apiUrl = 'http://127.0.0.1:8000/barang.php';

class Barang {
  final int id;
  final String kode;
  final String nama;
  final int stok;

  const Barang({required this.id, required this.kode, required this.nama, required this.stok});

  factory Barang.fromJson(Map<String, dynamic> json) => Barang(
    id: (json['id'] as num).toInt(),
    kode: json['kode'] as String,
    nama: json['nama'] as String,
    stok: (json['stok'] as num).toInt(),
  );
}

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override String toString() => message;
}

class BarangApi {
  final http.Client client;
  BarangApi(this.client);

  Future<dynamic> request(String method, {int? id, Map<String, dynamic>? body}) async {
    final uri = Uri.parse(apiUrl).replace(queryParameters: id == null ? null : {'id': '$id'});
    late http.Response response;
    try {
      response = await client.send(http.Request(method, uri)
        ..headers['Content-Type'] = 'application/json'
        ..body = body == null ? '' : jsonEncode(body)
      ).then(http.Response.fromStream).timeout(const Duration(seconds: 10));
    } catch (e) {
      throw ApiException('Tidak dapat menghubungi server: $e');
    }
    dynamic data;
    if (response.body.isNotEmpty) {
      try { data = jsonDecode(response.body); }
      catch (_) { throw ApiException('Respons server bukan JSON yang valid'); }
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final pesan = data is Map ? data['error']?.toString() : null;
      throw ApiException('HTTP ${response.statusCode}: ${pesan ?? 'Permintaan gagal'}');
    }
    return data;
  }

  Future<List<Barang>> semua() async {
    final data = await request('GET');
    if (data is! List) throw ApiException('Format daftar tidak sesuai');
    return data.map((x) => Barang.fromJson(x as Map<String, dynamic>)).toList();
  }

  Future<void> tambah(String kode, String nama, int stok) async {
    await request('POST', body: {'kode': kode, 'nama': nama, 'stok': stok});
  }
  Future<void> ubah(Barang barang, String kode, String nama, int stok) async {
    await request('PUT', id: barang.id, body: {'kode': kode, 'nama': nama, 'stok': stok});
  }
  Future<void> ubahStok(Barang barang, int stok) async {
    await request('PATCH', id: barang.id, body: {'stok': stok});
  }
  Future<void> hapus(Barang barang) async {
    await request('DELETE', id: barang.id);
  }
}

class BarangPage extends StatefulWidget {
  const BarangPage({super.key});
  @override State<BarangPage> createState() => _BarangPageState();
}

class _BarangPageState extends State<BarangPage> {
  final BarangApi api = BarangApi(http.Client());
  List<Barang> daftar = [];
  bool loading = false;
  String? pesanError;

  @override void initState() { super.initState(); muat(); }
  @override void dispose() { api.client.close(); super.dispose(); }

  Future<void> muat() async {
    setState(() { loading = true; pesanError = null; });
    try {
      final hasil = await api.semua();
      if (!mounted) return;
      setState(() => daftar = hasil);
    } catch (e) {
      if (!mounted) return;
      setState(() => pesanError = '$e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> aksi(Future<void> Function() fn) async {
    try {
      await fn();
      if (!mounted) return;
      await muat();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> bukaForm({Barang? barang}) async {
    final hasil = await Navigator.push<Map<String, dynamic>>(context,
      MaterialPageRoute(builder: (_) => BarangFormPage(barang: barang)));
    if (hasil == null || !mounted) return;
    await aksi(() => barang == null
      ? api.tambah(hasil['kode'] as String, hasil['nama'] as String, hasil['stok'] as int)
      : api.ubah(barang, hasil['kode'] as String, hasil['nama'] as String, hasil['stok'] as int));
  }
  Future<void> tambahSatuStok(Barang barang) async {
    await aksi(() => api.ubahStok(barang, barang.stok + 1));
  }
  Future<void> konfirmasiHapus(Barang barang) async {
    final setuju = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('Hapus barang?'),
      content: Text('Hapus ${barang.nama}?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Hapus')),
      ],
    ));
    if (setuju == true) await aksi(() => api.hapus(barang));
  }

  @override Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
  title: const Text('Inventaris Laboratorium'),
  actions: [
    IconButton(
      icon: const Icon(Icons.school),
      tooltip: 'Data Mahasiswa',
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const MahasiswaPage(),
          ),
        );
      },
    ),
  ],
),
      body: Column(children: [
        Padding(padding: const EdgeInsets.all(12), child: Row(children: [
          const Expanded(child: Text('Data dari PHP + MySQL')),
          IconButton(onPressed: loading ? null : muat, icon: const Icon(Icons.refresh)),
        ])),
        if (loading) const LinearProgressIndicator(),
        if (pesanError != null) Padding(padding: const EdgeInsets.all(12), child: Text(pesanError!, style: const TextStyle(color: Colors.red))),
        Expanded(child: daftar.isEmpty
          ? Center(child: Text(loading ? 'Memuat...' : 'Belum ada data atau gagal dimuat'))
          : ListView.builder(
              itemCount: daftar.length,
              itemBuilder: (context, i) {
                final b = daftar[i];
                return Card(child: ListTile(
                  title: Text(b.nama),
                  subtitle: Text('${b.kode} | Stok: ${b.stok}'),
                  trailing: Wrap(spacing: 1, children: [
                    IconButton(icon: const Icon(Icons.edit), tooltip: "Edit", onPressed: () => bukaForm(barang: b)),
                    IconButton(icon: const Icon(Icons.add_circle_outline), tooltip: "Tambah stok", onPressed: () => tambahSatuStok(b)),
                    IconButton(icon: const Icon(Icons.delete_outline), tooltip: "Hapus", onPressed: () => konfirmasiHapus(b)),
                  ]),
                ));
              },
            )),
      ]),
      floatingActionButton: FloatingActionButton(onPressed: () => bukaForm(), child: const Icon(Icons.add)),
    );
  }
}

class BarangFormPage extends StatefulWidget {
  final Barang? barang;
  const BarangFormPage({super.key, this.barang});
  @override State<BarangFormPage> createState() => _BarangFormPageState();
}
class _BarangFormPageState extends State<BarangFormPage> {
  final formKey = GlobalKey<FormState>();
  late final TextEditingController kode;
  late final TextEditingController nama;
  late final TextEditingController stok;
  @override void initState() {
    super.initState();
    kode = TextEditingController(text: widget.barang?.kode ?? '');
    nama = TextEditingController(text: widget.barang?.nama ?? '');
    stok = TextEditingController(text: widget.barang?.stok.toString() ?? '0');
  }
  @override void dispose() { kode.dispose(); nama.dispose(); stok.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.barang == null ? 'Tambah Barang' : 'Edit Barang')),
    body: Form(key: formKey, child: ListView(padding: const EdgeInsets.all(16), children: [
      TextFormField(controller: kode, decoration: const InputDecoration(labelText: 'Kode'),
        validator: (v) => v == null || v.trim().isEmpty ? 'Kode wajib diisi' : null),
      TextFormField(controller: nama, decoration: const InputDecoration(labelText: 'Nama'),
        validator: (v) => v == null || v.trim().isEmpty ? 'Nama wajib diisi' : null),
      TextFormField(controller: stok, decoration: const InputDecoration(labelText: 'Stok'),
        keyboardType: TextInputType.number,
        validator: (v) => int.tryParse(v ?? '') == null || int.parse(v!) < 0 ? 'Stok harus bilangan bulat >= 0' : null),
      const SizedBox(height: 20),
      FilledButton(onPressed: () {
        if (!formKey.currentState!.validate()) return;
        Navigator.pop(context, {'kode': kode.text.trim(), 'nama': nama.text.trim(), 'stok': int.parse(stok.text)});
      }, child: const Text('Simpan')),
    ])),
  );
}


class Mahasiswa {
  final int id;
  final String nim;
  final String nama;
  final String prodi;
  final String fakultas;
  final String angkatan;
  final String fotoUrl;
  final String profil;

  Mahasiswa({
    required this.id,
    required this.nim,
    required this.nama,
    required this.prodi,
    required this.fakultas,
    required this.angkatan,
    required this.fotoUrl,
    required this.profil,
  });

  factory Mahasiswa.fromJson(Map<String, dynamic> json) {
    return Mahasiswa(
      id: int.parse(json['id'].toString()),
      nim: json['nim'].toString(),
      nama: json['nama'].toString(),
      prodi: json['prodi'].toString(),
      fakultas: json['fakultas'].toString(),
      angkatan: json['angkatan'].toString(),
      fotoUrl: json['foto_url']?.toString() ?? '',
      profil: json['profil']?.toString() ?? '',
    );
  }
}

class MahasiswaApi {
  static const String url =
      'http://127.0.0.1:8000/mahasiswa.php';

  Future<List<Mahasiswa>> ambilData() async {
    final response = await http.get(Uri.parse(url));

    if (response.statusCode == 200) {
      final List data = jsonDecode(response.body);
      return data
          .map((item) => Mahasiswa.fromJson(item))
          .toList();
    } else {
      throw Exception('Gagal mengambil data mahasiswa');
    }
  }

  Future<void> tambah(Mahasiswa m, {Uint8List? fotoBytes}) async {
  final response = await http.post(
    Uri.parse(url),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({
      'nim': m.nim,
      'nama': m.nama,
      'prodi': m.prodi,
      'fakultas': m.fakultas,
      'angkatan': m.angkatan,
      'foto_url': m.fotoUrl,
      'foto_base64': fotoBytes == null ? null : base64Encode(fotoBytes),
      'profil': m.profil,
    }),
  );

  if (response.statusCode != 200) {
    throw Exception('Gagal menambahkan mahasiswa');
  }
}

Future<void> ubah(Mahasiswa m, {Uint8List? fotoBytes}) async {
  final response = await http.put(
    Uri.parse(url),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({
      'id': m.id,
      'nim': m.nim,
      'nama': m.nama,
      'prodi': m.prodi,
      'fakultas': m.fakultas,
      'angkatan': m.angkatan,
      'foto_url': m.fotoUrl,
      'foto_base64': fotoBytes == null ? null : base64Encode(fotoBytes),
      'profil': m.profil,
    }),
  );

  if (response.statusCode != 200) {
    throw Exception('Gagal mengubah mahasiswa');
  }
}

  Future<void> hapus(int id) async {
    final response = await http.delete(
      Uri.parse(url),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'id': id}),
    );

    if (response.statusCode != 200) {
      throw Exception('Gagal menghapus mahasiswa');
    }
  }
}


class MahasiswaPage extends StatefulWidget {
  const MahasiswaPage({super.key});

  @override
  State<MahasiswaPage> createState() => _MahasiswaPageState();
}

class _MahasiswaPageState extends State<MahasiswaPage> {
  final api = MahasiswaApi();
  late Future<List<Mahasiswa>> data;

  @override
  void initState() {
    super.initState();
    muatData();
  }

  void muatData() {
    data = api.ambilData();
  }

  Future<void> formMahasiswa({Mahasiswa? m}) async {
    final nim = TextEditingController(text: m?.nim ?? '');
    final nama = TextEditingController(text: m?.nama ?? '');
    final prodi = TextEditingController(text: m?.prodi ?? '');
    final fakultas = TextEditingController(text: m?.fakultas ?? '');
    final angkatan = TextEditingController(text: m?.angkatan ?? '2024');
    final foto = TextEditingController(text: m?.fotoUrl ?? '');
    XFile? fotoDipilih;
    Uint8List? fotoBytes;
    final profil = TextEditingController(text: m?.profil ?? '');

    final formKey = GlobalKey<FormState>();

    final hasil = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(m == null ? 'Tambah Mahasiswa' : 'Edit Mahasiswa'),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final item in [
                    [nim, 'NIM'],
                    [nama, 'Nama'],
                    [prodi, 'Program Studi'],
                    [fakultas, 'Fakultas'],
                    [angkatan, 'Angkatan'],
                    [profil, 'Profil'],
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: TextFormField(
                        controller: item[0] as TextEditingController,
                        decoration: InputDecoration(
                          labelText: item[1] as String,
                          border: const OutlineInputBorder(),
                        ),
                        validator: (v) =>
                            v == null || v.trim().isEmpty
                                ? 'Wajib diisi'
                                : null,
                      ),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final ImagePicker picker = ImagePicker();
                  final XFile? gambar = await picker.pickImage(
                    source: ImageSource.gallery,
                  );

                  if (gambar != null) {
                    fotoDipilih = gambar;
                     fotoBytes = await gambar.readAsBytes();
                  }
                },
                icon: const Icon(Icons.photo),
                label: const Text('Pilih Foto dari Laptop'),
              ),
            ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;

              final mahasiswa = Mahasiswa(
                id: m?.id ?? 0,
                nim: nim.text.trim(),
                nama: nama.text.trim(),
                prodi: prodi.text.trim(),
                fakultas: fakultas.text.trim(),
                angkatan: angkatan.text.trim(),
                fotoUrl: m?.fotoUrl ?? '',
                profil: profil.text.trim(),
              );

              try {
                if (m == null) {
                  await api.tambah(mahasiswa, fotoBytes: fotoBytes);
                } else {
                  await api.ubah(mahasiswa, fotoBytes: fotoBytes);
                }

                if (c.mounted) Navigator.pop(c, true);
              } catch (e) {
                if (c.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('$e')),
                  );
                }
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    nim.dispose();
    nama.dispose();
    prodi.dispose();
    fakultas.dispose();
    angkatan.dispose();
    foto.dispose();
    profil.dispose();

    if (hasil == true && mounted) {
      setState(muatData);
    }
  }

  Future<void> hapusMahasiswa(Mahasiswa m) async {
    final yakin = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Hapus Mahasiswa?'),
        content: Text('Yakin ingin menghapus ${m.nama}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (yakin == true) {
      try {
        await api.hapus(m.id);
        if (mounted) setState(muatData);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Data Mahasiswa'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: () => setState(muatData),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<Mahasiswa>>(
        future: data,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Text('Gagal memuat data: ${snapshot.error}'),
            );
          }

          final mahasiswa = snapshot.data ?? [];

          if (mahasiswa.isEmpty) {
            return const Center(
              child: Text('Belum ada data mahasiswa'),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: mahasiswa.length,
            itemBuilder: (context, index) {
              final m = mahasiswa[index];

              return Card(
                margin: const EdgeInsets.only(bottom: 14),
                elevation: 3,
                child: ListTile(
                  contentPadding: const EdgeInsets.all(12),
                  leading: ClipOval(
                    child: SizedBox(
                     width: 56,
                     height: 56,
                     child: m.fotoUrl.isEmpty
                         ? const Icon(Icons.person)
                         : Image.network(
                               m.fotoUrl,
                               fit: BoxFit.cover,
                               webHtmlElementStrategy:
                                  WebHtmlElementStrategy.prefer,
                               errorBuilder: (context, error, stackTrace) {
                                 return const Icon(Icons.person);
                               },
                             ),
                    ),
                  ),
                  title: Text(
                    m.nama,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(
                    '${m.nim}\n${m.prodi} • ${m.angkatan}',
                  ),
                  isThreeLine: true,
                  trailing: Wrap(
                    spacing: 0,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit, color: Colors.blue),
                        tooltip: 'Edit',
                        onPressed: () => formMahasiswa(m: m),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        tooltip: 'Hapus',
                        onPressed: () => hapusMahasiswa(m),
                      ),
                    ],
                  ),
                  onTap: () {
                    showDialog(
                      context: context,
                      builder: (c) => AlertDialog(
                        title: Text(m.nama),
                        content: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (m.fotoUrl.isNotEmpty)
                                Image.network(
                                  m.fotoUrl,
                                  height: 130,
                                  webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                                  errorBuilder: (_, __, ___) =>
                                      const Icon(Icons.person, size: 90),
                                ),
                              const SizedBox(height: 12),
                              Text('NIM: ${m.nim}'),
                              Text('Program Studi: ${m.prodi}'),
                              Text('Fakultas: ${m.fakultas}'),
                              Text('Angkatan: ${m.angkatan}'),
                              const SizedBox(height: 12),
                              Text('Profil: ${m.profil}'),
                            ],
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(c),
                            child: const Text('Tutup'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => formMahasiswa(),
        icon: const Icon(Icons.person_add),
        label: const Text('Tambah Mahasiswa'),
      ),
    );
  }
}
