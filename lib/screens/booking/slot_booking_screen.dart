import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'confirm_booking_screen.dart';

// --- INTERNAL MODEL ---
class TurfSlot {
  String time;
  bool isAvailable;
  int price;
  Map<String, dynamic>? bookingData;

  TurfSlot({
    required this.time,
    required this.isAvailable,
    required this.price,
    this.bookingData,
  });
}

class SlotBookingScreen extends StatefulWidget {
  final String turfId;
  final String turfName;
  final String turfImage;

  const SlotBookingScreen({
    super.key,
    required this.turfId,
    required this.turfName,
    required this.turfImage,
  });

  @override
  State<SlotBookingScreen> createState() => _SlotBookingScreenState();
}

class _SlotBookingScreenState extends State<SlotBookingScreen> {
  // --- THEME COLORS ---
  final Color backgroundColor = const Color(0xFF121212);
  final Color cardColor = const Color(0xFF1E1E1E);
  final Color accentColor = const Color(0xFF00E676);
  final Color bookedColor = const Color(0x80EF5350);
  final Color ownerBookedColor = const Color(0x80FFCA28);
  final Color weekendColor = const Color(0xFFFF9800);
  final Color calendarSelectedColor = const Color(0xFF4CAF50);

  // --- STATE ---
  List<TurfSlot> allSlots = [];
  List<DateTime> dateList = [];
  DateTime _selectedDate = DateTime.now();
  List<String> selectedSlots = [];
  bool loading = true;

  // --- TURF DATA ---
  int priceMorning = 0;
  int priceAfternoon = 0;
  int priceEvening = 0;
  int priceNight = 0;
  String openTimeStr = "06:00";
  String closeTimeStr = "23:00";
  String turfAddress = "Loading address...";

  @override
  void initState() {
    super.initState();
    _generateDates();
    _fetchTurfData();
  }

  void _generateDates() {
    final now = DateTime.now();
    dateList = List.generate(14, (index) => now.add(Duration(days: index)));
  }

  Future<void> _fetchTurfData() async {
    try {
      DocumentSnapshot doc = await FirebaseFirestore.instance
          .collection('turfs')
          .doc(widget.turfId)
          .get();

      if (doc.exists && mounted) {
        Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
        setState(() {
          priceMorning = int.tryParse(data['price_morning'].toString()) ?? 0;
          priceAfternoon = int.tryParse(data['price_afternoon'].toString()) ?? 0;
          priceEvening = int.tryParse(data['price_evening'].toString()) ?? 0;
          priceNight = int.tryParse(data['price_night'].toString()) ?? 0;
          openTimeStr = data['open_time'] ?? "06:00";
          closeTimeStr = data['close_time'] ?? "23:00";
          turfAddress = data['address'] ?? "Location not available";

          _generateSlots();
        });
        _listenToBookings();
      }
    } catch (e) {
      debugPrint("Error fetching turf data: $e");
      _generateSlots();
    }
  }

  void _generateSlots() {
    allSlots.clear();
    int openHour = int.parse(openTimeStr.split(":")[0]);
    int closeHour = int.parse(closeTimeStr.split(":")[0]);
    if (closeHour <= openHour) closeHour += 24;

    for (int i = openHour; i < closeHour; i++) {
      int currentHour = i % 24;
      TimeOfDay start = TimeOfDay(hour: currentHour, minute: 0);
      int nextHour = (currentHour + 1) % 24;
      TimeOfDay end = TimeOfDay(hour: nextHour, minute: 0);
      String timeString = "${_formatTime(start)} - ${_formatTime(end)}";

      int currentPrice = priceNight;
      if (currentHour >= 6 && currentHour < 12) currentPrice = priceMorning;
      else if (currentHour >= 12 && currentHour < 17) currentPrice = priceAfternoon;
      else if (currentHour >= 17 && currentHour < 22) currentPrice = priceEvening;

      allSlots.add(TurfSlot(
        time: timeString,
        isAvailable: true,
        price: currentPrice,
      ));
    }
    setState(() => loading = false);
  }

  void _listenToBookings() {
    String dateKey = DateFormat('dd/MM/yyyy').format(_selectedDate);

    FirebaseFirestore.instance
        .collection("bookings")
        .where("turf_id", isEqualTo: widget.turfId)
        .where("slot_date", isEqualTo: dateKey)
        .snapshots()
        .listen((snapshot) {

      Map<String, Map<String, dynamic>> bookedMap = {};

      for (var doc in snapshot.docs) {
        final data = doc.data();
        if (data["status"] == "cancelled") continue;

        data['docId'] = doc.id;

        if (data['slots'] != null && data['slots'] is List) {
          List<String> list = List<String>.from(data['slots']);
          for (var t in list) {
            bookedMap[t] = data;
          }
        }
        else if (data['slot'] != null) {
          bookedMap[data['slot'].toString()] = data;
        }
      }

      if (mounted) {
        setState(() {
          for (var slot in allSlots) {
            if (bookedMap.containsKey(slot.time)) {
              slot.isAvailable = false;
              slot.bookingData = bookedMap[slot.time];
            } else {
              slot.isAvailable = true;
              slot.bookingData = null;
            }
          }
          selectedSlots.removeWhere((s) => bookedMap.containsKey(s));
        });
      }
    });
  }

  Future<void> _bookSlots() async {
    if (selectedSlots.isEmpty) return;

    double total = 0;
    for (String slotTime in selectedSlots) {
      var slotObj = allSlots.firstWhere(
            (s) => s.time == slotTime,
        orElse: () => TurfSlot(time: slotTime, isAvailable: false, price: 0),
      );
      total += slotObj.price;
    }

    double effectivePricePerSlot = total / selectedSlots.length;

    final bool? result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ConfirmBookingScreen(
          turfId: widget.turfId,
          turfName: widget.turfName,
          date: _selectedDate,
          selectedSlots: List.from(selectedSlots),
          pricePerSlot: effectivePricePerSlot,
        ),
      ),
    );

    if (result == true && mounted) {
      setState(() {
        selectedSlots.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: const Text("Booking Successful!"), backgroundColor: accentColor),
      );
    }
  }

  // --- DETAILS DIALOG ---
  void _showBookingDetails(TurfSlot slot) {
    if (slot.bookingData == null) return;
    final data = slot.bookingData!;
    bool isOwnerBooking = data['booked_by'] == 'owner';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: cardColor,
        title: const Text("Slot Details", style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _detailRow(Icons.person, data['customer_name'] ?? data['userName'] ?? "Unknown"),
            const SizedBox(height: 10),
            _detailRow(Icons.phone, data['customer_phone'] ?? data['userPhone'] ?? "No Phone"),
            const SizedBox(height: 10),
            _detailRow(Icons.access_time, slot.time),
            const SizedBox(height: 10),
            _detailRow(Icons.attach_money, "₹${data['amount_total'] ?? data['price'] ?? '-'}"),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: isOwnerBooking ? Colors.amber.withOpacity(0.2) : Colors.redAccent.withOpacity(0.2),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: isOwnerBooking ? Colors.amber : Colors.redAccent),
              ),
              child: Text(
                isOwnerBooking ? "Manual Booking" : "Online User Booking",
                style: TextStyle(
                    color: isOwnerBooking ? Colors.amber : Colors.redAccent,
                    fontSize: 12,
                    fontWeight: FontWeight.bold
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Close", style: TextStyle(color: Colors.white70)),
          ),
          if (isOwnerBooking)
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _cancelBooking(data['docId']);
              },
              child: const Text("Cancel Booking", style: TextStyle(color: Colors.redAccent)),
            ),
        ],
      ),
    );
  }

  void _cancelBooking(String? docId) {
    if (docId == null) return;
    FirebaseFirestore.instance.collection('bookings').doc(docId).update({
      'status': 'cancelled'
    }).then((_) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Booking Cancelled"), backgroundColor: Colors.red)
      );
    });
  }

  Widget _detailRow(IconData icon, String text) {
    return Row(children: [
      Icon(icon, color: accentColor, size: 20),
      const SizedBox(width: 10),
      Expanded(child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 14))),
    ]);
  }

  String _formatTime(TimeOfDay time) {
    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final period = time.period == DayPeriod.am ? "AM" : "PM";
    String minute = time.minute.toString().padLeft(2, '0');
    return "$hour:$minute $period";
  }

  Map<String, List<TurfSlot>> _categorizeSlots(List<TurfSlot> slots) {
    List<TurfSlot> morning = [], afternoon = [], evening = [], night = [];
    for (var slot in slots) {
      try {
        String startTime = slot.time.split(" - ")[0];
        bool isPm = startTime.contains("PM");
        int hour = int.parse(startTime.split(":")[0]);
        if (isPm && hour != 12) hour += 12;
        if (!isPm && hour == 12) hour = 0;

        if (hour >= 6 && hour < 12) morning.add(slot);
        else if (hour >= 12 && hour < 17) afternoon.add(slot);
        else if (hour >= 17 && hour < 22) evening.add(slot);
        else night.add(slot);
      } catch (e) { evening.add(slot); }
    }
    return {"Morning": morning, "Afternoon": afternoon, "Evening": evening, "Night": night};
  }

  @override
  Widget build(BuildContext context) {
    final categorized = _categorizeSlots(allSlots);
    final totalCost = selectedSlots.fold(0, (sum, time) {
      var slot = allSlots.firstWhere((s) => s.time == time, orElse: () => TurfSlot(time: "", isAvailable: false, price: 0));
      return sum + slot.price;
    });

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: backgroundColor,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(widget.turfName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: loading
          ? Center(child: CircularProgressIndicator(color: accentColor))
          : Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    height: 200,
                    decoration: BoxDecoration(
                      image: DecorationImage(image: NetworkImage(widget.turfImage), fit: BoxFit.cover),
                    ),
                  ),
                  Container(
                    color: cardColor,
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(Icons.location_on, color: accentColor, size: 20),
                        const SizedBox(width: 8),
                        Expanded(child: Text(turfAddress, style: const TextStyle(color: Colors.white70))),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: const Text("Select Date", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                  ),
                  SizedBox(
                    height: 85,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: dateList.length,
                      itemBuilder: (context, index) {
                        final date = dateList[index];
                        final isSelected = DateUtils.isSameDay(date, _selectedDate);
                        final isWeekend = date.weekday == DateTime.saturday || date.weekday == DateTime.sunday;
                        Color bg = isSelected ? calendarSelectedColor : (isWeekend ? weekendColor.withOpacity(0.15) : cardColor);
                        Color textC = isWeekend && !isSelected ? weekendColor : Colors.white;

                        return GestureDetector(
                          onTap: () {
                            setState(() { _selectedDate = date; selectedSlots.clear(); });
                            _listenToBookings();
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: 65,
                            margin: const EdgeInsets.only(right: 12),
                            decoration: BoxDecoration(
                              color: bg,
                              borderRadius: BorderRadius.circular(16),
                              border: isSelected ? null : Border.all(color: Colors.white12),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(DateFormat('EEE').format(date).toUpperCase(), style: TextStyle(fontSize: 12, color: textC.withOpacity(0.7))),
                                const SizedBox(height: 4),
                                Text("${date.day}", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: textC)),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      children: [
                        _buildSectionUI("Morning", categorized["Morning"]!),
                        _buildSectionUI("Afternoon", categorized["Afternoon"]!),
                        _buildSectionUI("Evening", categorized["Evening"]!),
                        _buildSectionUI("Night", categorized["Night"]!),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomSheet: selectedSlots.isNotEmpty ? Container(
        color: backgroundColor,
        padding: const EdgeInsets.all(20),
        child: SafeArea(
          child: ElevatedButton(
            onPressed: _bookSlots,
            style: ElevatedButton.styleFrom(
              backgroundColor: accentColor,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text("Manual Book", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(width: 10),
                Container(width: 1, height: 16, color: Colors.black54),
                const SizedBox(width: 10),
                Text("₹$totalCost", style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))
              ],
            ),
          ),
        ),
      ) : null,
    );
  }

  Widget _buildSectionUI(String title, List<TurfSlot> slots) {
    if (slots.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 15),
          child: Row(
            children: [
              Icon(Icons.access_time, color: Colors.white70, size: 18),
              const SizedBox(width: 8),
              Text(title, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(width: 8),
              Expanded(child: Divider(color: Colors.white.withOpacity(0.1))),
            ],
          ),
        ),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              childAspectRatio: 2.4,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10
          ),
          itemCount: slots.length,
          itemBuilder: (context, index) {
            final slot = slots[index];
            final isSelected = selectedSlots.contains(slot.time);

            // Determine Colors
            bool isOwnerBooked = slot.bookingData?['booked_by'] == 'owner';
            Color bg;
            Color border;
            Color text;

            if (!slot.isAvailable) {
              bg = isOwnerBooked ? ownerBookedColor : bookedColor;
              border = isOwnerBooked ? ownerBookedColor : bookedColor;
              text = Colors.white70;
            } else if (isSelected) {
              bg = accentColor.withOpacity(0.2);
              border = accentColor;
              text = accentColor;
            } else {
              bg = cardColor;
              border = Colors.white12;
              text = Colors.white;
            }

            // ✅ Use the Animated Widget here
            return _SlotItem(
              text: slot.time.split(" - ")[0],
              bg: bg,
              border: border,
              textColor: text,
              isAvailable: slot.isAvailable,
              onTap: () {
                if (!slot.isAvailable) {
                  _showBookingDetails(slot);
                } else {
                  // Standard Selection Logic
                  setState(() {
                    int tappedIndex = allSlots.indexOf(slot);
                    if (selectedSlots.contains(slot.time)) {
                      List<int> currentIndices = selectedSlots.map((t) => allSlots.indexWhere((s) => s.time == t)).toList()..sort();
                      if (tappedIndex == currentIndices.first || tappedIndex == currentIndices.last) {
                        selectedSlots.remove(slot.time);
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Unselect from edges"), duration: Duration(milliseconds: 500)));
                      }
                    } else {
                      if (selectedSlots.isEmpty) {
                        selectedSlots.add(slot.time);
                      } else {
                        List<int> currentIndices = selectedSlots.map((t) => allSlots.indexWhere((s) => s.time == t)).toList()..sort();
                        if (tappedIndex == currentIndices.first - 1 || tappedIndex == currentIndices.last + 1) {
                          selectedSlots.add(slot.time);
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Select consecutive slots"), duration: Duration(milliseconds: 500)));
                        }
                      }
                    }
                  });
                }
              },
            );
          },
        ),
      ],
    );
  }
}

// --- NEW WIDGET: ANIMATED SLOT ITEM ---
class _SlotItem extends StatefulWidget {
  final String text;
  final Color bg;
  final Color border;
  final Color textColor;
  final bool isAvailable;
  final VoidCallback onTap;

  const _SlotItem({
    required this.text,
    required this.bg,
    required this.border,
    required this.textColor,
    required this.isAvailable,
    required this.onTap,
  });

  @override
  State<_SlotItem> createState() => _SlotItemState();
}

class _SlotItemState extends State<_SlotItem> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.92).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTap() async {
    // Only animate depth effect if the slot is BOOKED (unavailable)
    if (!widget.isAvailable) {
      await _controller.forward();
      await _controller.reverse();
    }
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _handleTap, // Use the animated tap handler
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: Container(
          decoration: BoxDecoration(
            color: widget.bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: widget.border),
            boxShadow: !widget.isAvailable
                ? [ BoxShadow(color: widget.bg.withOpacity(0.4), blurRadius: 4, offset: const Offset(0, 2)) ]
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            widget.text,
            style: TextStyle(
              color: widget.textColor,
              fontWeight: FontWeight.bold,
              fontSize: 13,
              decoration: !widget.isAvailable ? TextDecoration.lineThrough : null,
            ),
          ),
        ),
      ),
    );
  }
}