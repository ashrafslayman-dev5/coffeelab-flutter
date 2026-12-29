
import 'package:flutter/material.dart';

class ReservationScreen extends StatelessWidget {
  final String equipmentName;
  final String branchName;
  final String pickupTime;
  final String returnTime;
  final int quantity;

  const ReservationScreen({
    super.key,
    required this.equipmentName,
    required this.branchName,
    required this.pickupTime,
    required this.returnTime,
    required this.quantity,
  });

  static const Color blue = Color(0xFF315B98);
  static const Color orange = Color(0xFFE36727);
  static const Color background = Color(0xFFFFF8EF);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,

      appBar: AppBar(
        backgroundColor: blue,
        foregroundColor: Colors.white,
        title: const Text(
          'Confirm Reservation',
          style: TextStyle(color: Colors.white),
        ),
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),

          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 550,
              ),

              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,

                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),

                    decoration: BoxDecoration(
                      color: blue,
                      borderRadius:
                          BorderRadius.circular(24),
                    ),

                    child: Column(
                      children: [
                        const Icon(
                          Icons.event_available,
                          color: Colors.white,
                          size: 60,
                        ),

                        const SizedBox(height: 15),

                        const Text(
                          'Your Reservation',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 8),

                        const Text(
                          'Review your equipment loan details.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 25),

                  const Text(
                    'Reservation Details',
                    style: TextStyle(
                      color: blue,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 15),

                  Container(
                    padding: const EdgeInsets.all(20),

                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius:
                          BorderRadius.circular(22),
                    ),

                    child: Column(
                      children: [
                        detailRow(
                          Icons.coffee_maker_outlined,
                          'Equipment',
                          equipmentName,
                        ),

                        const Divider(height: 28),

                        detailRow(
                          Icons.location_on_outlined,
                          'Laboratory',
                          branchName,
                        ),

                        const Divider(height: 28),

                        detailRow(
                          Icons.calendar_month,
                          'Pickup date and time',
                          pickupTime,
                        ),

                        const Divider(height: 28),

                        detailRow(
                          Icons.event_available,
                          'Return date and time',
                          returnTime,
                        ),

                        const Divider(height: 28),

                        detailRow(
                          Icons.inventory_2_outlined,
                          'Quantity',
                          quantity.toString(),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 25),

                  Container(
                    padding: const EdgeInsets.all(16),

                    decoration: BoxDecoration(
                      color: orange.withValues(alpha: 0.10),
                      borderRadius:
                          BorderRadius.circular(16),
                    ),

                    child: const Row(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,

                      children: [
                        Icon(
                          Icons.info_outline,
                          color: orange,
                        ),

                        SizedBox(width: 12),

                        Expanded(
                          child: Text(
                            'Please collect and return your '
                            'equipment at the selected branch '
                            'within your reserved loan period.',
                            style: TextStyle(
                              color: blue,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 25),

                  SizedBox(
                    width: double.infinity,
                    height: 52,

                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context, true);
                      },

                      icon: const Icon(
                        Icons.check_circle_outline,
                      ),

                      label: const Text(
                        'CONFIRM RESERVATION',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      style: ElevatedButton.styleFrom(
                        backgroundColor: orange,
                        foregroundColor: Colors.white,

                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(25),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  SizedBox(
                    width: double.infinity,
                    height: 48,

                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(context, false);
                      },

                      style: OutlinedButton.styleFrom(
                        foregroundColor: blue,
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(25),
                        ),
                      ),

                      child: const Text('CANCEL'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget detailRow(
    IconData icon,
    String label,
    String value,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Container(
          width: 45,
          height: 45,

          decoration: BoxDecoration(
            color: orange.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),

          child: Icon(
            icon,
            color: orange,
          ),
        ),

        const SizedBox(width: 14),

        Expanded(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,

            children: [
              Text(
                label,
                style: const TextStyle(
                  color: Colors.grey,
                  fontSize: 13,
                ),
              ),

              const SizedBox(height: 5),

              Text(
                value,
                style: const TextStyle(
                  color: blue,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

