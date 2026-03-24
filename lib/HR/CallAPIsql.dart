import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:xvanFieldOpt/Constants.dart';

class SqlScreen extends StatefulWidget {
  const SqlScreen({super.key});

  @override
  _SqlScreenState createState() => _SqlScreenState();
}

class _SqlScreenState extends State<SqlScreen> {

  String sql_statement = """
  SELECT
    pp.id AS product_id,
    pt.name AS product_name,
    get_product_price_from_pricelist(pp.id, 1) AS sales_price, -- Replace 1 with your pricelist_id
    pt.standard_price AS cost_price
FROM product_product pp
JOIN product_template pt ON pt.id = pp.product_tmpl_id;

  """;

  List<Map<String, dynamic>> results = [];
  String error = '';

  Future<void> runSqlQuery() async {
    final url = Uri.parse('${AppGlobals.baseUrl}run_sql');

    var headers = {
      'Content-Type': 'application/json',
      'Cookie': 'session_id=N0i98jHU6UbrFu68HSVTjiyBpIBPgzN-GvbvrzT5oQAPa121tiILt7l6KcdVJEAdeg8LApAXq4_NvBQBBKdA'
    };
    var request = http.Request('POST',Uri.parse('${AppGlobals.baseUrl}run_sql'));
    request.body = json.encode({
      "jsonrpc": "2.0",
      "params": {
        //"query": "SELECT id, name FROM res_partner  LIMIT 5"
        "query": sql_statement
      }
    });
    request.headers.addAll(headers);

    http.StreamedResponse response = await request.send();

    if (response.statusCode == 200) {
      print(await response.stream.bytesToString());
    }
    else {
      print(response.reasonPhrase);
    }

    return ;





  }

  @override
  void initState() {
    super.initState();
    runSqlQuery(); // auto run on load
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('SQL Results')),
      body: error.isNotEmpty
          ? Center(child: Text('Error: $error'))
          : ListView.builder(
        itemCount: results.length,
        itemBuilder: (context, index) {
          final item = results[index];
          return ListTile(
            title: Text(item['name'] ?? 'No name'),
            subtitle: Text('ID: ${item['id']}'),
          );
        },
      ),
    );
  }
}
