
import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../services/session_service.dart';
import 'reservation_screen.dart';

class BrowseEquipmentScreen extends StatefulWidget {
  const BrowseEquipmentScreen({super.key});

  @override
  State<BrowseEquipmentScreen> createState() =>
      _BrowseEquipmentScreenState();
}

class _BrowseEquipmentScreenState
    extends State<BrowseEquipmentScreen> {
  static const Color blue = Color(0xFF315B98);
  static const Color orange = Color(0xFFE36727);
  static const Color background = Color(0xFFFFF8EF);

  final searchController = TextEditingController();
  final categoryController = TextEditingController();
  final quantityController = TextEditingController(text: '1');

  List<Map<String, dynamic>> branches = [];
  List<Map<String, dynamic>> slots = [];
  List<Map<String, dynamic>> equipment = [];

  int? branchId;
  int? slotId;
  DateTime? returnDate;

  bool loading = false;
  bool searched = false;

  String? errorMessage;
  String? successMessage;

  @override
  void initState() {
    super.initState();
    loadBranches();
  }

  List<Map<String, dynamic>> readList(dynamic value) {
    if (value is! List) return [];

    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  int? readId(dynamic value) {
    return int.tryParse(value.toString());
  }

  bool isAvailable(dynamic value) {
    return value == true ||
        value == 1 ||
        value == '1';
  }

  void clearResults() {
    equipment = [];
    searched = false;
    errorMessage = null;
    successMessage = null;
  }

  void filtersChanged() {
    setState(clearResults);
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // Load branches from Wasmer

  Future<void> loadBranches() async {
    setState(() {
      loading = true;
      errorMessage = null;
    });

    try {
      final response = await ApiService.getBranches();

      if (!mounted) return;

      if (response['success'] != true) {
        throw Exception(
          response['message'] ?? 'Unable to load branches',
        );
      }

      setState(() {
        branches = readList(
          response['branches'] ?? response['data'],
        );
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        errorMessage = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  // Load available pickup times

  Future<void> loadSlots(int id) async {
    setState(() {
      branchId = id;
      slotId = null;
      slots = [];
      clearResults();
      loading = true;
    });

    try {
      final response = await ApiService.getPickupSlots(id);

      if (!mounted) return;

      if (response['success'] != true) {
        throw Exception(
          response['message'] ??
              'Unable to load pickup times',
        );
      }

      setState(() {
        slots = readList(
          response['slots'] ?? response['data'],
        ).where(
          (slot) => isAvailable(slot['available']),
        ).toList();
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        errorMessage = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  // Date formatting

  String formatDate(DateTime date) {
    String two(int value) =>
        value.toString().padLeft(2, '0');

    return '${date.year}-${two(date.month)}-'
        '${two(date.day)} '
        '${two(date.hour)}:${two(date.minute)}';
  }

  String sqlDate(DateTime date) {
    return date.toUtc().toIso8601String().split('.')[0] + 'Z';
  }

  DateTime? parseServerDate(dynamic value) {
    final raw = value?.toString() ?? '';

    var date = DateTime.tryParse(raw);

    if (date != null && !date.isUtc) {
      date = DateTime.tryParse(
        '${raw.replaceFirst(' ', 'T')}Z',
      );
    }

    return date;
  }

  String formatServerDate(dynamic value) {
    final date = parseServerDate(value);

    return date == null
        ? value?.toString() ?? ''
        : formatDate(date.toLocal());
  }

  Map<String, dynamic>? get selectedBranch {
    for (final branch in branches) {
      if (readId(branch['id']) == branchId) {
        return branch;
      }
    }
    return null;
  }

  Map<String, dynamic>? get selectedSlot {
    for (final slot in slots) {
      if (readId(slot['id']) == slotId) {
        return slot;
      }
    }
    return null;
  }

  // Select return date

  Future<void> selectReturnDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final date = await showDatePicker(
      context: context,
      initialDate: returnDate != null &&
              !returnDate!.isBefore(today)
          ? returnDate!
          : now,
      firstDate: today,
      lastDate: now.add(const Duration(days: 365)),
    );

    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
        returnDate ?? now,
      ),
    );

    if (time == null || !mounted) return;

    setState(() {
      returnDate = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );

      clearResults();
    });
  }

  // Search available equipment

  Future<void> searchEquipment() async {
    if (loading) return;

    final quantity = int.tryParse(
      quantityController.text.trim(),
    );

    if (branchId == null ||
        slotId == null ||
        returnDate == null) {
      showMessage(
        'Select laboratory, pickup time and return time.',
      );
      return;
    }

    if (quantity == null || quantity < 1) {
      showMessage('Enter a valid quantity.');
      return;
    }

    if (!returnDate!.isAfter(DateTime.now())) {
      showMessage('Select a future return time.');
      return;
    }

    final pickupEnd = parseServerDate(
      selectedSlot?['ends_at'],
    );

    if (pickupEnd != null &&
        !returnDate!.isAfter(pickupEnd)) {
      showMessage(
        'Return time must be after the pickup window.',
      );
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      clearResults();
      loading = true;
    });

    try {
      final token = await SessionService.getToken();

      if (token == null || token.isEmpty) {
        throw Exception(
          'Session expired. Please log in again.',
        );
      }

      final response = await ApiService.post(
        'searchLoanEquipment.php',
        {
          'token': token,
          'branch_id': branchId,
          'pickup_slot_id': slotId,
          'return_due_at': sqlDate(returnDate!),
          'quantity': quantity,
          'category': categoryController.text.trim(),
          'search': searchController.text.trim(),
        },
      );

      if (!mounted) return;

      if (response['success'] != true) {
        throw Exception(
          response['message'] ?? 'Search failed',
        );
      }

      if (isAvailable(response['has_conflict'])) {
        throw Exception(
          'You already have an overlapping reservation.',
        );
      }

      if (response['pickup_available'] != null &&
          !isAvailable(response['pickup_available'])) {
        throw Exception(
          'Selected pickup time is unavailable.',
        );
      }

      setState(() {
        equipment = readList(response['equipment']);
        searched = true;
      });

    } catch (error) {
      if (!mounted) return;

      setState(() {
        errorMessage = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  // Confirm and submit reservation

  Future<void> reserveEquipment(
    Map<String, dynamic> item,
  ) async {
    if (loading || !searched) return;

    final menuId = readId(
      item['menu_id'] ?? item['id'],
    );

    final quantity = int.tryParse(
      quantityController.text.trim(),
    );

    final selectedBranchId = branchId;
    final selectedSlotId = slotId;
    final selectedReturnDate = returnDate;

    final branch = selectedBranch;
    final slot = selectedSlot;

    if (menuId == null ||
        menuId < 1 ||
        quantity == null ||
        quantity < 1 ||
        selectedBranchId == null ||
        selectedSlotId == null ||
        selectedReturnDate == null ||
        branch == null ||
        slot == null) {
      showMessage('Invalid reservation details.');
      return;
    }

    final available = readId(
      item['available_quantity'],
    );

    if (available == null || quantity > available) {
      showMessage('Insufficient equipment availability.');
      return;
    }

    setState(() {
      loading = true;
      errorMessage = null;
      successMessage = null;
    });

    bool submitted = false;

    try {
      final confirmed = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => ReservationScreen(
            equipmentName:
                item['name']?.toString() ?? 'Equipment',

            branchName:
                branch['name']?.toString() ?? 'Laboratory',

            pickupTime: formatServerDate(
              slot['starts_at'],
            ),

            returnTime: formatDate(selectedReturnDate),

            quantity: quantity,
          ),
        ),
      );

      if (!mounted || confirmed != true) return;

      final token = await SessionService.getToken();

      if (token == null || token.isEmpty) {
        throw Exception(
          'Session expired. Please log in again.',
        );
      }

      submitted = true;

      final response = await ApiService.post(
        'reserveEquipment.php',
        {
          'token': token,
          'menu_id': menuId,
          'branch_id': selectedBranchId,
          'pickup_slot_id': selectedSlotId,
          'return_due_at': sqlDate(selectedReturnDate),
          'quantity': quantity,
        },
      );

      if (!mounted) return;

      if (response['success'] != true) {
        final status = readId(response['status_code']);

        if (status == null || status < 400 || status >= 500) {
          throw Exception(
            'Reservation result could not be confirmed.',
          );
        }

        submitted = false;

        throw Exception(
          response['message'] ?? 'Reservation failed',
        );
      }

      final orderId = response['order_id'];

      if (orderId == null) {
        throw Exception(
          'Reservation reference was not received.',
        );
      }

      setState(() {
        equipment = [];
        searched = false;

        successMessage =
            'Reservation created successfully! '
            'Reservation ID: #$orderId. '
            'Status: ${response['status'] ?? 'Pending'}';
      });

      showMessage('Equipment reserved successfully!');

    } catch (error) {
      if (!mounted) return;

      setState(() {
        equipment = [];
        searched = false;

        errorMessage = submitted
            ? 'The reservation result could not be confirmed. '
              'Check your loan records before trying again.'
            : error.toString();
      });

    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  // Input design

  InputDecoration decoration(
    String label,
    IconData icon,
  ) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: orange),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide.none,
      ),
    );
  }

  // Equipment result card

  Widget equipmentCard(Map<String, dynamic> item) {
    final available = readId(
      item['available_quantity'],
    );

    final requested = int.tryParse(
      quantityController.text.trim(),
    );

    final menuId = readId(
      item['menu_id'] ?? item['id'],
    );

    final canReserve = !loading &&
        menuId != null &&
        menuId > 0 &&
        available != null &&
        requested != null &&
        requested > 0 &&
        available >= requested;

    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 14),

      child: Padding(
        padding: const EdgeInsets.all(18),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Container(
                  width: 60,
                  height: 60,

                  decoration: BoxDecoration(
                    color: orange.withValues(alpha: 0.12),
                    borderRadius:
                        BorderRadius.circular(15),
                  ),

                  child: const Icon(
                    Icons.science_outlined,
                    color: orange,
                    size: 32,
                  ),
                ),

                const SizedBox(width: 15),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,

                    children: [
                      Text(
                        item['name']?.toString() ??
                            'Equipment',

                        style: const TextStyle(
                          color: blue,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 6),

                      Text(
                        item['description']?.toString() ?? '',
                      ),

                      const SizedBox(height: 8),

                      Text(
                        "Category: ${item['category'] ?? '-'}",
                      ),

                      Text(
                        "Laboratory: "
                        "${selectedBranch?['name'] ?? '-'}",
                      ),

                      const SizedBox(height: 10),

                      Text(
                        'Available units: ${available ?? '-'}',

                        style: TextStyle(
                          color: available != null &&
                                  available > 0
                              ? Colors.green
                              : Colors.red,

                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),

            SizedBox(
              width: double.infinity,
              height: 46,

              child: ElevatedButton.icon(
                onPressed: canReserve
                    ? () => reserveEquipment(item)
                    : null,

                icon: const Icon(
                  Icons.event_available,
                ),

                label: const Text('RESERVE EQUIPMENT'),

                style: ElevatedButton.styleFrom(
                  backgroundColor: orange,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    searchController.dispose();
    categoryController.dispose();
    quantityController.dispose();
    super.dispose();
  }

  // Screen design

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,

      appBar: AppBar(
        backgroundColor: blue,
        foregroundColor: Colors.white,
        title: const Text(
          'Browse Equipment',
          style: TextStyle(color: Colors.white),
        ),
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),

          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 750,
              ),

              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,

                children: [
                  const Text(
                    'Find Your Equipment',

                    style: TextStyle(
                      color: blue,
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 10),

                  const Text(
                    'Select your preferred location '
                    'and loan period.',
                  ),

                  const SizedBox(height: 25),

                  TextField(
                    controller: searchController,
                    enabled: !loading,
                    onChanged: (_) => filtersChanged(),

                    decoration: decoration(
                      'Search equipment',
                      Icons.search,
                    ),
                  ),

                  const SizedBox(height: 15),

                  TextField(
                    controller: categoryController,
                    enabled: !loading,
                    onChanged: (_) => filtersChanged(),

                    decoration: decoration(
                      'Category (optional)',
                      Icons.category_outlined,
                    ),
                  ),

                  const SizedBox(height: 15),

                  DropdownButtonFormField<int>(
                    initialValue: branchId,
                    isExpanded: true,

                    decoration: decoration(
                      'Select laboratory',
                      Icons.location_on_outlined,
                    ),

                    items: branches.map(
                      (branch) => DropdownMenuItem<int>(
                        value: readId(branch['id']),
                        child: Text(
                          branch['name'].toString(),
                        ),
                      ),
                    ).toList(),

                    onChanged: loading
                        ? null
                        : (value) {
                            if (value != null) {
                              loadSlots(value);
                            }
                          },
                  ),

                  const SizedBox(height: 15),

                  DropdownButtonFormField<int>(
                    key: ValueKey(branchId),
                    initialValue: slotId,
                    isExpanded: true,

                    decoration: decoration(
                      'Pickup time',
                      Icons.calendar_month,
                    ),

                    items: slots.map(
                      (slot) => DropdownMenuItem<int>(
                        value: readId(slot['id']),
                        child: Text(
                          formatServerDate(
                            slot['starts_at'],
                          ),
                        ),
                      ),
                    ).toList(),

                    onChanged: loading
                        ? null
                        : (value) {
                            setState(() {
                              slotId = value;
                              clearResults();
                            });
                          },
                  ),

                  const SizedBox(height: 15),

                  SizedBox(
                    width: double.infinity,

                    child: OutlinedButton.icon(
                      onPressed:
                          loading ? null : selectReturnDate,

                      icon: const Icon(
                        Icons.event_available,
                      ),

                      label: Text(
                        returnDate == null
                            ? 'Select return date and time'
                            : formatDate(returnDate!),
                      ),

                      style: OutlinedButton.styleFrom(
                        foregroundColor: blue,
                        padding: const EdgeInsets.all(18),
                      ),
                    ),
                  ),

                  const SizedBox(height: 15),

                  TextField(
                    controller: quantityController,
                    enabled: !loading,
                    onChanged: (_) => filtersChanged(),
                    keyboardType: TextInputType.number,

                    decoration: decoration(
                      'Required quantity',
                      Icons.numbers,
                    ),
                  ),

                  const SizedBox(height: 25),

                  SizedBox(
                    width: double.infinity,
                    height: 52,

                    child: ElevatedButton.icon(
                      onPressed:
                          loading ? null : searchEquipment,

                      icon: const Icon(Icons.search),

                      label: const Text(
                        'SEARCH EQUIPMENT',
                      ),

                      style: ElevatedButton.styleFrom(
                        backgroundColor: orange,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  if (loading)
                    const Center(
                      child: CircularProgressIndicator(),
                    ),

                  if (errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.all(12),

                      child: Text(
                        errorMessage!,
                        style: const TextStyle(
                          color: Colors.red,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),

                  if (successMessage != null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),

                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius:
                            BorderRadius.circular(18),
                      ),

                      child: Column(
                        children: [
                          const Icon(
                            Icons.check_circle,
                            color: Colors.green,
                            size: 48,
                          ),

                          const SizedBox(height: 12),

                          Text(
                            successMessage!,
                            textAlign: TextAlign.center,

                            style: TextStyle(
                              color: Colors.green.shade900,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),

                  if (searched) ...[
                    Text(
                      '${equipment.length} matching items',

                      style: const TextStyle(
                        color: blue,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 15),

                    if (equipment.isEmpty)
                      const Center(
                        child: Text(
                          'No available equipment found.',
                        ),
                      ),

                    ...equipment.map(equipmentCard),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
