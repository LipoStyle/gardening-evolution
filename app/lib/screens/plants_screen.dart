import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/inventory.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/layout.dart';
import '../widgets/plant_photo.dart';
import 'entity_list_screen.dart';

Future<List<Plant>> loadPlants() async {
  final rows = await db.from('plants').select().order('name');
  return rows.map(Plant.fromMap).toList();
}

class PlantsScreen extends StatelessWidget {
  const PlantsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return EntityListScreen<Plant>(
      title: 'Δέντρα & Φυτά',
      addTooltip: 'Νέο φυτό',
      searchHint: 'Αναζήτηση δέντρου ή φυτού',
      emptyText: 'Δεν έχεις προσθέσει ακόμα δέντρα ή φυτά.\nΠάτα το + για να βάλεις το πρώτο.',
      load: loadPlants,
      searchText: (p) => '${p.name} ${p.scientificName ?? ''} ${p.kind ?? ''}',
      filters: [
        ('_now', 'Κλάδεμα αυτόν τον μήνα'),
        for (final k in plantKinds) (k, k),
      ],
      matchesFilter: (p, key) => key == '_now' ? p.pruneThisMonth : p.kind == key,
      itemBuilder: (context, p, onTap) => ItemCard(
        icon: Icons.park_outlined,
        leading: p.photoUrl == null ? null : PlantPhoto(p.photoUrl, width: 52, height: 52),
        title: p.name,
        subtitle: nullIfEmpty([p.scientificName, p.kind].whereType<String>().join(' · ')),
        extra: 'Κλάδεμα: ${formatMonths(p.pruneMonths)}',
        trailing: p.pruneThisMonth
            ? const Pill('Αυτόν τον μήνα', fg: Colors.white, bg: AppColors.green)
            : null,
        onTap: onTap,
      ),
      openForm: (context, p) => Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => PlantFormScreen(plant: p)),
      ),
    );
  }
}

class PlantFormScreen extends StatefulWidget {
  const PlantFormScreen({super.key, this.plant});
  final Plant? plant;

  @override
  State<PlantFormScreen> createState() => _PlantFormScreenState();
}

class _PlantFormScreenState extends State<PlantFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.plant?.name);
  late final _sci = TextEditingController(text: widget.plant?.scientificName);
  late final _pruning = TextEditingController(text: widget.plant?.pruning);
  late final _watering = TextEditingController(text: widget.plant?.watering);
  late final _fert = TextEditingController(text: widget.plant?.fertilizing);
  late final _diseases = TextEditingController(text: widget.plant?.diseases);
  late final _sun = TextEditingController(text: widget.plant?.sunSoil);
  late final _notes = TextEditingController(text: widget.plant?.notes);
  late String? _kind = widget.plant?.kind;
  late final Set<int> _months = {...?widget.plant?.pruneMonths};
  late String? _photo = widget.plant?.photoUrl;
  late String? _photoCredit = widget.plant?.photoCredit;
  bool _uploading = false;
  bool _saving = false;

  /// Φωτογραφίες που ανέβηκαν σε αυτή τη φόρμα: όσες δεν κρατηθούν
  /// σβήνονται από τη Supabase, για να μη μένουν άχρηστα αρχεία.
  final List<String> _uploadedHere = [];
  bool _saved = false;

  bool get _isNew => widget.plant?.id == null;

  bool get _photoChanged => _photo != widget.plant?.photoUrl || _photoCredit != widget.plant?.photoCredit;

  @override
  void dispose() {
    if (!_saved) {
      // Έφυγες χωρίς αποθήκευση: σβήσε ό,τι ανέβηκε εδώ.
      _uploadedHere.forEach(deleteStoredPhoto);
    }
    for (final c in [_name, _sci, _pruning, _watering, _fert, _diseases, _sun, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final data = Plant(
      name: _name.text.trim(),
      scientificName: nullIfEmpty(_sci.text),
      kind: _kind,
      pruneMonths: (_months.toList()..sort()),
      pruning: nullIfEmpty(_pruning.text),
      watering: nullIfEmpty(_watering.text),
      fertilizing: nullIfEmpty(_fert.text),
      diseases: nullIfEmpty(_diseases.text),
      sunSoil: nullIfEmpty(_sun.text),
      notes: nullIfEmpty(_notes.text),
      photoUrl: _photo,
      photoCredit: _photoCredit,
    ).toMap(withPhoto: _photoChanged);
    try {
      if (_isNew) {
        await db.from('plants').insert(data);
      } else {
        await db.from('plants').update(data).eq('id', widget.plant!.id!);
      }
      _saved = true;
      // Ό,τι ανέβηκε αλλά δεν κρατήθηκε, και η παλιά φωτογραφία αν άλλαξε.
      for (final ref in [..._uploadedHere, widget.plant?.photoUrl]) {
        if (ref != null && ref != _photo) deleteStoredPhoto(ref);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showError(context, e);
      }
    }
  }

  Future<void> _delete() async {
    if (!await confirmDelete(context, 'φυτού')) return;
    try {
      await db.from('plants').delete().eq('id', widget.plant!.id!);
      deleteStoredPhoto(widget.plant!.photoUrl);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _upload(ImageSource source) async {
    setState(() => _uploading = true);
    try {
      final ref = await pickAndUploadPlantPhoto(source);
      if (ref != null && mounted) {
        _uploadedHere.add(ref);
        setState(() {
          _photo = ref;
          _photoCredit = null;
        });
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _pasteLink() async {
    final ctrl = TextEditingController(text: isStoredPhoto(_photo) ? '' : _photo);
    final url = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Σύνδεσμος φωτογραφίας'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(hintText: 'https://…/φωτογραφία.jpg'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Άκυρο')),
          FilledButton(onPressed: () => Navigator.pop(context, ctrl.text.trim()), child: const Text('OK')),
        ],
      ),
    );
    ctrl.dispose();
    if (url == null || url.isEmpty || !mounted) return;
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      showError(context, 'Ο σύνδεσμος πρέπει να ξεκινά με https://');
      return;
    }
    setState(() {
      _photo = url;
      _photoCredit = null;
    });
  }

  Widget _photoSection() {
    final photo = _photo;
    final buttons = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: _uploading ? null : () => _upload(ImageSource.camera),
          icon: const Icon(Icons.photo_camera_outlined),
          label: const Text('Κάμερα'),
        ),
        OutlinedButton.icon(
          onPressed: _uploading ? null : () => _upload(ImageSource.gallery),
          icon: const Icon(Icons.photo_library_outlined),
          label: const Text('Από τη συλλογή'),
        ),
        OutlinedButton.icon(
          onPressed: _uploading ? null : _pasteLink,
          icon: const Icon(Icons.link),
          label: const Text('Σύνδεσμος'),
        ),
        if (photo != null)
          TextButton.icon(
            onPressed: _uploading ? null : () => setState(() {
              _photo = null;
              _photoCredit = null;
            }),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Αφαίρεση'),
          ),
      ],
    );
    return Labeled(
      'Φωτογραφία',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 10,
            child: _uploading
                ? Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFEEF2EC),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    alignment: Alignment.center,
                    child: const CircularProgressIndicator(),
                  )
                : photo == null
                    ? Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFFEEF2EC),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.inputBorder),
                        ),
                        alignment: Alignment.center,
                        child: const Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add_a_photo_outlined, size: 36, color: AppColors.textMuted),
                            SizedBox(height: 8),
                            Text('Χωρίς φωτογραφία', style: TextStyle(color: AppColors.textMuted)),
                          ],
                        ),
                      )
                    : GestureDetector(
                        onTap: () => PlantPhotoViewer.open(
                          context,
                          photoRef: photo,
                          title: _name.text.trim().isEmpty ? 'Φωτογραφία' : _name.text.trim(),
                          credit: _photoCredit,
                        ),
                        child: PlantPhoto(photo, radius: 16),
                      ),
          ),
          if (_photoCredit != null) ...[
            const SizedBox(height: 6),
            Text('Φωτογραφία: $_photoCredit',
                style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
          ],
          const SizedBox(height: 10),
          buttons,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kinds = [...plantKinds, if (_kind != null && !plantKinds.contains(_kind)) _kind!];
    return Scaffold(
      appBar: AppBar(title: Text(_isNew ? 'Νέο δέντρο / φυτό' : 'Δέντρο / φυτό')),
      body: FormWidth(child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _photoSection(),
            TextInput(label: 'Όνομα', controller: _name, hint: 'π.χ. Λεμονιά', required: true),
            TextInput(label: 'Επιστημονικό όνομα', controller: _sci, hint: 'π.χ. Citrus limon'),
            DropdownInput<String>(
              label: 'Τύπος',
              value: _kind,
              items: [(null, '—'), for (final k in kinds) (k, k)],
              onChanged: (v) => setState(() => _kind = v),
            ),
            Labeled(
              'Μήνες κλαδέματος',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var m = 1; m <= 12; m++)
                    FilterChip(
                      label: Text(monthShort[m - 1]),
                      selected: _months.contains(m),
                      showCheckmark: false,
                      selectedColor: AppColors.green,
                      backgroundColor: AppColors.surface,
                      labelStyle: TextStyle(
                        color: _months.contains(m) ? Colors.white : const Color(0xFF3E453C),
                        fontWeight: FontWeight.w500,
                      ),
                      side: BorderSide(color: _months.contains(m) ? AppColors.green : AppColors.inputBorder),
                      onSelected: (on) => setState(() => on ? _months.add(m) : _months.remove(m)),
                    ),
                ],
              ),
            ),
            TextInput(label: 'Πώς κλαδεύεται', controller: _pruning, lines: 3),
            TextInput(label: 'Πότισμα', controller: _watering, lines: 2),
            TextInput(label: 'Λίπανση', controller: _fert, lines: 2),
            TextInput(label: 'Ασθένειες & εχθροί', controller: _diseases, lines: 3,
                hint: 'Τι το προσβάλλει και με τι το αντιμετωπίζεις'),
            TextInput(label: 'Ήλιος & έδαφος', controller: _sun, lines: 2),
            TextInput(label: 'Σημειώσεις', controller: _notes, lines: 3),
            FormButtons(saving: _saving, onSave: _save, onDelete: _isNew ? null : _delete),
          ],
        ),
      )),
    );
  }
}
