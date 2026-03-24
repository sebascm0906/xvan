import 'package:flutter/material.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/app_theme.dart';
import 'package:xvanFieldOpt/HR/customers/CustomerInventory/CustInvModel.dart';
import 'package:xvanFieldOpt/HR/vanSales/Inventory/inventoryOdooStandard/TransfersListScreen.dart';
import 'package:xvanFieldOpt/HR/vanSales/Inventory/navigation/InventoryOptionsScreen.dart';
import 'package:xvanFieldOpt/HR/vanSales/Visit/PlannedVisits.dart';
import 'package:xvanFieldOpt/HR/customers/Nearst/NearestPartnersScreen.dart';
import 'package:xvanFieldOpt/HR/GpsRelated/EmployeeMovementMap.dart';
import 'package:xvanFieldOpt/HR/customers/mainCustomersScreens/CustomerList.dart';
import 'package:xvanFieldOpt/HR/vanSales/Reports/EmployeeStatisticsScreen.dart';
import 'package:xvanFieldOpt/HR/vanSales/Reports/EmployeeStatisticsScreenWithMap.dart';
import 'package:xvanFieldOpt/HR/target/EmployeeTargetComparisonScreen.dart';
import 'package:xvanFieldOpt/HR/vanSales/Visit/VisitReportScreenOneEmp.dart';
import 'package:xvanFieldOpt/HR/vanSales/Visit/VisitLineReportScreenOneEmp.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
import 'package:xvanFieldOpt/HR/vanSales/supervisor/MyEmployeesListScreen.dart';
import 'package:xvanFieldOpt/HR/vanSales/supervisor/VisitPlansListScreen.dart';
import 'package:xvanFieldOpt/HR/vanSales/widgets/CollapsibleStockInfoRow.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xvanFieldOpt/Petrol/FuelTransactionsScreen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int? _nearExpiryCount;
  bool _loadingNear = false;
  @override
  void initState() {
    super.initState();
    _loadNearExpiryCount();
  }

  Future<void> _loadNearExpiryCount() async {
    setState(() => _loadingNear = true);
    try {
      final count = await InventoryApi.fetchNearExpiryCount(nearDays: 30);
      if (!mounted) return;
      setState(() => _nearExpiryCount = count);
    } catch (e) {
      // optional: log or ignore
    } finally {
      if (mounted) setState(() => _loadingNear = false);
    }
  }

  bool _isRefreshing = false;
  String _refreshError = '';

  Future<void> refreshUserData() async {
    setState(() {
      _isRefreshing = true;
      _refreshError = '';
    });

    final prefs = await SharedPreferences.getInstance();
    final barcode = prefs.getString('barcode') ?? '';
    final pin = prefs.getString('pin') ?? '';
    final rememberMe = prefs.getBool('rememberMe') ?? false;

    final result = await HrLoginService().loginHrUser(
      context: context,
      barcode: barcode,
      pin: pin,
      rememberMe: rememberMe,
    );

    if (!mounted) return;

    setState(() {
      _isRefreshing = false;
      if (result != null) {
        _refreshError = result;
      }
    });

    if (!mounted) return;
    // after finishing:
    _loadNearExpiryCount(); // refresh the badge too
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppGlobals.primaryColor,
        foregroundColor: Colors.white,
        elevation: 6,
        centerTitle: true,
        title: Text(
          tr('home'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          // PopupMenuButton<Locale>(
          //   icon: const Icon(Icons.language),
          //   onSelected: (locale) => context.setLocale(locale),
          //   itemBuilder:
          //       (context) => [
          //         PopupMenuItem(
          //           value: const Locale('en', 'US'),
          //           child: Text('English'),
          //         ),
          //         PopupMenuItem(
          //           value: const Locale('ar', 'AR'),
          //           child: Text('عربي'),
          //         ),
          //       ],
          // ),
          IconButton(
            icon: const Icon(Icons.person_outline),
            onPressed: () => _showUserInfo(context),
          ),
          IconButton(
            icon:
                _isRefreshing
                    ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                    : const Icon(Icons.refresh),
            onPressed: _isRefreshing ? null : refreshUserData,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child:
            MediaQuery.of(context).orientation == Orientation.portrait
                ? _buildPortraitLayout(context)
                : _buildLandscapeLayout(context),
      ),
    );
  }

  Widget _buildPortraitLayout(BuildContext context) {
    final titleStyle = TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.bold,
      color: context.appPrimaryText,
    );
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('welcome_back'), style: titleStyle),
          if (_refreshError.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                _refreshError,
                style: const TextStyle(color: Colors.red),
              ),
            ),
          if (AppGlobals.original_company_name != "petroly" &&
              !AppGlobals.original_company_name.toLowerCase().contains("asset"))
            if (GlobalUser.stock_current_value != null &&
                GlobalUser.stock_value_limit != null &&
                GlobalUser.max_cash_limit != null)
              CollapsibleStockInfoRow(
                stockCurrent: GlobalUser.stock_current_value!,
                stockLimit: GlobalUser.stock_value_limit!,
                cashCurrent: GlobalUser.emp_journal_total_value_cashInHand,
                cashLimit: GlobalUser.max_cash_limit!,
              ),
          const SizedBox(height: 20),
          Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 10,
              children: _buildFeatureCards(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLandscapeLayout(BuildContext context) {
    final titleStyle = TextStyle(
      fontSize: 24,
      fontWeight: FontWeight.bold,
      color: context.appPrimaryText,
    );
    return Row(
      children: [
        if (AppGlobals.original_company_name != "petroly")
          Expanded(
            flex: 1,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('welcome_back'), style: titleStyle),
                  if (_refreshError.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        _refreshError,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  CollapsibleStockInfoRow(
                    stockCurrent: GlobalUser.stock_current_value ?? 0,
                    stockLimit: GlobalUser.stock_value_limit ?? 0,
                    cashCurrent:
                        GlobalUser.emp_journal_total_value_cashInHand ?? 0,
                    cashLimit: GlobalUser.max_cash_limit ?? 0,
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          flex: 2,
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: _buildFeatureCards(context),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildFeatureCards(BuildContext context) {
    return [
      _buildCard(
        context,
        Icons.directions_car_filled_outlined,
        tr('visits'),
        const SalesPersonPlannedVisits(),
      ),
      _buildCard(
        context,
        Icons.location_on_outlined,
        tr('near'),
        NearestPartnersScreen(),
      ),
      if (GlobalUser.is_supervisor!)
        _buildCard(
          context,
          Icons.map,
          tr('employee_movement_map'),
          EmployeeMovementMap(),
        ),
      if (GlobalUser.is_supervisor!)
        _buildCard(context, Icons.map, tr('my_team'), MyEmployeesListScreen()),
      _buildCard(context, Icons.people, tr('customer_list'), CustomersList()),
      if (GlobalUser.is_supervisor!)
        _buildCard(
          context,
          Icons.add_business_sharp,
          tr('visit_plan'),
          VisitPlansListScreen(),
        ),
      _buildCard(
        context,
        Icons.local_shipping_outlined,
        tr('TransfersList'),
        const TransfersListScreen(),
      ),
      if (AppGlobals.original_company_name == "petroly")
        _buildCard(
          context,
          Icons.people,
          tr('FuelTransactionsScreen'),
          FuelTransactionsScreen(),
        ),
      _buildCard(
        context,
        Icons.insert_chart,
        tr('reports'),
        () => _buildReportsBottomSheet(context),
      ),
      _buildCard(
        context,
        Icons.inventory_2_outlined,
        tr('refill_slash_unload'),
        const InventoryOptionsScreen(),
      ),
    ];

    // return [
    //      _buildCard(
    //       context,
    //       Icons.directions_car_filled_outlined,
    //       tr('visits'),
    //       const SalesPersonPlannedVisits(),
    //     ),
    //     // if (GlobalUser.allow_free_visits_mode!)
    //       _buildCard(
    //         context,
    //         Icons.location_on_outlined,
    //         tr('near'),
    //         NearestPartnersScreen(),
    //       ),
    //     if (GlobalUser.is_supervisor!)
    //       _buildCard(
    //         context,
    //         Icons.map,
    //         tr('employee_movement_map'),
    //         EmployeeMovementMap(),
    //       ),
    //
    //   if (GlobalUser.is_supervisor!)
    //     _buildCard(
    //       context,
    //       Icons.map,
    //       tr('my_team'),
    //       MyEmployeesListScreen(),
    //     ),
    //   // if (GlobalUser.is_supervisor!)
    //     _buildCard(
    //       context,
    //       Icons.map,
    //       tr('asset'),
    //       AssetListScreen(),
    //     ),
    //
    //     _buildCard(context, Icons.people, tr('customer_list'), CustomersList()),
    //   if (GlobalUser.is_supervisor!)
    //     _buildCard(context, Icons.add_business_sharp, tr('visit_plan'), VisitPlansListScreen()),
    //
    //
    //     // _buildCard(context, Icons.people, tr('MyInventoryGridScreen'), MyInventoryGridScreen()),
    //   // _buildCard(
    //   //   context,
    //   //   Icons.people,
    //   //   tr('customer_inventory'),
    //   //   const MyInventoryGridScreen(),
    //   //   badge: _countBadge(),
    //   // ),
    //
    //
    //
    //
    //   // _buildCard(
    //   //   context,
    //   //   Icons.local_shipping,
    //   //   tr('CreateTransferScreen'),
    //   //   const CreateTransferScreen(),
    //   //
    //   // ),
    //
    //
    //   _buildCard(
    //     context,
    //     Icons.local_shipping_outlined,
    //     tr('TransfersList'),
    //     const TransfersListScreen(),
    //
    //   ),
    //
    //
    //
    //   // if (AppGlobals.original_company_name == "petroly")
    //   //   _buildCard(
    //   //     context,
    //   //     Icons.people,
    //   //     tr('maintenance_requests'),
    //   //     MaintenanceRequestList(),
    //   //   ),
    //   // if (AppGlobals.original_company_name == "petroly")
    //   //   _buildCard(
    //   //     context,
    //   //     Icons.people,
    //   //     tr('equipments'),
    //   //     EquipmentListScreen(),
    //   //   ),
    //   if (AppGlobals.original_company_name == "petroly")
    //     _buildCard(
    //       context,
    //       Icons.people,
    //       tr('FuelTransactionsScreen'),
    //       FuelTransactionsScreen(),
    //     ),
    //
    //
    //
    //     _buildCard(
    //       context,
    //       Icons.insert_chart,
    //       tr('reports'),
    //       () => _buildReportsBottomSheet(context),
    //     ),
    //     _buildCard(
    //       context,
    //       Icons.inventory_2_outlined,
    //       tr('refill_slash_unload'),
    //       const InventoryOptionsScreen(),
    //     ),
    // ];
  }

  Widget _buildCard(
    BuildContext context,
    IconData icon,
    String title,
    dynamic destination, {
    Widget? badge,
  }) {
    final theme = Theme.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () {
          if (destination is Widget Function()) {
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(25.0)),
              ),
              builder: (context) => destination(),
            );
          } else {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => destination),
            );
          }
        },
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 160,
              height: 160,
              decoration: BoxDecoration(
                color: context.appSurface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: context.appBorder),
                boxShadow: [
                  BoxShadow(
                    color: context.appShadow,
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(12.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 40, color: theme.colorScheme.primary),
                  const SizedBox(height: 10),
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: context.appPrimaryText,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            if (badge != null) Positioned(top: -6, right: -6, child: badge),
          ],
        ),
      ),
    );
  }

  Widget _countBadge() {
    if (_loadingNear) {
      return const SizedBox(
        width: 26,
        height: 26,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }
    final n = _nearExpiryCount ?? 0;
    if (n <= 0) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.orange.shade700,
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(.15), blurRadius: 4),
        ],
      ),
      child: Text(
        n > 99 ? '99+' : '$n',
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildReportsBottomSheet(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      builder: (context, scrollController) {
        return SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tr('reports'),
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: context.appPrimaryText,
                ),
              ),
              const Divider(),
              _reportTile(
                context,
                tr('supervisor_stat'),
                EmployeeStatisticsScreen(),
              ),
              _reportTile(
                context,
                tr('target'),
                EmployeeTargetComparisonScreen(),
              ),
              _reportTile(
                context,
                tr('supervisor_stat_map'),
                EmployeeStatisticsScreen2(),
              ),
              _reportTile(context, tr('emp_stat'), VisitReportScreen()),
              _reportTile(
                context,
                tr('emp_stat_line'),
                VisitLineReportScreen(),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _reportTile(BuildContext context, String title, Widget screen) {
    return ListTile(
      leading: Icon(
        Icons.bar_chart,
        color: Theme.of(context).colorScheme.primary,
      ),
      title: Text(title),
      onTap: () {
        Navigator.pop(context);
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => screen),
        );
      },
    );
  }

  void _showUserInfo(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25.0)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          builder: (context, scrollController) {
            return SingleChildScrollView(
              controller: scrollController,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const SizedBox(height: 10),
                    CircleAvatar(
                      radius: 40,
                      backgroundColor: AppGlobals.primaryColor,
                      child: const Icon(
                        Icons.person,
                        size: 50,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      context.tr('my_info'),
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: context.appPrimaryText,
                      ),
                    ),
                    const SizedBox(height: 20),
                    AnimatedBuilder(
                      animation: AppThemeController.instance,
                      builder: (context, _) {
                        final currentMode =
                            AppThemeController.instance.themeMode;
                        return Card(
                          margin: const EdgeInsets.only(bottom: 18),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Tema',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: context.appPrimaryText,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children:
                                      ThemeMode.values.map((mode) {
                                        final selected = mode == currentMode;
                                        return ChoiceChip(
                                          label: Text(
                                            AppThemeController.instance
                                                .labelFor(mode),
                                          ),
                                          selected: selected,
                                          onSelected: (_) {
                                            AppThemeController.instance
                                                .setThemeMode(mode);
                                          },
                                        );
                                      }).toList(),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),

                    _buildInfoRow(
                      context,
                      context.tr('employee_name'),
                      GlobalUser.employeeName ?? 'Unknown',
                    ),
                    _buildInfoRow(
                      context,
                      context.tr('employee_id'),
                      GlobalUser.employeeId?.toString() ?? 'Unknown',
                    ),
                    _buildInfoRow(
                      context,
                      context.tr('company'),
                      GlobalUser.company_name,
                    ),
                    _buildInfoRow(
                      context,
                      context.tr('company_vat'),
                      GlobalUser.company_vat_number,
                    ),
                    _buildInfoRow(
                      context,
                      context.tr('warehouse_name'),
                      GlobalUser.warehouse_name ?? 'Unknown',
                    ),
                    _buildInfoRow(
                      context,
                      context.tr('warehouse_id'),
                      GlobalUser.warehouse_id.toString() ?? 'Unknown',
                    ),
                    _buildInfoRow(
                      context,
                      context.tr('user_name'),
                      AppGlobals.userName.toString() ?? 'Unknown',
                    ),
                    _buildInfoRow(
                      context,
                      context.tr('Database'),
                      AppGlobals.odooDatabase.toString() ?? 'Unknown',
                    ),
                    _buildInfoRow(
                      context,
                      context.tr('stock_value'),
                      Constants.formatToAccounting(
                        GlobalUser.stock_current_value,
                      ),
                    ),
                    // GlobalUser.stock_current_value?.toStringAsFixed(2) ?? 'N/A')
                    _buildInfoRow(
                      context,
                      context.tr('cash_in_hand'),
                      GlobalUser.emp_journal_total_value_cashInHand
                          .toStringAsFixed(2),
                    ),

                    const SizedBox(height: 30),
                    const Divider(),

                    Text(
                      Constants.appVersion,
                      style: TextStyle(color: context.appSecondaryText),
                    ),

                    // Text(context.tr('app_version'), style: const TextStyle(color: Colors.grey)),
                    const SizedBox(height: 30),

                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        backgroundColor: Colors.red.shade700,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.exit_to_app, color: Colors.white),
                      label: Text(
                        context.tr('exit_app'),
                        style: const TextStyle(
                          fontSize: 16,
                          color: Colors.white,
                        ),
                      ),
                      onPressed: () async {
                        final shouldExit = await showDialog<bool>(
                          context: context,
                          builder:
                              (ctx) => AlertDialog(
                                title: Text(context.tr('confirm_exit')),
                                content: Text(context.tr('are_you_sure_exit')),
                                actions: [
                                  TextButton(
                                    child: Text(context.tr('cancel')),
                                    onPressed:
                                        () => Navigator.of(ctx).pop(false),
                                  ),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.red,
                                    ),
                                    child: Text(context.tr('exit')),
                                    onPressed:
                                        () => Navigator.of(ctx).pop(true),
                                  ),
                                ],
                              ),
                        );

                        if (shouldExit == true) {
                          Navigator.pop(context); // close bottom sheet
                          Future.delayed(const Duration(milliseconds: 300), () {
                            SystemNavigator.pop(); // exit app
                          });
                        }
                      },
                    ),

                    const SizedBox(height: 10),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // Modified _buildInfoRow to allow copy on long-press
  Widget _buildInfoRow(BuildContext context, String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: context.appPrimaryText,
            ),
          ),
          Flexible(
            child: GestureDetector(
              onLongPress: () {
                Clipboard.setData(ClipboardData(text: value));
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text('$title copied')));
              },
              child: Text(
                value,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 16, color: context.appSecondaryText),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
