import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'danger_map.dart';
import 'reports.dart';
import 'userpage.dart';
import 'help.dart'; // ✅ Import new HelpPage

// --- Controllers ---
class DashboardController extends GetxController {
  var selectedIndex = 0.obs;

  void changeTab(int index) {
    selectedIndex.value = index;
    Get.back(); // closes the drawer after selection
  }
}

// --- Pages for each tab ---
class DangerMapPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return DangerMap();
  }
}

class CrookReportsPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return const ReportsPage();
  }
}

class UserAccountPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return const UserPage();
  }
}

class VictimInNeedPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return const HelpPage(); // ✅ Points to our new page
  }
}

// --- Dashboard Screen ---
class DashboardScreen extends StatelessWidget {
  final DashboardController controller = Get.put(DashboardController());

  final List<Widget> pages = [
    DangerMapPage(),
    CrookReportsPage(),
    VictimInNeedPage(), // ✅ Add new tab here
    UserAccountPage(),
  ];

  final List<String> titles = [
    "Danger Map",
    "Crook Reports",
    "Victim in Need", // ✅ Tab title
    "User Account",
  ];

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      return Scaffold(
        appBar: AppBar(
          title: Text(titles[controller.selectedIndex.value]),
          backgroundColor: Colors.redAccent,
        ),
        drawer: Drawer(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              DrawerHeader(
                decoration: const BoxDecoration(color: Colors.redAccent),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text(
                      "CrookWatch",
                      style: TextStyle(
                        fontSize: 24,
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      "Stay Safe. Stay Connected.",
                      style: TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
              ListTile(
                leading: const Icon(Icons.map),
                title: const Text("Danger Map"),
                onTap: () => controller.changeTab(0),
              ),
              ListTile(
                leading: const Icon(Icons.report),
                title: const Text("Crook Reports"),
                onTap: () => controller.changeTab(1),
              ),
              ListTile(
                leading: const Icon(Icons.sos),
                title: const Text("Victim in Need"), // ✅ New Drawer Option
                onTap: () => controller.changeTab(2),
              ),
              ListTile(
                leading: const Icon(Icons.person),
                title: const Text("User Account"),
                onTap: () => controller.changeTab(3),
              ),
            ],
          ),
        ),
        body: pages[controller.selectedIndex.value],
      );
    });
  }
}
