import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class TodaysBookingScreen extends StatefulWidget {
  const TodaysBookingScreen({super.key});

  @override
  State<TodaysBookingScreen> createState() => _TodaysBookingScreenState();
}

class _TodaysBookingScreenState extends State<TodaysBookingScreen> {
  final user = FirebaseAuth.instance.currentUser;
  List<String> _turfIds = [];
  bool _isLoading = true;

  final Color backgroundColor = const Color(0xFF121212);
  final Color cardColor = const Color(0xFF1E1E1E);
  final Color accentColor = const Color(0xFF00E676);

  @override
  void initState() {
    super.initState();
    _getOwnerTurfIds();
  }

  Future<void> _getOwnerTurfIds() async {
    if (user != null) {
      try {
        final turfSnapshot = await FirebaseFirestore.instance
            .collection('turfs')
            .where('owner_id', isEqualTo: user!.uid)
            .get();
        if (mounted) {
          setState(() {
            _turfIds = turfSnapshot.docs.map((doc) => doc.id).toList();
            _isLoading = false;
          });
        }
      } catch (e) {
        // Handle potential errors, e.g., permissions
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    } else {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Stream<QuerySnapshot> _getTodaysBookings() {
    if (_turfIds.isEmpty || user == null) {
      return const Stream.empty();
    }

    // Correctly handle timezones by converting local time to UTC
    DateTime now = DateTime.now();
    DateTime localStartOfDay = DateTime(now.year, now.month, now.day);
    DateTime localEndOfDay = localStartOfDay.add(const Duration(days: 1));

    // Convert to UTC for Firestore query
    Timestamp startOfDayUTC = Timestamp.fromDate(localStartOfDay.toUtc());
    Timestamp endOfDayUTC = Timestamp.fromDate(localEndOfDay.toUtc());

    return FirebaseFirestore.instance
        .collection('bookings')
        .where('turfId', whereIn: _turfIds)
        .where('bookingDate', isGreaterThanOrEqualTo: startOfDayUTC)
        .where('bookingDate', isLessThan: endOfDayUTC)
        .where('status', isEqualTo: 'confirmed')
        .snapshots();
  }

  Future<Map<String, dynamic>> _getTurfDetails(String turfId) async {
    final turfDoc =
        await FirebaseFirestore.instance.collection('turfs').doc(turfId).get();
    return turfDoc.data() ?? {};
  }

  Future<Map<String, dynamic>> _getUserDetails(String userId) async {
    final userDoc =
        await FirebaseFirestore.instance.collection('users').doc(userId).get();
    return userDoc.data() ?? {};
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: const Text("Today's Bookings",
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        backgroundColor: backgroundColor,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: accentColor))
          : StreamBuilder<QuerySnapshot>(
              stream: _getTodaysBookings(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return Center(child: CircularProgressIndicator(color: accentColor));
                }
                if (snapshot.hasError) {
                  // Provide a more helpful error message for the index issue
                  if (snapshot.error.toString().contains('firestore/failed-precondition')){
                     return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(16.0),
                        child: Text(
                          'This query requires a Firestore index. Please create it in your Firebase console using the link from the debug logs.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.amber, fontSize: 16)
                        ),
                      ));
                  }
                  return Center(
                      child: Text('Error: ${snapshot.error}',
                          style: const TextStyle(color: Colors.redAccent)));
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(
                      child: Text("No confirmed bookings for today.",
                          style: TextStyle(color: Colors.white70, fontSize: 16)));
                }

                final bookings = snapshot.data!.docs;

                return ListView.builder(
                  padding: const EdgeInsets.all(12.0),
                  itemCount: bookings.length,
                  itemBuilder: (context, index) {
                    final booking =
                        bookings[index].data() as Map<String, dynamic>;
                    final turfId = booking['turfId'];
                    final userId = booking['userId'];

                    return FutureBuilder(
                      future: Future.wait([
                        _getTurfDetails(turfId),
                        _getUserDetails(userId),
                      ]),
                      builder: (context,
                          AsyncSnapshot<List<dynamic>> detailsSnapshot) {
                        if (detailsSnapshot.connectionState ==
                            ConnectionState.waiting) {
                          return _buildBookingCardPlaceholder();
                        }

                        if (detailsSnapshot.hasError || !detailsSnapshot.hasData) {
                          return _buildBookingCardError();
                        }

                        final turfDetails =
                            detailsSnapshot.data![0] as Map<String, dynamic>? ??
                                {};
                        final userDetails =
                            detailsSnapshot.data![1] as Map<String, dynamic>? ??
                                {};

                        return _buildBookingCard(turfDetails, userDetails);
                      },
                    );
                  },
                );
              },
            ),
    );
  }

  Widget _buildBookingCard(Map<String, dynamic> turfDetails, Map<String, dynamic> userDetails) {
    final turfImage =
        turfDetails['images']?.isNotEmpty == true ? turfDetails['images'][0] : null;
    final playerName = userDetails['name'] ?? 'Unknown Player';
    final turfName = turfDetails['turf_name'] ?? 'Unnamed Turf';

    return Card(
      color: cardColor,
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15.0),
        side: BorderSide(color: Colors.white.withOpacity(0.1)),
      ),
      elevation: 0,
      child: Row(
        children: [
          SizedBox(
            width: 110,
            height: 110,
            child: (turfImage != null)
                ? Image.network(
                    turfImage,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      color: Colors.black.withOpacity(0.5),
                      child: const Center(
                          child: Icon(Icons.broken_image, size: 40, color: Colors.white38)),
                    ),
                  )
                : Container(
                    color: Colors.black.withOpacity(0.5),
                    child: const Center(
                        child: Icon(Icons.image_not_supported, size: 40, color: Colors.white38)),
                  ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(14.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    turfName,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 17.0,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8.0),
                  Text(
                    'Booked by: $playerName',
                    style: TextStyle(
                      fontSize: 14.0,
                      color: Colors.white.withOpacity(0.7),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBookingCardPlaceholder() {
    return Card(
      color: cardColor,
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15.0),
        side: BorderSide(color: Colors.white.withOpacity(0.1)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Center(child: CircularProgressIndicator(color: accentColor)),
      ),
    );
  }

  Widget _buildBookingCardError() {
    return Card(
      color: cardColor,
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15.0),
        side: BorderSide(color: Colors.red.withOpacity(0.5)),
      ),
      child: const Padding(
        padding: EdgeInsets.all(16.0),
        child: Center(
          child: Text(
            'Error loading booking details.',
            style: TextStyle(color: Colors.redAccent),
          ),
        ),
      ),
    );
  }
}
