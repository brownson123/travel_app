import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'booking_provider.dart';

class MyTripsScreen extends StatelessWidget {
  const MyTripsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final bookings = context.watch<BookingProvider>().bookings;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Your Itinerary", style: TextStyle(color: Colors.black)),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: bookings.isEmpty
          ? const Center(child: Text("No trips booked yet"))
          : ListView.separated(
              itemCount: bookings.length,
              separatorBuilder: (_, _) => const Divider(),
              itemBuilder: (context, index) {
                final booking = bookings[index];
                return Dismissible(
                  key: Key(booking.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    color: Colors.red,
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    child: const Icon(Icons.delete, color: Colors.white),
                  ),
                  onDismissed: (direction) {
                    context.read<BookingProvider>().cancelBooking(booking.id);
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Trip cancelled")));
                  },
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    title: Text(booking.trip.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text("Booked on ${DateFormat('MMM dd').format(booking.bookingDate)}"),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: Colors.green.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(4)),
                      child: Text(booking.status, style: TextStyle(color: Colors.green[800], fontSize: 12, fontWeight: FontWeight.bold)),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

