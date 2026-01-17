import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'details_screen.dart';
import 'models.dart';
import 'my_trips_screen.dart';
import 'booking_provider.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final List<Trip> allTrips = const [
    Trip(id: '1', title: 'Paris Getaway', destination: 'France', price: 1200.50, imageUrl: 'https://images.pexels.com/photos/1530259/pexels-photo-1530259.jpeg', duration: '5 Days'),
    Trip(id: '2', title: 'Beach Paradise', destination: 'Maldives', price: 850.00, imageUrl: 'https://images.unsplash.com/photo-1507525428034-b723cf961d3e', duration: '7 Days'),
    Trip(id: '3', title: 'Safari Adventure', destination: 'Kenya', price: 450.99, imageUrl: 'https://images.unsplash.com/photo-1516426122078-c23e76319801', duration: '4 Days'),
    Trip(id: '4', title: 'Kyoto Ancient', destination: 'Japan', price: 900.00, imageUrl: 'https://images.unsplash.com/photo-1493976040374-85c8e12f0c0e', duration: '6 Days'),
    Trip(id: '5', title: 'New York City', destination: 'USA', price: 1500.00, imageUrl: 'https://images.unsplash.com/photo-1496442226666-8d4d0e62e6e9', duration: '4 Days'),
  ];

  List<Trip> displayTrips = [];
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    displayTrips = allTrips;
  }

  void _runFilter(String enteredKeyword) {
    List<Trip> results = [];
    if (enteredKeyword.isEmpty) {
      results = allTrips;
    } else {
      results = allTrips
          .where((trip) =>
              trip.destination.toLowerCase().contains(enteredKeyword.toLowerCase()) ||
              trip.title.toLowerCase().contains(enteredKeyword.toLowerCase()))
          .toList();
    }

    setState(() {
      displayTrips = results;
    });
  }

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
                
                Container(
                  margin: const EdgeInsets.fromLTRB(20, 160, 20, 0),
                  height: 50,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, 4))],
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (value) => _runFilter(value),
                    decoration: const InputDecoration(
                      hintText: "Where to? (e.g. Paris, Kenya)",
                      hintStyle: TextStyle(color: Colors.grey),
                      prefixIcon: Icon(Icons.search, color: Colors.grey),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(horizontal: 15, vertical: 15),
                    ),
                  ),
                ),
              ],
            ),
            
            const SizedBox(height: 20),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Deals for your weekend", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  if (_searchController.text.isNotEmpty)
                     TextButton(
                       onPressed: () {
                         _searchController.clear();
                         _runFilter('');
                       },
                       child: const Text("Clear"),
                     )
                ],
              ),
            ),

            const SizedBox(height: 15),

            SizedBox(
              height: 280,
              child: displayTrips.isEmpty
                  ? const Center(child: Text("No trips found matching that location"))
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 15),
                      scrollDirection: Axis.horizontal,
                      itemCount: displayTrips.length,
                      itemBuilder: (context, index) {
                        final trip = displayTrips[index];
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
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2))],
      ),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                child: Hero(
                  tag: trip.id,
                  child: Image.network(trip.imageUrl, height: 140, width: double.infinity, fit: BoxFit.cover),
                ),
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
                    const Text("plus taxes", style: TextStyle(color: Colors.grey, fontSize: 10)),
                  ],
                ),
              )
            ],
          ),
          
          Positioned(
            top: 10,
            right: 10,
            child: Consumer<BookingProvider>(
              builder: (context, bookingProvider, child) {
                final isFavorite = bookingProvider.isFavorite(trip.id);
                return GestureDetector(
                  onTap: () {
                    bookingProvider.toggleFavorite(trip.id);
                  },
                  child: CircleAvatar(
                    backgroundColor: Colors.white,
                    radius: 16,
                    child: Icon(
                      isFavorite ? Icons.favorite : Icons.favorite_border,
                      color: isFavorite ? Colors.red : Colors.grey,
                      size: 20,
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

