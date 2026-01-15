import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'booking_provider.dart';
import 'models.dart';

class DetailsScreen extends StatelessWidget {
  final Trip trip;
  const DetailsScreen({super.key, required this.trip});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverAppBar(
                  expandedHeight: 300,
                  pinned: true,
                  flexibleSpace: FlexibleSpaceBar(
                    background: Image.network(trip.imageUrl, fit: BoxFit.cover),
                  ),
                  leading: IconButton(
                    icon: const CircleAvatar(backgroundColor: Colors.white, child: Icon(Icons.arrow_back, color: Colors.black)),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Container(
                    transform: Matrix4.translationValues(0, -20, 0), // Negative margin effect
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                    ),
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(trip.title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Color(0xFF00355F))),
                        const SizedBox(height: 8),
                        Text(trip.destination, style: const TextStyle(color: Colors.grey, fontSize: 16)),
                        const Divider(height: 30),
                        const Text("About this trip", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 10),
                        Text(
                          "Experience the adventure of a lifetime. This package includes ${trip.duration} and nights luxury accommodation, guided tours, and breakfast every morning.",
                          style: const TextStyle(color: Colors.black87, height: 1.4),
                        ),
                        // Add more UI chips/details here as needed
                      ],
                    ),
                  ),
                )
              ],
            ),
          ),
          
          // BOTTOM BAR
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10, offset: const Offset(0, -5))],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text("Total Price", style: TextStyle(color: Colors.grey, fontSize: 12)),
                    Text(NumberFormat.simpleCurrency().format(trip.price), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF00355F))),
                  ],
                ),
                ElevatedButton(
                  onPressed: () {
                    // BOOKING LOGIC
                    context.read<BookingProvider>().addBooking(trip, 'user123');
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Booked ${trip.title}!")));
                    Navigator.pop(context); // Go back home
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD91E18),
                    padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
                  ),
                  child: const Text("Book Now", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                )
              ],
            ),
          )
        ],
      ),
    );
  }
}