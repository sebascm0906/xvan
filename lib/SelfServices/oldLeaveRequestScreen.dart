// import 'package:flutter/material.dart';
// import 'dart:io';
// import 'package:file_picker/file_picker.dart';
// import 'package:xvanFieldOpt/Constants.dart';
//
// class LeaveRequestScreen extends StatefulWidget {
//   const LeaveRequestScreen({super.key});
//
//   @override
//   _LeaveRequestScreenState createState() => _LeaveRequestScreenState();
// }
//
// class _LeaveRequestScreenState extends State<LeaveRequestScreen> {
//   final _formKey = GlobalKey<FormState>();
//   final TextEditingController _descriptionController = TextEditingController();
//   DateTime? _startDate;
//   DateTime? _endDate;
//   bool _visaRequired = false;
//   File? _selectedFile;
//   final bool _isLoading = false;
//   final List<String> _timeOffTypes = ["Sick Leave", "Annual Leave", "Other"];
//   String? _timeOffType;
//
//   Future<void> _selectFile() async {
//     FilePickerResult? result = await FilePicker.platform.pickFiles();
//     if (result != null) {
//       setState(() {
//         _selectedFile = File(result.files.single.path!);
//       });
//     }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       appBar: AppBar(
//         title: const Text("Leave Request"),
//         backgroundColor: AppGlobals.primaryColor,
//         foregroundColor: Colors.white,
//       ),
//       body: Padding(
//         padding: const EdgeInsets.all(16.0),
//         child: OrientationBuilder(
//           builder: (context, orientation) {
//             return SingleChildScrollView(
//               child: Column(
//                 children: [
//                   _buildDropdown(),
//                   const SizedBox(height: 16),
//                   _buildDatePickers(),
//                   const SizedBox(height: 16),
//                   _buildDescriptionField(),
//                   const SizedBox(height: 16),
//                   _buildVisaCheckbox(),
//                   const SizedBox(height: 16),
//                   _buildFilePicker(),
//                   const SizedBox(height: 32),
//                   _isLoading
//                       ? const CircularProgressIndicator()
//                       : _buildSubmitButton(),
//                 ],
//               ),
//             );
//           },
//         ),
//       ),
//     );
//   }
//
//   Widget _buildDropdown() {
//     return DropdownButtonFormField<String>(
//       value: _timeOffType,
//       onChanged: (value) => setState(() => _timeOffType = value),
//       items: _timeOffTypes.map((type) {
//         return DropdownMenuItem<String>(
//           value: type,
//           child: Text(type),
//         );
//       }).toList(),
//       decoration: const InputDecoration(
//         labelText: "Time Off Type",
//         border: OutlineInputBorder(),
//         filled: true,
//         fillColor: Colors.white,
//       ),
//     );
//   }
//
//   Widget _buildDatePickers() {
//     return Row(
//       children: [
//         Expanded(child: _buildDateField("Start Date", _startDate, (date) => setState(() => _startDate = date))),
//         const SizedBox(width: 16),
//         Expanded(child: _buildDateField("End Date", _endDate, (date) => setState(() => _endDate = date))),
//       ],
//     );
//   }
//
//   Widget _buildDateField(String label, DateTime? date, Function(DateTime) onDateSelected) {
//     return TextFormField(
//       decoration: InputDecoration(
//         labelText: label,
//         border: const OutlineInputBorder(),
//         filled: true,
//         fillColor: Colors.white,
//       ),
//       readOnly: true,
//       onTap: () async {
//         DateTime? picked = await showDatePicker(
//           context: context,
//           initialDate: DateTime.now(),
//           firstDate: DateTime(2000),
//           lastDate: DateTime(2100),
//         );
//         if (picked != null) onDateSelected(picked);
//       },
//       controller: TextEditingController(
//         text: date != null ? "${date.toLocal().day}/${date.toLocal().month}/${date.toLocal().year}" : "",
//       ),
//     );
//   }
//
//   Widget _buildDescriptionField() {
//     return TextFormField(
//       controller: _descriptionController,
//       decoration: const InputDecoration(
//         labelText: "Description",
//         border: OutlineInputBorder(),
//         filled: true,
//         fillColor: Colors.white,
//       ),
//       maxLines: 3,
//     );
//   }
//
//   Widget _buildVisaCheckbox() {
//     return CheckboxListTile(
//       title: const Text("Visa Required"),
//       value: _visaRequired,
//       onChanged: (value) => setState(() => _visaRequired = value ?? false),
//     );
//   }
//
//   Widget _buildFilePicker() {
//     return Row(
//       children: [
//         ElevatedButton(
//           onPressed: _selectFile,
//           style: ElevatedButton.styleFrom(
//             backgroundColor: AppGlobals.primaryColor,
//             foregroundColor: Colors.white,
//           ),
//           child: const Text("Attach File"),
//         ),
//         const SizedBox(width: 16),
//         if (_selectedFile != null)
//           Expanded(child: Text(_selectedFile!.path.split('/').last, overflow: TextOverflow.ellipsis)),
//       ],
//     );
//   }
//
//   Widget _buildSubmitButton() {
//     return ElevatedButton(
//       onPressed: () {},
//       style: ElevatedButton.styleFrom(
//         backgroundColor: Colors.green,
//         foregroundColor: Colors.white,
//         shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
//       ),
//       child: const Text("Submit Request"),
//     );
//   }
// }
