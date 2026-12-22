import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import 'db.dart';
import 'export.dart';
import 'theme.dart';
import 'widgets.dart';

/// Veritabanı konumu penceresi. Veritabanı değiştiyse true döner (uygulama ekranları yeniden kurulmalı).
Future<bool> veriKonumuGoster(BuildContext context) async =>
    await showDialog<bool>(context: context, builder: (_) => const _VeriKonumuDialog()) ?? false;

class _VeriKonumuDialog extends StatefulWidget {
  const _VeriKonumuDialog();
  @override
  State<_VeriKonumuDialog> createState() => _VeriKonumuDialogState();
}

class _VeriKonumuDialogState extends State<_VeriKonumuDialog> {
  String? _hata;
  bool _calisiyor = false;
  String _varsayilan = '';

  @override
  void initState() {
    super.initState();
    Db.i.varsayilanYol().then((v) {
      if (mounted) setState(() => _varsayilan = v);
    });
  }

  bool get _varsayilanda => _varsayilan.isEmpty || Db.i.yol.toLowerCase() == _varsayilan.toLowerCase();

  Future<void> _calistir(Future<void> Function() f) async {
    setState(() {
      _calisiyor = true;
      _hata = null;
    });
    try {
      await f();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _hata = e.toString().replaceFirst('Exception: ', '');
          _calisiyor = false;
        });
      }
    }
  }

  Future<void> _ac() async {
    final f = await openFile(
      acceptedTypeGroups: [XTypeGroup(label: 'CBAM BOM veritabanı', extensions: const ['db'])],
      confirmButtonText: 'Aç',
    );
    if (f == null || !mounted) return;
    if (!await onayla(context, '${f.path}\n\nBu veritabanı açılsın mı? Uygulama bundan sonra hep bu dosyayı kullanır.', evet: 'Aç')) {
      return;
    }
    await _calistir(() => Db.i.baskaVeritabaniAc(f.path));
  }

  Future<void> _tasi() async {
    final klasor = await getDirectoryPath(confirmButtonText: 'Bu klasöre taşı');
    if (klasor == null || !mounted) return;
    if (!await onayla(context,
        'Veritabanı şu klasöre kopyalanacak ve uygulama bundan sonra oradakini kullanacak:\n$klasor\n\nEski dosya silinmez, yerinde kalır.',
        evet: 'Taşı')) {
      return;
    }
    await _calistir(() async {
      await Db.i.veritabaniniTasi(klasor);
    });
  }

  Future<void> _varsayilanaDon() async {
    if (!await onayla(context, 'Varsayılan konumdaki veritabanı açılsın mı?\n$_varsayilan', evet: 'Aç')) return;
    await _calistir(Db.i.varsayilanaDon);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return AlertDialog(
      title: const Text('Veri konumu'),
      content: SizedBox(
        width: 560,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Şu an kullanılan veritabanı', style: t.bodySmall),
          const SizedBox(height: 4),
          SelectableText(Db.i.yol, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Etiket(_varsayilanda ? 'Varsayılan konum' : 'Elle seçilmiş konum', renk: _varsayilanda ? kRenkBasari : kRenkUyari),
          const SizedBox(height: 16),
          Text(
            'Varsayılan konum sabittir (%APPDATA%\\CBAM_BOM). Yeni sürüm kurduğunda ya da projeyi başka klasöre aldığında değişmez.\n'
            'Excel çıktıları ve yedekler: Belgeler\\CBAM_BOM.',
            style: t.bodySmall,
          ),
          const SizedBox(height: 16),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton.icon(
              onPressed: _calisiyor ? null : () => klasordeGoster(Db.i.yol),
              icon: const Icon(Icons.folder_open_outlined, size: 18),
              label: const Text('Klasörde göster'),
            ),
            OutlinedButton.icon(
              onPressed: _calisiyor ? null : _ac,
              icon: const Icon(Icons.file_open_outlined, size: 18),
              label: const Text('Başka veritabanı aç…'),
            ),
            OutlinedButton.icon(
              onPressed: _calisiyor ? null : _tasi,
              icon: const Icon(Icons.drive_file_move_outline, size: 18),
              label: const Text('Başka klasöre taşı…'),
            ),
            if (!_varsayilanda)
              OutlinedButton.icon(
                onPressed: _calisiyor ? null : _varsayilanaDon,
                icon: const Icon(Icons.restore, size: 18),
                label: const Text('Varsayılana dön'),
              ),
          ]),
          if (_hata != null)
            Padding(padding: const EdgeInsets.only(top: 12), child: Text(_hata!, style: const TextStyle(color: kRenkHata))),
        ]),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Kapat'))],
    );
  }
}
