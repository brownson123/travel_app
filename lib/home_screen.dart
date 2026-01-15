import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'details_screen.dart';
import 'models.dart';
import 'my_trips_screen.dart';

class HomeScreen extends StatelessWidget {
  HomeScreen({super.key});

  final List<Trip> trips = [
    Trip(id: '1', title: 'Paris Getaway', destination: 'France', price: 1200.50, imageUrl: 'https://images.unsplash.com/photo-1499856871940-a09627c6dcf6', duration: '5 Days'),
    Trip(id: '2', title: 'Beach Paradise', destination: 'Maldives', price: 850.00, imageUrl: 'https://images.unsplash.com/photo-1507525428034-b723cf961d3e', duration: '7 Days'),
    Trip(id: '3', title: 'Safari Adventure', destination: 'Kenya', price: 450.99, imageUrl: 'https://images.unsplash.com/photo-1516426122078-c23e76319801', duration: '4 Days'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                Container(
                  height: 220,
                  width: double.infinity,
                  color: const Color(0xFF00355F),
                  padding: const EdgeInsets.fromLTRB(20, 60, 20, 0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Travel App',
                        style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold),
                      ),
                      ElevatedButton(
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyTripsScreen())),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFD91E18),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        ),
                        child: const Text('My Trips'),
                      )
                    ],
                  ),
                ),
              ],
            ),
            
            const SizedBox(height: 20),

            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20.0),
              child: Text("Deals for your weekend", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            ),

            const SizedBox(height: 15),

            SizedBox(
              height: 280,
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 15),
                scrollDirection: Axis.horizontal,
                itemCount: trips.length,
                itemBuilder: (context, index) {
                  final trip = trips[index];
                  return GestureDetector(
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DetailsScreen(trip: trip))),
                    child: _buildTripCard(trip),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTripCard(Trip trip) {
    return Container(
      width: 260,
      margin: const EdgeInsets.only(right: 15, bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4, offset: const Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            child: Image.network(trip.imageUrl, height: 140, width: double.infinity, fit: BoxFit.cover),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(trip.destination, style: const TextStyle(color: Colors.grey, fontSize: 12)),
                const SizedBox(height: 4),
                Text(trip.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 8),
                Text(NumberFormat.simpleCurrency().format(trip.price), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const Text("per night", style: TextStyle(color: Colors.grey, fontSize: 10)),
              ],
            ),
          )
        ],
      ),
    );
  }
}

