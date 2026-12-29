
import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../services/session_service.dart';

class ManageAvailabilityScreen extends StatefulWidget {
  const ManageAvailabilityScreen({super.key});

  @override
  State<ManageAvailabilityScreen> createState() =>
      _ManageAvailabilityScreenState();
}

class _ManageAvailabilityScreenState
    extends State<ManageAvailabilityScreen> {
  static const Color blue = Color(0xFF315B98);
  static const Color orange = Color(0xFFE36727);
  static const Color background = Color(0xFFFFF8EF);

  List<Map<String, dynamic>> branches = [];
  List<Map<String, dynamic>> slots = [];

  int? selectedBranchId;

  bool loading = true;
  bool updating = false;

  String? errorMessage;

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

  int? readInt(dynamic value) {
    return int.tryParse(value.toString());
  }

  DateTime? parseDate(dynamic value) {
    if (value == null) return null;

    final raw = value.toString().trim();
    final normalized = raw.replaceFirst(' ', 'T');

    final hasTimezone = RegExp(
      r'(Z|[+-]\d{2}:?\d{2})$',
      caseSensitive: false,
    ).hasMatch(normalized);

    return DateTime.tryParse(
      hasTimezone ? normalized : '${normalized}Z',
    )?.toLocal();
  }

  String formatDate(DateTime date) {
    String two(int number) =>
        number.toString().padLeft(2, '0');

    return '${date.year}-${two(date.month)}-'
        '${two(date.day)} '
        '${two(date.hour)}:${two(date.minute)}';
  }

  String serverDate(DateTime date) {
    return '${date.toUtc().toIso8601String().split('.')[0]}Z';
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // Load branches

  Future<void> loadBranches() async {
    if (!mounted) return;

    setState(() {
      loading = true;
      errorMessage = null;
    });

    try {
      final response = await ApiService.getBranches();

      if (!mounted) return;

      if (response['success'] != true) {
        throw Exception(
          response['message'] ??
              'Unable to load branches.',
        );
      }

      final result = readList(
        response['branches'] ?? response['data'],
      ).where(
        (branch) => readInt(branch['id']) != null,
      ).toList();

      setState(() {
        branches = result;

        selectedBranchId = branches.isEmpty
            ? null
            : readInt(branches.first['id']);

        slots = [];
      });

      if (selectedBranchId != null) {
        await loadSlots();
      }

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

  // Retrieve pickup windows

  Future<void> loadSlots() async {
    if (!mounted || selectedBranchId == null) return;

    setState(() {
      loading = true;
      errorMessage = null;
      slots = [];
    });

    try {
      final response = await ApiService.getPickupSlots(
        selectedBranchId!,
      );

      if (!mounted) return;

      if (response['success'] != true) {
        throw Exception(
          response['message'] ??
              'Unable to load pickup windows.',
        );
      }

      final rawSlots =
          response['slots'] ?? response['data'];

      if (rawSlots is! List) {
        throw Exception('Invalid pickup windows response.');
      }

      final result = readList(rawSlots);

      result.sort(
        (a, b) => a['starts_at']
            .toString()
            .compareTo(b['starts_at'].toString()),
      );

      setState(() {
        slots = result;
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

  // Date and time picker

  Future<DateTime?> pickDateTime(
    BuildContext dialogContext,
    DateTime initial,
  ) async {
    final now = DateTime.now();

    final firstDate = DateTime(
      now.year,
      now.month,
      now.day,
    );

    final selectedDate = await showDatePicker(
      context: dialogContext,
      initialDate: initial.isBefore(firstDate)
          ? firstDate
          : initial,
      firstDate: firstDate,
      lastDate: DateTime(now.year + 5),
    );

    if (selectedDate == null ||
        !dialogContext.mounted) {
      return null;
    }

    final selectedTime = await showTimePicker(
      context: dialogContext,
      initialTime: TimeOfDay.fromDateTime(initial),
    );

    if (selectedTime == null) return null;

    return DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      selectedTime.hour,
      selectedTime.minute,
    );
  }

  // Add or update a pickup window

  Future<void> editSlot({
    Map<String, dynamic>? slot,
  }) async {
    if (loading || updating ||
        selectedBranchId == null) {
      return;
    }

    final bool isNew = slot == null;
    final branchId = selectedBranchId!;

    final slotId = readInt(
      slot?['id'] ?? slot?['slot_id'],
    );

    if (!isNew && slotId == null) {
      showMessage('Invalid pickup window ID.');
      return;
    }

    final tomorrow = DateTime.now().add(
      const Duration(days: 1),
    );

    DateTime start = parseDate(slot?['starts_at']) ??
        DateTime(
          tomorrow.year,
          tomorrow.month,
          tomorrow.day,
          10,
        );

    DateTime end = parseDate(slot?['ends_at']) ??
        start.add(const Duration(hours: 1));

    final reserved =
        readInt(slot?['reserved_count']) ?? 0;

    String capacityText =
        (slot?['capacity'] ?? 5).toString();

    String? dialogError;

    setState(() => updating = true);

    try {
      final result = await showDialog<Map<String, dynamic>>(
        context: context,

        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                title: Text(
                  isNew
                      ? 'Add Pickup Window'
                      : 'Update Pickup Window',
                ),

                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment:
                        CrossAxisAlignment.start,

                    children: [
                      const Text(
                        'Pickup start',
                        style: TextStyle(
                          color: blue,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.calendar_month,
                          color: orange,
                        ),

                        title: Text(formatDate(start)),

                        trailing: const Icon(Icons.edit),

                        onTap: () async {
                          final selected =
                              await pickDateTime(
                            dialogContext,
                            start,
                          );

                          if (selected != null &&
                              dialogContext.mounted) {
                            setDialogState(() {
                              start = selected;
                              dialogError = null;

                              if (!end.isAfter(start)) {
                                end = start.add(
                                  const Duration(hours: 1),
                                );
                              }
                            });
                          }
                        },
                      ),

                      const SizedBox(height: 15),

                      const Text(
                        'Pickup end',
                        style: TextStyle(
                          color: blue,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.schedule,
                          color: orange,
                        ),

                        title: Text(formatDate(end)),

                        trailing: const Icon(Icons.edit),

                        onTap: () async {
                          final selected =
                              await pickDateTime(
                            dialogContext,
                            end,
                          );

                          if (selected != null &&
                              dialogContext.mounted) {
                            setDialogState(() {
                              end = selected;
                              dialogError = null;
                            });
                          }
                        },
                      ),

                      const SizedBox(height: 18),

                      TextFormField(
                        initialValue: capacityText,

                        keyboardType: TextInputType.number,

                        decoration: InputDecoration(
                          labelText: 'Reservation capacity',

                          border: OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(14),
                          ),
                        ),

                        onChanged: (value) {
                          capacityText = value;
                        },
                      ),

                      const SizedBox(height: 15),

                      Text(
                        'Existing reservations: $reserved',
                        style: const TextStyle(
                          color: blue,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      if (!isNew && reserved > 0) ...[
                        const SizedBox(height: 10),

                        const Text(
                          'Existing reservations must '
                          'remain protected.',
                          style: TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                      ],

                      if (dialogError != null) ...[
                        const SizedBox(height: 15),

                        Text(
                          dialogError!,
                          style: const TextStyle(
                            color: Colors.red,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                actions: [
                  TextButton(
                    onPressed: () {
                      Navigator.pop(dialogContext);
                    },

                    child: const Text('CANCEL'),
                  ),

                  ElevatedButton(
                    onPressed: () {
                      final capacity = int.tryParse(
                        capacityText.trim(),
                      );

                      String? validationError;

                      if (!start.isAfter(DateTime.now())) {
                        validationError =
                            'Pickup start must be in the future.';
                      } else if (!end.isAfter(start)) {
                        validationError =
                            'Pickup end must be after start.';
                      } else if (capacity == null ||
                          capacity < 1) {
                        validationError =
                            'Enter a valid positive capacity.';
                      } else if (capacity < reserved) {
                        validationError =
                            'Capacity must protect existing '
                            'reservations.';
                      }

                      if (validationError != null) {
                        setDialogState(() {
                          dialogError = validationError;
                        });

                        return;
                      }

                      Navigator.pop(
                        dialogContext,
                        <String, dynamic>{
                          'starts_at': serverDate(start),
                          'ends_at': serverDate(end),
                          'capacity': capacity!,
                        },
                      );
                    },

                    child: const Text('SAVE'),
                  ),
                ],
              );
            },
          );
        },
      );

      if (!mounted || result == null) return;

      final token = await SessionService.getToken();

      if (token == null || token.isEmpty) {
        throw Exception(
          'Session expired. Please log in again.',
        );
      }

      final response = await ApiService.post(
        isNew
            ? 'staffAddPickupSlot.php'
            : 'staffUpdatePickupSlot.php',

        {
          'token': token,
          'branch_id': branchId,

          if (!isNew) 'slot_id': slotId,

          ...result,
        },
      );

      if (!mounted) return;

      if (response['success'] == true) {
        showMessage(
          isNew
              ? 'Pickup window created successfully.'
              : 'Pickup window updated successfully.',
        );
      } else {
        showMessage(
          response['message']?.toString() ??
              'Unable to save pickup window.',
        );
      }

      await loadSlots();

    } catch (error) {
      if (!mounted) return;

      showMessage(
        'Unable to confirm save. Refreshing windows.',
      );

      await loadSlots();

    } finally {
      if (mounted) {
        setState(() => updating = false);
      }
    }
  }

  // Pickup window card

  Widget slotCard(Map<String, dynamic> slot) {
    final slotId =
        slot['id'] ?? slot['slot_id'] ?? '-';

    final start = parseDate(slot['starts_at']);
    final end = parseDate(slot['ends_at']);

    final capacity = readInt(slot['capacity']);
    final reserved = readInt(slot['reserved_count']);

    final remaining = readInt(slot['remaining']) ??
        (capacity != null && reserved != null
            ? capacity - reserved
            : null);

    final full = remaining != null && remaining <= 0;

    final statusColor = full
        ? Colors.red.shade700
        : remaining == null
            ? Colors.grey
            : Colors.green.shade700;

    final progress = capacity != null &&
            capacity > 0 &&
            reserved != null
        ? (reserved / capacity)
            .clamp(0.0, 1.0)
            .toDouble()
        : 0.0;

    return Card(
      color: Colors.white,

      margin: const EdgeInsets.only(bottom: 18),

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
      ),

      child: Padding(
        padding: const EdgeInsets.all(20),

        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,

          children: [
            Wrap(
              spacing: 15,
              runSpacing: 8,
              crossAxisAlignment:
                  WrapCrossAlignment.center,

              children: [
                Text(
                  'Pickup Window #$slotId',
                  style: const TextStyle(
                    color: blue,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                Text(
                  remaining == null
                      ? 'Unknown'
                      : full
                          ? 'Fully Booked'
                          : 'Available',

                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),

            const Divider(height: 30),

            ListTile(
              contentPadding: EdgeInsets.zero,

              leading: const Icon(
                Icons.calendar_month,
                color: orange,
              ),

              title: const Text('Pickup Start'),

              subtitle: Text(
                start == null
                    ? 'Not available'
                    : formatDate(start),
              ),
            ),

            ListTile(
              contentPadding: EdgeInsets.zero,

              leading: const Icon(
                Icons.schedule,
                color: orange,
              ),

              title: const Text('Pickup End'),

              subtitle: Text(
                end == null
                    ? 'Not available'
                    : formatDate(end),
              ),
            ),

            const Divider(height: 30),

            Text('Total capacity: ${capacity ?? '-'}'),

            const SizedBox(height: 8),

            Text('Reserved: ${reserved ?? '-'}'),

            const SizedBox(height: 8),

            Text(
              'Remaining: ${remaining ?? '-'}',

              style: TextStyle(
                color: statusColor,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 15),

            LinearProgressIndicator(
              value: progress,
              color: orange,
              backgroundColor:
                  orange.withValues(alpha: 0.12),
            ),

            const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              height: 48,

              child: ElevatedButton(
                onPressed: loading || updating
                    ? null
                    : () => editSlot(slot: slot),

                style: ElevatedButton.styleFrom(
                  backgroundColor: orange,
                  foregroundColor: Colors.white,

                  shape: RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(25),
                  ),
                ),

                child: const Text('UPDATE WINDOW'),
              ),
            ),
          ],
        ),
      ),
    );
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
          'Manage Availability',
          style: TextStyle(color: Colors.white),
        ),

        actions: [
          IconButton(
            onPressed: loading || updating
                ? null
                : () {
                    if (branches.isEmpty) {
                      loadBranches();
                    } else {
                      loadSlots();
                    }
                  },

            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            if (!loading && !updating) {
              if (branches.isEmpty) {
                await loadBranches();
              } else {
                await loadSlots();
              }
            }
          },

          child: ListView(
            padding: const EdgeInsets.all(20),

            physics:
                const AlwaysScrollableScrollPhysics(),

            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 750,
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

                        child: const Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,

                          children: [
                            Icon(
                              Icons.calendar_month,
                              color: Colors.white,
                              size: 45,
                            ),

                            SizedBox(height: 15),

                            Text(
                              'Pickup Availability',

                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            SizedBox(height: 8),

                            Text(
                              'Manage pickup windows '
                              'and reservation capacity.',

                              style: TextStyle(
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      const Text(
                        'Select Laboratory',

                        style: TextStyle(
                          color: blue,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 12),

                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 5,
                        ),

                        decoration: BoxDecoration(
                          color: Colors.white,

                          borderRadius:
                              BorderRadius.circular(15),

                          border: Border.all(
                            color: orange.withValues(
                              alpha: 0.25,
                            ),
                          ),
                        ),

                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            value: selectedBranchId,
                            isExpanded: true,

                            hint: const Text(
                              'Choose a branch',
                            ),

                            items: branches.map(
                              (branch) {
                                return DropdownMenuItem<int>(
                                  value: readInt(branch['id']),

                                  child: Text(
                                    branch['name']
                                            ?.toString() ??
                                        'Laboratory',

                                    overflow:
                                        TextOverflow.ellipsis,
                                  ),
                                );
                              },
                            ).toList(),

                            onChanged: loading || updating
                                ? null
                                : (value) {
                                    if (value == null) return;

                                    setState(() {
                                      selectedBranchId = value;
                                    });

                                    loadSlots();
                                  },
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),

                      SizedBox(
                        width: double.infinity,
                        height: 48,

                        child: ElevatedButton.icon(
                          onPressed:
                              loading ||
                              updating ||
                              selectedBranchId == null
                                  ? null
                                  : () => editSlot(),

                          style: ElevatedButton.styleFrom(
                            backgroundColor: orange,
                            foregroundColor: Colors.white,
                          ),

                          icon: const Icon(Icons.add),

                          label: const Text(
                            'ADD PICKUP WINDOW',
                          ),
                        ),
                      ),

                      const SizedBox(height: 25),

                      if (loading || updating)
                        const LinearProgressIndicator(),

                      if (errorMessage != null) ...[
                        const SizedBox(height: 20),

                        Text(
                          errorMessage!,

                          style: const TextStyle(
                            color: Colors.red,
                          ),
                        ),

                        const SizedBox(height: 15),

                        ElevatedButton(
                          onPressed: loading || updating
                              ? null
                              : () {
                                  if (branches.isEmpty) {
                                    loadBranches();
                                  } else {
                                    loadSlots();
                                  }
                                },

                          child: const Text('TRY AGAIN'),
                        ),
                      ]

                      else if (!loading) ...[
                        Text(
                          '${slots.length} upcoming windows',

                          style: const TextStyle(
                            color: blue,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 18),

                        if (slots.isEmpty)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.all(25),

                              child: Text(
                                'No upcoming pickup windows.',
                              ),
                            ),
                          ),

                        ...slots.map(slotCard),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
