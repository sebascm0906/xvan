import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:xvanFieldOpt/Constants.dart';

class BaseScaffold extends StatelessWidget {
  final PreferredSizeWidget? appBar;
  final Widget body;
  final bool isScrollable;
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;
  final Widget? bottomNavigationBar;
  final EdgeInsetsGeometry? contentPadding;

  const BaseScaffold({
    super.key,
    required this.body,
    this.appBar,
    this.isScrollable = false,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.bottomNavigationBar,
    this.contentPadding,
  });

  @override
  Widget build(BuildContext context) {
    final isArabic = context.locale.languageCode == 'ar';

    return //Directionality(
     // textDirection: TextDirection.LTR,
      //textDirection:  TextDirection.LTR;// isArabic ? TextDirection.RTL : TextDirection.LTR,
    //  child:
    Scaffold(
        extendBodyBehindAppBar: false,
        appBar: appBar ?? _buildGradientAppBar(context),
        floatingActionButton: floatingActionButton,
        floatingActionButtonLocation: floatingActionButtonLocation,
        bottomNavigationBar: bottomNavigationBar,
        body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.white,
                const Color(0xFFF8F8F8),
                AppGlobals.primaryColor.withOpacity(0.05),
              ],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: contentPadding ?? const EdgeInsets.all(12),
              child: isScrollable
                  ? SingleChildScrollView(child: body)
                  : body,
            ),
          ),
        ),
      )
   // )
    ;
  }

  AppBar _buildGradientAppBar(BuildContext context) {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      flexibleSpace: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Colors.white,
              const Color(0xFFF0F0F0),
              AppGlobals.primaryColor.withOpacity(0.08),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
      ),
      title: Text(
        'FieldOpt',
        style: TextStyle(
          fontSize: context.locale.languageCode == 'ar' ? 13 : 14,
          fontWeight: FontWeight.bold,
          color: Colors.black87,
        ),
      ),
    );
  }
}

