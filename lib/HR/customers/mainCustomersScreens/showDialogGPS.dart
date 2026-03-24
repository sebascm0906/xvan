import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

Future<bool> showConfirmationDialog_gps(BuildContext context) async {
  return (await showDialog<bool>(
    context: context,
    builder:
        (context) => AlertDialog(
      title: Text(context.tr('confirm_gps_update')),
      content: Text(
        "Do you want to fetch your current location and update the customer location?",
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(context.tr('cancel')),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(context.tr('confirm')),
        ),
      ],
    ),
  )) ??
      false;
}