

import 'package:flutter/material.dart';
import 'package:xvanFieldOpt/CompanyNearstBranches/BranchDetailsScreen.dart';
import 'package:xvanFieldOpt/CompanyNearstBranches/Providers/BranchProvider.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/widgets/CustomAppBar.dart';
import 'package:provider/provider.dart'; // Import the provider package

class BranchListScreen extends StatefulWidget {
  const BranchListScreen({super.key});

  @override
  _BranchListScreenState createState() => _BranchListScreenState();
}

class _BranchListScreenState extends State<BranchListScreen> {
  @override
  void initState() {
    super.initState();

    // Fetch the branches from the provider when the screen is initialized
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<BranchProvider>(context, listen: false).fetchBranches(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    // Access the provider
    final branchProvider = Provider.of<BranchProvider>(context);

    return Scaffold(
      appBar: buildAppBar(true , addtionalText :'Nearest Branches'),

      // appBar: AppBar(
      //   title: Text('Nearest Branches'),
      // ),
      body: branchProvider.isLoading
          ? const Center(child: CircularProgressIndicator()) // Show a loader when data is loading
          : Column(
        children: [
          Expanded(
            child: ListView.builder(
              itemCount: branchProvider.branches.length,
              itemBuilder: (context, index) {
                final branch = branchProvider.branches[index];
                return Padding(
                  padding: const EdgeInsets.only(top: 8.0),
                  child: ExpansionTile(
                    leading: branch.photoUrl != null && branch.photoUrl!.isNotEmpty
                        ? Image.network(branch.photoUrl!, width: 50, height: 50, fit: BoxFit.cover)
                        : const Icon(Icons.location_city, size: 50),
                    title: Text(branch.name),
                    subtitle: Text(
                        'Services: ${branch.services?.isNotEmpty == true ? branch.services!.join(', ') : 'N/A'}'),
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Working hours: ${branch.workingHours ?? 'N/A'}'),
                            const SizedBox(height: 10),
                            if (branch.extraServices != null && branch.extraServices!.isNotEmpty)
                              Text('Extra services: ${branch.extraServices!.join(', ')}'),
                            const SizedBox(height: 10),
                            ElevatedButton(
                              style: Constants.os_ButtonStyle,

                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => BranchDetailsScreen(branch: branch),
                                  ),
                                );
                              },
                              child: const Text('View More Details'),
                            ),
                          ],
                        ),
                      )
                    ],
                  ),
                );
              },
            ),
          ),
          if (branchProvider.isLoading) const CircularProgressIndicator(), // Show a loader if more data is being loaded
        ],
      ),
    );
  }
}


