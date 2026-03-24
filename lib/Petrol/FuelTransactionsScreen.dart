import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:xvanFieldOpt/Petrol/generate_fuel_transaction_pdf.dart';
import 'dart:convert';
import 'theme.dart';

class FuelTransactionsScreen extends StatefulWidget {
  const FuelTransactionsScreen({super.key});

  @override
  _FuelTransactionsScreenState createState() => _FuelTransactionsScreenState();
}

class _FuelTransactionsScreenState extends State<FuelTransactionsScreen> {
  List<dynamic> transactions = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    fetchTransactions();
  }

  Future<void> fetchTransactions() async {
    // final uri = Uri.parse("https://localhost:7226/api/sql/query?table=ad_Transec&limit=330&sort=Tarih DESC");
    final uri = Uri.parse("http://192.168.51.21/api/sql/query?table=ad_Transec&limit=330&sort=Tarih DESC");
    try {
      final response = await http.get(uri);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data is List && data.isNotEmpty) {
          setState(() {
            transactions = data;
            loading = false;
          });
          return;
        }
      }
      throw Exception('Empty or invalid response');
    } catch (e) {
      print('API error or unreachable. Showing sample data instead. Error: $e');
      setState(() {
        transactions = sampleData;
        loading = false;
      });
    }
  }

  String getProductName(dynamic urun) {
    final id = int.tryParse(urun.toString());
    switch (id) {
      case 1:
        return "91-Fuel";
      case 2:
        return "95-Fuel";
      case 3:
        return "Diesel";
      default:
        return "Unknown Product";
    }
  }

  Widget buildInfoRow(IconData icon, String label, String? value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(icon, size: 18, color: petrol_text_light),
          const SizedBox(width: 8),
          Text("$label: ", style: TextStyle(fontWeight: FontWeight.w600, color: petrol_text_light)),
          Expanded(child: Text(value ?? "-", style: TextStyle(color: petrol_text_light))),
        ],
      ),
    );
  }

  Widget buildCard(Map<String, dynamic> item) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: petrol_card,
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(Icons.local_gas_station, color: petrol_accent),
                Text(
                  item["Tarih"]?.split('T').first ?? '-',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: petrol_text_dark),
                ),
              ],
            ),
            const SizedBox(height: 8),
            buildInfoRow(Icons.access_time, "Time", item["Saat"]?.split('T').last ?? '-'),
            buildInfoRow(Icons.directions_car, "Plate", item["Plaka"]?.toString().trim()),
            buildInfoRow(Icons.inventory_2, "Product", getProductName(item["Urun"])),
            buildInfoRow(Icons.local_drink, "Liters", "${item["Litre"] ?? '-'}"),
            buildInfoRow(Icons.attach_money, "Amount", "${item["Tutar"] ?? '-'}"),
            buildInfoRow(Icons.description, "Description", item["Aciklama"]?.toString().trim()),
            const Divider(height: 24, thickness: 1, color: Colors.white12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                ElevatedButton.icon(
                  onPressed: () async {
                    await generateFuelTransactionPdf(
                      transaction: item,
                      // pageFormat: PdfPageFormat.a4,
                      pageFormat: PdfPageFormat.roll57,
                      open: true,
                      share: false,
                    );
                  },
                  icon: Icon(Icons.print, size: 18),
                  label: Text("Print"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: petrol_accent,
                    padding: EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () async {
                    await generateFuelTransactionPdf(
                      transaction: item,
                      // pageFormat: PdfPageFormat.a4,
                      pageFormat: PdfPageFormat.roll57,
                      open: false,
                      share: true,
                    );
                  },
                  icon: Icon(Icons.share, size: 18),
                  label: Text("Share"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: petrol_accent,
                    padding: EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            )
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: petrol_bg,
      appBar: AppBar(
        title: Text("Fuel Transactions"),
        backgroundColor: petrol_primary,
        foregroundColor: Colors.white,
      ),
      body: loading
          ? Center(child: CircularProgressIndicator(color: petrol_accent))
          : RefreshIndicator(
        onRefresh: fetchTransactions,
        color: petrol_accent,
        child: ListView.builder(
          itemCount: transactions.length,
          itemBuilder: (context, index) => buildCard(transactions[index]),
        ),
      ),
    );
  }



  final List<Map<String, dynamic>> sampleData = [
    {
      "ID": 999001,
      "Tarih": "2024-05-01T00:00:00",
      "Saat": "2024-05-01T12:30:00",
      "Plaka": "ABC1234",
      "Urun": 1,
      "Litre": 45.5,
      "Tutar": 100.0,
      "Pompa": 1,
      "TankNo": 1,
      "BirimFiyat": 2.20,
      "Aciklama": "SAMPLE PUMP OPERATION"
    },
    {
      "ID": 999002,
      "Tarih": "2024-05-02T00:00:00",
      "Saat": "2024-05-02T14:45:00",
      "Plaka": "XYZ5678",
      "Urun": 2,
      "Litre": 30.25,
      "Tutar": 66.55,
      "Pompa": 2,
      "TankNo": 1,
      "BirimFiyat": 2.20,
      "Aciklama": "SAMPLE BACKUP DATA"
    }
  ];
}
