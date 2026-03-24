
import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_gauges/gauges.dart';

class CollapsibleStockInfo extends StatefulWidget {
  final double currentValue;
  final double limitValue;
  final String title;
  final String currentLabel;
  final String limitLabel;

  const CollapsibleStockInfo({
    super.key,
    required this.currentValue,
    required this.limitValue,
    required this.title,
    required this.currentLabel,
    required this.limitLabel,
  });

  @override
  _CollapsibleStockInfoState createState() => _CollapsibleStockInfoState();
}

class _CollapsibleStockInfoState extends State<CollapsibleStockInfo> {
  bool isExpanded = false;

  double get percentage {
    final current = widget.currentValue;
    final limit = widget.limitValue == 0 ? 1 : widget.limitValue;
    return (current / limit * 100).clamp(0, 100);
  }

  // Color get progressColor {
  //   if (percentage < 50) return Colors.green;
  //   if (percentage < 80) return Colors.orange;
  //   return Colors.red;
  // }

  Color get progressColor {
    if (percentage < 50) return const Color(0xFF9FCF8F);    // Muted green
    if (percentage < 80) return const Color(0xFFF4C3A1);    // Soft orange/pink
    return const Color(0xFFA36995);                         // Odoo dark pink (alert)
  }


  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      child: Column(
        children: [
          ListTile(
            title: Text(
              widget.title,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  "${percentage.toStringAsFixed(1)}%",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: progressColor,
                  ),
                ),
                IconButton(
                  icon: Icon(isExpanded ? Icons.expand_less : Icons.expand_more),
                  onPressed: () {
                    setState(() {
                      isExpanded = !isExpanded;
                    });
                  },
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: LinearProgressIndicator(
              value: percentage / 100,
              minHeight: 10,
              backgroundColor: Colors.grey[300],
              valueColor: AlwaysStoppedAnimation<Color>(progressColor),
            ),
          ),
          if (isExpanded) ...[
            const SizedBox(height: 16),
            SizedBox(
              height: 150,
              child: SfRadialGauge(
                axes: <RadialAxis>[
                  RadialAxis(
                    minimum: 0,
                    maximum: 100,
                    radiusFactor: 0.9,




                    ranges:


                    <GaugeRange>[
                      GaugeRange(startValue: 0, endValue: 50, color: Color(0xFF9FCF8F)),    // Muted green
                      GaugeRange(startValue: 50, endValue: 80, color: Color(0xFFF4C3A1)),  // Soft orange/pink
                      GaugeRange(startValue: 80, endValue: 100, color: Color(0xFFA36995)), // Odoo magenta
                    ]

    // <GaugeRange>[
    // GaugeRange(startValue: 0, endValue: 50, color: Colors.green),
    // GaugeRange(startValue: 50, endValue: 80, color: Colors.orange),
    // GaugeRange(startValue: 80, endValue: 100, color: Colors.red),
    // ]


                    ,
                    pointers: <GaugePointer>[
                      NeedlePointer(
                        value: percentage,
                        needleColor: progressColor,
                        knobStyle: KnobStyle(color: progressColor),
                      )
                    ],
                    annotations: <GaugeAnnotation>[
                      GaugeAnnotation(
                        widget: Text(
                          '${percentage.toStringAsFixed(1)}%',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        angle: 90,
                        positionFactor: 0.5,
                      )
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "${widget.currentLabel}: ${formatNumber(widget.currentValue)}",
                    style: const TextStyle(fontSize: 16),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "${widget.limitLabel}: ${(widget.limitValue)}",
                    style: const TextStyle(fontSize: 16),
                  ),

                ],
              ),
            ),
          ],
        ],
      ),
    );
  }


  String formatNumber(double value) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(value % 1000000 == 0 ? 0 : 1)}M';
    } else if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(value % 1000 == 0 ? 0 : 1)}K';
    } else {
      return value.toStringAsFixed(0);
    }
  }

}
