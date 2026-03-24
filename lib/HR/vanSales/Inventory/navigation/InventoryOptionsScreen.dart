import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';

import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/vanSales/Inventory/refill/VanRefillRequesLISTScreen.dart';
import 'package:xvanFieldOpt/HR/vanSales/Inventory/unload/VanUnloadRequesLISTScreen.dart';
import 'package:xvanFieldOpt/HR/vanSales/InventoryScreen.dart';

class InventoryOptionsScreen extends StatelessWidget {
  const InventoryOptionsScreen({super.key});

  static const double _tileHeight = 96;

  @override
  Widget build(BuildContext context) {
    final items = <_Item>[
      _Item(
        icon: Icons.file_download,
        title: context.tr("refill_requests"),
        subtitle: context.tr("submit_and_track_refills"),
        color1: const Color(0xFF7D3C98),
        color2: const Color(0xFFD2B4DE),
        screen: const RefillRequestHistoryScreen(),
      ),
      _Item(
        icon: Icons.upload,
        title: context.tr("unload_requests"),
        subtitle: context.tr("unload_inventory"),
        color1: const Color(0xFF5D6D7E),
        color2: const Color(0xFFAAB7B8),
        screen: const UnloadRequestHistoryScreen(),
      ),
      _Item(
        icon: Icons.inventory_2,
        title: context.tr("inventory_management"),
        subtitle: context.tr("monitor_stock"),
        color1: const Color(0xFF2874A6),
        color2: const Color(0xFF85C1E9),
        screen: const InventoryScreen(),
      ),
      _Item(
        icon: Icons.person_search,
        title: context.tr("supervisor_view"),
        subtitle: context.tr("monitor_refill_approvals"),
        color1: const Color(0xFF1E8449),
        color2: const Color(0xFFA9DFBF),
        screen: const RefillRequestHistoryScreen(mode: 'supervisor'),
      ),
      _Item(
        icon: Icons.admin_panel_settings,
        title: context.tr("admin_view"),
        subtitle: context.tr("inventory_admin_controls"),
        color1: const Color(0xFFB9770E),
        color2: const Color(0xFFF9E79F),
        screen: const RefillRequestHistoryScreen(mode: 'inventadmin'),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('inventory_management')),
        backgroundColor: AppGlobals.primaryColor,
        foregroundColor: Colors.white,
        centerTitle: true,
        elevation: 10,
        shadowColor: AppGlobals.accentColor,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        // Fixed-height tiles via mainAxisExtent
        child: GridView.builder(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 1,
            mainAxisSpacing: 16,
            crossAxisSpacing: 0,
            mainAxisExtent: _tileHeight, // <<< hard limit per button
          ),
          itemCount: items.length,
          itemBuilder: (_, i) => _InventoryTile(
            item: items[i],
            height: _tileHeight,
          ),
        ),
      ),
    );
  }
}

class _Item {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color1;
  final Color color2;
  final Widget screen;
  const _Item({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color1,
    required this.color2,
    required this.screen,
  });
}

class _InventoryTile extends StatefulWidget {
  final _Item item;
  final double height;
  const _InventoryTile({required this.item, required this.height});

  @override
  State<_InventoryTile> createState() => _InventoryTileState();
}

class _InventoryTileState extends State<_InventoryTile> {
  double _scale = 1.0;

  void _go() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => widget.item.screen));
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height, // hard cap
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: _scale, end: _scale),
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeInOut,
        builder: (context, value, child) => Transform.scale(scale: value, child: child),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: _go,
            onTapDown: (_) => setState(() => _scale = 0.96),
            onTapCancel: () => setState(() => _scale = 1.0),
            onTapUp: (_) => setState(() => _scale = 1.0),
            child: Ink(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [widget.item.color1.withOpacity(0.8), widget.item.color2.withOpacity(0.7)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: widget.item.color1.withOpacity(0.35),
                    blurRadius: 10,
                    spreadRadius: 1.5,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: Colors.white,
                      radius: 26,
                      child: Icon(widget.item.icon, size: 26, color: widget.item.color1),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _TitleSubtitle(
                        title: widget.item.title,
                        subtitle: widget.item.subtitle,
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios, color: Colors.white, size: 18),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TitleSubtitle extends StatelessWidget {
  final String title;
  final String subtitle;
  const _TitleSubtitle({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    // Keep text from expanding height
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 18, // tighter for fixed height
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 12,
            color: Colors.white70,
            height: 1.1,
          ),
        ),
      ],
    );
  }
}
