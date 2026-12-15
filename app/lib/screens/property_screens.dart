import 'package:flutter/material.dart';

import '../models/client.dart';
import '../models/inventory.dart';
import '../utils/format.dart';
import '../widgets/plant_photo.dart';
import 'plants_screen.dart' show PlantFormScreen, loadPlants;
import 'property_items_screen.dart';
import 'tools_screen.dart' show ToolFormScreen, loadTools;

/// Εργαλεία που έχει ή χρειάζεται ένα σπίτι.
Widget propertyToolsScreen(Client client) => PropertyItemsScreen<Tool>(
      client: client,
      title: 'Εργαλεία σπιτιού',
      addTitle: 'Καταγραφή εργαλείου',
      itemLabel: 'Εργαλείο',
      table: 'client_tools',
      catalogTable: 'tools',
      fkColumn: 'tool_id',
      icon: Icons.handyman_outlined,
      loadCatalog: loadTools,
      fromCatalogMap: Tool.fromMap,
      idOf: (t) => t.id,
      nameOf: (t) => t.name,
      subtitleOf: (t) => t.model,
      newItemForm: () => const ToolFormScreen(),
      newItemLabel: 'Νέο εργαλείο στο αρχείο',
      statuses: const {'owned': 'Υπάρχει στο σπίτι', 'needed': 'Χρειάζεται'},
      quantityHint: 'π.χ. 1',
      notesHint: 'π.χ. στην αποθήκη του κήπου',
    );

/// Δέντρα & φυτά που έχει ένα σπίτι.
Widget propertyPlantsScreen(Client client) => PropertyItemsScreen<Plant>(
      client: client,
      title: 'Δέντρα & Φυτά σπιτιού',
      addTitle: 'Καταγραφή δέντρου / φυτού',
      itemLabel: 'Δέντρο / φυτό',
      table: 'client_plants',
      catalogTable: 'plants',
      fkColumn: 'plant_id',
      icon: Icons.park_outlined,
      loadCatalog: loadPlants,
      fromCatalogMap: Plant.fromMap,
      idOf: (p) => p.id,
      nameOf: (p) => p.name,
      subtitleOf: (p) {
        final parts = [p.kind, if (p.pruneMonths.isNotEmpty) 'Κλάδεμα: ${formatMonths(p.pruneMonths)}'];
        final s = parts.whereType<String>().join(' · ');
        return s.isEmpty ? null : s;
      },
      newItemForm: () => const PlantFormScreen(),
      newItemLabel: 'Νέο δέντρο / φυτό στο αρχείο',
      quantityHint: 'π.χ. 3 δέντρα, φράχτης 20 μ.',
      notesHint: 'π.χ. πίσω αυλή, δίπλα στην πισίνα',
      badgeOf: (p) => p.pruneThisMonth ? 'Κλάδεμα αυτόν τον μήνα' : null,
      leadingOf: (p) => p.photoUrl == null ? null : PlantPhoto(p.photoUrl, width: 44, height: 44, radius: 10),
    );
