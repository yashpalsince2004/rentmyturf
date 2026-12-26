import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:rentmyturf/screens/profile/profile_screen.dart';
import '../../widgets/floating_nav_bar.dart';
import '../booking/slot_booking_screen.dart'; // Ensure path is correct
import '../turf/turf_schedule_screen.dart';

class OwnerDashboard extends StatefulWidget {
  const OwnerDashboard({super.key});

  @override
  State<OwnerDashboard> createState() => _OwnerDashboardState();
}

class _OwnerDashboardState extends State<OwnerDashboard> {
  final user = FirebaseAuth.instance.currentUser;
  int _selectedIndex = 0;

  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _pages = [
      _buildHomeContent(),
      const TurfScheduleScreen(),
      const Center(child: Text("Favorites Page", style: TextStyle(color: Colors.white))),
      const ProfileScreen(),
    ];
  }

  String get firstName {
    if (user?.displayName == null || user!.displayName!.isEmpty) {
      return user?.phoneNumber ?? "Owner";
    }
    return user!.displayName!.split(" ").first;
  }

  final Color backgroundColor = const Color(0xFF121212);
  final Color cardColor = const Color(0xFF1E1E1E);
  final Color accentColor = const Color(0xFF00E676);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      body: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: IndexedStack(
              index: _selectedIndex,
              children: _pages,
            ),
          ),
          FloatingNavBar(
            selectedIndex: _selectedIndex,
            onItemSelected: (i) => setState(() => _selectedIndex = i),
          ),
        ],
      ),
    );
  }

  // ==========================================
  //      HOME CONTENT
  // ==========================================
  Widget _buildHomeContent() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Welcome Back,", style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 16, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 4),
                  Text(firstName, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 0.5)),
                ],
              ),
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: accentColor, width: 2)),
                child: const CircleAvatar(radius: 22, backgroundColor: Colors.grey, child: Icon(Icons.person, color: Colors.white)),
              )
            ],
          ),

          const SizedBox(height: 30),

          // Stats
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => Navigator.pushNamed(context, '/todaysBookings'),
                  child: _statCard(
                      title: "Today's Bookings",
                      value: "0",
                      icon: Icons.confirmation_number_outlined,
                      color: Colors.blueAccent,
                      bgColor: cardColor),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                  child: _statCard(
                      title: "Total Earnings",
                      value: "₹ 0",
                      icon: Icons.attach_money_rounded,
                      color: accentColor,
                      bgColor: cardColor)),
            ],
          ),

          const SizedBox(height: 40),

          // Turf List Stream
          StreamBuilder<QuerySnapshot>(
            // ⭐ FIXED: Changed 'ownerId' to 'owner_id' to match your DB screenshot
            stream: FirebaseFirestore.instance
                .collection('turfs')
                .where('owner_id', isEqualTo: user?.uid)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator(color: Colors.greenAccent));

              // Debugging: If no data, check console (optional)
              if (snapshot.hasError) return Center(child: Text("Error: \${snapshot.error}", style: TextStyle(color: Colors.white)));

              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) return _buildEmptyState(accentColor);

              var docs = snapshot.data!.docs;

              return Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Your Turfs", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)),
                      GestureDetector(
                        onTap: () => Navigator.pushNamed(context, "/addTurf"),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(color: cardColor, shape: BoxShape.circle, border: Border.all(color: Colors.white12)),
                          child: Icon(Icons.add, color: accentColor, size: 24),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  ...docs.map((doc) {
                    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
                    // Pass doc.id as the turfId
                    return _buildTurfCard(data, cardColor, accentColor, context, doc.id);
                  }).toList(),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  // ---------- WIDGETS ----------

  Widget _buildEmptyState(Color accentColor) {
    return Center(
      child: Column(
        children: [
          const SizedBox(height: 20),
          Icon(Icons.sports_soccer_rounded, size: 80, color: Colors.white.withOpacity(0.2)),
          const SizedBox(height: 20),
          const Text("No Turf Added Yet", style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 30),
          SizedBox(
            width: double.infinity,
            height: 55,
            child: ElevatedButton(
              onPressed: () => Navigator.pushNamed(context, "/addTurf"),
              style: ElevatedButton.styleFrom(backgroundColor: accentColor, foregroundColor: Colors.black, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
              child: const Text("Add Your Turf Now", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statCard({required String title, required String value, required IconData icon, required Color color, required Color bgColor}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white.withOpacity(0.05))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 16),
          Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
          const SizedBox(height: 4),
          Text(title, style: TextStyle(fontSize: 13, color: Colors.white.withOpacity(0.5))),
        ],
      ),
    );
  }

  Widget _buildTurfCard(Map<String, dynamic> data, Color cardColor, Color accentColor, BuildContext context, String turfId) {
    // ⭐ Matches your DB field "turf_name"
    String name = data['turf_name'] ?? data['name'] ?? "Unnamed Turf";
    String address = data['address'] ?? data['location'] ?? "No address provided";

    String? imageUrl;
    if (data['images'] != null && (data['images'] is List) && (data['images'] as List).isNotEmpty) {
      imageUrl = (data['images'] as List).first;
    } else if (data['image'] is String) {
      imageUrl = data['image'];
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 10, offset: const Offset(0, 5))],
      ),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: Container(
              height: 150,
              width: double.infinity,
              color: Colors.grey[900],
              child: (imageUrl != null && imageUrl.isNotEmpty)
                  ? Image.network(imageUrl, fit: BoxFit.cover, errorBuilder: (ctx, err, stack) => const Center(child: Icon(Icons.broken_image, color: Colors.white24)))
                  : const Center(child: Icon(Icons.image, color: Colors.white24, size: 50)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                const SizedBox(height: 4),
                Text(address, style: TextStyle(fontSize: 13, color: Colors.white.withOpacity(0.5)), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 16),

                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => SlotBookingScreen(
                            turfId: turfId,
                            turfName: name,
                            turfImage: imageUrl ?? "",
                          ),
                        ),
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: accentColor,
                      side: BorderSide(color: accentColor.withOpacity(0.5)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text("Book Slot"),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}