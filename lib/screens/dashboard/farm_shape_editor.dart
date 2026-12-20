import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/tr.dart';
import '../../main.dart';
import '../../models/farm_store.dart';
import '../../models/farmer.dart';
import '../../models/pagsanjan_boundary.dart';
import '../../providers/dashboard_provider.dart';
import '../../services/account_service.dart';
import '../../widgets/farm_polygon_map.dart';
import '../../widgets/field_background.dart';

/// Buong-screen na pahina para iguhit o baguhin ang pwesto ng taniman sa mapa. Binubuksan mula sa DSS.
class FarmShapeEditor extends StatefulWidget {
  const FarmShapeEditor({super.key});

  @override
  State<FarmShapeEditor> createState() => _FarmShapeEditorState();
}

class _FarmShapeEditorState extends State<FarmShapeEditor> {
  final _store = FarmStore.instance;
  late final Future<PagsanjanBoundary?> _boundary = PagsanjanBoundary.load();

  @override
  Widget build(BuildContext context) {
    final accountService = Provider.of<AccountService>(context);
    final dashboardP = Provider.of<DashboardProvider>(context, listen: false);
    final dynamic s = accountService;

    final String currentUsername = (dashboardP.currentUsername ?? s.activeUserName.toString()).trim().toLowerCase();
    final String profileName = (dashboardP.profile?.name ?? '').trim().toLowerCase();

    final List<Farmer> allFarmers = (s.farmers as List<dynamic>).cast<Farmer>();
    final farmer = allFarmers.firstWhere(
      (f) => f.username.trim().toLowerCase() == currentUsername ||
             f.profileName.trim().toLowerCase() == currentUsername ||
             (profileName.isNotEmpty && f.profileName.trim().toLowerCase() == profileName) ||
             (f.contactNumber.isNotEmpty && f.contactNumber == currentUsername),
      orElse: () => Farmer(id: '', username: currentUsername, password: '', profileName: profileName.isNotEmpty ? profileName : currentUsername, barangay: 'Biñan'),
    );

    final List<dynamic> allFarms = (s.farms as List<dynamic>);
    final dynamic supabaseFarm = allFarms.cast<dynamic>().firstWhere(
      (f) => f != null && (
        f.farmerId == farmer.id ||
        (f.farmerName != null && f.farmerName.toString().trim().isNotEmpty && f.farmerName.toString().trim().toLowerCase() == farmer.profileName.trim().toLowerCase()) ||
        (f.farmerName != null && f.farmerName.toString().trim().isNotEmpty && f.farmerName.toString().trim().toLowerCase() == currentUsername) ||
        (profileName.isNotEmpty && f.farmerName != null && f.farmerName.toString().trim().toLowerCase() == profileName)
      ),
      orElse: () => null,
    );

    List<LatLng> registeredLandBoundary = [];
    if (supabaseFarm != null && supabaseFarm.boundaryPoints != null) {
      if (supabaseFarm.boundaryPoints is List<LatLng>) {
        registeredLandBoundary = List<LatLng>.from(supabaseFarm.boundaryPoints as List<LatLng>);
      } else if (supabaseFarm.boundaryPoints is List) {
        try {
          final List<dynamic> pts = supabaseFarm.boundaryPoints as List<dynamic>;
          for (final pt in pts) {
            if (pt is LatLng) {
              registeredLandBoundary.add(pt);
            } else if (pt is Map) {
              final lat = (pt['lat'] as num?)?.toDouble();
              final lng = (pt['lng'] as num?)?.toDouble() ?? (pt['lon'] as num?)?.toDouble();
              if (lat != null && lng != null) registeredLandBoundary.add(LatLng(lat, lng));
            }
          }
        } catch (e) {
          debugPrint('Error parsing boundary points in FarmShapeEditor: $e');
        }
      }
    }

    if (registeredLandBoundary.isEmpty) {
      registeredLandBoundary = _store.current.polygon;
    }

    return Stack(children: [
      const Positioned.fill(child: FieldBackground()),
      Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(tr(context, 'Iguhit ang pwesto kung saan magtatanim', 'Draw planting location plot on map'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        ),
        body: SafeArea(
          child: LayoutBuilder(builder: (context, box) {
            final h = (box.maxHeight - 110).clamp(260.0, 900.0);
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                FutureBuilder<PagsanjanBoundary?>(
                  future: _boundary,
                  builder: (context, bs) => ListenableBuilder(
                    listenable: _store,
                    builder: (context, _) => FarmPolygonMap(
                      farm: _store.current,
                      outerLandBoundary: registeredLandBoundary,
                      height: h - 60,
                      startEditing: true,
                      boundary: bs.data,
                      onSave: (poly, home) => _store.save(poly, home),
                      onReset: _store.isCustom ? () => _store.reset() : null,
                      onClose: () {
                        if (mounted) Navigator.of(context).maybePop();
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  tr(context,
                      'Pindutin ang mapa sa LOOB ng iyong rehistradong bukid para iguhit ang pwesto at sukat ng iyong itatanim. Bawal lumagpas sa boundary ng iyong lupa.',
                      'Tap the map INSIDE your registered farm land boundary to draw where you plant. Cannot extend outside your land boundary.'),
                  style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.4),
                ),
              ]),
            );
          }),
        ),
      ),
    ]);
  }
}
