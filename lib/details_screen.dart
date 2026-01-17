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
    final isFavorite = context.watch<BookingProvider>().isFavorite(trip.id);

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
                  actions: [
                    IconButton(
                      icon: CircleAvatar(
                        backgroundColor: Colors.white.withOpacity(0.8),
                        radius: 18,
                        child: Icon(
                          isFavorite ? Icons.favorite : Icons.favorite_border,
                          color: isFavorite ? Colors.red : Colors.grey,
                          size: 20,
                        ),
                      ),
                      onPressed: () {
                        context.read<BookingProvider>().toggleFavorite(trip.id);
                      },
                    ),
                    const SizedBox(width: 15),
                  ],
                  flexibleSpace: FlexibleSpaceBar(
                    background: Hero(
                      tag: trip.id,
                      child: Image.network(trip.imageUrl, fit: BoxFit.cover),
                    ),
                  ),
                  leading: IconButton(
                    icon: const CircleAvatar(backgroundColor: Colors.white, child: Icon(Icons.arrow_back, color: Colors.black)),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Container(
                    transform: Matrix4.translationValues(0, -20, 0),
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
                          "Experience the adventure of a lifetime. This package includes ${trip.duration} of luxury accommodation, guided tours, and breakfast every morning.",
                          style: const TextStyle(color: Colors.black87, height: 1.4),
                        ),
                      ],
                    ),
                  ),
                )
              ],
            ),
          ),
          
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
                    const Text("Starting From", style: TextStyle(color: Colors.grey, fontSize: 12)),
                    Text(NumberFormat.simpleCurrency().format(trip.price), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF00355F))),
                  ],
                ),
                ElevatedButton(
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true, 
                      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
                      builder: (context) => BookingModal(trip: trip),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD91E18),
                    padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
                  ),
                  child: const Text("Customize & Book", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                )
              ],
            ),
          )
        ],
      ),
    );
  }
}

class BookingModal extends StatefulWidget {
  final Trip trip;
  const BookingModal({super.key, required this.trip});

  @override
  State<BookingModal> createState() => _BookingModalState();
}

class _BookingModalState extends State<BookingModal> {
  int _people = 1;
  bool _isVip = false;
  bool _acceptedTerms = false;
  DateTime? _selectedDate;

  static const double vipSurcharge = 200.0;

  double get _totalPrice {
    double base = widget.trip.price * _people;
    if (_isVip) {
      base += (vipSurcharge * _people);
    }
    return base;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365 * 2)),
    );
    
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 20, 
        right: 20, 
        top: 20
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(child: Container(width: 40, height: 5, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10)))),
          const SizedBox(height: 20),
          
          Text("Customize Trip", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor)),
          
          const SizedBox(height: 25),

          const Text("Select Start Date", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 10),
          InkWell(
            onTap: _pickDate,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey[300]!),
                borderRadius: BorderRadius.circular(12),
                color: Colors.white,
              ),
              child: Row(
                children: [
                  const Icon(Icons.calendar_today, color: Colors.grey, size: 20),
                  const SizedBox(width: 10),
                  Text(
                    _selectedDate == null 
                        ? "Tap to select date" 
                        : DateFormat('EEE, MMM d, yyyy').format(_selectedDate!),
                    style: TextStyle(
                      fontSize: 16, 
                      color: _selectedDate == null ? Colors.grey : Colors.black
                    ),
                  ),
                  const Spacer(),
                  if (_selectedDate != null)
                    const Icon(Icons.check_circle, color: Colors.green, size: 20),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("Guests", style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
              Container(
                decoration: BoxDecoration(border: Border.all(color: Colors.grey[300]!), borderRadius: BorderRadius.circular(10)),
                child: Row(
                  children: [
                    IconButton(icon: const Icon(Icons.remove), onPressed: _people > 1 ? () => setState(() => _people--) : null),
                    Text("$_people", style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    IconButton(icon: const Icon(Icons.add), onPressed: () => setState(() => _people++)),
                  ],
                ),
              )
            ],
          ),

          const SizedBox(height: 20),

          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: _isVip ? const Color(0xFFFFF8E1) : Colors.grey[50],
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _isVip ? Colors.amber : Colors.transparent),
            ),
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeColor: Colors.amber[800],
              title: const Text("VIP Treatment", style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text("Priority access, lounge & champagne (+${NumberFormat.simpleCurrency().format(vipSurcharge)}/person)", style: const TextStyle(fontSize: 12)),
              value: _isVip,
              onChanged: (val) => setState(() => _isVip = val),
            ),
          ),

          const SizedBox(height: 20),

          Row(
            children: [
              Checkbox(
                value: _acceptedTerms, 
                onChanged: (val) => setState(() => _acceptedTerms = val!),
                activeColor: const Color(0xFF00355F),
              ),
              const Expanded(child: Text("I agree to the rules and regulations", style: TextStyle(fontSize: 13))),
            ],
          ),

          const Divider(),

          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Total Price", style: TextStyle(color: Colors.grey)),
                    Text(NumberFormat.simpleCurrency().format(_totalPrice), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF00355F))),
                  ],
                ),
                ElevatedButton(
                  onPressed: (_acceptedTerms && _selectedDate != null)
                    ? () {
                        context.read<BookingProvider>().addBooking(
                          widget.trip, 
                          'user123', 
                          _people, 
                          _isVip, 
                          _totalPrice,
                          _selectedDate!
                        );
                        Navigator.pop(context); 
                        Navigator.pop(context); 
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Trip booked successfully!"), backgroundColor: Colors.green));
                      }
                    : null, 
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD91E18),
                    disabledBackgroundColor: Colors.grey[300],
                    padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
                  ),
                  child: const Text("Confirm Booking", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                )
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

