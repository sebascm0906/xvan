import 'package:flutter/material.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:xvanFieldOpt/SelfServices/ApprovalListScreen.dart';
import 'package:xvanFieldOpt/SelfServices/leave/LeaveRequestListScreen.dart';
import 'package:xvanFieldOpt/SelfServices/loans/EmployeeLoanListScreen.dart';
import 'package:xvanFieldOpt/SelfServices/ui/BaseScaffold.dart';

class SelfServicesScreen extends StatelessWidget {
  const SelfServicesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final List<Map<String, dynamic>> services = [
      {
        "name": tr("approval_requests"),
        "screen": const ApprovalListScreen(),
        "icon": Icons.checklist_rtl_sharp,
      },
      // {"name": tr("approval_request"), "screen": const ApprovalRequestScreen(), "icon": Icons.approval},
      {
        "name": tr("leave_request"),
        "screen": const LeaveRequestListScreen(),
        "icon": Icons.beach_access,
      },
      // {"name": tr("leave_request"), "screen": const LeaveRequestScreen(), "icon": Icons.beach_access},
      // {"name": tr("attendance_modification"), "screen": const AttendanceModificationScreen(), "icon": Icons.access_time},
      // {"name": tr("official_letter_request"), "screen": const MultiReportsScreen(), "icon": Icons.article},
      // {"name": tr("overtime_request"), "screen": const OvertimeRequestScreen(), "icon": Icons.timer},
      // {"name": tr("business_trip_request"), "screen": const BusinessTripScreen(), "icon": Icons.business},
      // {"name": tr("flight_booking_request"), "screen": const FlightBookingScreen(), "icon": Icons.flight},
      // {"name": tr("visa_request"), "screen": const VisaRequestScreen(), "icon": Icons.airplane_ticket},

      if (AppGlobals.original_company_name == "petrogen")
      {
        "name": tr("loans"),
        "screen": const EmployeeLoanListScreen(),
        "icon": Icons.attach_money,
      },


      // {"name": tr("loan_update_request"), "screen": const LoanUpdateRequestScreen(), "icon": Icons.update},
      // {"name": tr("resign_request"), "screen": const ResignRequestScreen(), "icon": Icons.exit_to_app},
    ];

    return BaseScaffold(
      appBar: AppBar(
        title: Text(
          tr("employee_self_services"),
          style: TextStyle(
            fontSize: context.locale.languageCode == 'ar' ? 13 : 14,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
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
        centerTitle: true,
      ),
      body: OrientationBuilder(
        builder: (context, orientation) {
          return Padding(
            padding: const EdgeInsets.all(16.0),
            child: GridView.builder(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: orientation == Orientation.portrait ? 2 : 3,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: 0.9,
              ),
              itemCount: services.length,
              itemBuilder: (context, index) {
                return _buildServiceCard(context, services[index]);
              },
            ),
          );
        },
      ),
      // backgroundColor is now handled inside BaseScaffold
    );
  }

  Widget _buildServiceCard(BuildContext context, Map<String, dynamic> service) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => service["screen"]),
        );
      },
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: isDark ? Colors.grey.shade700 : Colors.grey.shade300,
          ),
        ),
        elevation: 5,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              colors:
                  isDark
                      ? [
                        const Color(0xFF1E1E1E),
                        AppGlobals.accentColor.withOpacity(0.1),
                      ]
                      : [Colors.white, AppGlobals.accentColor.withOpacity(0.2)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: isDark ? Colors.grey[800] : Colors.grey[200],
                child: Icon(
                  service["icon"],
                  size: 30,
                  color: AppGlobals.primaryColor,
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8.0),
                child: Text(
                  service["name"],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white70 : Colors.grey.shade800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
