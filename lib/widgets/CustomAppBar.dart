import 'package:flutter/material.dart';
import 'package:xvanFieldOpt/Constants.dart';

AppBar buildAppBar(bool withActionButtons, {String addtionalText = ""}) {
  return AppBar(
    backgroundColor: Constants.primaryColor1,
    elevation: 4,
    shadowColor: Colors.black45,
    title: Row(
      children: [
        const Icon(Icons.work, color: Colors.white, size: 28),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            'Odoo Station Employee Services $addtionalText',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20.0,
              fontWeight: FontWeight.bold,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    ),
    leading: Visibility(
      visible: withActionButtons,
      child: IconButton(
        icon: const Icon(Icons.menu, color: Colors.white),
        onPressed: () {
          Constants.scaffoldKey.currentState!.openDrawer();
        },
      ),
    ),
    actions: withActionButtons
        ? [
      _buildRoundedIconButton(Icons.notifications, () {
        // Handle notifications
      }),
      _buildRoundedIconButton(Icons.search, () {
        // Handle search
      }),
    ]
        : [],
  );
}

Widget _buildRoundedIconButton(IconData icon, VoidCallback onPressed) {
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 6.0),
    child: InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onPressed,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.2),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white),
      ),
    ),
  );
}
