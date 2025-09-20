import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

// IMPORTANT: adjust the import path to where your AuthScreen actually lives.
// If auth_screen.dart is at project root use:
import 'auth_screen.dart';

class UserPage extends StatefulWidget {
  const UserPage({super.key});

  @override
  State<UserPage> createState() => _UserPageState();
}

class _UserPageState extends State<UserPage> {
  final user = FirebaseAuth.instance.currentUser;
  final TextEditingController nameController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();
  XFile? profileImage;
  String profileImageUrl = '';

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  @override
  void dispose() {
    nameController.dispose();
    phoneController.dispose();
    super.dispose();
  }

  void _loadUserData() async {
    if (user != null) {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user!.uid)
          .get();
      if (doc.exists) {
        final data = doc.data()!;
        nameController.text = data['name'] ?? '';
        phoneController.text = data['phone'] ?? '';
        setState(() {
          profileImageUrl = data['profileImage'] ?? '';
        });
      }
    }
  }

  Future<String> _uploadToCloudinary(XFile image) async {
    const cloudName = 'dcjlmdsdn';
    const uploadPreset = 'crookwatch';

    final url = Uri.parse(
      'https://api.cloudinary.com/v1_1/$cloudName/image/upload',
    );

    http.MultipartRequest request = http.MultipartRequest('POST', url)
      ..fields['upload_preset'] = uploadPreset;

    if (kIsWeb) {
      // Web: use bytes
      final bytes = await image.readAsBytes();
      request.files.add(
        http.MultipartFile.fromBytes('file', bytes, filename: image.name),
      );
    } else {
      // Mobile: use File path
      request.files.add(await http.MultipartFile.fromPath('file', image.path));
    }

    final response = await request.send();
    final resString = await response.stream.bytesToString();
    final jsonResp = json.decode(resString);

    if (jsonResp['secure_url'] != null) {
      return jsonResp['secure_url'];
    } else {
      throw Exception(
        'Failed to upload image: ${jsonResp['error'] ?? resString}',
      );
    }
  }

  void _updateProfile() async {
    if (user == null) return;

    try {
      String imageUrl = profileImageUrl;
      if (profileImage != null) {
        imageUrl = await _uploadToCloudinary(profileImage!);
      }

      await FirebaseFirestore.instance.collection('users').doc(user!.uid).set({
        'name': nameController.text.trim(),
        'phone': phoneController.text.trim(),
        'profileImage': imageUrl,
        'email': user!.email ?? '',
      }, SetOptions(merge: true));

      setState(() {
        profileImageUrl = imageUrl;
      });

      Get.snackbar(
        "Success",
        "Profile updated",
        backgroundColor: Colors.green,
        colorText: Colors.white,
      );
    } catch (e) {
      Get.snackbar(
        "Error",
        "Failed to update profile: $e",
        backgroundColor: Colors.redAccent,
        colorText: Colors.white,
      );
    }
  }

  void _pickProfileImage() async {
    final picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);

    if (image != null) {
      setState(() {
        profileImage = image;
      });
    }
  }

  Future<void> _logout() async {
    try {
      await FirebaseAuth.instance.signOut();
      // Navigate to auth/login screen.
      // Option A: navigate directly (recommended if you don't have named routes)
      Get.offAll(() => const AuthScreen());

      // Option B: if you prefer named routes, register '/login' in GetMaterialApp
      // and use:
      // Get.offAllNamed('/login');
    } catch (e) {
      Get.snackbar(
        "Error",
        "Failed to sign out: $e",
        backgroundColor: Colors.redAccent,
        colorText: Colors.white,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Use the saved profileImageUrl or the just-picked profileImage
    ImageProvider? avatarImage;
    if (profileImage != null) {
      avatarImage = FileImage(File(profileImage!.path));
    } else if (profileImageUrl.isNotEmpty) {
      avatarImage = NetworkImage(profileImageUrl);
    }

    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Stack(
              children: [
                CircleAvatar(
                  radius: 60,
                  backgroundImage: avatarImage,
                  child: avatarImage == null
                      ? const Icon(Icons.person, size: 60, color: Colors.white)
                      : null,
                  backgroundColor: Colors.redAccent,
                ),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: InkWell(
                    onTap: _pickProfileImage,
                    child: const CircleAvatar(
                      radius: 20,
                      backgroundColor: Colors.redAccent,
                      child: Icon(Icons.edit, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: "Full Name",
                prefixIcon: Icon(Icons.person),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: phoneController,
              decoration: const InputDecoration(
                labelText: "Phone Number",
                prefixIcon: Icon(Icons.phone),
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 12),
            // show email in a read-only TextField (no controller leak)
            TextField(
              decoration: InputDecoration(
                labelText: "Email",
                prefixIcon: const Icon(Icons.email),
                border: const OutlineInputBorder(),
              ),
              readOnly: true,
              controller: TextEditingController(text: user?.email ?? ''),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _updateProfile,
              icon: const Icon(Icons.save),
              label: const Text("Update Profile"),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                minimumSize: const Size.fromHeight(50),
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _logout,
              icon: const Icon(Icons.logout),
              label: const Text("Logout"),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.grey,
                minimumSize: const Size.fromHeight(50),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
