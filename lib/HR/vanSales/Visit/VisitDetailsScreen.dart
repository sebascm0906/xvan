import 'dart:convert';
import 'package:xvanFieldOpt/HR/api/Customer_Group_service.dart';
import 'package:xvanFieldOpt/HR/api/Customer_service.dart';
import 'package:xvanFieldOpt/HR/customers/CustomerInventory/CustInvScreen.dart';
import 'package:xvanFieldOpt/HR/customers/customer_statement/CustomerStatementScreen.dart';
import 'package:xvanFieldOpt/HR/customers/mainCustomersScreens/showDialogGPS.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
import 'package:xvanFieldOpt/HR/util/gps_util.dart';
import 'package:xvanFieldOpt/HR/vanSales/Payments/CustomerPaymentScreen.dart';
import 'package:xvanFieldOpt/HR/vanSales/Payments/Show/CustomerPaymentsList.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/create/CreateSalesOrderScreen.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/show/Retruns/ReturnsListScreen.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/show/SalesOrderListScreen.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/show/listOflines/SalesOrderListScreenCopy.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/show/list/SalesOrderListScreenRaw.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/show/listOflines/SalesOrderLinesOnlyScreen.dart';
import 'package:xvanFieldOpt/HR/vanSales/Visit/CollapsibleCreditLimitStatus.dart';
import 'package:xvanFieldOpt/HR/vanSales/Visit/VisitFailReason.dart';
import 'package:xvanFieldOpt/HR/vanSales/Visit/VisitImagesScreen.dart';
import 'package:xvanFieldOpt/HR/vanSales/Visit/service/CustomerService.dart';
import 'package:xvanFieldOpt/HR/vanSales/models/CustomerDetails.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:url_launcher/url_launcher.dart';

class VisitDetailsScreenx extends StatefulWidget {
  final Map<String, dynamic> visit;

  const VisitDetailsScreenx({super.key, required this.visit});

  @override
  _VisitDetailsScreenState createState() => _VisitDetailsScreenState();
}

class _VisitDetailsScreenState extends State<VisitDetailsScreenx> {

  bool get _needsLocationFix {
    final lat = customerDetails?.latitude;
    final lon = customerDetails?.longitude;
    return lat != null && lon != null && lat == 0 && lon == 0;
  }

  VoidCallback? _gate(VoidCallback action) => _needsLocationFix ? null : action;



  final CustomerService _customerService =
      CustomerService(); // Create an instance of the service

  // Calculate distance
  double distance = double.infinity;
  Position? currentPosition;
  bool showContactOptions = false;
  String state = "";
  bool isClosed = false;
  TextEditingController agentNotesController = TextEditingController();
  TextEditingController failureNotesController = TextEditingController();
  TextEditingController notesController = TextEditingController();
  TextEditingController latitudeController = TextEditingController();
  TextEditingController longitudeController = TextEditingController();
  CustomerDetails? customerDetails;
  CustomerGroup? customerGroup;
  bool _isGpsEnabled = true;

  @override
  void initState() {
    super.initState();
    _checkGpsStatus();

    _getCurrentPosition();

    _GEtCustDetails_checkGpsPermission(
      widget.visit["customer_id"][0],
    ); // Check if updating GPS location is allowed

    state = widget.visit["state"];

    isClosed = widget.visit["is_closed"] ?? false;
    if (widget.visit["agent_notes"] is! bool) {
      agentNotesController.text = widget.visit["agent_notes"] ?? '';
    }
    if (widget.visit["agent_failure_notes"] is! bool) {
      failureNotesController.text = widget.visit["agent_failure_notes"] ?? '';
    }
  }

  Future<void> _GEtCustDetails_checkGpsPermission(int customerId) async {
    // CollapsibleCreditLimitStatus.action_force_compute_sales_data(customer_id);

    // can add await
    CustomerService_statistics.action_force_compute_sales_data(customerId , context);


    final datax = await CustomerService.getCustomerDetails(customerId);
    if (datax == null) return;
    final details = CustomerDetails.fromJson(datax);
    setState(() {
      customerDetails = details;
      fetchCustomerGroupOnLoad();
    });
  }

  Future<void> _updateCustomerLocationAndVisit() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      _showSnackBar("Location services are disabled.", Colors.red);
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        _showSnackBar("Location permissions are denied", Colors.red);
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      _showSnackBar("Location permissions are permanently denied", Colors.red);
      return;
    }

    try {
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      final int customerId = widget.visit["customer_id"][0];
      final int visitId = widget.visit["id"];
      final double latitude = position.latitude;
      final double longitude = position.longitude;
      final String googleMapsUrl =
          "https://www.google.com/maps?q=$latitude,$longitude";

      final success = await _customerService.updateCustomerLocation(
        customerId,
        latitude,
        longitude,
        context,
      );
      if (success) {
        await _customerService.updateVisitLocation(visitId, googleMapsUrl, context);
        // reload details so UI unlocks
        await _GEtCustDetails_checkGpsPermission(customerId);
        setState(() {}); // refresh UI
      }
    } catch (e) {
      _showSnackBar("Error getting location: $e", Colors.red);
    }
  }

  // Make _showSnackBar a top-level function or put it in a helper class
  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message), backgroundColor: color));
  }

  Future<void> fetchCustomerGroupOnLoad() async {
    if (customerDetails!.groupId != null) {
      final group = await fetchCustomerGroup(customerDetails!.groupId!);
      if (group != null) {
        setState(() {
          customerGroup = group;
        });
        // print("Customer Group Loaded: ${group.name}");
      } else {
        // print("Failed to load customer group.");
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (customerDetails != null)
      if (currentPosition != null) {
        distance = calculateDistance(
          currentPosition!.latitude,
          currentPosition!.longitude,
          customerDetails!.latitude,
          customerDetails!.longitude,
        );
      }

    return Scaffold(
        appBar: AppBar(
          toolbarHeight: 64,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "${context.tr("visit_title")} #${widget.visit["id"] ?? ""}",
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.normal,
                    ),
                  ),
                  Text(
                    "${widget.visit["customer_id"][0]}",
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              Wrap(
                clipBehavior: Clip.hardEdge,
                children: [
                  SizedBox(
                    width: double.infinity, // or a fixed width like 200
                    child: Text(
                      "${widget.visit["customer_id"][1]}",
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                      softWrap: true,
                      overflow: TextOverflow.visible,
                    ),
                  ),
                ],
              ),


            ],
          ),
          backgroundColor: AppGlobals.primaryColor,
          foregroundColor: Colors.white,
          elevation: 3,
        ),



      backgroundColor: Colors.grey.shade100,
      body:
          customerDetails != null
              ? RefreshIndicator(
                onRefresh: refreshVisitData,
                child: ListView(
                  padding: EdgeInsets.all(16.0),
                  children: [





                    if ((widget.visit["summary_string"] ?? "")
                        .toString()
                        .trim()
                        .isNotEmpty)
                      Card(
                        elevation: 4,
                        margin: EdgeInsets.only(bottom: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        color: Colors.blueGrey.shade50,
                        child: Padding(
                          padding: const EdgeInsets.all(6.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (context.locale.toString() == "en_US")
                                Text(
                                  widget.visit["summary_string"]
                                      .toString()
                                      .trim(),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.black87,
                                  ),
                                ),
                              // if(widget.visit["summary_string_ar"]!= false)
                              // if ((widget.visit["summary_string_ar"] ?? ""))
                              if (context.locale.toString() == "ar_AR")
                                Text(
                                  widget.visit["summary_string_ar"].toString(),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.black87,
                                  ),
                                ),

                              // SizedBox(height: 0),
                              if (widget.visit["actual_start_time"] != null)
                                if (widget.visit["actual_start_time"] != "")
                                  Text(
                                    _getVisitDuration(),
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w400,
                                      color: AppGlobals.primaryColor,
                                    ),
                                  ),
                            ],
                          ),
                        ),
                      ),

                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            if (customerGroup != null)
                              Text(
                                "${customerGroup!.name} ${customerGroup!.emoji ?? ''}",
                              ),
                            if (distance > customerDetails!.allowedDistance)
                              Text(
                                "${GPS_util.formatDistance(distance)} > ${customerDetails!.allowedDistance}M",
                                style: TextStyle(color: Colors.red),
                              ),
                            if (distance < customerDetails!.allowedDistance)
                              Text(
                                "${GPS_util.formatDistance(distance)} < ${customerDetails!.allowedDistance}M",
                                style: TextStyle(color: Colors.green),
                              ),
                          ],
                        ),

                        //if (state == "pending" || state == "in_progress")
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            if (!_isGpsEnabled) _buildGpsPrompt(),

                            if(GlobalUser.allow_offdate_visits! || isToday( DateTime.parse(widget.visit["visit_date"]) ))
                            if ((state == "pending" || state == "completed")
                                &&
                                (distance <= customerDetails!.allowedDistance  || GlobalUser.allow_off_distance_visits!)

                            )
                              ElevatedButton(
                                // onPressed: () async {
                                //   await updateVisit(
                                //     widget.visit["id"],
                                //     "action_start_visit",
                                //   );
                                //   setState(() {
                                //     state = "in_progress";
                                //   });
                                //   await refreshVisitData();
                                // },
                                // Start Visit
                                onPressed: _gate(() async {
                                  await updateVisit(widget.visit["id"], "action_start_visit");
                                  setState(() => state = "in_progress");
                                  await refreshVisitData();
                                }),
                                style: ElevatedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  backgroundColor: Colors.green,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                child: Text(context.tr("start_visit")),
                              ),


                            if (_needsLocationFix)
                              Card(
                                color: Colors.orange.shade50,
                                margin: const EdgeInsets.only(bottom: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          const Icon(Icons.location_off, color: Colors.orange, size: 28),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              context.tr("customer_location_missing"),
                                              style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.orange,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        context.tr("please_update_to_continue"),
                                        style: const TextStyle(fontSize: 14, color: Colors.black87),
                                      ),
                                      const SizedBox(height: 12),
                                      SizedBox(
                                        width: double.infinity,
                                        child: ElevatedButton.icon(
                                          icon: const Icon(Icons.my_location),
                                          label: Text(context.tr("update_to_my_location")),
                                          onPressed: () async {
                                            final ok = await showConfirmationDialog_gps(context);
                                            if (ok) await _updateCustomerLocationAndVisit();
                                          },
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.teal,
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(vertical: 12),
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),






                            ElevatedButton(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder:
                                        (_) => CustomerStatementScreen(
                                          customerId:
                                              widget.visit["customer_id"][0],
                                          customerName:
                                              widget.visit["customer_id"][1],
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

                            if (state == "in_progress")
                              ElevatedButton(
                                onPressed: () {
                                  showDialog(
                                    context: context,
                                    builder: (BuildContext dialogContext) {
                                      return _buildEndVisitDialog(
                                        dialogContext,
                                      );
                                    },
                                  );
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.red,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                child: Text(context.tr("end_visit")),
                              ),
                          ],
                        ),

                        SizedBox(height: 8),
                        // _buildCreditLimitStatus(customerDetails!),
                        CollapsibleCreditLimitStatus(
                          customerDetails: customerDetails!,
                          visit: widget.visit,
                          onCustomerDetailsUpdated: (newDetails) {
                            setState(() {
                              customerDetails = newDetails;
                            });
                          },
                        ),
                      ],
                    ),





        Column(
          children: [
            Row(
              children: [

                Expanded(
                  child: _actionBtn(
                    icon: Icons.settings_backup_restore,
                    label: context.tr("returns"),
                    color: AppGlobals.primaryColor,
                    onPressed: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ReturnsListScreen(
                            customerId: widget.visit["customer_id"][0],
                            visit: widget.visit,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),



                // Expanded(
                //   child: _actionBtn(
                //     icon: Icons.settings_backup_restore,
                //     label: context.tr("returns"),
                //     color: AppGlobals.primaryColor,
                //     onPressed: () async {
                //       await Navigator.push(
                //         context,
                //         MaterialPageRoute(
                //           builder: (_) => SalesOrderLinesOnlyScreen(
                //             filterType: 'customer',
                //             filterId: widget.visit["customer_id"][0],
                //             visit: widget.visit,
                //           ),
                //         ),
                //       );
                //     },
                //   ),
                // ),
                // const SizedBox(width: 8),
                Expanded(
                  child: _actionBtn(
                    icon: Icons.list_alt,
                    label: context.tr("all_sales"),
                    color: AppGlobals.primaryColor,
                    onPressed: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => SalesOrderListScreen(
                            filterType: 'customer',
                            filterId: widget.visit["customer_id"][0],
                            visit: widget.visit,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8), // space between rows
            Row(
              children: [
                Expanded(
                  child: _actionBtn(
                    icon: Icons.inventory,
                    label: context.tr("customer_inventory"),
                    color: AppGlobals.primaryColor,
                    onPressed: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              MyInventoryGridScreen(customerId: customerDetails?.id),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _actionBtn(
                    icon: Icons.shopping_cart,
                    label: context.tr("new_order"),
                    color: AppGlobals.primaryColor,
                    onPressed: state != "in_progress"
                        ? null
                        : () async {
                      if (!validateCustomerDetails(customerDetails)) return;

                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => CreateSalesOrderScreen(
                            visit: widget.visit,
                            property_payment_term_id:
                            customerDetails!.paymentTermId!,
                            propertyPaymentTermIdName:
                            customerDetails!.paymentTermName,
                            vat: customerDetails!.vat,
                            visit_plan_id: widget.visit["visit_plan_id"][0],
                            visit_line_id: widget.visit["id"],
                            customerGroup: customerGroup,
                          ),
                        ),
                      );

                      await refreshVisitData();
                    },
                  ),
                ),
              ],
            ),
          ],
        )



        // // Sales & New Order
                    // Row(
                    //   children: [
                    //     Expanded(
                    //       child: _actionBtn(
                    //         icon: Icons.list_alt,
                    //         label: context.tr("returns"),
                    //         color: AppGlobals.primaryColor,
                    //         onPressed: () async {
                    //           await Navigator.push(
                    //             context,
                    //             MaterialPageRoute(
                    //               builder:
                    //                // (_) => SalesOrderListScreen(
                    //                (_) => SalesOrderLinesOnlyScreen(
                    //                     filterType: 'customer',
                    //                     filterId:
                    //                         widget.visit["customer_id"][0],
                    //                     visit: widget.visit,
                    //                   ),
                    //             ),
                    //           );
                    //         },
                    //       ),
                    //     ),
                    //     SizedBox(width: 8),
                    //
                    //     Expanded(
                    //       child: _actionBtn(
                    //         icon: Icons.list_alt,
                    //         label: context.tr("all_sales"),
                    //         color: AppGlobals.primaryColor,
                    //         onPressed: () async {
                    //           await Navigator.push(
                    //             context,
                    //             MaterialPageRoute(
                    //               builder:
                    //               (_) => SalesOrderListScreen(
                    //               //    (_) => SalesOrderLinesOnlyScreen(
                    //                 filterType: 'customer',
                    //                 filterId:
                    //                 widget.visit["customer_id"][0],
                    //                 visit: widget.visit,
                    //               ),
                    //             ),
                    //           );
                    //         },
                    //       ),
                    //     ),
                    //     SizedBox(width: 8),
                    //     Expanded(
                    //       child: _actionBtn(
                    //         icon: Icons.inventory,
                    //         label: context.tr("customer_inventory"),
                    //         color: AppGlobals.primaryColor,
                    //         onPressed: () async {
                    //
                    //          await Navigator.push(
                    //             context,
                    //             MaterialPageRoute(builder: (_) => MyInventoryGridScreen(customerId: customerDetails?.id )),
                    //           );
                    //
                    //
                    //           // await Navigator.push(
                    //           //   context,
                    //           //   MaterialPageRoute(
                    //           //     builder:
                    //           //         (_) => SalesOrderListScreen(
                    //           //           filterType: 'customer',
                    //           //           filterId:
                    //           //               widget.visit["customer_id"][0],
                    //           //           visit: widget.visit,
                    //           //         ),
                    //           //   ),
                    //           // );
                    //         },
                    //       ),
                    //     ),
                    //     SizedBox(width: 8),
                    //
                    //     Expanded(
                    //       child: _actionBtn(
                    //         icon: Icons.shopping_cart,
                    //         label: context.tr("new_order"),
                    //         color: AppGlobals.primaryColor,
                    //         onPressed:
                    //             state != "in_progress"
                    //                 ? null
                    //                 : () async {
                    //                   if (!validateCustomerDetails(
                    //                     customerDetails,
                    //                   ))
                    //                     return;
                    //
                    //                   await Navigator.push(
                    //                     context,
                    //                     MaterialPageRoute(
                    //                       builder:
                    //                           (_) => CreateSalesOrderScreen(
                    //                             visit: widget.visit,
                    //
                    //                             property_payment_term_id : customerDetails!.paymentTermId!,
                    //                             propertyPaymentTermIdName:
                    //                                 customerDetails!
                    //                                     .paymentTermName,
                    //                             vat: customerDetails!.vat,
                    //                             visit_plan_id:
                    //                                 widget
                    //                                     .visit["visit_plan_id"][0],
                    //                             visit_line_id:
                    //                                 widget.visit["id"],
                    //                             customerGroup: customerGroup,
                    //                             remainingCreditLimit:
                    //                                 customerDetails!
                    //                                     .remainingCreditLimit, // ✅ pass it here
                    //                           ),
                    //                     ),
                    //                   );
                    //
                    //                   await refreshVisitData();
                    //                 },
                    //       ),
                    //     ),
                    //   ],
                    // ),

                    // Location & Attachments
                    ,Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => _launchURL(widget.visit["google_maps_url"]),
                            child: Container(
                              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: AppGlobals.primaryColor),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.location_on, color: AppGlobals.primaryColor, size: 18),
                                  SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      context.tr("location"),
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: AppGlobals.primaryColor,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14,
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: 8), // <<==== Add spacing here between buttons
                        Expanded(
                          child: _actionBtn(
                            icon: Icons.camera_alt_outlined,
                            label: context.tr("photos"),
                            color: AppGlobals.primaryColor ,
                            onPressed: state != "in_progress"
                                ? null
                                : () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => VisitImagesScreen(
                                    visitLineId: widget.visit["id"],
                                  ),
                                ),
                              );
                              await refreshVisitData();
                            },
                          ),
                        ),
                      ],
                    ),


                    // Payments
                    Row(
                      children: [
                        Expanded(
                          child: _actionBtn(
                            icon: Icons.attach_money,
                            label: context.tr("payments"),
                            color: Colors.green,
                            onPressed: () async {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder:
                                      (_) => CustomerPaymentsList(
                                        partnerId:
                                            widget.visit["customer_id"][0],
                                        visit: widget.visit,
                                      ),
                                ),
                              );
                            },
                          ),
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: _actionBtn(
                            icon: Icons.payment,
                            label: context.tr("add_payment"),
                            color: Colors.orange,
                            onPressed:
                                state != "in_progress"
                                    ? null
                                    : () async {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder:
                                              (_) => CustomerPaymentScreen(
                                                visit: widget.visit,
                                                customer_id:
                                                    widget
                                                        .visit["customer_id"][0],
                                                customer_name:
                                                    widget
                                                        .visit["customer_id"][1],
                                                memo: "",
                                              ),
                                        ),
                                      ).then((_) {
                                        // This runs after CustomerPaymentScreen is closed
                                        refreshVisitData();
                                      });
                                    },
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8),

                    // Contact toggle button
                    // 🔘 Toggle Button
                    ElevatedButton.icon(
                      icon: Icon(
                        showContactOptions ? Icons.expand_less : Icons.phone,
                      ),
                      label: Text(
                        showContactOptions
                            ? context.tr("hide_contact_options")
                            : context.tr("contact_customer"),
                        style: TextStyle(fontWeight: FontWeight.w500),
                      ),
                      onPressed: () {
                        setState(() {
                          showContactOptions = !showContactOptions;
                        });
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppGlobals.primaryColor,
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    SizedBox(height: 8),

                    // 📦 Slide-Down Animated Contact Panel
                    if(customerDetails!.phone.isNotEmpty || customerDetails!.mobile.isNotEmpty)
                    AnimatedCrossFade(
                      duration: Duration(milliseconds: 250),
                      crossFadeState:
                          showContactOptions
                              ? CrossFadeState.showSecond
                              : CrossFadeState.showFirst,
                      firstChild: SizedBox.shrink(),
                      secondChild: Column(
                        children: [
                          if (customerDetails!.phone.isNotEmpty) ...[
                            Row(
                              children: [

                                Expanded(
                                  child: ElevatedButton.icon(
                                    icon: Icon(Icons.call, size: 18),
                                    label: Text(
                                      "${customerDetails!.phone}☎️",
                                      // "Call Phone",
                                      style: TextStyle(fontSize: 14),
                                    ),
                                    onPressed: () async {
                                      final Uri uri = Uri(
                                        scheme: 'tel',
                                        path: customerDetails!.phone,
                                      );
                                      if (await canLaunchUrl(uri)) {
                                        await launchUrl(uri);
                                      } else {
                                        _showSnackbar(
                                          // "❌ Could not initiate call."
                                          context.tr("could_not_initiate_call"),
                                        );
                                      }
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.green,
                                      padding: EdgeInsets.symmetric(
                                        vertical: 10,
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(width: 8),
                                Expanded(
                                  child: ElevatedButton.icon(
                                    icon: Icon(Icons.chat, size: 18),
                                    label: Text(
                                      context.tr("whatsapp"),
                                      style: TextStyle(fontSize: 14),
                                    ),
                                    onPressed: () async {
                                      final Uri uri = Uri.parse(
                                        "https://wa.me/${customerDetails!.phone}",
                                      );
                                      if (await canLaunchUrl(uri)) {
                                        await launchUrl(
                                          uri,
                                          mode: LaunchMode.externalApplication,
                                        );
                                      } else {
                                        _showSnackbar(
                                          context.tr("whatsapp_not_available"),
                                        );
                                      }
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.teal,
                                      padding: EdgeInsets.symmetric(
                                        vertical: 10,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 8),
                          ],
                          if (customerDetails!.mobile.isNotEmpty &&
                              customerDetails!.mobile !=
                                  customerDetails!.phone) ...[
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton.icon(
                                    icon: Icon(Icons.call, size: 18),
                                    label: Text(
                                      "📱", //"Call Mobile"
                                      style: TextStyle(fontSize: 14),
                                    ),
                                    onPressed: () async {
                                      final Uri uri = Uri(
                                        scheme: 'tel',
                                        path: customerDetails!.mobile,
                                      );
                                      if (await canLaunchUrl(uri)) {
                                        await launchUrl(uri);
                                      } else {
                                        _showSnackbar(
                                          context.tr("could_not_initiate_call"),
                                        );
                                      }
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.green,
                                      padding: EdgeInsets.symmetric(
                                        vertical: 10,
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(width: 8),
                                Expanded(
                                  child: ElevatedButton.icon(
                                    icon: Icon(Icons.chat, size: 18),
                                    label: Text(
                                      context.tr("whatsapp"),
                                      style: TextStyle(fontSize: 14),
                                    ),
                                    onPressed: () async {
                                      final Uri uri = Uri.parse(
                                        "https://wa.me/${customerDetails!.mobile}",
                                      );
                                      if (await canLaunchUrl(uri)) {
                                        await launchUrl(
                                          uri,
                                          mode: LaunchMode.externalApplication,
                                        );
                                      } else {
                                        _showSnackbar(
                                          context.tr("whatsapp_not_available"),
                                        );
                                      }
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.teal,
                                      padding: EdgeInsets.symmetric(
                                        vertical: 10,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 8),
                          ],
                        ],
                      ),
                    ),

                    SizedBox(height: 10),

                    // COLLAPSIBLE INFO CARD
                    Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 4,
                      child: ExpansionTile(
                        tilePadding: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        title: Text(
                          context.tr("customer_info"),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        childrenPadding: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        children: [
                          _buildInfoRow(
                            Icons.account_balance,

                            context.tr("remaining_credit"),
                            "${customerDetails!.remainingCreditLimit.toStringAsFixed(2)} SAR",
                            // valueColor: customerDetails!.remainingCreditLimit <= 0
                            //     ? Colors.red // Red if zero
                            //     : customerDetails!.remainingCreditLimit < 10
                            //     ? Colors.orange // Warning if near zero
                            //     : Colors.green, // Normal color if above threshold
                          ),
                          _buildInfoRow(
                            Icons.gps_fixed,
                            context.tr("allow_change_gps"),
                            customerDetails!.allowChangeGps
                                ? context.tr("yes")
                                : context.tr("no"),
                          ),

                          if (customerDetails!.allowChangeGps)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: ElevatedButton.icon(
                                onPressed: () async {
                                  bool confirmed =
                                      await showConfirmationDialog_gps(context);
                                  if (confirmed) {
                                    await _updateCustomerLocationAndVisit();
                                  }
                                },
                                icon: Icon(Icons.my_location),
                                label: Text(
                                  context.tr("update_to_my_location"),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.teal,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  textStyle: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ),



                          SizedBox(height: 10),
                          _buildInfoRow(
                            Icons.account_balance_wallet,
                            context.tr("total_debit"),
                            "${customerDetails?.totalDebit.toStringAsFixed(2)} SAR",
                          ),
                          _buildInfoRow(
                            Icons.favorite,
                            context.tr("favorite_summary"),
                            customerDetails!.favoriteSummary,
                          ),

                          if (customerDetails?.vat != null)
                            _buildInfoRow(
                              Icons.money_off,
                              "VAT",
                              customerDetails!.vat!,
                            ),

                          _buildInfoRow(
                            Icons.shopping_bag,
                            context.tr("total_sales"),
                            "${customerDetails?.totalSalesAmount.toStringAsFixed(2)} SAR",
                          ),
                          _buildInfoRow(
                            Icons.monetization_on_outlined,
                            context.tr("credit_limit"),
                            "${customerDetails!.creditLimit.toStringAsFixed(2)} SAR",
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              )
              : const Center(child: CircularProgressIndicator()),
    );
  }

  Widget _actionBtn({
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
    required Color color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          minimumSize: Size(double.infinity, 48),
        ),
        icon: Icon(icon),
        label: Text(label, style: TextStyle(fontSize: 16)),
        onPressed: onPressed,
      ),
    );
  }

  Widget _buildInfoRow(
    IconData icon,
    String label,
    String value, {
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppGlobals.primaryColor),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value,
              style: TextStyle(
                color: valueColor ?? Colors.black87,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> updateVisit(int visitId, String action) async {
    final url = Uri.parse(AppGlobals.apiUrlCreateUpdate);
    final Map<String, dynamic> requestBody = {
      "jsonrpc": "2.0",
      "params": {
        "model": "salesperson.visit.line",
        "method": "function",
        "ids": [visitId],
        "function": action,
        "sudo": 1,
        "dict": {},
      },
    };

    try {
      final response = await http.post(
        url,
        headers: {
          "Content-Type": "application/json",
          // "api_key": AppGlobals.apiKey,
        },
        body: jsonEncode(requestBody),
      );

      final responseData = jsonDecode(response.body);
      if (responseData["result"]["case"] == -3) {
        _showSnackbar(
          "${context.tr("action_not_allowed")}: ${responseData["result"]["error"]}",
        );
      } else {
        _showSnackbar(
          action == "action_start_visit"
              ? context.tr("visit_started")
              : context.tr("visit_ended"),
        );
        //fetchVisits();
      }
    } catch (error) {
      _showSnackbar("${context.tr("error")}: $error");
    }
  }

  void _showSnackbar(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _launchURL(String url) async {
    final Uri uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      _showSnackbar(context.tr("could_not_open_map"));
    }
  }

  Future<void> _saveVisitNotes(int? failReasonId) async {
    final url = Uri.parse(AppGlobals.apiUrlCreateUpdate);
    final Map<String, dynamic> updateDict = {
      "is_closed": isClosed,
      "agent_notes": agentNotesController.text,
      "agent_failure_notes": failureNotesController.text,
    };

    if (failReasonId != null) {
      updateDict["fail_reason_id"] = failReasonId;
    }

    final Map<String, dynamic> requestBody = {
      "jsonrpc": "2.0",
      "params": {
        "model": "salesperson.visit.line",
        "method": "update",
        "ids": [widget.visit["id"]],
        "dict": updateDict,
        "sudo": 1
      },
    };

    try {
      final response = await http.post(
        url,
        headers: {
          "Content-Type": "application/json",
          // "api_key": AppGlobals.apiKey,
        },
        body: jsonEncode(requestBody),
      );

      final responseData = jsonDecode(response.body);
      if (responseData["result"]["success"] == true) {
        // _showSnackbar("✅ Visit notes saved successfully.");
      } else {
        _showSnackbar(
          "${context.tr("failed")}: ${responseData["result"]["message"]}",
        );
      }
    } catch (e) {
      _showSnackbar("❌ ${context.tr("error")}: $e");
    }
  }

  Widget _buildEndVisitDialog(BuildContext dialogContext) {
    if (GlobalUser.must_take_photos_to_end_visit!)
      if ((widget.visit["image_count"] ?? 0) == 0) {
        return AlertDialog(
          title: Text(context.tr("missing_photos")),
          content: Text(context.tr("must_attach_photo")),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(); // Close the dialog
              },
              child: Text(context.tr("ok")),
            ),
          ],
        );
      }

    ///todo show that no images are attached , its mandatory

    int saleOrderCount = widget.visit["sale_order_count"] ?? 0;
    String summaryString = widget.visit["summary_string"] ?? "";
    String summarystringAr = widget.visit["summary_string_ar"] ?? "";
    VisitFailReason? selectedReason;

    return AlertDialog(
      title: Text(context.tr("end_visit")),
      content: SingleChildScrollView(
        child: StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  summaryString,
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),

                SizedBox(height: 10),
                SwitchListTile(
                  title: Text(context.tr("is_closed")),
                  value: isClosed,
                  onChanged: (value) {
                    setDialogState(() {
                      isClosed = value;
                    });
                  },
                ),
                TextField(
                  controller: agentNotesController,
                  decoration: InputDecoration(
                    labelText: context.tr("agent_notes"),
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 3,
                ),
                SizedBox(height: 10),

                if (saleOrderCount == 0) ...[
                  FutureBuilder<List<VisitFailReason>>(
                    future: fetchVisitFailReasons(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return Center(child: CircularProgressIndicator());
                      } else if (snapshot.hasError) {
                        return Text(context.tr("failed_to_load_reasons"));
                      } else {
                        return DropdownButtonFormField<VisitFailReason>(
                          decoration: InputDecoration(
                            labelText: context.tr("please_select_reason"),
                            border: OutlineInputBorder(),
                          ),
                          items:
                              snapshot.data!
                                  .map(
                                    (reason) =>
                                        DropdownMenuItem<VisitFailReason>(
                                          value: reason,
                                          child: Text(reason.displayName),
                                        ),
                                  )
                                  .toList(),
                          value: selectedReason,
                          onChanged: (value) {
                            setDialogState(() {
                              selectedReason = value;
                            });
                          },
                        );
                      }
                    },
                  ),
                ],
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton(
          child: Text(context.tr('cancel')),
          onPressed: () => Navigator.of(dialogContext).pop(),
        ),
        ElevatedButton.icon(
          icon: Icon(Icons.check),
          label: Text(context.tr('confirm')),
          onPressed: () async {
            if (saleOrderCount == 0) {
              if (selectedReason == null) {
                _showSnackbar(context.tr("please_select_reason"));
                return;
              }
            }

            if (selectedReason == null) {
              await _saveVisitNotes(null);
            } else {
              await _saveVisitNotes(selectedReason!.id);
            }

            await updateVisit(widget.visit["id"], "action_end_visit");

            setState(() {
              state = "completed";
            });

            await refreshVisitData();
            Navigator.of(dialogContext).pop();
          },
        ),
      ],
    );
  }

  Future<List<VisitFailReason>> fetchVisitFailReasons() async {
    final response = await http.post(
      Uri.parse(AppGlobals.baseUrlGetRecords18),
      headers: {
        'Content-Type': 'application/json',
        // 'api_key': AppGlobals.apiKey,
      },
      body: jsonEncode({
        "jsonrpc": "2.0",
        "params": {
          "model": "visit.line.fail.reason",
          "fields": ["id", "display_name"],
          "sudo": 1,
          "limit": 200,
        },
      }),
    );

    if (response.statusCode == 200) {
      final Map<String, dynamic> decoded = jsonDecode(response.body);
      final List<dynamic> records = decoded['result']['response'];

      return records.map((e) => VisitFailReason.fromJson(e)).toList();
    } else {
      throw Exception(context.tr('failed_to_load_reasons'));
    }
  }

  Future<void> refreshVisitData() async {
    final requestBody = jsonEncode({
      "jsonrpc": "2.0",
      "params": {
        "model": "salesperson.visit.line",
        "fields": [
          "id",
          "actual_start_time",
          "actual_end_time",
          "visit_date",
          "is_achieved",
          "customer_id",
          "google_maps_url_combined",
          "google_maps_url",
          "visit_plan_state",
          "state",
          "is_closed",
          "sale_order_count",
          "payment_count",
          "summary_string",
          "summary_string_ar",
          "visit_plan_id",
          "image_count",
        ],
        "domain": [
          ["id", "=", widget.visit["id"]],
        ],
        "many": ["order_line", "payment_ids"],// odoo18was:sale_order_ids
        "sudo": 1,
        "limit": 2,
      },
    });

    try {
      final response = await http.post(
        Uri.parse(AppGlobals.baseUrlGetRecords18),
        headers: {
          "Content-Type": "application/json",
          // "api_key": AppGlobals.apiKey,
        },
        body: requestBody,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data["result"]["status"] == 200 && data["result"]["count"] > 0) {
          setState(() {
            widget.visit.clear();
            widget.visit.addAll(data["result"]["response"][0]);
          });
        }
      } else {
        _showSnackbar(context.tr('failed_to_refresh_visit'));
      }
    } catch (e) {
      _showSnackbar("❌ Error: $e");
    }
  }

  String _getVisitDuration() {
    try {
      final startString = widget.visit["actual_start_time"];
      if (startString == null) return "";

      final start = DateTime.parse(startString);
      final endString = widget.visit["actual_end_time"];
      if (endString == false) {
        final end = DateTime.now();

        final duration = end.difference(start);
        int minutes = duration.inMinutes;
if (minutes>179) minutes=minutes-180;
        return "${context.tr("duration")}: $minutes ${context.tr("mins")}";
      } else {
        final end =
            endString != null ? DateTime.parse(endString) : DateTime.now();

        final duration = end.difference(start);
        final minutes = duration.inMinutes;

        return "${context.tr("duration")}: $minutes ${context.tr("mins")}";
      }
    } catch (e) {
      return "";
    }
  }


  void _showError(String message) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.tr(message))));
      // setState(() => _isLoading = false);
    });
  }

  Future<void> _checkGpsStatus() async {
    bool isEnabled = await Geolocator.isLocationServiceEnabled();
    setState(() {
      _isGpsEnabled = isEnabled;
    });
  }

  Widget _buildGpsPrompt() {
    return Column(
      children: [
        Text(
          context.tr('gps_disabled'),
          style: TextStyle(color: Colors.red, fontSize: 14),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Future<void> _getCurrentPosition() async {
    bool serviceEnabled;
    LocationPermission permission;

    // Check if location services are enabled
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      // GPS not enabled
      return;
    }

    // Check location permission
    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return;
    }

    // Get current position
    Position position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );

    setState(() {
      currentPosition = position;
    });
  }

  Future<bool> _showConfirmationDialogx(BuildContext context) async {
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

  bool validateCustomerDetails(CustomerDetails? customerDetails) {
    if (customerDetails == null) return true;
    final dueUnpaidInvoices = customerDetails.due_unpaid_invoice_count ?? 0;
    final unpaidInvoices = customerDetails.unpaid_invoice_count ?? 0;
    final maxUnpaidInvoices = customerDetails.max_unpaid_invoice_count ?? 0;

    bool validCustomer = true;

    if (dueUnpaidInvoices > 0) {
      _showSnackbar(
        context.tr('cannot_create_due', args: [dueUnpaidInvoices.toString()]) + dueUnpaidInvoices.toString(),
      );
      // _showSnackbar("❌ Cannot create new order: There are $dueUnpaidInvoices unpaid overdue invoices!");
      validCustomer = false;
    }

    if (maxUnpaidInvoices != 0 && unpaidInvoices > maxUnpaidInvoices) {
      _showSnackbar(context.tr('cannot_create_max_invoices'));
      // _showSnackbar("❌ Cannot create new order: Number of unpaid invoices exceeded the allowed limit!");
      validCustomer = false;
    }

    if (!validCustomer)
      if (customerDetails.allow_skip_limit_once) {
        _updateCustomer(customerDetails.id, {"allow_skip_limit_once": false});
        _showSnackbar("Allow Skip validation once!");
        validCustomer = true;
      }
    return validCustomer;
  }

  Future<bool> _updateCustomer(
    int customerId,
    Map<String, dynamic> dict,
  ) async {
    final body = jsonEncode({
      "jsonrpc": "2.0",
      "lang": AppGlobals.getLocalePrefix(context),
      "params": {
        "model": "res.partner",
        "method": "update",
        "ids": [customerId],
        "dict": dict, //{"latitude": lat, "longitude": lng},
        "app": "blazorPage",
        "app_ver": "1.0.0",
      },
    });

    final response = await http.post(
      Uri.parse(AppGlobals.apiUrlCreateUpdate),
      headers: {"Content-Type": "application/json"},
      body: body,
    );

    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data["result"]["success"] == true) {
      _showSnackBar(context.tr('customer_updated'), Colors.green);
      return true;
    } else {
      throw Exception(
        "${context.tr('cust_update_failed')}: ${data["result"]["message"]}",
      );
    }
  }
}
