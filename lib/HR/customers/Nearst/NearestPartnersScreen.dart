import 'dart:async';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/customers/customer_statement/CustomerStatementScreen.dart';
import 'package:xvanFieldOpt/HR/vanSales/Payments/CustomerPaymentScreen.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
import 'package:xvanFieldOpt/HR/customers/Nearst/fetchNearestPartners.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/create/CreateSalesOrderScreen.dart';

class NearestPartnersScreen extends StatefulWidget {
  const NearestPartnersScreen({super.key});

  @override
  State<NearestPartnersScreen> createState() => _NearestPartnersScreenState();
}

enum SortOption {
  nearest,
  highestSales,
  mostVisits,
  overdueBalance,
  oldestPurchase,
}

extension SortOptionLabel on SortOption {
  String label(BuildContext context) {
    final locale = context.locale.toString();
    switch (this) {
      case SortOption.nearest:
        return locale == "ar_AR" ? "📍 الأقرب" : "📍 Nearest";
      case SortOption.highestSales:
        return locale == "ar_AR" ? "💰 أعلى مبيعات" : "💰 Highest Sales";
      case SortOption.mostVisits:
        return locale == "ar_AR" ? "🧭 أكثر زيارات" : "🧭 Most Visits";
      case SortOption.overdueBalance:
        return locale == "ar_AR" ? "📉 أعلى مديونية" : "📉 Highest Balance";
      case SortOption.oldestPurchase:
        return locale == "ar_AR" ? "📆 أقدم عملية شراء" : "📆 Oldest Purchase";
    }
  }
}

class _CustomerStatus {
  final String label;
  final Color color;

  const _CustomerStatus({required this.label, required this.color});
}

class _NearestPartnersScreenState extends State<NearestPartnersScreen> {
  List<Map<String, dynamic>> partners = [];
  List<Map<String, dynamic>> filteredPartners = [];
  bool isLoading = true;
  Timer? _refreshTimer;
  String searchQuery = '';
  Position? _currentPosition;
  int refreshInterval = 5;
  bool autoRefreshEnabled = true;
  bool _gpsOk = true;
  SortOption selectedSort = SortOption.nearest;
  Map<String, double> stockMap = {};
  bool showMapView = false;

  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _searchDebounce;

  bool get _nearestEnabled => _gpsOk && _currentPosition != null;

  bool _hasValidLatLon(Map<String, dynamic> p) {
    final lat = (p['lat'] as num?)?.toDouble();
    final lon = (p['long'] as num?)?.toDouble();
    return lat != null && lon != null && lat != 0 && lon != 0;
  }

  @override
  void initState() {
    super.initState();
    _loadSavedSortOption();
    stockMap = parseStockText(GlobalUser.warehouse_inventory_summary);
    _loadPartners();
    _setupAutoRefresh();
  }

  bool hasPurchasedItemsInStock(String topItemsString) {
    final products = extractProductNames(topItemsString);
    return products.any((product) => stockMap.containsKey(product));
  }

  List<String> purchasedItemsMissingInStock(String topItemsString) {
    final products = extractProductNames(topItemsString);
    return products.where((product) => !stockMap.containsKey(product)).toList();
  }

  List<String> extractProductNames(String topItemsString) {
    if (topItemsString.trim().toLowerCase() == 'none') return [];
    return topItemsString
        .split(',')
        .map((e) => e.trim().split('(')[0].trim())
        .where((name) => name.isNotEmpty)
        .toList();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSavedSortOption() async {
    final prefs = await SharedPreferences.getInstance();
    final index = prefs.getInt('selectedSortOption') ?? 0;
    setState(() {
      selectedSort = SortOption.values[index];
    });
  }

  Future<void> _saveSortOption(SortOption option) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('selectedSortOption', option.index);
  }

  void _setupAutoRefresh() {
    _refreshTimer?.cancel();
    if (autoRefreshEnabled && refreshInterval > 0) {
      _refreshTimer = Timer.periodic(
        Duration(minutes: refreshInterval),
            (_) => _loadPartners(),
      );
    }
  }

  Future<void> _loadPartners() async {
    setState(() => isLoading = true);
    try {
      final pos = await _tryGetPosition();
      _gpsOk = pos != null;

      final lat = pos?.latitude ?? 0.0; // fallback
      final lon = pos?.longitude ?? 0.0;

      final data = await fetchNearestPartners(context, lat: lat, lon: lon, limit: 100);

      setState(() {
        _currentPosition = pos;
        partners = data;

        if (!_nearestEnabled && selectedSort == SortOption.nearest) {
          selectedSort = SortOption.highestSales;
        }

        _applySearch();
        isLoading = false;
      });
    } catch (e) {
      setState(() => isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("${tr('error_loading_data')}: $e")),
      );
    }
  }

  Future<Position?> _tryGetPosition() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;

      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        perm = await Geolocator.requestPermission();
        if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
          return null;
        }
      }

      return await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
    } catch (_) {
      return null;
    }
  }

  void _onSearchChanged(String q) {
    searchQuery = q;
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 250), _applySearch);
  }

  void _applySearch() {
    filteredPartners = partners.where((p) {
      final name = p['name']?.toString().toLowerCase() ?? '';
      final q = searchQuery.toLowerCase();
      return name.contains(q);
    }).toList();

    switch (selectedSort) {
      case SortOption.nearest:
        filteredPartners.sort(
              (a, b) => (a['distance_km'] ?? 0).compareTo(b['distance_km'] ?? 0),
        );
        break;
      case SortOption.highestSales:
        filteredPartners.sort(
              (b, a) => (a['total_sales'] ?? 0).compareTo(b['total_sales'] ?? 0),
        );
        break;
      case SortOption.mostVisits:
        filteredPartners.sort(
              (b, a) => (a['visit_count'] ?? 0).compareTo(b['visit_count'] ?? 0),
        );
        break;
      case SortOption.overdueBalance:
        filteredPartners.sort(
              (b, a) => (a['current_balance'] ?? 0).compareTo(b['current_balance'] ?? 0),
        );
        break;
      case SortOption.oldestPurchase:
        filteredPartners.sort(
              (a, b) => _safeParseDate(a['latest_purchase_date'])
              .compareTo(_safeParseDate(b['latest_purchase_date'])),
        );
        break;
    }

    setState(() {});
  }

  DateTime _safeParseDate(dynamic value) {
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value) ?? DateTime(1900);
    }
    return DateTime(1900);
  }

  void _openInMaps(double lat, double lon) async {
    final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lon');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr("cannot_open_maps"))),
      );
    }
  }

  void _callNumber(String phone) async {
    if (phone.isEmpty) return;
    final uri = Uri.parse('tel:$phone');
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  void _showRefreshSettingsDialog() {
    int tempValue = refreshInterval;
    bool tempEnabled = autoRefreshEnabled;
    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setInnerState) {
          return AlertDialog(
            title: Text(tr("auto_refresh_settings")),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile(
                  title: Text(tr("enable_auto_refresh")),
                  value: tempEnabled,
                  onChanged: (val) => setInnerState(() => tempEnabled = val),
                ),
                if (tempEnabled)
                  DropdownButtonFormField<int>(
                    value: tempValue,
                    decoration: InputDecoration(labelText: tr("refresh_interval")),
                    items: [1, 2, 5, 10, 15, 30]
                        .map((min) => DropdownMenuItem(
                      value: min,
                      child: Text("$min ${tr("minutes")}"),
                    ))
                        .toList(),
                    onChanged: (val) => setInnerState(() => tempValue = val!),
                  ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(tr("cancel")),
              ),
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    autoRefreshEnabled = tempEnabled;
                    refreshInterval = tempValue;
                    _setupAutoRefresh();
                  });
                  Navigator.pop(context);
                },
                child: Text(tr("apply")),
              ),
            ],
          );
        },
      ),
    );
  }

  Map<String, double> parseStockText(String stockText) {
    final lines = stockText.trim().split('\n');
    final stock = <String, double>{};
    for (var line in lines.skip(1)) {
      final parts = line.split(':');
      if (parts.length == 2) {
        final product = parts[0].trim();
        final quantity = double.tryParse(parts[1].trim()) ?? 0;
        stock[product] = quantity;
      }
    }
    return stock;
  }

  _CustomerStatus _getCustomerStatus(
      Map<String, dynamic> partner, DateTime latestPurchase) {
    final hasOverdueBalance = (partner['current_balance'] ?? 0) > 0;
    final int thresholdDays =
        AppGlobals.number_of_days_to_check_cust_stat_purchases;
    final noRecentPurchase = latestPurchase.isBefore(
      DateTime.now().subtract(Duration(days: thresholdDays)),
    );

    if (hasOverdueBalance) {
      return _CustomerStatus(
        label: tr("overdue_balance"),
        color: Colors.red.shade700,
      );
    }

    if (noRecentPurchase) {
      return _CustomerStatus(
        label: tr("no_recent_purchases"),
        color: Colors.orange.shade700,
      );
    }

    return _CustomerStatus(
      label: tr("active"),
      color: Colors.green.shade700,
    );
  }

  List<Widget> _buildPartnerStats(
      Map<String, dynamic> partner, DateTime latestPurchase) {
    final widgets = <Widget>[];

    if (partner['top_items_string'] != null) {
      widgets.add(
        Text("${tr("top_items")}: ${partner['top_items_string']}"),
      );
    }
    widgets.add(
      Text("${tr("total_sales")}: ${partner['total_sales'] ?? 0}"),
    );
    widgets.add(
      Text("${tr("balance")}: ${partner['current_balance'] ?? '0'}"),
    );

    if (latestPurchase.year != 1900) {
      final diffDays = DateTime.now().difference(latestPurchase).inDays;
      Color diffColor;
      if (diffDays > 90) {
        diffColor = Colors.red;
      } else if (diffDays > 30) {
        diffColor = Colors.orange;
      } else {
        diffColor = Colors.green;
      }

      widgets.add(
        Text("${tr("last_purchase")}: ${partner['latest_purchase_date'] ?? 'N/A'}"),
      );
      widgets.add(
        Text(
          "${tr("days_since_last_purchase")}: $diffDays ${tr("days")}",
          style: TextStyle(color: diffColor),
        ),
      );
    }

    widgets.add(
      Text("${tr("first_purchase")}: ${partner['first_purchase_date'] ?? 'N/A'}"),
    );

    if (partner['visit_count'] != null) {
      widgets.add(
        Text(
          "${tr("visits")}: ${partner['visit_count']} | ✅ Success: ${partner['successful_visit_count']}",
        ),
      );
    }
    if (partner['total_sales_amount_from_visits'] != null) {
      widgets.add(
        Text(
          "${tr("sales_from_visits")}: ${partner['total_sales_amount_from_visits']}",
        ),
      );
    }
    if (partner['total_payment_amount_from_visits'] != null) {
      widgets.add(
        Text(
          "${tr("payments_from_visits")}: ${partner['total_payment_amount_from_visits']}",
        ),
      );
    }
    if (partner['payment_ratio'] != null) {
      final ratio =
          double.tryParse(partner['payment_ratio'].toString()) ?? 0.0;
      widgets.add(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("${tr("payment_ratio")}: ${partner['payment_ratio']}%"),
            LinearProgressIndicator(
              value: (ratio / 100).clamp(0.0, 1.0),
              backgroundColor: Colors.grey.shade300,
              color: AppGlobals.primaryColor,
            ),
          ],
        ),
      );
    }

    return widgets;
  }

  Widget _buildPartnerActions(
      BuildContext context, Map<String, dynamic> partner) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      alignment: WrapAlignment.end,
      children: [
        ElevatedButton.icon(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => CreateSalesOrderScreen(
                  customerId: partner['id'],
                  customerName: partner['name'],
                  warehouseId: GlobalUser.warehouse_id,
                  propertyPaymentTermIdName:
                      partner['property_payment_term_id_name'] == false
                          ? null
                          : partner['property_payment_term_id_name'],
                ),
              ),
            );
          },
          icon: const Icon(Icons.add_shopping_cart),
          label: Text(tr("create_order")),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppGlobals.primaryColor,
            foregroundColor: Colors.white,
          ),
        ),
        if (partner["name"] != null && partner["id"] != null)
          ElevatedButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CustomerStatementScreen(
                    customerId: partner["id"],
                    customerName: partner["name"],
                  ),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.grey,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(context.tr("transactions")),
          ),
        ElevatedButton.icon(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => CustomerPaymentScreen(
                  customer_id: partner['id'],
                  customer_name: partner['name'],
                  amount: partner['current_balance'],
                  memo: "",
                ),
              ),
            );
          },
          icon: const Icon(Icons.receipt),
          label: Text(tr("create_payment")),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.green,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }

  void _showPartnerBottomSheet(Map<String, dynamic> partner) {
    final latestPurchase = _safeParseDate(partner['latest_purchase_date']);
    final status = _getCustomerStatus(partner, latestPurchase);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            bottom: MediaQuery.of(context).viewInsets.bottom + 16,
            top: 16,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        partner['name'] ?? '',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: status.color.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    status.label,
                    style: TextStyle(color: status.color),
                  ),
                ),
                const SizedBox(height: 10),
                if (_nearestEnabled && partner['distance_km'] != null)
                  Text(
                    "${tr("distance_km")}: ${partner['distance_km']}",
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                if (partner["days_since_last_visit"] != -1)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      '${tr("last_visit_since")}: ${partner["days_since_last_visit"]} ${tr("day")}',
                      style: TextStyle(
                        color: AppGlobals.primaryColor.shade800,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    if ((partner['phone'] ?? '').toString().isNotEmpty)
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          _callNumber(partner['phone']);
                        },
                        icon: const Icon(Icons.phone),
                        label: Text(tr("call")),
                      ),
                    if (_hasValidLatLon(partner))
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          _openInMaps(
                            (partner['lat'] as num).toDouble(),
                            (partner['long'] as num).toDouble(),
                          );
                        },
                        icon: const Icon(Icons.map),
                        label: Text(tr("navigate")),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                ..._buildPartnerStats(partner, latestPurchase),
                const SizedBox(height: 16),
                _buildPartnerActions(context, partner),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMapView() {
    final validPartners =
        filteredPartners.where((p) => _hasValidLatLon(p)).toList();

    if (validPartners.isEmpty) {
      return Center(
        child: Text(tr("no_location_in_range")),
      );
    }

    final userPoint = _currentPosition != null
        ? LatLng(_currentPosition!.latitude, _currentPosition!.longitude)
        : null;

    final initialCenter = userPoint ??
        LatLng(
          (validPartners.first['lat'] as num).toDouble(),
          (validPartners.first['long'] as num).toDouble(),
        );

    final markers = <Marker>[];

    if (userPoint != null) {
      markers.add(
        Marker(
          point: userPoint,
          width: 120,
          height: 80,
          alignment: Alignment.topCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.my_location, color: Colors.blueAccent, size: 30),
              Container(
                margin: const EdgeInsets.only(top: 4),
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: const [
                    BoxShadow(color: Colors.black12, blurRadius: 6),
                  ],
                ),
                child: Text(
                  tr("my_location"),
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ],
          ),
        ),
      );
    }

    for (final partner in validPartners) {
      final lat = (partner['lat'] as num).toDouble();
      final lon = (partner['long'] as num).toDouble();
      final latestPurchase = _safeParseDate(partner['latest_purchase_date']);
      final status = _getCustomerStatus(partner, latestPurchase);

      markers.add(
        Marker(
          point: LatLng(lat, lon),
          width: 160,
          height: 120,
          alignment: Alignment.topCenter,
          child: GestureDetector(
            onTap: () => _showPartnerBottomSheet(partner),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.location_on, color: status.color, size: 36),
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: const [
                      BoxShadow(color: Colors.black12, blurRadius: 6),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        partner['name'] ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (_nearestEnabled && partner['distance_km'] != null)
                        Text(
                          "${partner['distance_km']} km",
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.black54,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return FlutterMap(
      options: MapOptions(
        initialCenter: initialCenter,
        initialZoom: 12,
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
          subdomains: const ['a', 'b', 'c'],
          userAgentPackageName: 'com.cashvan0.app',
        ),
        MarkerLayer(markers: markers),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final dropdownOptions = SortOption.values.where((opt) {
      if (!_nearestEnabled && opt == SortOption.nearest) return false;
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(tr("nearest_customers")),
        backgroundColor: AppGlobals.primaryColor,
        foregroundColor: Colors.white,
        elevation: 2,
        actions: [
          IconButton(
            icon: Icon(showMapView ? Icons.list : Icons.map),
            tooltip: showMapView ? tr("customer_list") : tr("view_on_map"),
            onPressed: () => setState(() => showMapView = !showMapView),
          ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadPartners),
          IconButton(icon: const Icon(Icons.settings), onPressed: _showRefreshSettingsDialog),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(20),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              '${tr("sort_by")}: ${selectedSort.label(context)}',
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ),
        ),
      ),
      body: isLoading
          ? Center(
        child: CircularProgressIndicator(color: AppGlobals.primaryColor),
      )
          : Column(
        children: [
          if (!_nearestEnabled)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.location_off, color: Colors.orange.shade700),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      tr("location_disabled_using_sales_sort"),
                      style: TextStyle(color: Colors.orange.shade800),
                    ),
                  ),
                  TextButton(onPressed: _loadPartners, child: Text(tr("retry"))),
                ],
              ),
            ),

          // Search box
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: TextField(
              controller: _searchCtrl,
              onChanged: _onSearchChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: tr("search"),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: searchQuery.isEmpty
                    ? null
                    : IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _searchCtrl.clear();
                    _onSearchChanged('');
                  },
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                isDense: true,
                contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
          ),

          // chips
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: SortOption.values.map((opt) {
                  if (!_nearestEnabled && opt == SortOption.nearest) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(opt.label(context)),
                        selected: false,
                        onSelected: null, // disabled
                      ),
                    );
                  }
                  final isSel = selectedSort == opt;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(opt.label(context)),
                      selected: isSel,
                      onSelected: (_) {
                        setState(() {
                          selectedSort = opt;
                          _saveSortOption(opt);
                          _applySearch();
                        });
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),

          // dropdown
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                Text(tr("sort_by")),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButton<SortOption>(
                    value: dropdownOptions.contains(selectedSort)
                        ? selectedSort
                        : SortOption.highestSales,
                    isExpanded: true,
                    onChanged: (SortOption? newValue) {
                      if (newValue != null) {
                        setState(() {
                          selectedSort = newValue;
                          _applySearch();
                          _saveSortOption(newValue);
                        });
                      }
                    },
                    items: dropdownOptions
                        .map((opt) => DropdownMenuItem(
                        value: opt, child: Text(opt.label(context))))
                        .toList(),
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: showMapView
                ? _buildMapView()
                : RefreshIndicator(
                    color: AppGlobals.primaryColor,
                    onRefresh: _loadPartners,
                    child: ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: filteredPartners.length,
                      itemBuilder: (context, index) {
                        final p = filteredPartners[index];
                        final latestPurchase =
                            _safeParseDate(p['latest_purchase_date']);

                        final topItems = p['top_items_string'] ?? '';
                        final purchasedInStock =
                            hasPurchasedItemsInStock(topItems);

                        final status = _getCustomerStatus(p, latestPurchase);

                        return Slidable(
                    key: ValueKey(p['id']),
                    startActionPane: ActionPane(
                      motion: const ScrollMotion(),
                      children: [
                        SlidableAction(
                          onPressed: (_) => _callNumber(p['phone'] ?? ''),
                          backgroundColor: Colors.green,
                          icon: Icons.phone,
                          label: tr("call"),
                        ),
                        if (_hasValidLatLon(p))
                          SlidableAction(
                            onPressed: (_) => _openInMaps(
                              (p['lat'] as num).toDouble(),
                              (p['long'] as num).toDouble(),
                            ),
                            backgroundColor: Colors.blue,
                            icon: Icons.map,
                            label: tr("navigate"),
                          ),
                      ],
                    ),
                    child: Card(
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      elevation: 3,
                      child: ExpansionTile(
                        trailing: purchasedInStock
                            ? const Icon(Icons.check_circle, color: Colors.green)
                            : const Icon(Icons.error_outline, color: Colors.orange),
                        initiallyExpanded: false,
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                p['name'] ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style:
                                const TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: status.color.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                status.label,
                                style: TextStyle(
                                    color: status.color, fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_nearestEnabled && (p['distance_km'] != null))
                              Text("${p['distance_km']} km away"),
                            if (p["days_since_last_visit"] != -1)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                margin: const EdgeInsets.only(top: 4),
                                child: Text(
                                  '${tr("last_visit_since")}: ${p["days_since_last_visit"]} ${tr("day")}',
                                  style: TextStyle(
                                    color: AppGlobals.primaryColor.shade800,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ..._buildPartnerStats(p, latestPurchase),
                                const SizedBox(height: 10),
                                _buildPartnerActions(context, p),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
