import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:provider/provider.dart';

import '../dashboard_data.dart';
import '../models/farmer.dart';
import '../services/account_service.dart';
import '../services/supabase_service.dart';
import 'map_screen.dart';

class TriangleClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    path.moveTo(0, 0);
    path.lineTo(size.width / 2, size.height);
    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}

class TechnicianSpreadsheetRecord {
  String id;
  String date;
  String barangay;
  String farmerName;
  String cropType;
  String category;
  String valueOrVolume;
  String unitOrPrice;
  String statusOrFindings;

  TechnicianSpreadsheetRecord({
    required this.id,
    required this.date,
    required this.barangay,
    required this.farmerName,
    required this.cropType,
    required this.category,
    required this.valueOrVolume,
    required this.unitOrPrice,
    required this.statusOrFindings,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date,
    'barangay': barangay,
    'farmerName': farmerName,
    'cropType': cropType,
    'category': category,
    'valueOrVolume': valueOrVolume,
    'unitOrPrice': unitOrPrice,
    'statusOrFindings': statusOrFindings,
  };
}

class TechnicianExcelSheet {
  String id;
  String title;
  List<String> headers;
  List<List<String>> rows;

  TechnicianExcelSheet({
    required this.id,
    required this.title,
    required this.headers,
    required this.rows,
  });
}

class DssZoneRecord {
  final String id;
  String name;
  String barangay;
  String soilType;
  String recommendedCrops;
  String irrigationAdvice;
  String pestAdvice;
  String notes;
  List<LatLng> boundaryPoints;
  double landAreaHectares;
  DateTime createdAt;

  DssZoneRecord({
    required this.id,
    required this.name,
    required this.barangay,
    required this.soilType,
    required this.recommendedCrops,
    required this.irrigationAdvice,
    required this.pestAdvice,
    required this.notes,
    required this.boundaryPoints,
    required this.landAreaHectares,
    required this.createdAt,
  });
}

class TechnicianScreen extends StatefulWidget {
  const TechnicianScreen({super.key});

  @override
  State<TechnicianScreen> createState() => _TechnicianScreenState();
}

class _TechnicianScreenState extends State<TechnicianScreen> {
  int _selectedIndex = 4; // Default to Spreadsheet Excel Logs as shown in screenshot
  String _searchQuery = '';
  String _selectedBarangayFilter = 'All';

  // Interactive Map State
  bool _showRegisteredPins = true;
  bool _showMapSidePanel = true;
  bool _showLandmarks = true;
  String _mapOverlayFilter = 'All'; // 'All', 'Farmers Land', 'Technician DSS Zones'
  LatLng _mapCenter = const LatLng(14.2790, 121.4550);
  double _mapZoom = 13.5;
  final MapController _techMapController = MapController();
  final ScrollController _horizScrollController = ScrollController();

  // Field Visits Data State
  final List<TechnicianVisit> _manualVisits = [];

  // Selected Crop for DSS Advisory
  String _dssSelectedCrop = 'Rice';
  String _dssSelectedStage = 'Vegetative Stage';

  // DSS MAPPED BOUNDARY ZONES & SPECIAL LOCATIONS
  final List<DssZoneRecord> _dssZones = [
    DssZoneRecord(
      id: 'DSS_ZONE_001',
      name: 'Sitio Tubigan Lowland Sector A',
      barangay: 'Biñan',
      soilType: 'Clay Loam',
      recommendedCrops: 'Rice / Palay (Inbred & Hybrid)',
      irrigationAdvice: 'Irrigated Lowland (NIA Canal Water Year-Round)',
      pestAdvice: 'Stem Borer & Planthopper Watch - Apply Neem Spray',
      notes: 'Optimal for two-cropping palay season. Maintain 3-5 cm water level.',
      boundaryPoints: const [
        LatLng(14.2790, 121.4550),
        LatLng(14.2810, 121.4580),
        LatLng(14.2780, 121.4600),
        LatLng(14.2760, 121.4570),
      ],
      landAreaHectares: 12.5,
      createdAt: DateTime.now().subtract(const Duration(days: 2)),
    ),
    DssZoneRecord(
      id: 'DSS_ZONE_002',
      name: 'Anibong High-Value Vegetable Slope Zone',
      barangay: 'Anibong',
      soilType: 'Sandy Loam',
      recommendedCrops: 'Solanaceous Crops (Talong, Kamatis, Sili)',
      irrigationAdvice: 'Drip Irrigation & Well-Drained Soil',
      pestAdvice: 'Fruit & Shoot Borer Traps + Botanical Spray',
      notes: 'Well-drained slope ideal for high-value solanaceous vegetables.',
      boundaryPoints: const [
        LatLng(14.2690, 121.4650),
        LatLng(14.2710, 121.4680),
        LatLng(14.2680, 121.4700),
      ],
      landAreaHectares: 8.2,
      createdAt: DateTime.now().subtract(const Duration(days: 5)),
    ),
  ];

  // SPREADSHEET EXCEL DATA ENTRY STATE
  String _selectedSpreadsheetCategory = 'Field Inspection Logs';
  final Set<String> _selectedRowIds = {};

  final List<TechnicianSpreadsheetRecord> _spreadsheetRows = [
    TechnicianSpreadsheetRecord(
      id: 'EXCEL_001',
      date: DateFormat('yyyy-MM-dd').format(DateTime.now()),
      barangay: 'Biñan',
      farmerName: 'Juan Dela Cruz',
      cropType: 'Palay (NSIC Rc 222)',
      category: 'Field Inspection Logs',
      valueOrVolume: '1.5 ha',
      unitOrPrice: 'Vegetative Stage',
      statusOrFindings: 'Low Pest Attack (3%) - Basal Fertilizer Applied',
    ),
    TechnicianSpreadsheetRecord(
      id: 'EXCEL_002',
      date: DateFormat('yyyy-MM-dd').format(DateTime.now().subtract(const Duration(days: 1))),
      barangay: 'Anibong',
      farmerName: 'Maria Santos',
      cropType: 'Fertilizer (Complete 14-14-14)',
      category: 'Seed & Fertilizer Subsidy',
      valueOrVolume: '4 Sacks (200kg)',
      unitOrPrice: '₱0.00 (Subsidy)',
      statusOrFindings: 'Distributed & Verified MAO Beneficiary',
    ),
    TechnicianSpreadsheetRecord(
      id: 'EXCEL_003',
      date: DateFormat('yyyy-MM-dd').format(DateTime.now().subtract(const Duration(days: 3))),
      barangay: 'Buboy',
      farmerName: 'Pedro Gonzales',
      cropType: 'Talong (Ilocano Long)',
      category: 'Soil Testing & pH Assessment',
      valueOrVolume: 'Clay Loam',
      unitOrPrice: 'pH 6.2 (Optimal)',
      statusOrFindings: 'High NPK Rating - Ideal for Solanaceous Crops',
    ),
    TechnicianSpreadsheetRecord(
      id: 'EXCEL_004',
      date: DateFormat('yyyy-MM-dd').format(DateTime.now().subtract(const Duration(days: 5))),
      barangay: 'Cabanbanan',
      farmerName: 'Jose Mercado',
      cropType: 'Kalabasa & Okra',
      category: 'Calamity & Disaster Damage',
      valueOrVolume: '0.8 ha Damaged',
      unitOrPrice: '₱28,500 Estimated Loss',
      statusOrFindings: 'Heavy Rainfall Inundation - Inspected for MAO Relief',
    ),
    TechnicianSpreadsheetRecord(
      id: 'EXCEL_005',
      date: DateFormat('yyyy-MM-dd').format(DateTime.now()),
      barangay: 'Pagsanjan Market',
      farmerName: 'MAO Spot Price Monitor',
      cropType: 'Sili Espada (Green Pepper)',
      category: 'Market Farmgate Spot Price',
      valueOrVolume: '₱85.00 / kg',
      unitOrPrice: '₱120.00 / kg Retail',
      statusOrFindings: 'Price Stable (+2% Weekly Trend)',
    ),
  ];

  final List<TechnicianExcelSheet> _customExcelSheets = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Provider.of<AccountService>(context, listen: false).loadFromSupabase();
      }
    });
  }

  @override
  void dispose() {
    _horizScrollController.dispose();
    super.dispose();
  }

  List<TechnicianVisit> _getEffectiveVisits(AccountService service) {
    final list = <TechnicianVisit>[...service.technicianVisits, ..._manualVisits];
    for (int i = 0; i < service.farmers.length; i++) {
      final farmer = service.farmers[i];
      final existing = list.any((v) => v.farmerId == farmer.id || v.farmerName.toLowerCase() == farmer.profileName.toLowerCase());
      if (!existing) {
        final farm = service.farms.firstWhere(
          (f) => f.farmerId == farmer.id || f.farmerName == farmer.profileName,
          orElse: () => FarmRecord(
            id: 'AUTO_${farmer.id}',
            farmerId: farmer.id,
            farmerName: farmer.profileName,
            locationName: 'Sitio ${farmer.barangay}',
            latitude: 14.2790,
            longitude: 121.4550,
            landAreaHectares: 2.0,
            tenureStatus: 'Owner',
            cropType: 'Rice',
            barangay: farmer.barangay,
            soilType: 'Clay Loam',
          ),
        );
        list.add(
          TechnicianVisit(
            id: 'V_${farmer.id}',
            farmerId: farmer.id,
            farmerName: farmer.profileName,
            barangay: farmer.barangay,
            cropType: farm.cropType,
            scheduledDate: DateTime.now().add(Duration(days: i % 5)),
            purpose: farm.boundaryPoints.isEmpty ? 'Farm Visit & Land Boundary Mapping (Soil Typing)' : 'Routine Field Inspection',
            status: farm.boundaryPoints.isEmpty ? 'Scheduled' : 'Completed',
            findings: farm.boundaryPoints.isEmpty ? '' : 'Boundary mapped & soil assessed.',
          ),
        );
      }
    }

    // 2. Add pending visit tasks ONLY for farmers who have unmapped farm lots
    for (int i = 0; i < service.farmers.length; i++) {
      final farmer = service.farmers[i];
      final farmerFarms = service.farms.where((f) => f.farmerId == farmer.id || f.farmerName.toLowerCase() == farmer.profileName.toLowerCase()).toList();

      final unmappedLots = farmerFarms.isEmpty || farmerFarms.any((f) => f.boundaryPoints.isEmpty);
      final missingSoil = farmerFarms.isNotEmpty && farmerFarms.any((f) => f.boundaryPoints.isNotEmpty && (f.soilType.isEmpty || f.soilType == 'N/A'));

      if (unmappedLots || missingSoil) {
        final existing = list.any((v) => v.farmerId == farmer.id || v.farmerName.toLowerCase() == farmer.profileName.toLowerCase());
        if (!existing) {
          final cropStr = farmerFarms.isNotEmpty ? farmerFarms.map((f) => f.cropType).toSet().join(', ') : 'Rice';
          final specificMissing = service.isTagalog
              ? (unmappedLots ? '⚠️ Kulang: Boundary Mapping' : '⚠️ Kulang: Uri ng Lupa (Soil Type)')
              : (unmappedLots ? '⚠️ Missing: Boundary Mapping' : '⚠️ Missing: Soil Type');

          list.add(
            TechnicianVisit(
              id: 'V_${farmer.id}',
              farmerId: farmer.id,
              farmerName: farmer.profileName,
              barangay: farmer.barangay,
              cropType: cropStr,
              scheduledDate: DateTime.now().add(Duration(days: i % 5)),
              purpose: specificMissing,
              status: 'Scheduled',
              findings: '',
            ),
          );
        }
      }
    }

    return list;
  }

  List<String> _getUniqueDatabaseCrops(AccountService service) {
    final set = <String>{};
    for (final farm in service.farms) {
      final crop = farm.cropType.trim();
      if (crop.isNotEmpty && crop != 'N/A') {
        for (final item in crop.split(',')) {
          final clean = item.trim();
          if (clean.isNotEmpty) set.add(clean);
        }
      }
    }
    for (final h in service.historicalRecords) {
      final crop = h.crop.trim();
      if (crop.isNotEmpty) set.add(crop);
    }
    for (final m in service.marketPriceRecords) {
      final veg = m.vegetable.trim();
      if (veg.isNotEmpty) set.add(veg);
    }
    final list = set.toList()..sort();
    if (list.isEmpty) {
      return ['Rice', 'Talong (Eggplant)', 'Kamatis (Tomato)', 'Saging (Banana)', 'Sitaw (Yardlong Bean)'];
    }
    return list;
  }

  double calculatePolygonAreaSqM(List<LatLng> points) {
    if (points.length < 3) return 0.0;
    const double radius = 6378137.0;
    double area = 0.0;
    for (int i = 0; i < points.length; i++) {
      final p1 = points[i];
      final p2 = points[(i + 1) % points.length];
      final lat1 = p1.latitude * math.pi / 180.0;
      final lat2 = p2.latitude * math.pi / 180.0;
      final lon1 = p1.longitude * math.pi / 180.0;
      final lon2 = p2.longitude * math.pi / 180.0;
      area += (lon2 - lon1) * (2.0 + math.sin(lat1) + math.sin(lat2));
    }
    area = (area * radius * radius / 2.0).abs();
    return area;
  }

  double calculatePolygonAreaHectares(List<LatLng> points) {
    return calculatePolygonAreaSqM(points) / 10000.0;
  }

  LatLng calculatePolygonCentroid(List<LatLng> points) {
    if (points.isEmpty) return const LatLng(14.2790, 121.4550);
    double sumLat = 0;
    double sumLng = 0;
    for (final p in points) {
      sumLat += p.latitude;
      sumLng += p.longitude;
    }
    return LatLng(sumLat / points.length, sumLng / points.length);
  }

  bool isPointInPolygon(LatLng point, List<LatLng> polygon) {
    if (polygon.length < 3) return false;
    bool inside = false;
    int j = polygon.length - 1;
    for (int i = 0; i < polygon.length; i++) {
      final pi = polygon[i];
      final pj = polygon[j];
      if ((pi.longitude > point.longitude) != (pj.longitude > point.longitude) &&
          (point.latitude < (pj.latitude - pi.latitude) * (point.longitude - pi.longitude) / (pj.longitude - pi.longitude) + pi.latitude)) {
        inside = !inside;
      }
      j = i;
    }
    return inside;
  }

  bool doLineSegmentsIntersect(LatLng p1, LatLng p2, LatLng p3, LatLng p4) {
    double ccw(LatLng a, LatLng b, LatLng c) {
      return (c.longitude - a.longitude) * (b.latitude - a.latitude) - (b.longitude - a.longitude) * (c.latitude - a.latitude);
    }
    final ccw1 = ccw(p1, p2, p3);
    final ccw2 = ccw(p1, p2, p4);
    final ccw3 = ccw(p3, p4, p1);
    final ccw4 = ccw(p3, p4, p2);
    if (((ccw1 > 0 && ccw2 < 0) || (ccw1 < 0 && ccw2 > 0)) &&
        ((ccw3 > 0 && ccw4 < 0) || (ccw3 < 0 && ccw4 > 0))) {
      return true;
    }
    return false;
  }

  bool doPolygonsOverlap(List<LatLng> poly1, List<LatLng> poly2) {
    if (poly1.length < 3 || poly2.length < 3) return false;
    for (int i = 0; i < poly1.length; i++) {
      final a = poly1[i];
      final b = poly1[(i + 1) % poly1.length];
      for (int j = 0; j < poly2.length; j++) {
        final c = poly2[j];
        final d = poly2[(j + 1) % poly2.length];
        if (doLineSegmentsIntersect(a, b, c, d)) return true;
      }
    }
    for (final p in poly1) {
      if (isPointInPolygon(p, poly2)) return true;
    }
    for (final p in poly2) {
      if (isPointInPolygon(p, poly1)) return true;
    }
    return false;
  }

  FarmRecord? findOverlappingFarm(List<LatLng> newPoly, List<FarmRecord> allFarms, {String? excludeFarmId, String? excludeFarmerId, String? excludeFarmerName}) {
    if (newPoly.length < 3) return null;
    for (final farm in allFarms) {
      if (excludeFarmId != null && farm.id == excludeFarmId) continue;
      if (excludeFarmerId != null && (farm.farmerId == excludeFarmerId || farm.farmerName.toLowerCase() == (excludeFarmerName ?? '').toLowerCase())) {
        continue; // Allow same owner's other parcels without flagging overlap error
      }
      if (farm.boundaryPoints.length >= 3) {
        if (doPolygonsOverlap(newPoly, farm.boundaryPoints)) return farm;
      }
    }
    return null;
  }

  LatLng _movePoint(MapController mapController, LatLng from, Offset delta) {
    try {
      final camera = mapController.camera;
      final screenPoint = camera.latLngToScreenPoint(from);
      final newScreenPoint = math.Point(screenPoint.x + delta.dx, screenPoint.y + delta.dy);
      return camera.pointToLatLng(newScreenPoint);
    } catch (_) {
      return from;
    }
  }

  void _addOrInsertPoint(LatLng p, List<LatLng> boundaryPoints) {
    if (boundaryPoints.length < 3) {
      boundaryPoints.add(p);
      return;
    }
    final k = math.cos(p.latitude * math.pi / 180);
    double distanceSqToSegment(LatLng a, LatLng b) {
      final ax = a.longitude * k, ay = a.latitude;
      final bx = b.longitude * k, by = b.latitude;
      final px = p.longitude * k, py = p.latitude;
      final dx = bx - ax, dy = by - ay;
      final len2 = dx * dx + dy * dy;
      final t = len2 == 0 ? 0.0 : (((px - ax) * dx + (py - ay) * dy) / len2).clamp(0.0, 1.0);
      final cx = ax + t * dx, cy = ay + t * dy;
      return (px - cx) * (px - cx) + (py - cy) * (py - cy);
    }
    var bestIndex = 0;
    var minDistanceSq = double.infinity;
    for (var i = 0; i < boundaryPoints.length; i++) {
      final distSq = distanceSqToSegment(boundaryPoints[i], boundaryPoints[(i + 1) % boundaryPoints.length]);
      if (distSq < minDistanceSq) {
        minDistanceSq = distSq;
        bestIndex = i;
      }
    }
    boundaryPoints.insert(bestIndex + 1, p);
  }

  Marker _buildDraggableHandle(
    int i,
    LatLng point,
    MapController mapController,
    StateSetter setMapState,
    List<LatLng> boundaryPoints, [
    Function(bool)? setDraggingState,
  ]) {
    return Marker(
      key: ValueKey('drag_handle_$i'),
      point: point,
      width: 52,
      height: 52,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => setDraggingState?.call(true),
        onPointerUp: (_) => setDraggingState?.call(false),
        onPointerCancel: (_) => setDraggingState?.call(false),
        onPointerMove: (event) {
          try {
            final camera = mapController.camera;
            final currentScreenPoint = camera.latLngToScreenPoint(boundaryPoints[i]);
            final newScreenPoint = math.Point(
              currentScreenPoint.x + event.delta.dx,
              currentScreenPoint.y + event.delta.dy,
            );
            final newLatLng = camera.pointToLatLng(newScreenPoint);
            setMapState(() {
              boundaryPoints[i] = newLatLng;
            });
          } catch (_) {}
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPress: () {
            if (boundaryPoints.length <= 3) return;
            setMapState(() {
              boundaryPoints.removeAt(i);
            });
          },
          child: Container(
            width: 52,
            height: 52,
            color: Colors.transparent,
            child: Center(
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: const Color(0xFF0056B3),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2.5),
                  boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 6)],
                ),
                child: Center(
                  child: Text(
                    '${i + 1}',
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Marker _buildBlueFarmMarker(FarmRecord farm, VoidCallback onTap) {
    return Marker(
      point: LatLng(farm.latitude, farm.longitude),
      width: 44,
      height: 44,
      child: Tooltip(
        message: '🧑‍🌾 ${farm.farmerName}\n🌾 ${farm.cropType} (${farm.landAreaHectares} ha)\n📍 Brgy. ${farm.barangay}',
        preferBelow: false,
        decoration: BoxDecoration(color: const Color(0xFF0F172A), borderRadius: BorderRadius.circular(8)),
        textStyle: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: const Color(0xFF0056B3),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2.5),
              boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 6, offset: Offset(0, 2))],
            ),
            child: const Icon(Icons.agriculture_rounded, color: Colors.white, size: 22),
          ),
        ),
      ),
    );
  }

  void _showFarmerPinDetailDialog(BuildContext context, AccountService service, FarmRecord farm, bool isTagalog) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(color: Color(0xFFDBEAFE), shape: BoxShape.circle),
              child: const Icon(Icons.agriculture_rounded, color: Color(0xFF0056B3), size: 24),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(farm.farmerName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  Text('Brgy. ${farm.barangay} • Mapped Farm Lot', style: const TextStyle(fontSize: 11.5, color: Colors.grey)),
                ],
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('🌾 ${isTagalog ? "Pananim" : "Crop"}: ${farm.cropType}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0056B3))),
                    const SizedBox(height: 4),
                    Text('📐 ${isTagalog ? "Sukat" : "Area"}: ${farm.landAreaHectares.toStringAsFixed(2)} ha (${farm.tenureStatus})', style: const TextStyle(fontSize: 12)),
                    Text('🌱 ${isTagalog ? "Uri ng Lupa" : "Soil Type"}: ${farm.soilType.isNotEmpty ? farm.soilType : "Clay Loam"}', style: const TextStyle(fontSize: 12)),
                    if (farm.locationName.isNotEmpty)
                      Text('📍 ${isTagalog ? "Lokasyon" : "Location"}: ${farm.locationName}', style: const TextStyle(fontSize: 11.5, color: Colors.black87)),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(isTagalog ? 'Isara' : 'Close'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0056B3), foregroundColor: Colors.white),
            icon: const Icon(Icons.polyline_rounded, size: 16),
            label: Text(isTagalog ? '✏️ Edit Boundary & Soil' : '✏️ Edit Boundary & Soil'),
            onPressed: () {
              Navigator.pop(ctx);
              _showEditFarmBoundaryDialog(context, service, farm, isTagalog);
            },
          ),
        ],
      ),
    );
  }

  Marker _buildDssZoneMarker(DssZoneRecord zone, VoidCallback onTap) {
    final centroid = zone.boundaryPoints.isNotEmpty
        ? calculatePolygonCentroid(zone.boundaryPoints)
        : (BarangayResolver.barangayCenters[zone.barangay] ?? const LatLng(14.2790, 121.4550));

    return Marker(
      point: centroid,
      width: 150,
      height: 44,
      child: Tooltip(
        message: '🗺️ DSS Zone: ${zone.name}\n🌱 Soil: ${zone.soilType}\n🌾 Crops: ${zone.recommendedCrops}',
        preferBelow: false,
        decoration: BoxDecoration(color: const Color(0xFF0F172A), borderRadius: BorderRadius.circular(8)),
        textStyle: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFF16A34A),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white, width: 2.2),
              boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 6, offset: Offset(0, 2))],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.location_on_rounded, color: Colors.white, size: 16),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    zone.name,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showDssZoneDetailDialog(BuildContext context, AccountService service, DssZoneRecord zone, bool isTagalog) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(color: Color(0xFFDCFCE7), shape: BoxShape.circle),
              child: const Icon(Icons.map_rounded, color: Color(0xFF16A34A), size: 24),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(zone.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  Text('Brgy. ${zone.barangay} • Mapped Area (${zone.landAreaHectares.toStringAsFixed(2)} ha)', style: const TextStyle(fontSize: 11.5, color: Colors.grey)),
                ],
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.terrain_rounded, size: 18, color: Color(0xFFD97706)),
                          const SizedBox(width: 6),
                          Text('${isTagalog ? "Uri ng Lupa" : "Soil Type"}: ', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF1E3A8A))),
                          Text(zone.soilType, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFFB45309))),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.grass_rounded, size: 18, color: Color(0xFF16A34A)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: RichText(
                              text: TextSpan(
                                style: const TextStyle(fontSize: 12.5, color: Colors.black87),
                                children: [
                                  TextSpan(text: '${isTagalog ? "Puwedeng Itanim" : "Suitable Crops"}: ', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF15803D))),
                                  TextSpan(text: zone.recommendedCrops, style: const TextStyle(fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.water_drop_rounded, size: 18, color: Color(0xFF0284C7)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: RichText(
                              text: TextSpan(
                                style: const TextStyle(fontSize: 12.5, color: Colors.black87),
                                children: [
                                  TextSpan(text: '${isTagalog ? "Patubig" : "Irrigation"}: ', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0284C7))),
                                  TextSpan(text: zone.irrigationAdvice),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.bug_report_rounded, size: 18, color: Colors.redAccent),
                          const SizedBox(width: 6),
                          Expanded(
                            child: RichText(
                              text: TextSpan(
                                style: const TextStyle(fontSize: 12.5, color: Colors.black87),
                                children: [
                                  TextSpan(text: '${isTagalog ? "Pest Alert" : "Pest Advisory"}: ', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.redAccent)),
                                  TextSpan(text: zone.pestAdvice),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (zone.notes.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(color: Colors.amber.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(8)),
                          child: Text(
                            '📝 Bilin ng Techniyan: ${zone.notes}',
                            style: const TextStyle(fontSize: 11.5, fontStyle: FontStyle.italic, color: Color(0xFF92400E)),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(isTagalog ? 'Isara' : 'Close'),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFF0056B3), side: const BorderSide(color: Color(0xFF0056B3))),
            icon: const Icon(Icons.send_rounded, size: 16),
            label: Text(isTagalog ? '📢 Broadcast Advisory' : '📢 Broadcast Advisory', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
            onPressed: () {
              service.addPost(
                '📢 MAO Suitability Zone: ${zone.name} (Brgy. ${zone.barangay})',
                '📍 Mapped Area: ${zone.landAreaHectares.toStringAsFixed(2)} ha\n🌱 Soil Type: ${zone.soilType}\n🌾 Suggested Crops: ${zone.recommendedCrops}\n💧 Water & Irrigation: ${zone.irrigationAdvice}\n🐛 Pest Control: ${zone.pestAdvice}\n📝 Field Notes: ${zone.notes}',
                category: 'General Advisory',
              );
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    isTagalog ? 'Naipost na ang Payo sa Tanim para sa lahat ng magsasaka!' : 'Technical advisory broadcasted to all farmers!',
                  ),
                  backgroundColor: const Color(0xFF0056B3),
                ),
              );
            },
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0056B3), foregroundColor: Colors.white),
            icon: const Icon(Icons.edit_location_alt_rounded, size: 16),
            label: Text(isTagalog ? '✏️ Edit Zone & Rules' : '✏️ Edit Zone & Rules'),
            onPressed: () {
              Navigator.pop(ctx);
              _showCreateDssZoneDialog(context, isTagalog, service, zone);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCropTagsWidget(String cropTypeStr) {
    if (cropTypeStr.trim().isEmpty) return const SizedBox.shrink();

    final rawCrops = cropTypeStr.split(',');
    final tags = <Widget>[];

    for (var raw in rawCrops) {
      final crop = raw.trim();
      if (crop.isEmpty) continue;

      Color bg;
      Color fg;
      IconData icon;

      final lower = crop.toLowerCase();
      if (lower.contains('rice') || lower.contains('palay')) {
        bg = const Color(0xFFDCFCE7);
        fg = const Color(0xFF15803D);
        icon = Icons.grass_rounded;
      } else if (lower.contains('gulay') || lower.contains('veg')) {
        bg = const Color(0xFFE0F2FE);
        fg = const Color(0xFF0369A1);
        icon = Icons.eco_rounded;
      } else if (lower.contains('prutas') || lower.contains('fruit')) {
        bg = const Color(0xFFFEF3C7);
        fg = const Color(0xFFB45309);
        icon = Icons.apple_rounded;
      } else {
        bg = const Color(0xFFEFF6FF);
        fg = const Color(0xFF1D4ED8);
        icon = Icons.local_florist_rounded;
      }

      tags.add(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: fg.withValues(alpha: 0.3), width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 12, color: fg),
              const SizedBox(width: 4),
              Text(
                crop,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: fg),
              ),
            ],
          ),
        ),
      );
    }

    return Wrap(
      spacing: 4,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: tags,
    );
  }

  @override
  Widget build(BuildContext context) {
    final service = Provider.of<AccountService>(context);
    final isDark = service.isDarkMode;
    final isTagalog = service.isTagalog;

    final cardBg = isDark ? const Color(0xFF121E31) : Colors.white;
    final textColor = isDark ? const Color(0xFFE2E8F0) : const Color(0xFF0F172A);
    final subtextColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);
    final cardBorder = isDark ? const Color(0xFF1E2E4A) : const Color(0xFFD0E1F9);
    const primaryAccent = Color(0xFF0056B3);

    Widget bodyWidget;
    switch (_selectedIndex) {
      case 0:
        bodyWidget = _buildFieldVisitsView(service, isTagalog, isDark, cardBg, textColor, subtextColor, cardBorder, primaryAccent);
        break;
      case 1:
        bodyWidget = _buildMonitoringView(service, isTagalog, isDark, cardBg, textColor, subtextColor, cardBorder, primaryAccent);
        break;
      case 2:
        bodyWidget = _buildInteractiveMapView(service, isTagalog, isDark, cardBg, textColor, subtextColor, cardBorder, primaryAccent);
        break;
      case 3:
        bodyWidget = _buildDssAdvisoryView(service, isTagalog, isDark, cardBg, textColor, subtextColor, cardBorder, primaryAccent);
        break;
      case 4:
        bodyWidget = _buildSpreadsheetView(service, isTagalog, isDark, cardBg, textColor, subtextColor, cardBorder, primaryAccent);
        break;
      default:
        bodyWidget = _buildSpreadsheetView(service, isTagalog, isDark, cardBg, textColor, subtextColor, cardBorder, primaryAccent);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 768;

        if (isMobile) {
          return Scaffold(
            backgroundColor: isDark ? const Color(0xFF0A111E) : const Color(0xFFF0F4F9),
            appBar: AppBar(
              elevation: 1,
              backgroundColor: isDark ? const Color(0xFF081427) : const Color(0xFF0056B3),
              foregroundColor: Colors.white,
              title: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Image.asset(
                      'Pagri.jpg',
                      width: 28,
                      height: 28,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const Icon(Icons.agriculture_rounded, color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isTagalog ? 'MAO Technician' : 'Agri Technician',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.sync_rounded, size: 20),
                  tooltip: 'Sync',
                  onPressed: () async {
                    await service.loadFromSupabase();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(isTagalog ? 'Na-sync na sa Supabase!' : 'Synced with Supabase!'),
                          backgroundColor: const Color(0xFF0056B3),
                        ),
                      );
                    }
                  },
                ),
                IconButton(
                  icon: Icon(isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, size: 20),
                  tooltip: 'Theme',
                  onPressed: () => service.toggleTheme(),
                ),
                IconButton(
                  icon: const Icon(Icons.logout_rounded, size: 20),
                  tooltip: 'Logout',
                  onPressed: () => Navigator.pushReplacementNamed(context, '/thank_you'),
                ),
              ],
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
              indicatorColor: const Color(0xFF0056B3).withValues(alpha: 0.18),
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.assignment_ind_outlined),
                  selectedIcon: const Icon(Icons.assignment_ind_rounded, color: Color(0xFF0056B3)),
                  label: isTagalog ? 'Bisita' : 'Visits',
                ),
                NavigationDestination(
                  icon: const Icon(Icons.nature_people_outlined),
                  selectedIcon: const Icon(Icons.nature_people_rounded, color: Color(0xFF0056B3)),
                  label: isTagalog ? 'Tanim' : 'Monitoring',
                ),
                NavigationDestination(
                  icon: const Icon(Icons.map_outlined),
                  selectedIcon: const Icon(Icons.map_rounded, color: Color(0xFF0056B3)),
                  label: isTagalog ? 'Mapa' : 'Map',
                ),
                NavigationDestination(
                  icon: const Icon(Icons.psychology_outlined),
                  selectedIcon: const Icon(Icons.psychology_rounded, color: Color(0xFF0056B3)),
                  label: isTagalog ? 'DSS' : 'Advisory',
                ),
                NavigationDestination(
                  icon: const Icon(Icons.table_chart_outlined),
                  selectedIcon: const Icon(Icons.table_chart_rounded, color: Color(0xFF0056B3)),
                  label: isTagalog ? 'Excel' : 'Excel Logs',
                ),
              ],
            ),
            body: bodyWidget,
          );
        }

        // DESKTOP / TABLET SIDEBAR LAYOUT (MATCHING EXACT SCREENSHOT)
        return Scaffold(
          backgroundColor: isDark ? const Color(0xFF0A111E) : const Color(0xFFF0F4F9),
          body: Row(
            children: [
              _buildSidebar(service, isTagalog, isDark, primaryAccent),
              Expanded(
                child: Column(
                  children: [
                    _buildTopBar(service, isTagalog, isDark, textColor, subtextColor, primaryAccent),
                    Expanded(child: bodyWidget),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ==========================================
  // ADMIN-STYLE LEFT NAVIGATION SIDEBAR (EXACT MATCHING SCREENSHOT)
  // ==========================================
  Widget _buildSidebar(AccountService service, bool isTagalog, bool isDark, Color primaryAccent) {
    final navItems = [
      {'icon': Icons.badge_rounded, 'label': isTagalog ? 'Field Inspection Visits' : 'Field Inspection Visits'},
      {'icon': Icons.nature_people_rounded, 'label': isTagalog ? 'Farm Land Monitoring' : 'Farm Land Monitoring'},
      {'icon': Icons.map_rounded, 'label': isTagalog ? 'GIS Interactive Map' : 'GIS Interactive Map'},
      {'icon': Icons.psychology_rounded, 'label': isTagalog ? 'Crop & DSS Advisory' : 'Crop & DSS Advisory'},
      {'icon': Icons.table_chart_rounded, 'label': isTagalog ? 'Spreadsheet Excel Logs' : 'Spreadsheet Excel Logs'},
    ];

    final String displayName = service.activeUserName.isNotEmpty ? service.activeUserName : 'nhiel (Agricultural Technician)';
    final String displayRole = service.activeStaff.role.isNotEmpty ? service.activeStaff.role : 'Agricultural Technician';

    return Container(
      width: 250,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF081427) : const Color(0xFF003875),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(2, 0))],
      ),
      child: Column(
        children: [
          // BRAND HEADER
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.12))),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.asset(
                    'Pagri.jpg',
                    width: 36,
                    height: 36,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Icon(Icons.agriculture_rounded, color: Colors.white, size: 28),
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'TECHNICIAN PORTAL',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13, letterSpacing: 0.8),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'MAO Pagsanjan Office',
                        style: TextStyle(color: Color(0xFF93C5FD), fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // NAV ITEMS
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              itemCount: navItems.length,
              itemBuilder: (context, idx) {
                final item = navItems[idx];
                final isSelected = _selectedIndex == idx;
                return Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: Material(
                    color: isSelected ? const Color(0xFF0284C7) : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() => _selectedIndex = idx),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        child: Row(
                          children: [
                            Icon(
                              item['icon'] as IconData,
                              color: isSelected ? Colors.white : const Color(0xFF93C5FD),
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                item['label'] as String,
                                style: TextStyle(
                                  color: isSelected ? Colors.white : const Color(0xFFE2E8F0),
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // TECHNICIAN PROFILE FOOTER (MATCHING EXACT SCREENSHOT)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.2),
              border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.12))),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: const Color(0xFF0284C7),
                  child: Text(
                    displayName.isNotEmpty ? displayName[0].toUpperCase() : 'N',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        displayName,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        displayRole,
                        style: const TextStyle(color: Color(0xFF93C5FD), fontSize: 10),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // TOPBAR HEADER BANNER (MATCHING EXACT SCREENSHOT)
  // ==========================================
  Widget _buildTopBar(
    AccountService service,
    bool isTagalog,
    bool isDark,
    Color textColor,
    Color subtextColor,
    Color primaryAccent,
  ) {
    final titles = [
      'Field Inspection & Visit Logs',
      'Farm Land & Crop Growth Monitoring',
      'GIS Interactive Map & GPS Boundaries',
      'DSS Crop Recommendation & Advisory Engine',
      'Spreadsheet Excel Logs & Field Data Entry',
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F1E36) : Colors.white,
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2))],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  titles[_selectedIndex.clamp(0, titles.length - 1)],
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: textColor),
                ),
                Text(
                  'Agricultural Technician Portal • Pagsanjan MAO Office',
                  style: TextStyle(fontSize: 11, color: subtextColor),
                ),
              ],
            ),
          ),
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF0056B3),
                  backgroundColor: const Color(0xFFEFF6FF),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () async {
                  await service.loadFromSupabase();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(isTagalog ? 'Na-sync na ang pinakabagong datos mula sa Supabase!' : 'Synchronized latest data from Supabase!'),
                        backgroundColor: const Color(0xFF0056B3),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.sync_rounded, size: 16),
                label: const Text('Sync', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: textColor,
                  backgroundColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                icon: const Icon(Icons.language_rounded, size: 16),
                label: Text(isTagalog ? '🇵🇭 Tagalog' : '🇺🇸 English', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5)),
                onPressed: () {
                  service.toggleLanguage();
                  try {
                    final p = Provider.of<DashboardProvider>(context, listen: false);
                    p.setLanguage(service.isTagalog ? AppLanguage.tagalog : AppLanguage.english);
                  } catch (_) {}
                },
              ),
              IconButton(
                icon: Icon(isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, color: primaryAccent),
                tooltip: 'Toggle Theme',
                onPressed: () => service.toggleTheme(),
              ),
              IconButton(
                icon: const Icon(Icons.logout_rounded, color: Colors.redAccent),
                tooltip: 'Logout',
                onPressed: () => Navigator.pushReplacementNamed(context, '/thank_you'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================
  // MODULE 1: FIELD VISITS
  // ==========================================
  Widget _buildFieldVisitsView(
    AccountService service,
    bool isTagalog,
    bool isDark,
    Color cardBg,
    Color textColor,
    Color subtextColor,
    Color cardBorder,
    Color primaryAccent,
  ) {
    final effectiveVisits = _getEffectiveVisits(service);
    final filteredVisits = effectiveVisits.where((v) {
      final isPending = v.status != 'Completed';
      final matchesBrgy = _selectedBarangayFilter == 'All' || v.barangay.toLowerCase() == _selectedBarangayFilter.toLowerCase();
      final query = _searchQuery.toLowerCase();
      final matchesQuery = query.isEmpty || v.farmerName.toLowerCase().contains(query) || v.purpose.toLowerCase().contains(query);
      return isPending && matchesBrgy && matchesQuery;
    }).toList();

    final pendingVisitsCount = filteredVisits.length;
    final coveredBarangaysCount = filteredVisits.map((v) => v.barangay).toSet().length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('TECHNICIAN FIELDWORK', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF0056B3), letterSpacing: 1)),
                  const SizedBox(height: 2),
                  Text(
                    isTagalog ? 'Pagbisita sa Sakahan (Field Visits)' : 'Field Visits & Inspection Logs',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: textColor),
                  ),
                ],
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryAccent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
                onPressed: () => _showScheduleVisitDialog(context, service, isTagalog),
                icon: const Icon(Icons.add_location_alt_rounded, size: 18),
                label: Text(
                  isTagalog ? 'Mag-iskedyul ng Pagbisita' : 'Schedule Field Visit',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // SUMMARY CARDS
          Row(
            children: [
              Expanded(
                child: _buildStatCard(
                  title: isTagalog ? 'Pending na Pagbisita' : 'Pending Field Visits',
                  value: '$pendingVisitsCount',
                  icon: Icons.event_note_rounded,
                  color: const Color(0xFFD97706),
                  cardBg: cardBg,
                  textColor: textColor,
                  cardBorder: cardBorder,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatCard(
                  title: isTagalog ? 'Mga Barangay na Bisitahin' : 'Barangays to Visit',
                  value: '$coveredBarangaysCount',
                  icon: Icons.map_rounded,
                  color: const Color(0xFF0056B3),
                  cardBg: cardBg,
                  textColor: textColor,
                  cardBorder: cardBorder,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // FILTERS
          Row(
            children: [
              Expanded(
                child: TextField(
                  onChanged: (val) => setState(() => _searchQuery = val),
                  style: TextStyle(color: textColor, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: isTagalog ? 'Magsaliksik ng magsasaka sa database...' : 'Search farmer name from database...',
                    hintStyle: TextStyle(color: subtextColor, fontSize: 12),
                    prefixIcon: Icon(Icons.search_rounded, color: subtextColor, size: 18),
                    filled: true,
                    fillColor: cardBg,
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: cardBorder)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 160,
                child: DropdownButtonFormField<String>(
                  initialValue: _selectedBarangayFilter,
                  dropdownColor: cardBg,
                  style: TextStyle(color: textColor, fontSize: 12),
                  decoration: InputDecoration(
                    labelText: 'Barangay',
                    isDense: true,
                    filled: true,
                    fillColor: cardBg,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: cardBorder)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                  items: ['All', ...AccountService.pagsanjanBarangays].map((b) => DropdownMenuItem(value: b, child: Text(b))).toList(),
                  onChanged: (val) => setState(() => _selectedBarangayFilter = val ?? 'All'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // VISITS LIST
          if (filteredVisits.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  isTagalog ? 'Walang nahanap na iskedyul ng pagbisita.' : 'No field visits scheduled yet.',
                  style: TextStyle(color: subtextColor),
                ),
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: filteredVisits.length,
              itemBuilder: (context, index) {
                final visit = filteredVisits[index];
                final isCompleted = visit.status == 'Completed';

                return Card(
                  color: cardBg,
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: cardBorder),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: (isCompleted ? const Color(0xFF16A34A) : const Color(0xFF0284C7)).withValues(alpha: 0.15),
                              foregroundColor: isCompleted ? const Color(0xFF16A34A) : const Color(0xFF0284C7),
                              child: Icon(isCompleted ? Icons.check_circle_rounded : Icons.event_available_rounded),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(visit.farmerName, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: textColor)),
                                  Text('Brgy. ${visit.barangay} • ${visit.cropType}', style: TextStyle(fontSize: 12, color: subtextColor)),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: (isCompleted ? const Color(0xFF16A34A) : const Color(0xFF0284C7)).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                visit.status,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: isCompleted ? const Color(0xFF16A34A) : const Color(0xFF0284C7),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '${isTagalog ? "Layunin ng Pagbisita" : "Purpose"}: ${visit.purpose}',
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: textColor),
                        ),
                        if (visit.findings.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.notes_rounded, size: 16, color: Color(0xFF0284C7)),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    '${isTagalog ? "Mga Natuklasan / Payo" : "Technician Findings"}: ${visit.findings}',
                                    style: TextStyle(fontSize: 12, color: subtextColor),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              DateFormat('MMM dd, yyyy · hh:mm a').format(visit.scheduledDate),
                              style: TextStyle(fontSize: 11, color: subtextColor),
                            ),
                            Wrap(
                              spacing: 8,
                              children: [
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFF0056B3),
                                    side: const BorderSide(color: Color(0xFF0056B3), width: 1.5),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  ),
                                  icon: const Icon(Icons.polyline_rounded, size: 16),
                                  label: Text(
                                    isTagalog ? 'Iguhit/Edit Boundary' : 'Draw/Edit Boundary',
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                  ),
                                  onPressed: () {
                                    final farmerFarm = service.farms.firstWhere(
                                      (f) => f.farmerId == visit.farmerId || f.farmerName.trim().toLowerCase() == visit.farmerName.trim().toLowerCase(),
                                      orElse: () => FarmRecord(
                                        id: 'AUTO_${visit.farmerId}',
                                        farmerId: visit.farmerId,
                                        farmerName: visit.farmerName,
                                        locationName: 'Sitio ${visit.barangay}',
                                        latitude: 14.2790,
                                        longitude: 121.4550,
                                        landAreaHectares: 2.0,
                                        tenureStatus: 'Owner',
                                        cropType: visit.cropType,
                                        barangay: visit.barangay,
                                        soilType: 'Clay Loam',
                                      ),
                                    );
                                    _showEditFarmBoundaryDialog(context, service, farmerFarm, isTagalog);
                                  },
                                ),
                                if (!isCompleted)
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: const Color(0xFF16A34A),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    ),
                                    icon: const Icon(Icons.check_rounded, size: 16),
                                    label: Text(isTagalog ? 'I-mark bilang Completed' : 'Mark Completed'),
                                    onPressed: () => _showAddFindingsDialog(context, visit, isTagalog),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  // ==========================================
  // MODULE 2: FARMER & FARM/PLANTING MONITORING (EXACT MATCHING SCREENSHOT)
  // ==========================================
  Widget _buildMonitoringView(
    AccountService service,
    bool isTagalog,
    bool isDark,
    Color cardBg,
    Color textColor,
    Color subtextColor,
    Color cardBorder,
    Color primaryAccent,
  ) {
    final activeFarmers = service.activeFarmers;
    final activeFarms = service.activeFarms;

    final filteredFarmers = activeFarmers.where((farmer) {
      final matchesBrgy = _selectedBarangayFilter == 'All' || farmer.barangay.toLowerCase() == _selectedBarangayFilter.toLowerCase();
      final query = _searchQuery.toLowerCase();
      final matchesQuery = query.isEmpty ||
          farmer.profileName.toLowerCase().contains(query) ||
          farmer.organization.toLowerCase().contains(query) ||
          farmer.barangay.toLowerCase().contains(query);
      return matchesBrgy && matchesQuery;
    }).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isTagalog ? 'Pagsubaybay sa Sakahan at Uri ng Lupa' : 'Farm Land & Soil Monitoring',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: textColor),
          ),
          const SizedBox(height: 4),
          Text(
            isTagalog ? 'I-update ang GPS Boundaries, Soil Type (Lupa), at Status ng Sakahan' : 'Update GPS boundaries, soil typing & farm status for DSS AI precision',
            style: TextStyle(fontSize: 12, color: subtextColor),
          ),
          const SizedBox(height: 16),

          if (filteredFarmers.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  isTagalog ? 'Walang nahanap na magsasaka sa database.' : 'No farmers found in database.',
                  style: TextStyle(color: subtextColor),
                ),
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: filteredFarmers.length,
              itemBuilder: (context, index) {
                final farmer = filteredFarmers[index];
                final farmerFarms = activeFarms.where(
                  (f) => f.farmerId == farmer.id || f.farmerName.trim().toLowerCase() == farmer.profileName.trim().toLowerCase(),
                ).toList();

                final displayFarms = farmerFarms.isNotEmpty
                    ? farmerFarms
                    : [
                        FarmRecord(
                          id: 'AUTO_${farmer.id}',
                          farmerId: farmer.id,
                          farmerName: farmer.profileName,
                          locationName: 'Farm Lot, Brgy. ${farmer.barangay}, Pagsanjan',
                          latitude: 14.2790,
                          longitude: 121.4550,
                          landAreaHectares: 1.01,
                          tenureStatus: 'Owner',
                          cropType: 'Rice',
                          barangay: farmer.barangay,
                          soilType: 'Clay Loam',
                        ),
                      ];

                return Card(
                  color: cardBg,
                  margin: const EdgeInsets.only(bottom: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: cardBorder),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // FARMER HEADER ROW (EXACT MATCHING SCREENSHOT)
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 22,
                              backgroundColor: const Color(0xFFDBEAFE),
                              child: Text(
                                farmer.profileName.isNotEmpty ? farmer.profileName[0].toUpperCase() : 'A',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF0056B3)),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    farmer.profileName,
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: textColor),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Brgy. ${farmer.barangay} • Contact: ${farmer.contactNumber}',
                                    style: TextStyle(fontSize: 12, color: subtextColor),
                                  ),
                                  Text(
                                    'Association: ${farmer.organization.isNotEmpty ? farmer.organization : "Independent"}',
                                    style: TextStyle(fontSize: 11.5, color: subtextColor),
                                  ),
                                ],
                              ),
                            ),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF0056B3),
                                side: const BorderSide(color: Color(0xFF0056B3), width: 1.5),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              ),
                              icon: const Icon(Icons.map_rounded, size: 16),
                              label: Text(
                                isTagalog ? '🗺️ View Map' : 'View Map',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                              ),
                              onPressed: () {
                                final firstFarm = displayFarms.first;
                                setState(() {
                                  _mapCenter = LatLng(firstFarm.latitude, firstFarm.longitude);
                                  _mapZoom = 17.5;
                                  _selectedIndex = 2; // Switch to GIS Map tab
                                });
                              },
                            ),
                          ],
                        ),

                        const Divider(height: 24, thickness: 1.2),

                        Text(
                          isTagalog ? 'Monitored Farms & Crops mula sa Database:' : 'Monitored Farms & Crops from Database:',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0056B3)),
                        ),
                        const SizedBox(height: 10),

                        // MONITORED FARMS CONTAINER LIST (EXACT MATCHING SCREENSHOT)
                        ...displayFarms.map((farm) {
                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF0F172A) : const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFBFDBFE)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.eco_rounded, color: Color(0xFF16A34A), size: 20),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Crop: ${farm.cropType} (${farm.landAreaHectares.toStringAsFixed(2)} ha) • Soil: ${farm.soilType.isNotEmpty ? farm.soilType : "Clay Loam"}',
                                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: textColor),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFDCFCE7),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Text(
                                        'Database Active',
                                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF15803D)),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Location: ${farm.locationName.isNotEmpty ? farm.locationName : "Farm Lot, Brgy. ${farm.barangay}, Pagsanjan"} • Tenure: ${farm.tenureStatus}',
                                  style: TextStyle(fontSize: 12, color: subtextColor),
                                ),
                                const SizedBox(height: 12),

                                // FULL WIDTH PRIMARY BUTTON (EXACT MATCHING SCREENSHOT)
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF0056B3),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(vertical: 12),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                      elevation: 2,
                                    ),
                                    icon: const Icon(Icons.polyline_rounded, size: 18),
                                    label: Text(
                                      isTagalog ? '🗺️ Draw / Edit Farm Boundary & Soil' : '🗺️ Draw / Edit Farm Boundary & Soil',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                    ),
                                    onPressed: () => _showEditFarmBoundaryDialog(context, service, farm, isTagalog),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  // ==========================================
  // MODULE 3: INTERACTIVE MAP
  // ==========================================
  Widget _buildInteractiveMapView(
    AccountService service,
    bool isTagalog,
    bool isDark,
    Color cardBg,
    Color textColor,
    Color subtextColor,
    Color cardBorder,
    Color primaryAccent,
  ) {
    final List<FarmRecord> displayedFarms = [];
    final mapMarkers = <Marker>[];
    final Map<String, int> barangayPinCounts = {};

    final activeFarmers = service.activeFarmers;
    final activeFarms = service.activeFarms;

    for (int index = 0; index < activeFarmers.length; index++) {
      final farmer = activeFarmers[index];

      final isHired = farmer.organization.toLowerCase().contains('hired') ||
          activeFarms.any((f) => (f.farmerId == farmer.id || f.farmerName == farmer.profileName) && f.tenureStatus.toLowerCase().contains('hired'));
      if (isHired) continue;

      final normBrgy = AccountService.normalizeBarangay(farmer.barangay);
      final matchesBarangay = _selectedBarangayFilter == 'All' ||
          normBrgy.toLowerCase() == AccountService.normalizeBarangay(_selectedBarangayFilter).toLowerCase();
      final query = _searchQuery.toLowerCase();
      final matchesQuery = query.isEmpty ||
          farmer.profileName.toLowerCase().contains(query) ||
          farmer.username.toLowerCase().contains(query) ||
          farmer.organization.toLowerCase().contains(query) ||
          normBrgy.toLowerCase().contains(query);

      if (!matchesBarangay || !matchesQuery) continue;

      final pinNumInBrgy = barangayPinCounts[normBrgy] ?? 0;
      barangayPinCounts[normBrgy] = pinNumInBrgy + 1;

      final center = BarangayResolver.barangayCenters[normBrgy] ?? const LatLng(14.2790, 121.4550);
      double angle = pinNumInBrgy * (2 * math.pi / 6);
      double radius = pinNumInBrgy == 0 ? 0.0 : (0.0022 + (pinNumInBrgy ~/ 6) * 0.0015);

      final pinLat = center.latitude + (radius * math.cos(angle));
      final pinLng = center.longitude + (radius * math.sin(angle));

      final matchingFarms = activeFarms.where(
        (f) => f.farmerId == farmer.id ||
               (f.farmerName.trim().isNotEmpty && f.farmerName.trim().toLowerCase() == farmer.profileName.trim().toLowerCase()) ||
               (f.farmerName.trim().isNotEmpty && f.farmerName.trim().toLowerCase() == farmer.username.trim().toLowerCase()),
      ).toList();

      if (matchingFarms.isNotEmpty) {
        for (int pIdx = 0; pIdx < matchingFarms.length; pIdx++) {
          final farm = matchingFarms[pIdx];
          final farmLat = farm.boundaryPoints.length >= 3
              ? calculatePolygonCentroid(farm.boundaryPoints).latitude
              : (farm.latitude != 0 ? farm.latitude : pinLat);
          final farmLng = farm.boundaryPoints.length >= 3
              ? calculatePolygonCentroid(farm.boundaryPoints).longitude
              : (farm.longitude != 0 ? farm.longitude : pinLng);

          final plotNameLabel = matchingFarms.length > 1
              ? '${farmer.profileName} (Lote ${pIdx + 1})'
              : farmer.profileName;

          final realFarmPlot = FarmRecord(
            id: farm.id,
            farmerId: farmer.id,
            farmerName: plotNameLabel,
            locationName: farm.locationName,
            latitude: farmLat,
            longitude: farmLng,
            landAreaHectares: farm.landAreaHectares,
            tenureStatus: farm.tenureStatus,
            cropType: farm.cropType,
            barangay: farm.barangay,
            boundaryPoints: farm.boundaryPoints,
          );

          displayedFarms.add(realFarmPlot);

          final showFarmerPins = _showRegisteredPins && (_mapOverlayFilter == 'All' || _mapOverlayFilter == 'Farmers Land');

          if (showFarmerPins) {
            mapMarkers.add(_buildBlueFarmMarker(realFarmPlot, () {
              LatLng center = LatLng(realFarmPlot.latitude, realFarmPlot.longitude);
              if (realFarmPlot.boundaryPoints.length >= 3) {
                center = calculatePolygonCentroid(realFarmPlot.boundaryPoints);
              }
              setState(() {
                _mapCenter = center;
                _mapZoom = 17.5;
              });
              _showFarmerPinDetailDialog(context, service, realFarmPlot, isTagalog);
            }));
          }
        }
      }
    }

    final farmBoundaryPolygons = <Polygon>[];

    // 1. FARMERS REGISTERED LAND POLYGONS
    if (_mapOverlayFilter == 'All' || _mapOverlayFilter == 'Farmers Land') {
      for (final farm in activeFarms) {
        if (farm.tenureStatus.toLowerCase().contains('hired')) continue;

        List<LatLng> polyPoints = List.from(farm.boundaryPoints);
        if (polyPoints.length < 3 && farm.latitude != 0 && farm.longitude != 0) {
          final sideM = math.sqrt(farm.landAreaHectares * 10000);
          final latOffset = (sideM / 2) / 111320.0;
          final lonOffset = (sideM / 2) / (111320.0 * math.cos(farm.latitude * math.pi / 180.0));

          polyPoints = [
            LatLng(farm.latitude - latOffset, farm.longitude - lonOffset),
            LatLng(farm.latitude - latOffset, farm.longitude + lonOffset),
            LatLng(farm.latitude + latOffset, farm.longitude + lonOffset),
            LatLng(farm.latitude + latOffset, farm.longitude - lonOffset),
          ];
        }

        if (polyPoints.length >= 3) {
          final cropLower = farm.cropType.toLowerCase();
          Color polyColor;

          if (cropLower.contains('rice') || cropLower.contains('palay')) {
            polyColor = const Color(0xFF15803D).withValues(alpha: 0.45);
          } else if (cropLower.contains('gulay') || cropLower.contains('veg')) {
            polyColor = const Color(0xFF0284C7).withValues(alpha: 0.45);
          } else if (cropLower.contains('prutas') || cropLower.contains('fruit')) {
            polyColor = const Color(0xFFD97706).withValues(alpha: 0.45);
          } else {
            polyColor = const Color(0xFF0056B3).withValues(alpha: 0.45);
          }

          farmBoundaryPolygons.add(
            Polygon(
              points: polyPoints,
              color: polyColor,
              borderColor: const Color(0xFFFACC15),
              borderStrokeWidth: 4.0,
            ),
          );
        }
      }
    }

    // 2. TECHNICIAN DSS SUITABILITY ZONES
    if (_mapOverlayFilter == 'All' || _mapOverlayFilter == 'Technician DSS Zones') {
      final effectiveDssZoneRecords = <DssZoneRecord>[
        for (final rec in service.cropRecommendations)
          DssZoneRecord(
            id: rec.id,
            name: rec.zoneName,
            barangay: rec.barangay,
            soilType: rec.soilType,
            recommendedCrops: rec.suggestedCrops.join(', '),
            irrigationAdvice: rec.irrigationAdvice,
            pestAdvice: rec.pestWarnings,
            notes: rec.seasonalNotes,
            boundaryPoints: rec.boundaryPoints,
            landAreaHectares: calculatePolygonAreaHectares(rec.boundaryPoints),
            createdAt: rec.createdAt,
          ),
        for (final z in _dssZones)
          if (!service.cropRecommendations.any((r) => r.id == z.id))
            z,
      ];

      for (final zone in effectiveDssZoneRecords) {
        if (zone.boundaryPoints.length >= 3) {
          farmBoundaryPolygons.add(
            Polygon(
              points: zone.boundaryPoints,
              color: const Color(0xFF16A34A).withValues(alpha: 0.35),
              borderColor: const Color(0xFF16A34A),
              borderStrokeWidth: 4.0,
            ),
          );

          mapMarkers.add(_buildDssZoneMarker(zone, () {
            LatLng center = calculatePolygonCentroid(zone.boundaryPoints);
            setState(() {
              _mapCenter = center;
              _mapZoom = 17.5;
            });
            _showDssZoneDetailDialog(context, service, zone, isTagalog);
          }));
        }
      }
    }

    return Container(
      padding: const EdgeInsets.all(16),
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: PagsanjanMapWidget(
              mapController: _techMapController,
              initialCenter: _mapCenter,
              initialZoom: _mapZoom,
              markers: mapMarkers,
              extraPolygons: farmBoundaryPolygons,
            ),
          ),

          // FLOATING MAP BOUNDARY FILTER BAR (ALL BORDERS vs FARMERS LAND vs DSS ZONES)
          Positioned(
            left: 16,
            top: 16,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0F172A) : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: primaryAccent, width: 1.5),
                boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 3))],
              ),
              child: SegmentedButton<String>(
                showSelectedIcon: false,
                style: ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  backgroundColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.selected)) {
                      return primaryAccent;
                    }
                    return Colors.transparent;
                  }),
                  foregroundColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.selected)) {
                      return Colors.white;
                    }
                    return primaryAccent;
                  }),
                ),
                segments: [
                  ButtonSegment(
                    value: 'All',
                    icon: const Icon(Icons.layers_rounded, size: 16),
                    label: Text(isTagalog ? 'Lahat (Both)' : 'All Borders', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                  ),
                  ButtonSegment(
                    value: 'Farmers Land',
                    icon: const Icon(Icons.agriculture_rounded, size: 16),
                    label: Text(isTagalog ? 'Lupa ng Magsasaka' : 'Farmers Land', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                  ),
                  ButtonSegment(
                    value: 'Technician DSS Zones',
                    icon: const Icon(Icons.map_rounded, size: 16),
                    label: Text(isTagalog ? 'DSS Area Zones' : 'DSS Area Zones', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                  ),
                ],
                selected: {_mapOverlayFilter},
                onSelectionChanged: (s) {
                  setState(() {
                    _mapOverlayFilter = s.first;
                  });
                },
              ),
            ),
          ),
          Positioned(
            right: 16,
            top: 16,
            child: ElevatedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PagsanjanMapScreen(
                    markers: mapMarkers,
                    extraPolygons: farmBoundaryPolygons,
                  ),
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryAccent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              icon: const Icon(Icons.fullscreen_rounded, size: 18),
              label: Text(isTagalog ? 'Buong Screen' : 'Full Screen'),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // MODULE 4: CROP & DSS ADVISORY (EXACT FULL ENHANCED ENGINE)
  // ==========================================
  Widget _buildDssAdvisoryView(
    AccountService service,
    bool isTagalog,
    bool isDark,
    Color cardBg,
    Color textColor,
    Color subtextColor,
    Color cardBorder,
    Color primaryAccent,
  ) {
    final availableCrops = _getUniqueDatabaseCrops(service);
    if (!availableCrops.contains(_dssSelectedCrop)) {
      _dssSelectedCrop = availableCrops.first;
    }

    final displayZones = <DssZoneRecord>[
      for (final rec in service.cropRecommendations)
        DssZoneRecord(
          id: rec.id,
          name: rec.zoneName,
          barangay: rec.barangay,
          soilType: rec.soilType,
          recommendedCrops: rec.suggestedCrops.join(', '),
          irrigationAdvice: rec.irrigationAdvice,
          pestAdvice: rec.pestWarnings,
          notes: rec.seasonalNotes,
          boundaryPoints: rec.boundaryPoints,
          landAreaHectares: calculatePolygonAreaHectares(rec.boundaryPoints),
          createdAt: rec.createdAt,
        ),
      for (final z in _dssZones)
        if (!service.cropRecommendations.any((r) => r.id == z.id))
          z,
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('DECISION SUPPORT SYSTEM', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF0056B3), letterSpacing: 1)),
                  const SizedBox(height: 2),
                  Text(
                    isTagalog ? 'Payo sa Tanim at DSS Advisory Engine' : 'Crop Recommendation & DSS Advisory Engine',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: textColor),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          // DSS GENERATOR FORM CARD
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cardBorder),
              boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 2))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: const BoxDecoration(color: Color(0xFFDBEAFE), shape: BoxShape.circle),
                      child: const Icon(Icons.psychology_rounded, color: Color(0xFF0056B3), size: 22),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      isTagalog ? 'Gumawa ng Payo sa Tanim (Technician Advisory)' : 'Generate Technical Crop Recommendation',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: textColor),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _dssSelectedCrop,
                        isExpanded: true,
                        dropdownColor: cardBg,
                        style: TextStyle(color: textColor, fontSize: 13),
                        decoration: InputDecoration(
                          labelText: isTagalog ? 'Pananim mula sa Database' : 'Target Crop from Database',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        ),
                        items: availableCrops.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                        onChanged: (val) => setState(() => _dssSelectedCrop = val ?? availableCrops.first),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _dssSelectedStage,
                        isExpanded: true,
                        dropdownColor: cardBg,
                        style: TextStyle(color: textColor, fontSize: 13),
                        decoration: InputDecoration(
                          labelText: isTagalog ? 'Yugto ng Tanim' : 'Growth Stage',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        ),
                        items: ['Early Planting / Seedling', 'Vegetative Stage', 'Flowering / Tillering', 'Harvest-Ready']
                            .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                            .toList(),
                        onChanged: (val) => setState(() => _dssSelectedStage = val ?? 'Vegetative Stage'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // DYNAMIC DSS ADVISORY RESULT CARD 1: FERTILIZER & WATER ADVISORY
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF0F172A) : const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.lightbulb_rounded, color: Colors.amber, size: 20),
                          SizedBox(width: 8),
                          Text(
                            'Pagsanjan Micro-climate Recommendation:',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: Color(0xFF1E3A8A)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _getDssRecommendationText(_dssSelectedCrop, _dssSelectedStage, isTagalog),
                        style: TextStyle(fontSize: 13, color: isDark ? Colors.white70 : const Color(0xFF1E293B), height: 1.45),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // DYNAMIC DSS ADVISORY RESULT CARD 2: PEST & DISEASE ALERT
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E1B2E) : const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFCA5A5)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.bug_report_rounded, color: Colors.redAccent, size: 20),
                          SizedBox(width: 8),
                          Text(
                            'Pest & Disease Advisory Warning:',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: Color(0xFF991B1B)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _getPestWarningText(_dssSelectedCrop, isTagalog),
                        style: TextStyle(fontSize: 13, color: isDark ? Colors.white70 : const Color(0xFF7F1D1D), height: 1.45),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0056B3),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () {
                      service.addPost(
                        'Technical Advisory: $_dssSelectedCrop ($_dssSelectedStage)',
                        '${_getDssRecommendationText(_dssSelectedCrop, _dssSelectedStage, isTagalog)}\n\n⚠️ Pest Warning: ${_getPestWarningText(_dssSelectedCrop, isTagalog)}',
                        category: 'General Advisory',
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            isTagalog ? 'Naipost na ang Payo sa Tanim para sa lahat ng magsasaka sa Supabase!' : 'Technical advisory broadcasted to all farmers in Supabase!',
                          ),
                          backgroundColor: const Color(0xFF0056B3),
                        ),
                      );
                    },
                    icon: const Icon(Icons.send_rounded, size: 18),
                    label: Text(
                      isTagalog ? 'I-broadcast ang Payong Ito sa Lahat ng Magsasaka' : 'Broadcast Advisory to All Farmers',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // DSS AREA BOUNDARY ZONES & SPECIAL LOCATIONS SECTION
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cardBorder),
              boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 2))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: const BoxDecoration(color: Color(0xFFDCFCE7), shape: BoxShape.circle),
                            child: const Icon(Icons.map_rounded, color: Color(0xFF16A34A), size: 22),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isTagalog ? 'Mga Mapped DSS Area Zones at Uri ng Lupa' : 'Mapped DSS Area Zones & Special Locations',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: textColor),
                                ),
                                Text(
                                  isTagalog ? 'Mag-plot ng boundary zone sa mapa para itakda ang uri ng lupa at kung ano ang puwedeng itanim' : 'Plot location boundaries on map to set soil types and suitable crops per zone',
                                  style: TextStyle(fontSize: 11.5, color: subtextColor),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0056B3),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      ),
                      onPressed: () => _showCreateDssZoneDialog(context, isTagalog, service),
                      icon: const Icon(Icons.add_location_alt_rounded, size: 18),
                      label: Text(
                        isTagalog ? '➕ Mag-plot ng Area Boundary' : '➕ Draw Area Boundary Zone',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                if (displayZones.isEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        isTagalog ? 'Walang na-plot na DSS Area Zone pa sa Supabase.' : 'No DSS boundary zones plotted yet in Supabase.',
                        style: TextStyle(color: subtextColor),
                      ),
                    ),
                  )
                else
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: displayZones.length,
                    itemBuilder: (context, index) {
                      final zone = displayZones[index];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF0F172A) : const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFBFDBFE)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.location_on_rounded, color: Color(0xFF0056B3), size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${zone.name} (Brgy. ${zone.barangay})',
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textColor),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(color: const Color(0xFFD97706).withValues(alpha: 0.15), borderRadius: BorderRadius.circular(8)),
                                  child: Text('Lupa: ${zone.soilType}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFFB45309))),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(color: const Color(0xFF16A34A).withValues(alpha: 0.15), borderRadius: BorderRadius.circular(8)),
                                  child: Text('${zone.landAreaHectares.toStringAsFixed(1)} ha', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF15803D))),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '🌾 Puwedeng Itanim: ${zone.recommendedCrops}',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0056B3)),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '💧 Patubig: ${zone.irrigationAdvice} • 🐛 Pest Alert: ${zone.pestAdvice}',
                              style: TextStyle(fontSize: 11.5, color: subtextColor),
                            ),
                            if (zone.notes.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                '📝 Bilin: ${zone.notes}',
                                style: TextStyle(fontSize: 11.5, fontStyle: FontStyle.italic, color: subtextColor),
                              ),
                            ],
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFF0056B3),
                                    side: const BorderSide(color: Color(0xFF0056B3)),
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  ),
                                  icon: const Icon(Icons.edit_location_alt_rounded, size: 16),
                                  label: Text(isTagalog ? 'I-edit ang Boundary Zone' : 'Edit Zone Boundary', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                                  onPressed: () => _showCreateDssZoneDialog(context, isTagalog, service, zone),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.redAccent,
                                    side: const BorderSide(color: Colors.redAccent),
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  ),
                                  icon: const Icon(Icons.delete_outline_rounded, size: 16),
                                  label: Text(isTagalog ? 'Bura' : 'Delete', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                                  onPressed: () async {
                                    setState(() {
                                      _dssZones.removeWhere((z) => z.id == zone.id);
                                    });
                                    await service.deleteTechnicianCropRecommendation(zone.id);
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _getDssRecommendationText(String crop, String stage, bool isTagalog) {
    final lowerCrop = crop.toLowerCase();
    if (lowerCrop.contains('rice') || lowerCrop.contains('palay')) {
      if (stage.contains('Vegetative')) {
        return isTagalog
            ? '🌿 Pataba: Maglagay ng Nitrogen (Urea 46-0-0) sa sukat na 2-3 bags/ha. Panatilihin ang antas ng tubig sa 3-5 cm. Monitorin ang posibleng brown planthopper.'
            : '🌿 Fertilizer: Apply Nitrogen (Urea 46-0-0) at 2-3 bags/ha. Maintain 3-5 cm shallow water level. Monitor for early stem borer and planthopper.';
      } else {
        return isTagalog
            ? '🌾 Katamtamang patubig bago ang ani. Iwasan ang labis na abono para sa magandang timbang ng palay.'
            : '🌾 Moderate irrigation prior to harvest. Avoid excessive nitrogen to ensure proper grain filling.';
      }
    } else if (lowerCrop.contains('talong') || lowerCrop.contains('eggplant')) {
      return isTagalog
          ? '🍆 Abono: Complete (14-14-14) tuwing 14 araw. Mag-spray ng organic neem-based extract laban sa fruit and shoot borer.'
          : '🍆 Fertilizer: Apply Complete (14-14-14) every 14 days. Apply botanical pesticides to manage fruit & shoot borer.';
    } else {
      return isTagalog
          ? '🌱 Panatilihin ang sapat na drainage at basang lupa para sa $crop. Maglagay ng organic compost o complete fertilizer.'
          : '🌱 Ensure adequate soil drainage and moisture for $crop. Apply organic compost or complete fertilizer.';
    }
  }

  String _getPestWarningText(String crop, bool isTagalog) {
    final lowerCrop = crop.toLowerCase();
    if (lowerCrop.contains('rice') || lowerCrop.contains('palay')) {
      return isTagalog
          ? '⚠️ Babala sa Stem Borer at Brown Planthopper: Mag-inspeksyon sa ilalim ng dahon. Gumamit ng Neem oil extract o aprobadong botanical spray kung lumagpas sa 5% ang infestation.'
          : '⚠️ Stem Borer & Planthopper Warning: Inspect lower tillers. Apply approved neem-based or botanical spray if infestation exceeds 5% threshold.';
    } else if (lowerCrop.contains('talong') || lowerCrop.contains('eggplant')) {
      return isTagalog
          ? '⚠️ Babala sa Fruit & Shoot Borer: Putulin at sunugin ang mga napektuhang ugat o bunga. Maglagay ng sticky traps sa paligid ng taniman.'
          : '⚠️ Fruit & Shoot Borer Alert: Prune affected shoots immediately. Place yellow sticky traps around the eggplant field.';
    } else {
      return isTagalog
          ? '⚠️ Mag-iingat sa Aphids, Whiteflies, at Leaf Miners. Panatilihing malinis ang paligid ng taniman mula sa mga damo.'
          : '⚠️ Monitor for Aphids, Whiteflies & Leaf Miners. Keep field perimeters clear of weeds to reduce pest reservoirs.';
    }
  }

  // ==========================================
  // MODULE 5: SPREADSHEET EXCEL DATA ENTRY (EXACT MATCHING USER SCREENSHOT)
  // ==========================================
  Widget _buildSpreadsheetView(
    AccountService service,
    bool isTagalog,
    bool isDark,
    Color cardBg,
    Color textColor,
    Color subtextColor,
    Color cardBorder,
    Color primaryAccent,
  ) {
    final defaultCategories = [
      {'key': 'Field Inspection Logs', 'label': isTagalog ? '🔍 Field Inspection Logs' : '🔍 Field Inspection Logs'},
      {'key': 'Seed & Fertilizer Subsidy', 'label': isTagalog ? '🌱 Seed & Fertilizer Subsidy' : '🌱 Seed & Fertilizer Subsidy'},
      {'key': 'Soil Testing & pH Assessment', 'label': isTagalog ? '🧪 Soil Testing & pH' : '🧪 Soil Testing & pH'},
      {'key': 'Calamity & Disaster Damage', 'label': isTagalog ? '⛈️ Calamity & Disaster Damage' : '⛈️ Calamity & Disaster Damage'},
      {'key': 'Market Farmgate Spot Price', 'label': isTagalog ? '📈 Market Spot Prices' : '📈 Market Spot Prices'},
    ];

    final filteredStandardRows = _spreadsheetRows.where((r) {
      final matchesCat = _selectedSpreadsheetCategory == 'All' || r.category == _selectedSpreadsheetCategory;
      final q = _searchQuery.toLowerCase();
      final matchesQ = q.isEmpty || r.farmerName.toLowerCase().contains(q) || r.barangay.toLowerCase().contains(q) || r.cropType.toLowerCase().contains(q);
      return matchesCat && matchesQ;
    }).toList();

    final customSheetIndex = _customExcelSheets.indexWhere((s) => s.title == _selectedSpreadsheetCategory);
    final isCustomSheet = customSheetIndex != -1;
    final activeCustomSheet = isCustomSheet ? _customExcelSheets[customSheetIndex] : null;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('SPREADSHEET EXCEL ENGINE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF0056B3), letterSpacing: 1)),
                  const SizedBox(height: 2),
                  Text(
                    'Spreadsheet Excel Data Entry & Field Logs',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: textColor),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0056B3),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                    onPressed: () => _showCreateCustomTableDialog(context, isTagalog),
                    icon: const Icon(Icons.grid_on_rounded, size: 18),
                    label: Text(isTagalog ? '➕ Create Custom Table' : '➕ Create Custom Table', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                    onPressed: () {
                      setState(() {
                        if (isCustomSheet && activeCustomSheet != null) {
                          activeCustomSheet.rows.add(
                            List.generate(activeCustomSheet.headers.length, (colIdx) => colIdx == 0 ? DateFormat('yyyy-MM-dd').format(DateTime.now()) : ''),
                          );
                        } else {
                          _spreadsheetRows.add(
                            TechnicianSpreadsheetRecord(
                              id: 'EXCEL_${DateTime.now().millisecondsSinceEpoch}',
                              date: DateFormat('yyyy-MM-dd').format(DateTime.now()),
                              barangay: 'Biñan',
                              farmerName: 'New Farmer Entry',
                              cropType: 'Palay / Gulay',
                              category: _selectedSpreadsheetCategory,
                              valueOrVolume: '1.0 ha / 2 Sacks',
                              unitOrPrice: '₱50.00',
                              statusOrFindings: 'Newly Logged Entry',
                            ),
                          );
                        }
                      });
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(isTagalog ? 'Naidagdag ang bagong row sa spreadsheet!' : 'Added new row to spreadsheet!'),
                          backgroundColor: const Color(0xFF16A34A),
                          duration: const Duration(seconds: 1),
                        ),
                      );
                    },
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('➕ Add Row', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0284C7),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                    onPressed: () async {
                      // SAVE DRAFT TO SUPABASE & LOCAL MEMORY
                      try {
                        int saveCount = 0;
                        for (final row in _spreadsheetRows) {
                          try {
                            await SupabaseService.client.from('technician_field_logs').upsert({
                              'id': row.id,
                              'date': row.date,
                              'barangay': row.barangay,
                              'farmer_name': row.farmerName,
                              'crop_type': row.cropType,
                              'category': row.category,
                              'value_or_volume': row.valueOrVolume,
                              'unit_or_price': row.unitOrPrice,
                              'status_or_findings': row.statusOrFindings,
                              'status': 'Draft',
                              'technician_name': service.activeUserName,
                              'created_at': DateTime.now().toUtc().toIso8601String(),
                            });
                            saveCount++;
                          } catch (e) {
                            debugPrint('Note on technician_field_logs draft save: $e');
                          }
                        }
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isTagalog
                                    ? '💾 Na-save na ang $saveCount draft rows sa Supabase! Hindi mawawala ang inyong gawa.'
                                    : '💾 Saved $saveCount draft rows to Supabase! Your work is preserved.',
                              ),
                              backgroundColor: const Color(0xFF0284C7),
                            ),
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Supabase save notice: $e'), backgroundColor: Colors.orange.shade800),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.save_rounded, size: 18),
                    label: Text(isTagalog ? '💾 Save Draft' : '💾 Save Draft', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    ),
                    onPressed: () async {
                      // SELECTIVE SUBMISSION DIRECTLY TO SUPABASE
                      final selectedRowsToSubmit = _spreadsheetRows.where((r) => _selectedRowIds.contains(r.id)).toList();

                      if (selectedRowsToSubmit.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              isTagalog
                                  ? 'Pumili muna ng kahit isang row/entry gamit ang Checkbox bago mag-submit sa Admin!'
                                  : 'Please select at least one row/entry using the Checkbox before submitting!',
                            ),
                            backgroundColor: Colors.orange.shade800,
                          ),
                        );
                        return;
                      }

                      try {
                        int syncCount = 0;
                        for (final row in selectedRowsToSubmit) {
                          try {
                            await SupabaseService.client.from('technician_field_logs').upsert({
                              'id': row.id,
                              'date': row.date,
                              'barangay': row.barangay,
                              'farmer_name': row.farmerName,
                              'crop_type': row.cropType,
                              'category': row.category,
                              'value_or_volume': row.valueOrVolume,
                              'unit_or_price': row.unitOrPrice,
                              'status_or_findings': row.statusOrFindings,
                              'status': 'Submitted',
                              'technician_name': service.activeUserName,
                              'created_at': DateTime.now().toUtc().toIso8601String(),
                            });
                          } catch (e) {
                            debugPrint('Note on technician_field_logs submit: $e');
                          }

                          await SupabaseService.client.from('activity_logs').insert({
                            'id': 'LOG_${DateTime.now().millisecondsSinceEpoch}_${math.Random().nextInt(9999)}',
                            'user_name': service.activeUserName,
                            'action': 'SUBMITTED_SPREADSHEET_REPORT',
                            'module': 'Technician Portal',
                            'details': '[${row.category}] Farmer: ${row.farmerName} (${row.barangay}) - Crop: ${row.cropType} (${row.valueOrVolume}): ${row.statusOrFindings}',
                            'timestamp': DateTime.now().toUtc().toIso8601String(),
                          });
                          syncCount++;
                        }
                        await service.loadFromSupabase(silent: true);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isTagalog
                                    ? '📤 Matagumpay na na-submit ang $syncCount napiling ulat sa Main Admin Dashboard sa Supabase!'
                                    : '📤 Successfully submitted $syncCount selected reports to Main Admin Dashboard in Supabase!',
                              ),
                              backgroundColor: const Color(0xFF16A34A),
                            ),
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Supabase submit notice: $e'), backgroundColor: Colors.orange.shade800),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.send_rounded, size: 18),
                    label: Text(
                      isTagalog ? '📤 I-submit ang Napili (${_selectedRowIds.length})' : '📤 Submit Selected (${_selectedRowIds.length})',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          // SPREADSHEET TABLE / SHEET TABS (DEFAULT CATEGORIES + CUSTOM CREATED TABLES)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ...defaultCategories.map((cat) {
                  final isSel = _selectedSpreadsheetCategory == cat['key'];
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      selected: isSel,
                      label: Text(cat['label']!, style: TextStyle(fontWeight: isSel ? FontWeight.bold : FontWeight.normal, fontSize: 12)),
                      selectedColor: const Color(0xFFDBEAFE),
                      checkmarkColor: primaryAccent,
                      side: BorderSide(color: isSel ? primaryAccent : cardBorder),
                      onSelected: (val) {
                        setState(() {
                          _selectedSpreadsheetCategory = cat['key']!;
                        });
                      },
                    ),
                  );
                }),
                ..._customExcelSheets.map((sheet) {
                  final isSel = _selectedSpreadsheetCategory == sheet.title;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      selected: isSel,
                      avatar: const Icon(Icons.grid_on_rounded, size: 14, color: Color(0xFF0284C7)),
                      label: Text('📄 ${sheet.title}', style: TextStyle(fontWeight: isSel ? FontWeight.bold : FontWeight.normal, fontSize: 12)),
                      selectedColor: const Color(0xFFE0F2FE),
                      checkmarkColor: const Color(0xFF0284C7),
                      side: BorderSide(color: isSel ? const Color(0xFF0284C7) : cardBorder),
                      onSelected: (val) {
                        setState(() {
                          _selectedSpreadsheetCategory = sheet.title;
                        });
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // SPREADSHEET EXCEL GRID TABLE (EXACT MATCHING SCREENSHOT ROUNDED PILLS)
          Card(
            color: cardBg,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: cardBorder)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.menu_rounded, color: Color(0xFF16A34A), size: 20),
                      const SizedBox(width: 8),
                      Text(
                        isCustomSheet
                            ? 'Excel Grid: ${activeCustomSheet?.title} (${activeCustomSheet?.rows.length} Rows)'
                            : 'Excel Grid: $_selectedSpreadsheetCategory (${filteredStandardRows.length} Rows)',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textColor),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // HORIZONTALLY SCROLLABLE SPREADSHEET GRID (ROUNDED PILL CELL EDITING)
                  Scrollbar(
                    thumbVisibility: true,
                    controller: _horizScrollController,
                    child: SingleChildScrollView(
                      controller: _horizScrollController,
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: isCustomSheet && activeCustomSheet != null
                            ? DataTable(
                                headingRowColor: WidgetStateProperty.all(isDark ? const Color(0xFF1E293B) : const Color(0xFFEFF6FF)),
                                columns: [
                                  ...activeCustomSheet.headers.map((h) => DataColumn(
                                        label: Text(h, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                      )),
                                  const DataColumn(label: Text('Action', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                ],
                                rows: activeCustomSheet.rows.map((rowCells) {
                                  final rIdx = activeCustomSheet.rows.indexOf(rowCells);
                                  return DataRow(
                                    cells: [
                                      ...List.generate(activeCustomSheet.headers.length, (cIdx) {
                                        final cellValue = (cIdx < rowCells.length) ? rowCells[cIdx] : '';
                                        return DataCell(
                                          Container(
                                            width: 140,
                                            height: 38,
                                            padding: const EdgeInsets.symmetric(horizontal: 10),
                                            decoration: BoxDecoration(
                                              color: isDark ? const Color(0xFF1E293B) : Colors.white,
                                              borderRadius: BorderRadius.circular(20),
                                              border: Border.all(color: Colors.grey.shade300),
                                            ),
                                            child: Center(
                                              child: TextFormField(
                                                initialValue: cellValue,
                                                style: TextStyle(fontSize: 12, color: textColor),
                                                decoration: const InputDecoration(
                                                  isDense: true,
                                                  contentPadding: EdgeInsets.zero,
                                                  border: InputBorder.none,
                                                ),
                                                onChanged: (val) {
                                                  if (cIdx < rowCells.length) {
                                                    rowCells[cIdx] = val;
                                                  }
                                                },
                                              ),
                                            ),
                                          ),
                                        );
                                      }),
                                      DataCell(
                                        IconButton(
                                          icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 18),
                                          tooltip: 'Delete Row',
                                          onPressed: () {
                                            setState(() {
                                              activeCustomSheet.rows.removeAt(rIdx);
                                            });
                                          },
                                        ),
                                      ),
                                    ],
                                  );
                                }).toList(),
                              )
                            : DataTable(
                                headingRowColor: WidgetStateProperty.all(isDark ? const Color(0xFF1E293B) : const Color(0xFFEFF6FF)),
                                columns: [
                                  DataColumn(
                                    label: Tooltip(
                                      message: 'Select All / Unselect All',
                                      child: Checkbox(
                                        value: filteredStandardRows.isNotEmpty && _selectedRowIds.containsAll(filteredStandardRows.map((r) => r.id)),
                                        activeColor: const Color(0xFF16A34A),
                                        onChanged: (val) {
                                          setState(() {
                                            if (val == true) {
                                              _selectedRowIds.addAll(filteredStandardRows.map((r) => r.id));
                                            } else {
                                              _selectedRowIds.removeAll(filteredStandardRows.map((r) => r.id));
                                            }
                                          });
                                        },
                                      ),
                                    ),
                                  ),
                                  const DataColumn(label: Text('Date', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                  const DataColumn(label: Text('Barangay', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                  const DataColumn(label: Text('Farmer Name', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                  const DataColumn(label: Text('Crop / Item', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                  const DataColumn(label: Text('Category / Activity', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                  const DataColumn(label: Text('Quantity / Area', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                  const DataColumn(label: Text('Price / Unit', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                  const DataColumn(label: Text('Status & Findings', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                  const DataColumn(label: Text('Action', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                ],
                                rows: filteredStandardRows.map((row) {
                                  return DataRow(
                                    cells: [
                                      DataCell(
                                        Checkbox(
                                          value: _selectedRowIds.contains(row.id),
                                          activeColor: const Color(0xFF16A34A),
                                          onChanged: (val) {
                                            setState(() {
                                              if (val == true) {
                                                _selectedRowIds.add(row.id);
                                              } else {
                                                _selectedRowIds.remove(row.id);
                                              }
                                            });
                                          },
                                        ),
                                      ),
                                      DataCell(
                                        Container(
                                          width: 110,
                                          height: 38,
                                          padding: const EdgeInsets.symmetric(horizontal: 10),
                                          decoration: BoxDecoration(
                                            color: isDark ? const Color(0xFF1E293B) : Colors.white,
                                            borderRadius: BorderRadius.circular(20),
                                            border: Border.all(color: Colors.grey.shade300),
                                          ),
                                          child: Center(
                                            child: TextFormField(
                                              initialValue: row.date,
                                              style: TextStyle(fontSize: 12, color: textColor),
                                              decoration: const InputDecoration(isDense: true, border: InputBorder.none, contentPadding: EdgeInsets.zero),
                                              onChanged: (val) => row.date = val,
                                            ),
                                          ),
                                        ),
                                      ),
                                      DataCell(
                                        Container(
                                          width: 100,
                                          height: 38,
                                          padding: const EdgeInsets.symmetric(horizontal: 10),
                                          decoration: BoxDecoration(
                                            color: isDark ? const Color(0xFF1E293B) : Colors.white,
                                            borderRadius: BorderRadius.circular(20),
                                            border: Border.all(color: Colors.grey.shade300),
                                          ),
                                          child: Center(
                                            child: TextFormField(
                                              initialValue: row.barangay,
                                              style: TextStyle(fontSize: 12, color: textColor),
                                              decoration: const InputDecoration(isDense: true, border: InputBorder.none, contentPadding: EdgeInsets.zero),
                                              onChanged: (val) => row.barangay = val,
                                            ),
                                          ),
                                        ),
                                      ),
                                      DataCell(
                                        Container(
                                          width: 140,
                                          height: 38,
                                          padding: const EdgeInsets.symmetric(horizontal: 10),
                                          decoration: BoxDecoration(
                                            color: isDark ? const Color(0xFF1E293B) : Colors.white,
                                            borderRadius: BorderRadius.circular(20),
                                            border: Border.all(color: Colors.grey.shade300),
                                          ),
                                          child: Center(
                                            child: TextFormField(
                                              initialValue: row.farmerName,
                                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0056B3)),
                                              decoration: const InputDecoration(isDense: true, border: InputBorder.none, contentPadding: EdgeInsets.zero),
                                              onChanged: (val) => row.farmerName = val,
                                            ),
                                          ),
                                        ),
                                      ),
                                      DataCell(
                                        Container(
                                          width: 130,
                                          height: 38,
                                          padding: const EdgeInsets.symmetric(horizontal: 10),
                                          decoration: BoxDecoration(
                                            color: isDark ? const Color(0xFF1E293B) : Colors.white,
                                            borderRadius: BorderRadius.circular(20),
                                            border: Border.all(color: Colors.grey.shade300),
                                          ),
                                          child: Center(
                                            child: TextFormField(
                                              initialValue: row.cropType,
                                              style: TextStyle(fontSize: 12, color: textColor),
                                              decoration: const InputDecoration(isDense: true, border: InputBorder.none, contentPadding: EdgeInsets.zero),
                                              onChanged: (val) => row.cropType = val,
                                            ),
                                          ),
                                        ),
                                      ),
                                      DataCell(
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(row.category, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF0284C7))),
                                        ),
                                      ),
                                      DataCell(
                                        Container(
                                          width: 120,
                                          height: 38,
                                          padding: const EdgeInsets.symmetric(horizontal: 10),
                                          decoration: BoxDecoration(
                                            color: isDark ? const Color(0xFF1E293B) : Colors.white,
                                            borderRadius: BorderRadius.circular(20),
                                            border: Border.all(color: Colors.grey.shade300),
                                          ),
                                          child: Center(
                                            child: TextFormField(
                                              initialValue: row.valueOrVolume,
                                              style: TextStyle(fontSize: 12, color: textColor),
                                              decoration: const InputDecoration(isDense: true, border: InputBorder.none, contentPadding: EdgeInsets.zero),
                                              onChanged: (val) => row.valueOrVolume = val,
                                            ),
                                          ),
                                        ),
                                      ),
                                      DataCell(
                                        Container(
                                          width: 110,
                                          height: 38,
                                          padding: const EdgeInsets.symmetric(horizontal: 10),
                                          decoration: BoxDecoration(
                                            color: isDark ? const Color(0xFF1E293B) : Colors.white,
                                            borderRadius: BorderRadius.circular(20),
                                            border: Border.all(color: Colors.grey.shade300),
                                          ),
                                          child: Center(
                                            child: TextFormField(
                                              initialValue: row.unitOrPrice,
                                              style: TextStyle(fontSize: 12, color: textColor),
                                              decoration: const InputDecoration(isDense: true, border: InputBorder.none, contentPadding: EdgeInsets.zero),
                                              onChanged: (val) => row.unitOrPrice = val,
                                            ),
                                          ),
                                        ),
                                      ),
                                      DataCell(
                                        Container(
                                          width: 180,
                                          height: 38,
                                          padding: const EdgeInsets.symmetric(horizontal: 10),
                                          decoration: BoxDecoration(
                                            color: isDark ? const Color(0xFF1E293B) : Colors.white,
                                            borderRadius: BorderRadius.circular(20),
                                            border: Border.all(color: Colors.grey.shade300),
                                          ),
                                          child: Center(
                                            child: TextFormField(
                                              initialValue: row.statusOrFindings,
                                              style: TextStyle(fontSize: 12, color: textColor),
                                              decoration: const InputDecoration(isDense: true, border: InputBorder.none, contentPadding: EdgeInsets.zero),
                                              onChanged: (val) => row.statusOrFindings = val,
                                            ),
                                          ),
                                        ),
                                      ),
                                      DataCell(
                                        IconButton(
                                          icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 18),
                                          tooltip: 'Delete Row',
                                          onPressed: () {
                                            setState(() {
                                              _spreadsheetRows.remove(row);
                                            });
                                          },
                                        ),
                                      ),
                                    ],
                                  );
                                }).toList(),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showCreateCustomTableDialog(BuildContext context, bool isTagalog) {
    final titleCtrl = TextEditingController();
    final headersCtrl = TextEditingController(text: 'Date, Barangay, Farmer Name, Crop / Item, Quantity / Value, Status / Notes');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.grid_on_rounded, color: Color(0xFF0056B3)),
            const SizedBox(width: 8),
            Text(isTagalog ? 'Gumawa ng Bagong Talaan / Table' : 'Create New Custom Spreadsheet Table'),
          ],
        ),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: InputDecoration(
                  labelText: isTagalog ? 'Pangalan ng Talaan / Sheet Name' : 'Table / Sheet Name',
                  hintText: isTagalog ? 'hal. Ulat sa Fertilization Q2 2026' : 'e.g., Q2 2026 Fertilizer Report',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: headersCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: isTagalog ? 'Mga Pangalan ng Column / Headers (Nakahati sa Comma)' : 'Column Names / Headers (Comma Separated)',
                  hintText: 'Date, Barangay, Farmer Name, Crop, Quantity, Notes',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  helperText: isTagalog ? 'I-type ang mga pangalan ng haligi na nakahati sa comma (,)' : 'Type column names separated by commas',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(isTagalog ? 'Kanselahin' : 'Cancel')),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0056B3), foregroundColor: Colors.white),
            icon: const Icon(Icons.check_rounded, size: 18),
            label: Text(isTagalog ? 'I-save ang Talaan' : 'Create Table'),
            onPressed: () {
              final title = titleCtrl.text.trim();
              final rawHeaders = headersCtrl.text.split(',').map((h) => h.trim()).where((h) => h.isNotEmpty).toList();
              if (title.isNotEmpty && rawHeaders.isNotEmpty) {
                setState(() {
                  final newSheetId = 'CUSTOM_SHEET_${DateTime.now().millisecondsSinceEpoch}';
                  _customExcelSheets.add(
                    TechnicianExcelSheet(
                      id: newSheetId,
                      title: title,
                      headers: rawHeaders,
                      rows: [
                        List.generate(rawHeaders.length, (colIdx) => colIdx == 0 ? DateFormat('yyyy-MM-dd').format(DateTime.now()) : ''),
                      ],
                    ),
                  );
                  _selectedSpreadsheetCategory = title;
                });
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(isTagalog ? 'Naidagdag ang bagong custom table na "$title"!' : 'Created custom table "$title"!'),
                    backgroundColor: const Color(0xFF0056B3),
                  ),
                );
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required Color cardBg,
    required Color textColor,
    required Color cardBorder,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardBorder),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.15),
            foregroundColor: color,
            radius: 20,
            child: Icon(icon, size: 22),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.bold)),
              Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: textColor)),
            ],
          ),
        ],
      ),
    );
  }

  void _showScheduleVisitDialog(BuildContext context, AccountService service, bool isTagalog) {
    String selectedFarmerId = service.farmers.isNotEmpty ? service.farmers.first.id : '';
    final purposeCtrl = TextEditingController(text: 'Pest Inspection & Soil Check');
    DateTime selectedDate = DateTime.now().add(const Duration(days: 1));

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final farmer = service.farmers.firstWhere((f) => f.id == selectedFarmerId, orElse: () => service.farmers.first);
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                const Icon(Icons.event_note_rounded, color: Color(0xFF0056B3)),
                const SizedBox(width: 8),
                Text(isTagalog ? 'I-iskedyul ang Pagbisita' : 'Schedule Field Visit'),
              ],
            ),
            content: SizedBox(
              width: 440,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: selectedFarmerId,
                    decoration: InputDecoration(
                      labelText: isTagalog ? 'Pumili ng Magsasaka mula sa Database' : 'Select Farmer from Database',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    items: service.farmers.map((f) => DropdownMenuItem(value: f.id, child: Text('${f.profileName} (${f.barangay})'))).toList(),
                    onChanged: (val) {
                      if (val != null) setDialogState(() => selectedFarmerId = val);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: purposeCtrl,
                    decoration: InputDecoration(
                      labelText: isTagalog ? 'Layunin ng Pagbisita' : 'Purpose of Visit',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(isTagalog ? 'Petsa ng Pagbisita:' : 'Scheduled Date:'),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: selectedDate,
                            firstDate: DateTime.now(),
                            lastDate: DateTime.now().add(const Duration(days: 90)),
                          );
                          if (picked != null) setDialogState(() => selectedDate = picked);
                        },
                        icon: const Icon(Icons.calendar_month_rounded, size: 16),
                        label: Text(DateFormat('MMM dd, yyyy').format(selectedDate)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: Text(isTagalog ? 'Kanselahin' : 'Cancel')),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0056B3), foregroundColor: Colors.white),
                onPressed: () {
                  final farm = service.farms.firstWhere((f) => f.farmerId == farmer.id || f.farmerName == farmer.profileName, orElse: () => service.farms.first);
                  setState(() {
                    _manualVisits.insert(
                      0,
                      TechnicianVisit(
                        id: 'V_${DateTime.now().millisecondsSinceEpoch}',
                        farmerId: farmer.id,
                        farmerName: farmer.profileName,
                        barangay: farmer.barangay,
                        cropType: farm.cropType,
                        scheduledDate: selectedDate,
                        purpose: purposeCtrl.text.trim().isEmpty ? 'General Field Inspection' : purposeCtrl.text.trim(),
                      ),
                    );
                  });
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(isTagalog ? 'Nai-iskedyul na ang pagbisita!' : 'Field visit scheduled successfully!'), backgroundColor: const Color(0xFF0056B3)),
                  );
                },
                child: Text(isTagalog ? 'I-save ang Iskedyul' : 'Save Schedule'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showEditFarmBoundaryDialog(BuildContext context, AccountService service, FarmRecord farm, bool isTagalog) {
    final List<LatLng> boundaryPoints = List.from(farm.boundaryPoints);
    String selectedSoilType = farm.soilType.isNotEmpty ? farm.soilType : 'Clay Loam';
    String seasonSuitability = farm.seasonSuitability.isNotEmpty ? farm.seasonSuitability : 'Irrigated Lowland (NIA Canal Water Year-Round)';
    String soilPh = farm.soilPh.isNotEmpty ? farm.soilPh : 'Optimal pH (6.0 - 6.8) - High NPK Rating';
    String fertilizerAdvice = farm.fertilizerAdvice.isNotEmpty ? farm.fertilizerAdvice : 'Urea (46-0-0) @ 2-3 bags/ha + Complete (14-14-14)';
    String irrigationAdvice = farm.irrigationAdvice.isNotEmpty ? farm.irrigationAdvice : 'Maintain 3-5 cm shallow water level (AWD)';
    String pestAdvice = farm.pestAdvice.isNotEmpty ? farm.pestAdvice : 'Monitor for Stem Borer & Planthopper; Neem Oil Spray';
    String recommendedCrops = farm.recommendedCrops.isNotEmpty ? farm.recommendedCrops : 'Rice / Palay (Inbred & Hybrid)';
    final notesCtrl = TextEditingController(text: farm.technicianNotes);
    bool isPanelExpanded = false; // MINIMIZABLE PANEL CONTROL (Defaults to minimized for max map space)
    final MapController mapController = MapController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final computedHa = calculatePolygonAreaHectares(boundaryPoints);

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            contentPadding: EdgeInsets.zero,
            backgroundColor: const Color(0xFFF8FAFC),
            title: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: const BoxDecoration(
                color: Color(0xFF0056B3),
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.map_rounded, color: Colors.white, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isTagalog ? 'Iguhit at I-edit ang Boundary ni ${farm.farmerName}' : 'Draw & Edit Boundary for ${farm.farmerName}',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          'Brgy. ${farm.barangay} • ${farm.cropType} (${computedHa > 0 ? computedHa.toStringAsFixed(2) : farm.landAreaHectares.toStringAsFixed(2)} ha)',
                          style: const TextStyle(fontSize: 11, color: Color(0xFFBFDBFE)),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(isPanelExpanded ? Icons.tune_rounded : Icons.tune_outlined, color: Colors.white),
                    tooltip: isPanelExpanded ? 'Minimize Options' : 'Configure DSS & Soil Rules',
                    onPressed: () => setDialogState(() => isPanelExpanded = !isPanelExpanded),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
            content: SizedBox(
              width: 760,
              height: 600,
              child: Column(
                children: [
                  // MINIMIZABLE / EXPANDABLE DSS LAND USAGE CONFIGURATION PANEL
                  Container(
                    width: double.infinity,
                    color: const Color(0xFFEFF6FF),
                    child: Column(
                      children: [
                        // MINIMIZED BAR (Compact 1-line summary when collapsed)
                        InkWell(
                          onTap: () => setDialogState(() => isPanelExpanded = !isPanelExpanded),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            child: Row(
                              children: [
                                const Icon(Icons.psychology_rounded, color: Color(0xFF0056B3), size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Row(
                                      children: [
                                        Text(
                                          '${isTagalog ? "DSS Plot Settings" : "DSS Plot Rules"}: ',
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF1E3A8A)),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(color: const Color(0xFFD97706).withValues(alpha: 0.15), borderRadius: BorderRadius.circular(6)),
                                          child: Text('Lupa: $selectedSoilType', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFFB45309))),
                                        ),
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(color: const Color(0xFF16A34A).withValues(alpha: 0.15), borderRadius: BorderRadius.circular(6)),
                                          child: Text('Puwedeng Itanim: $recommendedCrops', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF15803D))),
                                        ),
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(color: const Color(0xFF0284C7).withValues(alpha: 0.15), borderRadius: BorderRadius.circular(6)),
                                          child: Text('Tubig: $seasonSuitability', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF0284C7))),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(
                                  isPanelExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                                  color: const Color(0xFF0056B3),
                                  size: 20,
                                ),
                                Text(
                                  isPanelExpanded ? (isTagalog ? 'I-minimize' : 'Minimize') : (isTagalog ? 'I-expand Options' : 'Expand Options'),
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF0056B3)),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // EXPANDABLE CHOICES PANEL FOR TECHNICIAN
                        if (isPanelExpanded)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              border: Border(bottom: BorderSide(color: Colors.grey.shade300)),
                            ),
                            child: SingleChildScrollView(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isTagalog
                                        ? '⚙️ Techniyan Preskripsyon sa Lupa & Pananim (Land Use Zoning & DSS Rules):'
                                        : '⚙️ Technician Soil & Crop Land Prescription (Land Zoning & DSS Rules):',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0056B3)),
                                  ),
                                  const SizedBox(height: 12),

                                  // ROW 1: SOIL TYPE & SUITABLE CROPS
                                  Row(
                                    children: [
                                      Expanded(
                                        child: DropdownButtonFormField<String>(
                                          initialValue: selectedSoilType,
                                          isExpanded: true,
                                          decoration: InputDecoration(
                                            labelText: isTagalog ? 'Uri ng Lupa (Soil Type Classification)' : 'Soil Type Classification',
                                            isDense: true,
                                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                          ),
                                          items: [
                                            'Clay Loam',
                                            'Silty Clay',
                                            'Alluvial Soil',
                                            'Sandy Loam',
                                            'Clay Soil',
                                            'Loam Soil',
                                            'Volcanic Loam'
                                          ].map((s) => DropdownMenuItem(value: s, child: Text(s, style: const TextStyle(fontSize: 12)))).toList(),
                                          onChanged: (val) {
                                            if (val != null) setDialogState(() => selectedSoilType = val);
                                          },
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: DropdownButtonFormField<String>(
                                          initialValue: recommendedCrops,
                                          isExpanded: true,
                                          decoration: InputDecoration(
                                            labelText: isTagalog ? 'Ano ang Puwedeng Itanim Dito (Suitable Crops)' : 'Suitable Crops to Plant Here',
                                            isDense: true,
                                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                          ),
                                          items: [
                                            'Rice / Palay (Inbred & Hybrid)',
                                            'Solanaceous Crops (Talong, Kamatis, Sili)',
                                            'High-Value Vegetables (Pechay, Sitaw, Kalabasa, Okra)',
                                            'Grain & Feed Crops (Mais / Yellow Corn, White Corn)',
                                            'Fruit Crops (Saging, Papaya, Mangga, Calamansi)',
                                            'Root Crops (Kamote, Gabi, Cassava)',
                                            'Diversified / Multi-Cropping (Gulay + Palay System)'
                                          ].map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 11)))).toList(),
                                          onChanged: (val) {
                                            if (val != null) setDialogState(() => recommendedCrops = val);
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),

                                  // ROW 2: WATER / SEASON AVAILABILITY & SOIL PH FERTILITY
                                  Row(
                                    children: [
                                      Expanded(
                                        child: DropdownButtonFormField<String>(
                                          initialValue: seasonSuitability,
                                          isExpanded: true,
                                          decoration: InputDecoration(
                                            labelText: isTagalog ? 'Tubig & Season Suitability' : 'Irrigation & Season Suitability',
                                            isDense: true,
                                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                          ),
                                          items: [
                                            'Irrigated Lowland (NIA Canal Water Year-Round)',
                                            'Rainfed Lowland (Wet Season Only)',
                                            'Upland Rainfed (Well-Drained Slope)',
                                            'Flood-Prone Basin (Short-Duration Crops Only)'
                                          ].map((w) => DropdownMenuItem(value: w, child: Text(w, style: const TextStyle(fontSize: 11)))).toList(),
                                          onChanged: (val) {
                                            if (val != null) setDialogState(() => seasonSuitability = val);
                                          },
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: DropdownButtonFormField<String>(
                                          initialValue: soilPh,
                                          isExpanded: true,
                                          decoration: InputDecoration(
                                            labelText: isTagalog ? 'Soil pH & Katabaan ng Lupa' : 'Soil pH & Fertility Rating',
                                            isDense: true,
                                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                          ),
                                          items: [
                                            'Optimal pH (6.0 - 6.8) - High NPK Rating',
                                            'Slightly Acidic (pH 5.2 - 5.8) - Apply Lime',
                                            'Alkaline Soil (pH > 7.2) - Organic Matter Needed'
                                          ].map((p) => DropdownMenuItem(value: p, child: Text(p, style: const TextStyle(fontSize: 11)))).toList(),
                                          onChanged: (val) {
                                            if (val != null) setDialogState(() => soilPh = val);
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),

                                  // ROW 3: FERTILIZER REGIMEN & PEST MANAGEMENT ADVISORY
                                  Row(
                                    children: [
                                      Expanded(
                                        child: DropdownButtonFormField<String>(
                                          initialValue: fertilizerAdvice,
                                          isExpanded: true,
                                          decoration: InputDecoration(
                                            labelText: isTagalog ? 'Payo sa Abono / Fertilizer' : 'Recommended Fertilizer Regimen',
                                            isDense: true,
                                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                          ),
                                          items: [
                                            'Urea (46-0-0) @ 2-3 bags/ha + Complete (14-14-14)',
                                            'Complete (14-14-14) + Organic Compost',
                                            'Potassium Nitrate + Organic Bio-fertilizer',
                                            'Balanced NPK (16-16-16) Split Application'
                                          ].map((f) => DropdownMenuItem(value: f, child: Text(f, style: const TextStyle(fontSize: 11)))).toList(),
                                          onChanged: (val) {
                                            if (val != null) setDialogState(() => fertilizerAdvice = val);
                                          },
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: DropdownButtonFormField<String>(
                                          initialValue: pestAdvice,
                                          isExpanded: true,
                                          decoration: InputDecoration(
                                            labelText: isTagalog ? 'Pest & Disease Advisory' : 'Pest & Disease Control Rule',
                                            isDense: true,
                                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                          ),
                                          items: [
                                            'Monitor for Stem Borer & Planthopper; Neem Oil Spray',
                                            'Fruit & Shoot Borer Traps + Botanical Spray',
                                            'Integrated Pest Management (IPM) & Crop Rotation',
                                            'Leaf Miner & Aphid Monitoring'
                                          ].map((p) => DropdownMenuItem(value: p, child: Text(p, style: const TextStyle(fontSize: 11)))).toList(),
                                          onChanged: (val) {
                                            if (val != null) setDialogState(() => pestAdvice = val);
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),

                                  // ROW 4: TECHNICIAN FIELD NOTES / PRESCRIPTION
                                  TextField(
                                    controller: notesCtrl,
                                    style: const TextStyle(fontSize: 12),
                                    decoration: InputDecoration(
                                      labelText: isTagalog ? 'Notes / Bilin ng Techniyan para sa Magsasaka' : 'Technician Field Advisory Notes for Farmer',
                                      isDense: true,
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton.icon(
                                      onPressed: () => setDialogState(() => isPanelExpanded = false),
                                      icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 16),
                                      label: Text(isTagalog ? 'I-minimize para mag-drawing sa mapa 🗺️' : 'Minimize to draw on map 🗺️'),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  // INTERACTIVE MAP BOUNDARY PLOTTER
                  Expanded(
                    child: Stack(
                      children: [
                        PagsanjanMapWidget(
                          mapController: mapController,
                          initialCenter: boundaryPoints.isNotEmpty
                              ? calculatePolygonCentroid(boundaryPoints)
                              : LatLng(farm.latitude != 0 ? farm.latitude : 14.2790, farm.longitude != 0 ? farm.longitude : 121.4550),
                          initialZoom: 17.5,
                          extraPolygons: [
                            if (boundaryPoints.length >= 3)
                              Polygon(
                                points: boundaryPoints,
                                color: const Color(0xFF0284C7).withValues(alpha: 0.45),
                                borderColor: const Color(0xFF0056B3),
                                borderStrokeWidth: 3.5,
                              )
                          ],
                          markers: [
                            for (int i = 0; i < boundaryPoints.length; i++)
                              _buildDraggableHandle(i, boundaryPoints[i], mapController, setDialogState, boundaryPoints, (_) {}),
                          ],
                          onTap: (point) {
                            setDialogState(() {
                              _addOrInsertPoint(point, boundaryPoints);
                            });
                          },
                        ),
                        Positioned(
                          top: 10,
                          right: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.75), borderRadius: BorderRadius.circular(8)),
                            child: Text(
                              isTagalog ? 'I-tap ang mapa para maglagay ng points' : 'Tap map to add boundary points',
                              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(isTagalog ? 'Kanselahin' : 'Cancel', style: const TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: boundaryPoints.length < 3 ? Colors.grey : const Color(0xFF0056B3),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                ),
                icon: const Icon(Icons.check_circle_rounded, size: 18),
                label: Text(
                  isTagalog ? 'I-save ang Boundary at DSS Rules' : 'Save Boundary & DSS Rules',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                onPressed: boundaryPoints.length < 3
                    ? null
                    : () async {
                        await BarangayResolver.ensureLoaded();
                        final centroid = calculatePolygonCentroid(boundaryPoints);
                        final totalHa = calculatePolygonAreaHectares(boundaryPoints);
                        final rawBrgy = BarangayResolver.resolveBarangay(centroid);
                        final detectedBrgy = AccountService.normalizeBarangay(rawBrgy);

                        await service.updateFarmRecord(
                          farm.id,
                          locationName: farm.locationName.isEmpty ? 'Farm Lot, Brgy. $detectedBrgy, Pagsanjan' : farm.locationName,
                          landAreaHectares: totalHa > 0 ? double.parse(totalHa.toStringAsFixed(2)) : farm.landAreaHectares,
                          tenureStatus: farm.tenureStatus,
                          cropType: farm.cropType,
                          barangay: detectedBrgy,
                          latitude: centroid.latitude,
                          longitude: centroid.longitude,
                          boundaryPoints: boundaryPoints,
                          soilType: selectedSoilType,
                          fertilizerAdvice: fertilizerAdvice,
                          irrigationAdvice: irrigationAdvice,
                          pestAdvice: pestAdvice,
                          technicianNotes: notesCtrl.text.trim(),
                          recommendedCrops: recommendedCrops,
                          seasonSuitability: seasonSuitability,
                          soilPh: soilPh,
                        );

                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isTagalog
                                    ? 'Matagumpay na na-save sa Supabase ang boundary at DSS rules ni ${farm.farmerName}!'
                                    : 'Successfully saved boundary & DSS rules for ${farm.farmerName} in Supabase!',
                              ),
                              backgroundColor: const Color(0xFF0056B3),
                            ),
                          );
                        }
                      },
              ),
            ],
          );
        },
      ),
    );
  }

  void _showCreateDssZoneDialog(
    BuildContext context,
    bool isTagalog,
    AccountService service, [
    DssZoneRecord? zoneToEdit,
  ]) {
    final isEditing = zoneToEdit != null;
    final nameCtrl = TextEditingController(text: isEditing ? zoneToEdit.name : 'Biñan High-Yield Rice');
    String selectedBrgy = isEditing ? zoneToEdit.barangay : 'Biñan';
    String selectedSoilType = isEditing ? zoneToEdit.soilType : 'Clay Loam';

    final List<String> suggestedCrops = isEditing && zoneToEdit.recommendedCrops.isNotEmpty
        ? zoneToEdit.recommendedCrops.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList()
        : ['Rice', 'Talong (Eggplant)', 'Kamatis (Tomato)'];
    final addCropCtrl = TextEditingController();

    final phCtrl = TextEditingController(text: isEditing ? zoneToEdit.notes : '6.0 - 6.8');
    final fertCtrl = TextEditingController(text: isEditing ? zoneToEdit.notes : 'Urea (46-0-0) 2-3 bags/ha');
    final waterCtrl = TextEditingController(text: isEditing ? zoneToEdit.irrigationAdvice : 'Maintain 3-5 cm shallow water level (AWD)');
    final pestCtrl = TextEditingController(text: isEditing ? zoneToEdit.pestAdvice : 'Monitor for Stem Borer & Planthopper');
    final notesCtrl = TextEditingController(text: isEditing ? zoneToEdit.notes : 'Highly recommended for 2nd cropping season');

    final List<LatLng> boundaryPoints = isEditing ? List.from(zoneToEdit.boundaryPoints) : [];
    bool isSidePanelMinimized = false;
    final MapController mapController = MapController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final computedHa = calculatePolygonAreaHectares(boundaryPoints);

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            contentPadding: EdgeInsets.zero,
            backgroundColor: const Color(0xFFF8FAFC),
            title: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: const BoxDecoration(
                color: Color(0xFF0056B3),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.map_rounded, color: Colors.white, size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isEditing
                              ? (isTagalog ? 'I-edit ang Suitability Zone & Boundary' : 'Edit Suitability Zone & Boundary')
                              : (isTagalog ? 'Iguhit ang Suitability Zone & Boundary' : 'Draw Suitability Zone & Boundary'),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        Text(
                          'Pagsanjan Special Location Zoning (${computedHa > 0 ? computedHa.toStringAsFixed(2) : "0.00"} ha)',
                          style: const TextStyle(fontSize: 11.5, color: Color(0xFFBFDBFE)),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(isSidePanelMinimized ? Icons.open_in_full_rounded : Icons.unfold_less_rounded, color: Colors.white),
                    tooltip: isSidePanelMinimized ? 'Expand Form Panel' : 'Minimize Panel (Full Map View)',
                    onPressed: () => setDialogState(() => isSidePanelMinimized = !isSidePanelMinimized),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
            content: SizedBox(
              width: 980,
              height: 640,
              child: Row(
                children: [
                  // LEFT SIDE: INTERACTIVE SATELLITE MAP (EXACT MATCHING SCREENSHOT)
                  Expanded(
                    flex: isSidePanelMinimized ? 1 : 6,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: ClipRRect(
                            borderRadius: BorderRadius.only(
                              bottomLeft: const Radius.circular(24),
                              bottomRight: isSidePanelMinimized ? const Radius.circular(24) : Radius.zero,
                            ),
                            child: PagsanjanMapWidget(
                              mapController: mapController,
                              initialCenter: boundaryPoints.isNotEmpty
                                  ? calculatePolygonCentroid(boundaryPoints)
                                  : (BarangayResolver.barangayCenters[selectedBrgy] ?? const LatLng(14.2790, 121.4550)),
                              initialZoom: 16.5,
                              extraPolygons: [
                                // Existing DSS Area Zone Boundaries from Supabase & local state
                                ...service.cropRecommendations
                                    .where((rec) => !isEditing || rec.id != zoneToEdit.id)
                                    .where((rec) => rec.boundaryPoints.length >= 3)
                                    .map(
                                      (rec) => Polygon(
                                        points: rec.boundaryPoints,
                                        color: const Color(0xFF0056B3).withValues(alpha: 0.25),
                                        borderColor: const Color(0xFF0056B3),
                                        borderStrokeWidth: 2.5,
                                      ),
                                    ),
                                ..._dssZones
                                    .where((z) => !isEditing || z.id != zoneToEdit.id)
                                    .where((z) => !service.cropRecommendations.any((r) => r.id == z.id))
                                    .where((z) => z.boundaryPoints.length >= 3)
                                    .map(
                                      (z) => Polygon(
                                        points: z.boundaryPoints,
                                        color: const Color(0xFF0056B3).withValues(alpha: 0.25),
                                        borderColor: const Color(0xFF0056B3),
                                        borderStrokeWidth: 2.5,
                                      ),
                                    ),
                                // Currently being drawn/edited boundary zone (rendered in bright green)
                                if (boundaryPoints.length >= 3)
                                  Polygon(
                                    points: boundaryPoints,
                                    color: const Color(0xFF16A34A).withValues(alpha: 0.35),
                                    borderColor: const Color(0xFF16A34A),
                                    borderStrokeWidth: 4.0,
                                  ),
                              ],
                              markers: [
                                for (int i = 0; i < boundaryPoints.length; i++)
                                  _buildDraggableHandle(i, boundaryPoints[i], mapController, setDialogState, boundaryPoints, (_) async {
                                    if (boundaryPoints.isNotEmpty) {
                                      await BarangayResolver.ensureLoaded();
                                      final centroid = calculatePolygonCentroid(boundaryPoints);
                                      final rawBrgy = BarangayResolver.resolveBarangay(centroid);
                                      final detectedBrgy = AccountService.normalizeBarangay(rawBrgy);
                                      if (AccountService.pagsanjanBarangays.contains(detectedBrgy)) {
                                        setDialogState(() {
                                          selectedBrgy = detectedBrgy;
                                        });
                                      }
                                    }
                                  }),
                              ],
                              onTap: (point) async {
                                _addOrInsertPoint(point, boundaryPoints);
                                if (boundaryPoints.isNotEmpty) {
                                  await BarangayResolver.ensureLoaded();
                                  final centroid = calculatePolygonCentroid(boundaryPoints);
                                  final rawBrgy = BarangayResolver.resolveBarangay(centroid);
                                  final detectedBrgy = AccountService.normalizeBarangay(rawBrgy);
                                  if (AccountService.pagsanjanBarangays.contains(detectedBrgy)) {
                                    selectedBrgy = detectedBrgy;
                                  }
                                }
                                setDialogState(() {});
                              },
                            ),
                          ),
                        ),

                        // TOP-LEFT FLOATING CARD (MATCHING SCREENSHOT)
                        Positioned(
                          top: 14,
                          left: 14,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 3))],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text('👉 ', style: TextStyle(fontSize: 15)),
                                Text(
                                  isTagalog ? 'Tap map to draw\nborderline zone (3+ points)' : 'Tap map to draw\nborderline zone (3+ points)',
                                  style: const TextStyle(
                                    color: Color(0xFF0284C7),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12.5,
                                    height: 1.25,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // TOP-RIGHT FLOATING RE-EXPAND BUTTON (WHEN MINIMIZED)
                        if (isSidePanelMinimized)
                          Positioned(
                            top: 14,
                            right: 14,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0056B3),
                                foregroundColor: Colors.white,
                                elevation: 4,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              ),
                              icon: const Icon(Icons.tune_rounded, size: 18),
                              label: Text(
                                isTagalog ? '⚙️ Buksan ang Form Panel' : '⚙️ Open Options Form',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                              ),
                              onPressed: () => setDialogState(() => isSidePanelMinimized = false),
                            ),
                          ),

                        // BOTTOM-RIGHT FLOATING MAP CONTROL BUTTONS
                        Positioned(
                          right: 14,
                          bottom: 14,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FloatingActionButton.small(
                                heroTag: 'dss_map_search_btn',
                                backgroundColor: const Color(0xFF0056B3),
                                foregroundColor: Colors.white,
                                tooltip: 'Center Barangay',
                                onPressed: () {
                                  final center = BarangayResolver.barangayCenters[selectedBrgy] ?? const LatLng(14.2790, 121.4550);
                                  mapController.move(center, 16.5);
                                },
                                child: const Icon(Icons.search_rounded, size: 18),
                              ),
                              const SizedBox(height: 6),
                              FloatingActionButton.small(
                                heroTag: 'dss_map_zoom_in_btn',
                                backgroundColor: const Color(0xFF0056B3),
                                foregroundColor: Colors.white,
                                tooltip: 'Zoom In',
                                onPressed: () {
                                  mapController.move(mapController.camera.center, mapController.camera.zoom + 0.8);
                                },
                                child: const Icon(Icons.add_rounded, size: 20),
                              ),
                              const SizedBox(height: 6),
                              FloatingActionButton.small(
                                heroTag: 'dss_map_zoom_out_btn',
                                backgroundColor: const Color(0xFF0056B3),
                                foregroundColor: Colors.white,
                                tooltip: 'Zoom Out',
                                onPressed: () {
                                  mapController.move(mapController.camera.center, mapController.camera.zoom - 0.8);
                                },
                                child: const Icon(Icons.remove_rounded, size: 20),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // RIGHT SIDE: CONFIGURATION FORM PANEL (MATCHING SCREENSHOT)
                  if (!isSidePanelMinimized)
                    Container(
                      width: 400,
                      height: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border(left: BorderSide(color: Colors.grey.shade300, width: 1.2)),
                      ),
                      child: Column(
                        children: [
                          Expanded(
                            child: SingleChildScrollView(
                              physics: const BouncingScrollPhysics(),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // MINIMIZE HEADER ROW
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        isTagalog ? '⚙️ Zone Configuration' : '⚙️ Zone Configuration',
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0056B3)),
                                      ),
                                      TextButton.icon(
                                        style: TextButton.styleFrom(
                                          foregroundColor: const Color(0xFF0056B3),
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        ),
                                        icon: const Icon(Icons.chevron_right_rounded, size: 18),
                                        label: Text(
                                          isTagalog ? 'I-minimize' : 'Minimize',
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5),
                                        ),
                                        onPressed: () => setDialogState(() => isSidePanelMinimized = true),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  // 1. SUITABILITY ZONE NAME
                                  TextFormField(
                                    controller: nameCtrl,
                                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                                    decoration: InputDecoration(
                                      labelText: 'Suitability Zone Name',
                                      floatingLabelBehavior: FloatingLabelBehavior.always,
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(22)),
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                    ),
                                  ),
                                  const SizedBox(height: 14),

                                  // 2. BARANGAY & SOIL TYPE (2-COLUMN ROW)
                                  Row(
                                    children: [
                                      Expanded(
                                        child: DropdownButtonFormField<String>(
                                          initialValue: AccountService.pagsanjanBarangays.contains(selectedBrgy) ? selectedBrgy : 'Biñan',
                                          isExpanded: true,
                                          decoration: InputDecoration(
                                            labelText: 'Barangay',
                                            floatingLabelBehavior: FloatingLabelBehavior.always,
                                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(22)),
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                          ),
                                          items: AccountService.pagsanjanBarangays.map((b) => DropdownMenuItem(value: b, child: Text(b, style: const TextStyle(fontSize: 12.5)))).toList(),
                                          onChanged: (val) {
                                            if (val != null) setDialogState(() => selectedBrgy = val);
                                          },
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: DropdownButtonFormField<String>(
                                          initialValue: selectedSoilType,
                                          isExpanded: true,
                                          decoration: InputDecoration(
                                            labelText: 'Soil Type',
                                            floatingLabelBehavior: FloatingLabelBehavior.always,
                                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(22)),
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                          ),
                                          items: [
                                            'Clay Loam',
                                            'Silty Clay',
                                            'Alluvial Soil',
                                            'Sandy Loam',
                                            'Clay Soil',
                                            'Loam Soil',
                                            'Volcanic Loam'
                                          ].map((s) => DropdownMenuItem(value: s, child: Text(s, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)))).toList(),
                                          onChanged: (val) {
                                            if (val != null) setDialogState(() => selectedSoilType = val);
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),

                                  // 3. MUNGKAHING PANANIM (SUGGESTED CROPS CHIPS) (MATCHING SCREENSHOT)
                                  const Row(
                                    children: [
                                      Icon(Icons.eco_rounded, color: Color(0xFF7C3AED), size: 18),
                                      SizedBox(width: 6),
                                      Text(
                                        'Mungkahing Pananim (Suggested Crops):',
                                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF7C3AED)),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),

                                  // CHIP TAGS LIST (MATCHING EXACT SCREENSHOT PURPLE PILLS)
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      ...suggestedCrops.map((crop) {
                                        return Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF7C3AED),
                                            borderRadius: BorderRadius.circular(20),
                                            boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2))],
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                crop,
                                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                                              ),
                                              const SizedBox(width: 6),
                                              GestureDetector(
                                                onTap: () {
                                                  setDialogState(() {
                                                    suggestedCrops.remove(crop);
                                                  });
                                                },
                                                child: Container(
                                                  decoration: const BoxDecoration(color: Colors.white30, shape: BoxShape.circle),
                                                  padding: const EdgeInsets.all(2),
                                                  child: const Icon(Icons.close_rounded, color: Colors.white, size: 12),
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      }),
                                    ],
                                  ),
                                  const SizedBox(height: 10),

                                  // ADD CROP INPUT FIELD (MATCHING SCREENSHOT)
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextFormField(
                                          controller: addCropCtrl,
                                          style: const TextStyle(fontSize: 12.5),
                                          decoration: InputDecoration(
                                            hintText: 'Type or select Crop...',
                                            isDense: true,
                                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(22)),
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                          ),
                                          onFieldSubmitted: (val) {
                                            if (val.trim().isNotEmpty) {
                                              setDialogState(() {
                                                suggestedCrops.add(val.trim());
                                                addCropCtrl.clear();
                                              });
                                            }
                                          },
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      FloatingActionButton.small(
                                        heroTag: 'add_crop_chip_btn',
                                        backgroundColor: const Color(0xFF7C3AED),
                                        foregroundColor: Colors.white,
                                        elevation: 2,
                                        onPressed: () {
                                          final val = addCropCtrl.text.trim();
                                          if (val.isNotEmpty) {
                                            setDialogState(() {
                                              suggestedCrops.add(val);
                                              addCropCtrl.clear();
                                            });
                                          }
                                        },
                                        child: const Icon(Icons.add_rounded, size: 20),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),

                                  // 4. TARGET SOIL PH RANGE
                                  TextFormField(
                                    controller: phCtrl,
                                    style: const TextStyle(fontSize: 12.5),
                                    decoration: InputDecoration(
                                      labelText: 'Target Soil pH Range',
                                      floatingLabelBehavior: FloatingLabelBehavior.always,
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(22)),
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                    ),
                                  ),
                                  const SizedBox(height: 14),

                                  // 5. RECOMMENDED FERTILIZER
                                  TextFormField(
                                    controller: fertCtrl,
                                    style: const TextStyle(fontSize: 12.5),
                                    decoration: InputDecoration(
                                      labelText: 'Recommended Fertilizer',
                                      floatingLabelBehavior: FloatingLabelBehavior.always,
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(22)),
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                    ),
                                  ),
                                  const SizedBox(height: 14),

                                  // 6. IRRIGATION & WATER ADVICE
                                  TextFormField(
                                    controller: waterCtrl,
                                    style: const TextStyle(fontSize: 12.5),
                                    decoration: InputDecoration(
                                      labelText: 'Irrigation & Water Advice',
                                      floatingLabelBehavior: FloatingLabelBehavior.always,
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(22)),
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                    ),
                                  ),
                                  const SizedBox(height: 14),

                                  // 7. PEST & DISEASE ADVISORY WARNING
                                  TextFormField(
                                    controller: pestCtrl,
                                    style: const TextStyle(fontSize: 12.5),
                                    decoration: InputDecoration(
                                      labelText: 'Pest & Disease Advisory Warning',
                                      floatingLabelBehavior: FloatingLabelBehavior.always,
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(22)),
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                    ),
                                  ),
                                  const SizedBox(height: 14),

                                  // 8. SEASONAL PLANTING NOTES
                                  TextFormField(
                                    controller: notesCtrl,
                                    maxLines: 2,
                                    style: const TextStyle(fontSize: 12.5),
                                    decoration: InputDecoration(
                                      labelText: 'Seasonal Planting Notes',
                                      floatingLabelBehavior: FloatingLabelBehavior.always,
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(22)),
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          const SizedBox(height: 12),

                          // ACTION BUTTONS
                          Row(
                            children: [
                              Expanded(
                                child: TextButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: Text(
                                    isTagalog ? 'Kanselahin' : 'Cancel',
                                    style: const TextStyle(color: Colors.grey, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 2,
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: boundaryPoints.length < 3 ? Colors.grey : const Color(0xFF0056B3),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                  ),
                                  icon: const Icon(Icons.send_rounded, size: 16),
                                  label: Text(
                                    isTagalog ? 'I-save at I-broadcast' : 'Save & Broadcast Zone',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                  ),
                                  onPressed: boundaryPoints.length < 3
                                      ? null
                                      : () async {
                                          await BarangayResolver.ensureLoaded();
                                          final centroid = calculatePolygonCentroid(boundaryPoints);
                                          final rawBrgy = BarangayResolver.resolveBarangay(centroid);
                                          final detectedBrgy = AccountService.normalizeBarangay(rawBrgy);
                                          if (AccountService.pagsanjanBarangays.contains(detectedBrgy)) {
                                            selectedBrgy = detectedBrgy;
                                          }

                                          final zoneName = nameCtrl.text.trim().isEmpty ? '$selectedBrgy High-Yield Zone' : nameCtrl.text.trim();
                                          final totalHa = calculatePolygonAreaHectares(boundaryPoints);
                                          final joinedCrops = suggestedCrops.join(', ');

                                          final rec = TechnicianCropRecommendation(
                                            id: isEditing ? zoneToEdit.id : 'DSS_ZONE_${DateTime.now().millisecondsSinceEpoch}',
                                            technicianName: service.activeUserName.isNotEmpty ? service.activeUserName : 'MAO Technician',
                                            zoneName: zoneName,
                                            barangay: selectedBrgy,
                                            suggestedCrops: List.from(suggestedCrops),
                                            soilType: selectedSoilType,
                                            targetPh: phCtrl.text.trim(),
                                            recommendedFertilizer: fertCtrl.text.trim(),
                                            irrigationAdvice: waterCtrl.text.trim(),
                                            pestWarnings: pestCtrl.text.trim(),
                                            seasonalNotes: notesCtrl.text.trim(),
                                            boundaryPoints: List.from(boundaryPoints),
                                            createdAt: DateTime.now(),
                                          );

                                          await service.saveTechnicianCropRecommendation(rec);

                                          // Broadcast post to farmers in Supabase
                                          service.addPost(
                                            '📢 MAO Suitability Zone: $zoneName (Brgy. $selectedBrgy)',
                                            '📍 Mapped Area: ${totalHa.toStringAsFixed(2)} ha\n🌱 Soil Type: $selectedSoilType (pH: ${phCtrl.text.trim()})\n🌾 Suggested Crops: $joinedCrops\n🧪 Fertilizer: ${fertCtrl.text.trim()}\n💧 Water & Irrigation: ${waterCtrl.text.trim()}\n🐛 Pest Control: ${pestCtrl.text.trim()}\n📝 Notes: ${notesCtrl.text.trim()}',
                                            category: 'General Advisory',
                                          );

                                          if (ctx.mounted) {
                                            Navigator.pop(ctx);
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  isTagalog
                                                      ? 'Matagumpay na na-save at naipost ang Suitability Zone "$zoneName"!'
                                                      : 'Successfully saved & broadcasted Suitability Zone "$zoneName"!',
                                                ),
                                                backgroundColor: const Color(0xFF0056B3),
                                              ),
                                            );
                                          }
                                        },
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showAddFindingsDialog(BuildContext context, TechnicianVisit visit, bool isTagalog) {
    final findingsCtrl = TextEditingController(text: visit.findings);
    final service = Provider.of<AccountService>(context, listen: false);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isTagalog ? 'I-record ang Natuklasan sa Bukid' : 'Log Field Visit Findings'),
        content: SizedBox(
          width: 420,
          child: TextField(
            controller: findingsCtrl,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: isTagalog ? 'Mga Natuklasan at Payo ng Technician' : 'Technician Observations & Advice',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(isTagalog ? 'Kanselahin' : 'Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
            onPressed: () async {
              setState(() {
                visit.findings = findingsCtrl.text.trim();
                visit.status = 'Completed';
              });
              await service.updateTechnicianVisitFindings(visit.id, findingsCtrl.text.trim());
              if (ctx.mounted) {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(isTagalog ? 'Na-markahan na bilang Completed sa Supabase!' : 'Marked as Completed in Supabase!'), backgroundColor: const Color(0xFF16A34A)),
                );
              }
            },
            child: Text(isTagalog ? 'I-mark bilang Completed' : 'Complete Visit'),
          ),
        ],
      ),
    );
  }
}
