part of '../procode_app.dart';

/// Menyinkronkan halaman dengan server secara otomatis: berkala selama
/// halaman terlihat, dan setiap kali aplikasi dibuka kembali.
///
/// Sinkronisasi dilewati saat ada dialog/halaman lain di atasnya atau saat
/// pengguna sedang menyeret kartu. Hasil sinkronisasi dibuang bila tampilan
/// berubah selama data diambil, agar perubahan lokal tidak tertimpa data lama.
mixin _AutoSync<T extends StatefulWidget> on State<T> {
  static const syncInterval = Duration(seconds: 10);

  Timer? _syncTimer;
  AppLifecycleListener? _lifecycle;
  bool _syncing = false;
  int _interactions = 0;
  int _changeVersion = 0;

  /// Mengambil data terbaru dari server dan menerapkannya ke tampilan.
  /// Gunakan [isStale] sebelum menerapkan hasil.
  Future<void> syncFromServer(bool Function() isStale);

  void startAutoSync() {
    _syncTimer = Timer.periodic(syncInterval, (_) => requestSync());
    _lifecycle = AppLifecycleListener(onResume: requestSync);
  }

  /// Dipanggil saat pengguna mulai/selesai menyeret kartu.
  void beginInteraction() => _interactions++;
  void endInteraction() {
    if (_interactions > 0) _interactions--;
  }

  @override
  void setState(VoidCallback fn) {
    _changeVersion++;
    super.setState(fn);
  }

  Future<void> requestSync() async {
    if (!mounted || _syncing || _interactions > 0) return;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return;
    _syncing = true;
    final version = _changeVersion;
    try {
      await syncFromServer(
        () => !mounted || _interactions > 0 || version != _changeVersion,
      );
    } catch (_) {
      // Gangguan jaringan: data yang tampil tetap dipakai, dicoba lagi nanti.
    } finally {
      _syncing = false;
    }
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    _lifecycle?.dispose();
    super.dispose();
  }
}
