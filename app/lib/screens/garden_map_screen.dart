import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/client.dart';
import '../models/garden.dart';
import '../models/inventory.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/plant_photo.dart';
import 'plants_screen.dart' show PlantFormScreen, loadPlants;

/// Πόσα pixel πιάνει ένα τετραγωνάκι πριν από το ζουμ.
const double _cellPx = 40;

/// Ο χάρτης του κήπου ενός πελάτη: το οικόπεδο σε τετραγωνάκια, με το έδαφος
/// (μπετό, διάδρομοι, παρτέρια…) και τα φυτά στη θέση τους.
/// Ζουμ με δύο δάχτυλα ή ροδέλα, μετακίνηση με σύρσιμο, όπως στους χάρτες.
class GardenMapScreen extends StatefulWidget {
  const GardenMapScreen({super.key, required this.client});
  final Client client;

  @override
  State<GardenMapScreen> createState() => _GardenMapScreenState();
}

enum _Mode { plants, ground }

class _GardenMapScreenState extends State<GardenMapScreen> {
  GardenMap? _map;
  List<MapPlant> _plants = [];
  bool _loading = true;
  Object? _error;
  bool _missingTables = false;

  _Mode _mode = _Mode.plants;
  Ground _brush = grounds.first;
  MapPlant? _moving; // φυτό που περιμένει νέα θέση

  final _view = TransformationController();
  bool _fitted = false;

  // Αποθήκευση εδάφους λίγο μετά την τελευταία αλλαγή.
  Timer? _saveTimer;
  bool _dirty = false;
  bool _saving = false;

  // Βάψιμο με σύρσιμο (μόνο ένα δάχτυλο / ποντίκι).
  final _pointers = <int>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    if (_dirty) _saveCells();
    _view.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final row = await db.from('garden_maps').select().eq('client_id', widget.client.id).maybeSingle();
      final map = row == null ? null : GardenMap.fromMap(row);
      var plants = <MapPlant>[];
      if (map != null) plants = await _loadPlants(map.id);
      if (!mounted) return;
      setState(() {
        _map = map;
        _plants = plants;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      final s = '$e';
      setState(() {
        _loading = false;
        _missingTables = s.contains('garden_') &&
            (s.contains('PGRST205') || s.contains('42P01') || s.contains('does not exist') || s.contains('schema cache'));
        _error = e;
      });
    }
  }

  Future<List<MapPlant>> _loadPlants(String mapId) async {
    final rows = await db
        .from('garden_map_plants')
        .select('*, plants(*), garden_plant_tasks(*)')
        .eq('map_id', mapId)
        .order('created_at');
    return rows.map(MapPlant.fromMap).toList();
  }

  Future<void> _reloadPlants() async {
    final map = _map;
    if (map == null) return;
    try {
      final plants = await _loadPlants(map.id);
      if (mounted) setState(() => _plants = plants);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  // ------------------------------------------------------------ Έδαφος

  void _paintAt(Offset local) {
    final map = _map;
    if (map == null) return;
    final x = (local.dx / _cellPx).floor(), y = (local.dy / _cellPx).floor();
    if (x < 0 || y < 0 || x >= map.cols || y >= map.rows) return;
    if (map.setGround(x, y, _brush.code)) {
      setState(() => _dirty = true);
      _saveTimer?.cancel();
      _saveTimer = Timer(const Duration(milliseconds: 900), _saveCells);
    }
  }

  Future<void> _saveCells() async {
    final map = _map;
    if (map == null || !_dirty) return;
    _dirty = false;
    if (mounted) setState(() => _saving = true);
    try {
      await db.from('garden_maps').update({
        'cells': map.cells,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', map.id);
    } catch (e) {
      _dirty = true;
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ------------------------------------------------------------ Φυτά

  MapPlant? _plantAt(int x, int y) {
    for (final p in _plants.reversed) {
      if (p.covers(x, y)) return p;
    }
    return null;
  }

  Future<void> _tapCell(Offset local) async {
    final map = _map;
    if (map == null) return;
    final x = (local.dx / _cellPx).floor(), y = (local.dy / _cellPx).floor();
    if (x < 0 || y < 0 || x >= map.cols || y >= map.rows) return;

    final moving = _moving;
    if (moving != null) {
      await _moveTo(moving, x, y);
      return;
    }
    final existing = _plantAt(x, y);
    if (existing != null) {
      _openPlant(existing);
    } else if (map.groundAt(x, y) == groundOutside.code) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Αυτό το τετράγωνο είναι έξω από το οικόπεδο')));
    } else {
      _addPlant(x, y);
    }
  }

  Future<void> _addPlant(int x, int y) async {
    final map = _map!;
    final result = await showModalBottomSheet<_NewPlant>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _AddPlantSheet(map: map, x: x, y: y, ground: groundOf(map.groundAt(x, y))),
    );
    if (result == null) return;
    final w = math.min(result.w, map.cols - x), h = math.min(result.h, map.rows - y);
    try {
      await db.from('garden_map_plants').insert({
        'map_id': map.id,
        'plant_id': result.plant?.id,
        'label': nullIfEmpty(result.label),
        'notes': nullIfEmpty(result.notes),
        'x': x,
        'y': y,
        'w': w,
        'h': h,
      });
      await _reloadPlants();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _moveTo(MapPlant p, int x, int y) async {
    final map = _map!;
    final nx = math.min(x, map.cols - p.w), ny = math.min(y, map.rows - p.h);
    setState(() {
      _moving = null;
      p.x = nx;
      p.y = ny;
    });
    try {
      await db.from('garden_map_plants').update({'x': nx, 'y': ny}).eq('id', p.id);
    } catch (e) {
      if (mounted) showError(context, e);
      _reloadPlants();
    }
  }

  Future<void> _openPlant(MapPlant p) async {
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => MapPlantScreen(mapPlant: p, cellSizeM: _map!.cellSizeM, maxW: _map!.cols - p.x, maxH: _map!.rows - p.y)),
    );
    if (!mounted) return;
    if (result == 'move') {
      setState(() {
        _mode = _Mode.plants;
        _moving = p;
      });
    }
    _reloadPlants();
  }

  // ------------------------------------------------------------ Χάρτης

  Future<void> _createMap(int cols, int rows, double cell) async {
    try {
      await db.from('garden_maps').insert({
        'client_id': widget.client.id,
        'cols': cols,
        'rows': rows,
        'cell_size_m': cell,
        'cells': groundEmpty.code * (cols * rows),
      });
      _fitted = false;
      await _load();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  /// Καθαρίζει τον χάρτη: το έδαφος γίνεται ξανά «χώμα / κενό» και,
  /// αν το διαλέξει ο χρήστης, φεύγουν και τα φυτά με τις εργασίες τους.
  /// Το περίγραμμα («Εκτός οικοπέδου») μένει, εκτός αν ζητηθεί κι αυτό.
  Future<void> _clear() async {
    final map = _map!;
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Καθαρισμός χάρτη'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'ground'),
            child: const ListTile(
              leading: Icon(Icons.layers_clear_outlined),
              title: Text('Μόνο το έδαφος'),
              subtitle: Text('Σβήνει σπίτι, μπετά, διαδρόμους, παρτέρια. Μένουν το σχήμα του οικοπέδου και τα φυτά.'),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'all'),
            child: const ListTile(
              leading: Icon(Icons.delete_sweep_outlined),
              title: Text('Έδαφος και φυτά'),
              subtitle: Text('Σβήνει και όλα τα φυτά με τις εργασίες τους. Μένει μόνο το σχήμα του οικοπέδου.'),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'everything'),
            child: const ListTile(
              leading: Icon(Icons.restart_alt, color: AppColors.danger),
              title: Text('Όλα, και το σχήμα'),
              subtitle: Text('Ο χάρτης γίνεται άδειος, σαν καινούργιος.'),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text('Άκυρο'),
            ),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    final withPlants = choice != 'ground';
    if (withPlants && _plants.isNotEmpty) {
      if (!await confirmDelete(context, '${_plants.length} φυτών του χάρτη και των εργασιών τους')) return;
    }
    _saveTimer?.cancel();
    final keepOutline = choice != 'everything';
    final cleared = map.cells
        .split('')
        .map((c) => keepOutline && c == groundOutside.code ? c : groundEmpty.code)
        .join();
    try {
      if (withPlants) await db.from('garden_map_plants').delete().eq('map_id', map.id);
      await db.from('garden_maps').update({
        'cells': cleared,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', map.id);
      _dirty = false;
      if (!mounted) return;
      setState(() {
        map.cells = cleared;
        if (withPlants) _plants = [];
        _moving = null;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ο χάρτης καθαρίστηκε')));
      }
    } catch (e) {
      if (mounted) showError(context, e);
      _load();
    }
  }

  Future<void> _editSize() async {
    final map = _map!;
    final r = await showDialog<(int, int)>(
      context: context,
      builder: (_) => _SizeDialog(map: map),
    );
    if (r == null) return;
    final (cols, rows) = r;
    if (cols == map.cols && rows == map.rows) return;
    await _saveCells();
    try {
      // Πρώτα τα φυτά που θα έμεναν έξω: έρχονται στην άκρη του νέου χάρτη,
      // ώστε να μη χαθούν μαζί με τις εργασίες τους.
      for (final p in _plants) {
        final (x, y, w, h) = p.fittedTo(cols, rows);
        if (x == p.x && y == p.y && w == p.w && h == p.h) continue;
        await db.from('garden_map_plants').update({'x': x, 'y': y, 'w': w, 'h': h}).eq('id', p.id);
      }
      await db.from('garden_maps').update({
        'cols': cols,
        'rows': rows,
        'cells': map.resized(cols, rows),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', map.id);
      _fitted = false;
      await _load();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  void _fit(Size viewport) {
    final map = _map;
    if (map == null || _fitted || viewport.isEmpty) return;
    _fitted = true;
    final w = map.cols * _cellPx, h = map.rows * _cellPx;
    final s = math.min(viewport.width / w, viewport.height / h) * 0.94;
    final dx = (viewport.width - w * s) / 2, dy = (viewport.height - h * s) / 2;
    _view.value = Matrix4.identity()
      ..translateByDouble(dx, dy, 0, 1)
      ..scaleByDouble(s, s, 1, 1);
  }

  void _showList() {
    final items = [..._plants]..sort((a, b) {
        final c = b.pendingCount.compareTo(a.pendingCount);
        return c != 0 ? c : a.name.compareTo(b.name);
      });
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        builder: (ctx, scroll) => ListView(
          controller: scroll,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('Φυτά στον χάρτη (${items.length})',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Text('Δεν έχεις βάλει ακόμα φυτά. Πάτα ένα τετραγωνάκι με «+».',
                    style: TextStyle(color: AppColors.textMuted)),
              ),
            for (final p in items)
              ListTile(
                leading: PlantPhoto(p.plant?.photoUrl, width: 44, height: 44, radius: 22),
                title: Text(p.name),
                subtitle: Text(p.pendingCount == 0
                    ? 'Καμία εκκρεμότητα'
                    : '${p.pendingCount} ${p.pendingCount == 1 ? 'εργασία' : 'εργασίες'} να γίνουν'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.pop(ctx);
                  _openPlant(p);
                },
              ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ UI

  @override
  Widget build(BuildContext context) {
    final map = _map;
    return Scaffold(
      appBar: AppBar(
        title: Text('Χάρτης κήπου · ${widget.client.fullName}', overflow: TextOverflow.ellipsis),
        actions: [
          if (map != null) ...[
            IconButton(
              tooltip: 'Λίστα φυτών',
              icon: const Icon(Icons.format_list_bulleted),
              onPressed: _showList,
            ),
            IconButton(
              tooltip: 'Όλος ο χάρτης',
              icon: const Icon(Icons.fit_screen_outlined),
              onPressed: () => setState(() => _fitted = false),
            ),
            IconButton(
              tooltip: 'Μέγεθος οικοπέδου',
              icon: const Icon(Icons.straighten),
              onPressed: _editSize,
            ),
            IconButton(
              tooltip: 'Καθαρισμός χάρτη',
              icon: const Icon(Icons.cleaning_services_outlined),
              onPressed: _clear,
            ),
          ],
          const SizedBox(width: 4),
        ],
      ),
      body: _body(map),
    );
  }

  Widget _body(GardenMap? map) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _missingTables
                ? 'Ο χάρτης χρειάζεται τους νέους πίνακες στη βάση.\n'
                    'Τρέξε το αρχείο supabase/009_garden_map.sql στη Supabase (SQL Editor) και ξαναμπές.'
                : 'Σφάλμα φόρτωσης: $_error',
            textAlign: TextAlign.center,
            style: TextStyle(color: _missingTables ? AppColors.textMuted : AppColors.danger),
          ),
        ),
      );
    }
    if (map == null) return _SetupView(onCreate: _createMap);

    return Column(
      children: [
        _toolbar(map),
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            if (!_fitted) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) setState(() => _fit(box.biggest));
              });
            }
            return ClipRect(
              child: Container(
                color: const Color(0xFFE9ECE4),
                child: InteractiveViewer(
                  transformationController: _view,
                  constrained: false,
                  minScale: 0.1,
                  maxScale: 8,
                  boundaryMargin: const EdgeInsets.all(400),
                  panEnabled: _mode == _Mode.plants,
                  child: _canvas(map),
                ),
              ),
            );
          }),
        ),
        if (_mode == _Mode.ground) _palette() else _legend(),
      ],
    );
  }

  Widget _toolbar(GardenMap map) {
    final moving = _moving;
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: moving != null
          ? Row(
              children: [
                const Icon(Icons.open_with, color: AppColors.green),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Πάτα το νέο σημείο για: ${moving.name}',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                TextButton(onPressed: () => setState(() => _moving = null), child: const Text('Άκυρο')),
              ],
            )
          : Row(
              children: [
                SegmentedButton<_Mode>(
                  segments: const [
                    ButtonSegment(value: _Mode.plants, icon: Icon(Icons.park_outlined), label: Text('Φυτά')),
                    ButtonSegment(value: _Mode.ground, icon: Icon(Icons.layers_outlined), label: Text('Έδαφος')),
                  ],
                  selected: {_mode},
                  showSelectedIcon: false,
                  onSelectionChanged: (s) {
                    _saveCells();
                    setState(() => _mode = s.first);
                  },
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _saving
                        ? 'Αποθήκευση…'
                        : '${map.areaLabel}\nκάθε τετράγωνο ${_fmtM(map.cellSizeM)} μ.',
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _canvas(GardenMap map) {
    final size = Size(map.cols * _cellPx, map.rows * _cellPx);
    final painting = _mode == _Mode.ground;
    final grid = CustomPaint(
      size: size,
      painter: _GroundPainter(map: map, plants: _plants, showPlus: !painting),
    );
    return SizedBox.fromSize(
      size: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (painting)
            // Listener: δεν «παλεύει» με το ζουμ, οπότε με ένα δάχτυλο βάφει
            // και με δύο κάνει ζουμ.
            Listener(
              onPointerDown: (e) {
                _pointers.add(e.pointer);
                if (_pointers.length == 1) _paintAt(e.localPosition);
              },
              onPointerMove: (e) {
                if (_pointers.length == 1) _paintAt(e.localPosition);
              },
              onPointerUp: (e) => _pointers.remove(e.pointer),
              onPointerCancel: (e) => _pointers.remove(e.pointer),
              child: grid,
            )
          else
            GestureDetector(onTapUp: (d) => _tapCell(d.localPosition), child: grid),
          for (final p in _plants)
            Positioned(
              left: p.x * _cellPx,
              top: p.y * _cellPx,
              width: p.w * _cellPx,
              height: p.h * _cellPx,
              child: IgnorePointer(
                ignoring: painting || _moving != null,
                child: Opacity(
                  opacity: painting ? 0.45 : (_moving != null && _moving != p ? 0.6 : 1),
                  child: _PlantMarker(
                    plant: p,
                    highlighted: _moving == p,
                    onTap: () => _openPlant(p),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _palette() {
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Διάλεξε είδος και πάτα ή σύρε πάνω στα τετραγωνάκια. Δύο δάχτυλα για ζουμ.',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final g in grounds)
                  ChoiceChip(
                    selected: _brush == g,
                    onSelected: (_) => setState(() => _brush = g),
                    avatar: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: g.color,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: Colors.black26),
                      ),
                    ),
                    label: Text(g.label),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _legend() {
    final used = _map!.cells.split('').toSet();
    final shown = grounds.where((g) => g != groundEmpty && g != groundOutside && used.contains(g.code)).toList();
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      child: SafeArea(
        top: false,
        child: shown.isEmpty
            ? const Text(
                'Πάτα «+» σε ένα τετραγωνάκι για να βάλεις φυτό. '
                'Στο «Έδαφος» σημειώνεις σπίτι, μπετά, διαδρόμους και παρτέρια.',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              )
            : Wrap(
                spacing: 14,
                runSpacing: 6,
                children: [
                  for (final g in shown)
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(color: g.color, borderRadius: BorderRadius.circular(3)),
                      ),
                      const SizedBox(width: 5),
                      Text(g.label, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                    ]),
                ],
              ),
      ),
    );
  }
}

String _fmtM(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString().replaceAll('.', ',');

/// Ζωγραφίζει το έδαφος, τις γραμμές του κανάβου και τα «+» στα ελεύθερα τετράγωνα.
class _GroundPainter extends CustomPainter {
  _GroundPainter({required this.map, required this.plants, required this.showPlus})
      : _cells = map.cells,
        _plantKey = plants.map((p) => '${p.x},${p.y},${p.w},${p.h}').join(';');

  final GardenMap map;
  final List<MapPlant> plants;
  final bool showPlus;
  final String _cells;
  final String _plantKey;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint();
    final hatch = Paint()
      ..color = Colors.black.withValues(alpha: 0.10)
      ..strokeWidth = 1;
    for (var y = 0; y < map.rows; y++) {
      for (var x = 0; x < map.cols; x++) {
        final code = map.groundAt(x, y);
        final rect = Rect.fromLTWH(x * _cellPx, y * _cellPx, _cellPx, _cellPx);
        fill.color = groundOf(code).color;
        canvas.drawRect(rect, fill);
        if (code == groundOutside.code) {
          // Διαγράμμιση: «εδώ δεν είναι το κτήμα».
          canvas.drawLine(rect.bottomLeft, rect.topRight, hatch);
          canvas.drawLine(rect.centerLeft, rect.topCenter, hatch);
          canvas.drawLine(rect.bottomCenter, rect.centerRight, hatch);
        }
      }
    }

    // Λεπτές γραμμές κανάβου, πιο έντονες κάθε 5 τετράγωνα.
    final thin = Paint()
      ..color = Colors.black.withValues(alpha: 0.08)
      ..strokeWidth = 1;
    final bold = Paint()
      ..color = Colors.black.withValues(alpha: 0.18)
      ..strokeWidth = 1.4;
    for (var x = 0; x <= map.cols; x++) {
      canvas.drawLine(Offset(x * _cellPx, 0), Offset(x * _cellPx, size.height), x % 5 == 0 ? bold : thin);
    }
    for (var y = 0; y <= map.rows; y++) {
      canvas.drawLine(Offset(0, y * _cellPx), Offset(size.width, y * _cellPx), y % 5 == 0 ? bold : thin);
    }

    if (showPlus) {
      final plus = Paint()
        ..color = Colors.black.withValues(alpha: 0.22)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      final taken = <int>{};
      for (final p in plants) {
        for (var y = p.y; y < p.y + p.h; y++) {
          for (var x = p.x; x < p.x + p.w; x++) {
            taken.add(y * map.cols + x);
          }
        }
      }
      const arm = _cellPx * 0.14;
      for (var y = 0; y < map.rows; y++) {
        for (var x = 0; x < map.cols; x++) {
          final code = map.groundAt(x, y);
          // Όχι «+» πάνω στο σπίτι, την πισίνα, τον δρόμο και έξω από το οικόπεδο.
          if (taken.contains(y * map.cols + x) || const {'h', 'w', 'r', 'x'}.contains(code)) continue;
          final c = Offset((x + 0.5) * _cellPx, (y + 0.5) * _cellPx);
          canvas.drawLine(c.translate(-arm, 0), c.translate(arm, 0), plus);
          canvas.drawLine(c.translate(0, -arm), c.translate(0, arm), plus);
        }
      }
    }

    // Περίγραμμα οικοπέδου
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = const Color(0xFF3E453C),
    );
  }

  @override
  bool shouldRepaint(_GroundPainter old) =>
      old._cells != _cells || old._plantKey != _plantKey || old.showPlus != showPlus ||
      old.map.cols != map.cols || old.map.rows != map.rows;
}

/// Ένα φυτό πάνω στον χάρτη: στρογγυλή φωτογραφία, όνομα και κουκκίδα
/// με τις εκκρεμείς εργασίες.
class _PlantMarker extends StatelessWidget {
  const _PlantMarker({required this.plant, required this.onTap, this.highlighted = false});
  final MapPlant plant;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final pending = plant.pendingCount;
    final overdue = plant.tasks.any((t) => t.overdue);
    return GestureDetector(
      onTap: onTap,
      child: LayoutBuilder(builder: (context, box) {
        final d = math.min(box.maxWidth, box.maxHeight) - 4;
        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Container(
              width: box.maxWidth - 4,
              height: box.maxHeight - 4,
              decoration: BoxDecoration(
                color: const Color(0xFF4F8A3C).withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(d / 2),
                border: Border.all(
                  color: highlighted ? Colors.orange : const Color(0xFF2F6B3F),
                  width: highlighted ? 3 : 2,
                ),
              ),
            ),
            SizedBox(
              width: d * 0.78,
              height: d * 0.78,
              child: PlantPhoto(plant.plant?.photoUrl, radius: d, icon: Icons.park),
            ),
            // Το όνομα μένει μέσα στο πλαίσιο του φυτού, ώστε το πάτημα
            // πάνω του να ανοίγει το φυτό.
            Positioned(
              bottom: 0,
              child: Container(
                constraints: BoxConstraints(maxWidth: box.maxWidth),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(6),
                  boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 2)],
                ),
                child: Text(
                  plant.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: AppColors.text),
                ),
              ),
            ),
            if (pending > 0)
              Positioned(
                top: -4,
                right: -4,
                child: Container(
                  width: 16,
                  height: 16,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: overdue ? AppColors.danger : const Color(0xFFE08A1E),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: Text('$pending',
                      style: const TextStyle(fontSize: 9, color: Colors.white, fontWeight: FontWeight.w700)),
                ),
              ),
          ],
        );
      }),
    );
  }
}

// ---------------------------------------------------------------- Νέος χάρτης

class _SetupView extends StatefulWidget {
  const _SetupView({required this.onCreate});
  final Future<void> Function(int cols, int rows, double cell) onCreate;

  @override
  State<_SetupView> createState() => _SetupViewState();
}

class _SetupViewState extends State<_SetupView> {
  final _w = TextEditingController(text: '15');
  final _h = TextEditingController(text: '20');
  double _cell = 1;
  bool _busy = false;

  @override
  void dispose() {
    _w.dispose();
    _h.dispose();
    super.dispose();
  }

  double? _num(TextEditingController c) => double.tryParse(c.text.trim().replaceAll(',', '.'));

  @override
  Widget build(BuildContext context) {
    final w = _num(_w), h = _num(_h);
    final cols = w == null ? 0 : (w / _cell).ceil(), rows = h == null ? 0 : (h / _cell).ceil();
    final ok = cols > 0 && rows > 0 && cols <= 200 && rows <= 200;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Icon(Icons.map_outlined, size: 48, color: AppColors.green),
        const SizedBox(height: 12),
        const Text('Νέος χάρτης κήπου',
            textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        const Text(
          'Δώσε περίπου τις διαστάσεις του οικοπέδου. Μπορείς να τις αλλάξεις αργότερα.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textMuted),
        ),
        const SizedBox(height: 20),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _w,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Πλάτος (μ.)'),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _h,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Μήκος (μ.)'),
              onChanged: (_) => setState(() {}),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        const Text('Μέγεθος τετραγώνου', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        SegmentedButton<double>(
          segments: const [
            ButtonSegment(value: 0.5, label: Text('0,5 μ.')),
            ButtonSegment(value: 1, label: Text('1 μ.')),
            ButtonSegment(value: 2, label: Text('2 μ.')),
          ],
          selected: {_cell},
          onSelectionChanged: (s) => setState(() => _cell = s.first),
        ),
        const SizedBox(height: 8),
        Text(
          ok
              ? '$cols × $rows τετράγωνα (${(w! * h!).round()} τ.μ.). Μικρότερο τετράγωνο = πιο ακριβής θέση για μικρά φυτά.'
              : 'Γράψε πλάτος και μήκος (έως ${(200 * _cell).toInt()} μ.).',
          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: !ok || _busy
              ? null
              : () async {
                  setState(() => _busy = true);
                  await widget.onCreate(cols, rows, _cell);
                  if (mounted) setState(() => _busy = false);
                },
          child: const Text('Δημιουργία χάρτη'),
        ),
      ],
    );
  }
}

class _SizeDialog extends StatefulWidget {
  const _SizeDialog({required this.map});
  final GardenMap map;

  @override
  State<_SizeDialog> createState() => _SizeDialogState();
}

class _SizeDialogState extends State<_SizeDialog> {
  late final _w = TextEditingController(text: _fmtM(widget.map.cols * widget.map.cellSizeM));
  late final _h = TextEditingController(text: _fmtM(widget.map.rows * widget.map.cellSizeM));

  @override
  void dispose() {
    _w.dispose();
    _h.dispose();
    super.dispose();
  }

  int? _cells(TextEditingController c) {
    final v = double.tryParse(c.text.trim().replaceAll(',', '.'));
    if (v == null || v <= 0) return null;
    final n = (v / widget.map.cellSizeM).ceil();
    return n > 200 ? null : n;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Μέγεθος οικοπέδου'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _w,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Πλάτος (μ.)'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _h,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Μήκος (μ.)'),
          ),
          const SizedBox(height: 10),
          const Text('Αν μικρύνει, χάνεται το έδαφος δεξιά ή κάτω από το νέο όριο. Τα φυτά έρχονται στην άκρη.',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Άκυρο')),
        TextButton(
          onPressed: () {
            final c = _cells(_w), r = _cells(_h);
            if (c == null || r == null) return;
            Navigator.pop(context, (c, r));
          },
          child: const Text('Αποθήκευση'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- Νέο φυτό

class _NewPlant {
  _NewPlant(this.plant, this.w, this.h, this.label, this.notes);
  final Plant? plant;
  final int w, h;
  final String label, notes;
}

class _AddPlantSheet extends StatefulWidget {
  const _AddPlantSheet({required this.map, required this.x, required this.y, required this.ground});
  final GardenMap map;
  final int x, y;
  final Ground ground;

  @override
  State<_AddPlantSheet> createState() => _AddPlantSheetState();
}

class _AddPlantSheetState extends State<_AddPlantSheet> {
  late Future<List<Plant>> _catalog = loadPlants();
  String _q = '';
  Plant? _picked;
  int _w = 1, _h = 1;
  bool _missingName = false;
  final _label = TextEditingController();
  final _notes = TextEditingController();

  @override
  void dispose() {
    _label.dispose();
    _notes.dispose();
    super.dispose();
  }

  int get _maxW => widget.map.cols - widget.x;
  int get _maxH => widget.map.rows - widget.y;

  @override
  Widget build(BuildContext context) {
    final cell = widget.map.cellSizeM;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.8,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Text(_picked == null ? 'Ποιο φυτό είναι εδώ;' : _picked!.name,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Τετράγωνο ${widget.x + 1}, ${widget.y + 1} · ${widget.ground.label}',
                style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
            ),
            Expanded(child: _picked == null ? _pickList() : _details(cell)),
          ],
        ),
      ),
    );
  }

  Widget _pickList() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SearchField(hint: 'Αναζήτηση φυτού', onChanged: (v) => setState(() => _q = v)),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: FutureBuilder<List<Plant>>(
            future: _catalog,
            builder: (context, snap) {
              if (snap.hasError) {
                return Center(
                  child: TextButton(
                    onPressed: () => setState(() => _catalog = loadPlants()),
                    child: Text('Σφάλμα: ${snap.error}. Ξαναδοκίμασε'),
                  ),
                );
              }
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final q = normalizeGreek(_q);
              final list = snap.data!
                  .where((p) => q.isEmpty || normalizeGreek('${p.name} ${p.kind ?? ''} ${p.scientificName ?? ''}').contains(q))
                  .toList();
              return ListView(
                children: [
                  ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: AppColors.greenSoft,
                      child: Icon(Icons.edit_outlined, color: AppColors.green),
                    ),
                    title: const Text('Φυτό που δεν είναι στο αρχείο'),
                    subtitle: const Text('Γράφεις μόνο ένα όνομα'),
                    onTap: () => setState(() => _picked = Plant(name: 'Άλλο φυτό')),
                  ),
                  for (final p in list)
                    ListTile(
                      leading: PlantPhoto(p.photoUrl, width: 44, height: 44, radius: 22),
                      title: Text(p.name),
                      subtitle: p.kind == null ? null : Text(p.kind!),
                      onTap: () => setState(() {
                        _picked = p;
                        // Τα δέντρα πιάνουν συνήθως περισσότερο χώρο.
                        final big = p.kind == 'Δέντρο' || p.kind == 'Οπωροφόρο' || p.kind == 'Φοίνικας & κύκας';
                        final n = big ? math.max(1, (3 / widget.map.cellSizeM).round()) : 1;
                        _w = math.min(n, _maxW);
                        _h = math.min(n, _maxH);
                      }),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _details(double cell) {
    final custom = _picked!.id == null;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      children: [
        if (!custom)
          Row(children: [
            PlantPhoto(_picked!.photoUrl, width: 64, height: 64, radius: 32),
            const SizedBox(width: 12),
            Expanded(child: Text(_picked!.kind ?? '', style: const TextStyle(color: AppColors.textMuted))),
            TextButton(onPressed: () => setState(() => _picked = null), child: const Text('Αλλαγή')),
          ]),
        const SizedBox(height: 12),
        const Text('Πόσο χώρο πιάνει', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        _Stepper(
          label: 'Πλάτος',
          value: _w,
          max: _maxW,
          unit: cell,
          onChanged: (v) => setState(() => _w = v),
        ),
        _Stepper(
          label: 'Μήκος',
          value: _h,
          max: _maxH,
          unit: cell,
          onChanged: (v) => setState(() => _h = v),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _label,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) {
            if (_missingName) setState(() => _missingName = false);
          },
          decoration: InputDecoration(
            errorText: _missingName ? 'Γράψε όνομα για το φυτό' : null,
            labelText: custom ? 'Όνομα φυτού' : 'Όνομα στον χάρτη (προαιρετικό)',
            hintText: custom ? 'π.χ. Αγιόκλημα' : 'π.χ. Λεμονιά δίπλα στην πόρτα',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _notes,
          minLines: 2,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Σημειώσεις (προαιρετικό)'),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          icon: const Icon(Icons.add_location_alt_outlined),
          label: const Text('Τοποθέτηση στον χάρτη'),
          onPressed: () {
            if (custom && _label.text.trim().isEmpty) {
              // Μέσα στο πεδίο: ένα snackbar θα κρυβόταν πίσω από αυτό το φύλλο.
              setState(() => _missingName = true);
              return;
            }
            Navigator.pop(context, _NewPlant(custom ? null : _picked, _w, _h, _label.text, _notes.text));
          },
        ),
      ],
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.label, required this.value, required this.max, required this.unit, required this.onChanged});
  final String label;
  final int value, max;
  final double unit;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 70, child: Text(label, style: const TextStyle(color: AppColors.textMuted))),
        IconButton(
          onPressed: value > 1 ? () => onChanged(value - 1) : null,
          icon: const Icon(Icons.remove_circle_outline),
        ),
        SizedBox(
          width: 90,
          child: Text(
            '$value ${value == 1 ? 'τετρ.' : 'τετρ.'} (${_fmtM(value * unit)} μ.)',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ),
        IconButton(
          onPressed: value < max ? () => onChanged(value + 1) : null,
          icon: const Icon(Icons.add_circle_outline),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- Ένα φυτό

/// Η σελίδα ενός φυτού του χάρτη: φωτογραφία, τι έγινε και τι πρέπει να γίνει.
/// Επιστρέφει 'move' αν ο χρήστης θέλει να το μετακινήσει στον χάρτη.
class MapPlantScreen extends StatefulWidget {
  const MapPlantScreen({
    super.key,
    required this.mapPlant,
    required this.cellSizeM,
    required this.maxW,
    required this.maxH,
  });
  final MapPlant mapPlant;
  final double cellSizeM;
  final int maxW, maxH;

  @override
  State<MapPlantScreen> createState() => _MapPlantScreenState();
}

const _quickTasks = ['Κλάδεμα', 'Λίπανση', 'Ψεκασμός', 'Πότισμα', 'Σκάλισμα', 'Καθάρισμα'];

class _MapPlantScreenState extends State<MapPlantScreen> {
  MapPlant get p => widget.mapPlant;
  late List<PlantTask> _tasks = [...p.tasks];
  final _input = TextEditingController();
  DateTime? _due;
  bool _busy = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _reloadTasks() async {
    final rows = await db.from('garden_plant_tasks').select().eq('map_plant_id', p.id);
    if (!mounted) return;
    setState(() => _tasks = sortTasks(rows.map(PlantTask.fromMap).toList()));
  }

  Future<void> _add({required bool done, String? text}) async {
    final t = (text ?? _input.text).trim();
    if (t.isEmpty) return;
    setState(() => _busy = true);
    try {
      await db.from('garden_plant_tasks').insert({
        'map_plant_id': p.id,
        'text': t,
        'done': done,
        if (done) 'done_on': isoDate(DateTime.now()),
        if (!done && _due != null) 'due_on': isoDate(_due!),
      });
      _input.clear();
      _due = null;
      await _reloadTasks();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggle(PlantTask t) async {
    try {
      await db.from('garden_plant_tasks').update({
        'done': !t.done,
        'done_on': t.done ? null : isoDate(DateTime.now()),
      }).eq('id', t.id);
      await _reloadTasks();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _deleteTask(PlantTask t) async {
    if (!await confirmDelete(context, 'εργασίας')) return;
    try {
      await db.from('garden_plant_tasks').delete().eq('id', t.id);
      await _reloadTasks();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _pickDue() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _due ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 3),
    );
    if (d != null) setState(() => _due = d);
  }

  /// Ο οδηγός φροντίδας από το αρχείο. Μετά από αλλαγή τον ξαναφορτώνουμε,
  /// αλλιώς ένα δεύτερο άνοιγμα θα έγραφε πάλι τα παλιά στοιχεία.
  Future<void> _openGuide(Plant plant) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => PlantFormScreen(plant: plant)),
    );
    if (changed != true) return;
    try {
      final row = await db.from('plants').select().eq('id', plant.id!).maybeSingle();
      if (mounted) setState(() => p.plant = row == null ? null : Plant.fromMap(row));
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _resize() async {
    var w = p.w, h = p.h;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Πόσο χώρο πιάνει'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            _Stepper(label: 'Πλάτος', value: w, max: widget.maxW, unit: widget.cellSizeM, onChanged: (v) => set(() => w = v)),
            _Stepper(label: 'Μήκος', value: h, max: widget.maxH, unit: widget.cellSizeM, onChanged: (v) => set(() => h = v)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Άκυρο')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Αποθήκευση')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await db.from('garden_map_plants').update({'w': w, 'h': h}).eq('id', p.id);
      setState(() {
        p.w = w;
        p.h = h;
      });
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _remove() async {
    if (!await confirmDelete(context, 'φυτού από τον χάρτη (μαζί με τις εργασίες του)')) return;
    try {
      await db.from('garden_map_plants').delete().eq('id', p.id);
      if (mounted) Navigator.pop(context, 'deleted');
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final plant = p.plant;
    final pending = _tasks.where((t) => !t.done).toList();
    final done = _tasks.where((t) => t.done).toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(p.name, overflow: TextOverflow.ellipsis),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              switch (v) {
                case 'move':
                  Navigator.pop(context, 'move');
                case 'resize':
                  _resize();
                case 'delete':
                  _remove();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'move', child: Text('Μετακίνηση στον χάρτη')),
              PopupMenuItem(value: 'resize', child: Text('Αλλαγή μεγέθους')),
              PopupMenuItem(value: 'delete', child: Text('Αφαίρεση από τον χάρτη')),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: plant?.photoUrl == null
                    ? null
                    : () => PlantPhotoViewer.open(context,
                        photoRef: plant!.photoUrl!, title: plant.name, credit: plant.photoCredit),
                child: PlantPhoto(plant?.photoUrl, width: 96, height: 96, radius: 16),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (plant != null && p.label != null)
                      Text(plant.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                    if (plant?.kind != null)
                      Text(plant!.kind!, style: const TextStyle(color: AppColors.textMuted)),
                    const SizedBox(height: 4),
                    Text(
                      'Θέση ${p.x + 1}, ${p.y + 1} · πιάνει ${_fmtM(p.w * widget.cellSizeM)} × ${_fmtM(p.h * widget.cellSizeM)} μ.',
                      style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                    ),
                    if (plant != null && plant.pruneMonths.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text('Κλάδεμα: ${formatMonths(plant.pruneMonths)}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: plant.pruneThisMonth ? FontWeight.w700 : FontWeight.normal,
                            color: plant.pruneThisMonth ? const Color(0xFFB45309) : AppColors.textMuted,
                          )),
                    ],
                    if (plant?.id != null)
                      TextButton.icon(
                        style: TextButton.styleFrom(padding: EdgeInsets.zero),
                        onPressed: () => _openGuide(plant!),
                        icon: const Icon(Icons.menu_book_outlined, size: 18),
                        label: const Text('Οδηγός φροντίδας'),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (p.notes != null) ...[
            const SizedBox(height: 12),
            Text(p.notes!, style: const TextStyle(color: AppColors.textMuted)),
          ],
          const SizedBox(height: 20),
          const Text('Νέα εργασία', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final q in _quickTasks)
                ActionChip(label: Text(q), onPressed: () => setState(() => _input.text = q)),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _input,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'π.χ. Ψεκασμός για βαμβακάδα'),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : () => _add(done: false),
                  icon: const Icon(Icons.schedule),
                  label: Text(_due == null ? 'Να γίνει' : 'Να γίνει ${formatDate(_due!)}'),
                ),
              ),
              IconButton(
                tooltip: 'Πότε να γίνει',
                onPressed: _pickDue,
                icon: Icon(Icons.event, color: _due == null ? AppColors.textMuted : AppColors.green),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _busy ? null : () => _add(done: true),
                  icon: const Icon(Icons.check),
                  label: const Text('Έγινε σήμερα'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text('Να γίνουν (${pending.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          if (pending.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('Καμία εκκρεμότητα', style: TextStyle(color: AppColors.textMuted)),
            ),
          for (final t in pending) _taskTile(t),
          const SizedBox(height: 20),
          Text('Έγιναν (${done.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          if (done.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('Δεν έχει καταγραφεί ακόμα εργασία', style: TextStyle(color: AppColors.textMuted)),
            ),
          for (final t in done) _taskTile(t),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _taskTile(PlantTask t) {
    final sub = t.done
        ? (t.doneOn == null ? null : 'Έγινε ${formatDate(t.doneOn!)}')
        : (t.dueOn == null ? null : '${t.overdue ? 'Έπρεπε' : 'Να γίνει'} ${formatDate(t.dueOn!)}');
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Checkbox(value: t.done, onChanged: (_) => _toggle(t)),
      title: Text(t.text,
          style: TextStyle(color: t.done ? AppColors.textMuted : AppColors.text)),
      subtitle: sub == null
          ? null
          : Text(sub, style: TextStyle(color: t.overdue ? AppColors.danger : AppColors.textMuted)),
      trailing: IconButton(
        tooltip: 'Διαγραφή',
        icon: const Icon(Icons.delete_outline, color: AppColors.textMuted),
        onPressed: () => _deleteTask(t),
      ),
    );
  }
}
