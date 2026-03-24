import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_gauges/gauges.dart';

class CashLimitGauge extends StatelessWidget {
  final double maxLimit;
  final double currentValue;

  const CashLimitGauge({
    super.key,
    required this.maxLimit,
    required this.currentValue,
  });

  // Helper method to format numbers
  String formatNumber(double value) {
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(value % 1000 == 0 ? 0 : 1)}K';
    } else {
      return value.toStringAsFixed(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (maxLimit <= currentValue) return const SizedBox.shrink();

    return SizedBox(
      height: 200, // Prevent overflow
      child: SfRadialGauge(
        axes: <RadialAxis>[
          RadialAxis(
            minimum: 0,
            maximum: maxLimit,
            ranges: <GaugeRange>[
              GaugeRange(
                startValue: 0,
                endValue: maxLimit,
                color: Colors.grey.shade300,
              ),
              GaugeRange(
                startValue: 0,
                endValue: currentValue,
                color: Colors.green,
              ),
            ],
            pointers: <GaugePointer>[
              NeedlePointer(value: currentValue),
            ],
            annotations: <GaugeAnnotation>[
              GaugeAnnotation(
                widget: Text(
                  '${formatNumber(currentValue)} / ${formatNumber(maxLimit)}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                angle: 90,
                positionFactor: 0.75,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
