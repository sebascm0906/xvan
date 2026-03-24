import 'package:flutter/material.dart';
import 'package:xvanFieldOpt/Constants.dart';

class BusinessTripScreen extends StatefulWidget {
  const BusinessTripScreen({super.key});

  @override
  _BusinessTripScreenState createState() => _BusinessTripScreenState();
}

class _BusinessTripScreenState extends State<BusinessTripScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _departureCityController = TextEditingController();
  final TextEditingController _destinationCityController = TextEditingController();
  final TextEditingController _departureDateController = TextEditingController();
  final TextEditingController _returnDateController = TextEditingController();
  final TextEditingController _numDaysController = TextEditingController();
  final TextEditingController _numNightsController = TextEditingController();
  final TextEditingController _costCenterController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();

  String? _tripType = "طائرة";
  bool _preApprovalRequired = false;
  final bool _isLoading = false;

  final List<String> _tripTypes = ["طائرة", "سيارة", "قطار", "أخرى"];

  Future<void> _selectDate(TextEditingController controller) async {
    DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (pickedDate != null) {
      setState(() {
        controller.text = "${pickedDate.day}/${pickedDate.month}/${pickedDate.year}";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("رحلة عمل"),
        backgroundColor: AppGlobals.primaryColor,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: OrientationBuilder(
          builder: (context, orientation) {
            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildDropdown(),
                  const SizedBox(height: 16),
                  _buildTextField("يغادر من", _departureCityController),
                  const SizedBox(height: 16),
                  _buildTextField("الذهاب الى", _destinationCityController),
                  const SizedBox(height: 16),
                  _buildDatePickers(),
                  const SizedBox(height: 16),
                  _buildNumberFields(),
                  const SizedBox(height: 16),
                  _buildTextField("مركز التكلفة", _costCenterController),
                  const SizedBox(height: 16),
                  _buildCheckbox(),
                  const SizedBox(height: 16),
                  _buildDescriptionField(),
                  const SizedBox(height: 32),
                  _isLoading ? const Center(child: CircularProgressIndicator()) : _buildSubmitButton(),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildDropdown() {
    return DropdownButtonFormField<String>(
      value: _tripType,
      onChanged: (value) => setState(() => _tripType = value),
      items: _tripTypes.map((type) {
        return DropdownMenuItem<String>(
          value: type,
          child: Text(type),
        );
      }).toList(),
      decoration: const InputDecoration(
        labelText: "نوع الرحلة",
        border: OutlineInputBorder(),
        filled: true,
        fillColor: Colors.white,
      ),
    );
  }

  Widget _buildTextField(String label, TextEditingController controller) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        filled: true,
        fillColor: Colors.white,
      ),
    );
  }

  Widget _buildDatePickers() {
    return Row(
      children: [
        Expanded(child: _buildDateField("تاريخ المغادرة", _departureDateController)),
        const SizedBox(width: 16),
        Expanded(child: _buildDateField("تاريخ العودة", _returnDateController)),
      ],
    );
  }

  Widget _buildDateField(String label, TextEditingController controller) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        filled: true,
        fillColor: Colors.white,
      ),
      readOnly: true,
      onTap: () => _selectDate(controller),
    );
  }

  Widget _buildNumberFields() {
    return Row(
      children: [
        Expanded(child: _buildTextField("عدد الأيام", _numDaysController)),
        const SizedBox(width: 16),
        Expanded(child: _buildTextField("عدد الليالي", _numNightsController)),
      ],
    );
  }

  Widget _buildCheckbox() {
    return CheckboxListTile(
      title: const Text("مطلوب موافقة مسبقة"),
      value: _preApprovalRequired,
      onChanged: (value) => setState(() => _preApprovalRequired = value ?? false),
    );
  }

  Widget _buildDescriptionField() {
    return TextFormField(
      controller: _descriptionController,
      decoration: const InputDecoration(
        labelText: "وصف الرحلة",
        border: OutlineInputBorder(),
        filled: true,
        fillColor: Colors.white,
      ),
      maxLines: 3,
    );
  }

  Widget _buildSubmitButton() {
    return Center(
      child: ElevatedButton(
        onPressed: () {},
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.green,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: const Text("إرسال الطلب"),
      ),
    );
  }
}
