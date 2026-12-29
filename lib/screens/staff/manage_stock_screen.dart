
import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../services/session_service.dart';

class ManageStockScreen extends StatefulWidget {
  const ManageStockScreen({super.key});

  @override
  State<ManageStockScreen> createState() =>
      _ManageStockScreenState();
}

class _ManageStockScreenState
    extends State<ManageStockScreen> {
  static const Color blue = Color(0xFF315B98);
  static const Color orange = Color(0xFFE36727);
  static const Color background = Color(0xFFFFF8EF);

  List<Map<String, dynamic>> branches = [];
  List<Map<String, dynamic>> stock = [];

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
        stock = [];

        selectedBranchId = branches.isEmpty
            ? null
            : readInt(branches.first['id']);
      });

      if (selectedBranchId != null) {
        await loadStock();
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

  // Load stock from Wasmer

  Future<void> loadStock() async {
    if (!mounted || selectedBranchId == null) return;

    final branchId = selectedBranchId!;

    setState(() {
      loading = true;
      errorMessage = null;
      stock = [];
    });

    try {
      final token = await SessionService.getToken();

      if (token == null || token.isEmpty) {
        throw Exception(
          'Session expired. Please log in again.',
        );
      }

      final response = await ApiService.post(
        'staffGetStock.php',
        {
          'token': token,
          'branch_id': branchId,
        },
      );

      if (!mounted) return;

      if (response['success'] != true) {
        throw Exception(
          response['message'] ??
              'Unable to load stock.',
        );
      }

      if (response['stock'] is! List) {
        throw Exception(
          'Invalid stock response from server.',
        );
      }

      setState(() {
stock = readList(response['stock']).where((item) {
  if (item.containsKey('is_returnable')) {
    final value = item['is_returnable'];

    return value == true ||
        value == 1 ||
        value == '1';
  }

  return item['category']
          ?.toString()
          .trim()
          .toLowerCase() ==
      'equipment';
}).toList();      });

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

  // Update equipment quantity

  Future<void> updateStock(
    Map<String, dynamic> item,
  ) async {
    if (loading || updating) return;

    final menuId = readInt(item['menu_id']);
    final branchId = selectedBranchId;

    if (menuId == null || branchId == null) {
      showMessage('Invalid equipment or branch.');
      return;
    }

    final currentQuantity = readInt(
      item['quantity'],
    );

    if (currentQuantity == null) {
      showMessage('Invalid stock quantity.');
      return;
    }

    final controller = TextEditingController(
      text: currentQuantity.toString(),
    );

    final formKey = GlobalKey<FormState>();

    setState(() => updating = true);

    int? newQuantity;

    try {
      newQuantity = await showDialog<int>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Update Stock'),

            content: Form(
              key: formKey,

              child: Column(
                mainAxisSize: MainAxisSize.min,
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

                  const SizedBox(height: 12),

                  Text(
                    'Current stock: $currentQuantity',
                  ),

                  const SizedBox(height: 18),

                  TextFormField(
                    controller: controller,

                    keyboardType:
                        TextInputType.number,

                    decoration: InputDecoration(
                      labelText: 'New total quantity',

                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(14),
                      ),
                    ),

                    validator: (value) {
                      final quantity = int.tryParse(
                        value?.trim() ?? '',
                      );

                      if (quantity == null ||
                          quantity < 0 ||
                          quantity > 100000) {
                        return 'Enter a valid quantity.';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 15),

                  const Text(
                    'Existing reservations must remain '
                    'protected when changing stock.',
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 12,
                    ),
                  ),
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
                  if (formKey.currentState!.validate()) {
                    Navigator.pop(
                      dialogContext,
                      int.parse(
                        controller.text.trim(),
                      ),
                    );
                  }
                },
                child: const Text('SAVE'),
              ),
            ],
          );
        },
      );

      if (!mounted || newQuantity == null) return;

      if (newQuantity == currentQuantity) {
        showMessage('No changes made.');
        return;
      }

      final token = await SessionService.getToken();

      if (token == null || token.isEmpty) {
        throw Exception(
          'Session expired. Please log in again.',
        );
      }

      final response = await ApiService.post(
        'staffUpdateStock.php',
        {
          'token': token,
          'branch_id': branchId,
          'menu_id': menuId,
          'quantity': newQuantity,
        },
      );

      if (!mounted) return;

      if (response['success'] == true) {
        showMessage(
          'Stock updated successfully.',
        );
      } else {
        showMessage(
          response['message']?.toString() ??
              'Unable to update stock.',
        );
      }

      await loadStock();

    } catch (error) {
      if (!mounted) return;

      showMessage(
        'Unable to confirm update. Refreshing stock.',
      );

      await loadStock();

    } finally {
      controller.dispose();

      if (mounted) {
        setState(() => updating = false);
      }
    }
  }

  // Equipment stock card

  Widget stockCard(Map<String, dynamic> item) {
    final name =
        item['name']?.toString() ?? 'Equipment';

    final category =
        item['category']?.toString() ?? 'Uncategorized';

    final description =
        item['description']?.toString() ?? '';

    final quantity = readInt(item['quantity']);

    final stockColor = quantity == null
        ? Colors.grey
        : quantity > 0
            ? Colors.green.shade700
            : Colors.red.shade700;

    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 16),

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
      ),

      child: Padding(
        padding: const EdgeInsets.all(20),

        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,

          children: [
            Row(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [
                Container(
                  width: 65,
                  height: 65,

                  decoration: BoxDecoration(
                    color: orange.withValues(
                      alpha: 0.12,
                    ),

                    borderRadius:
                        BorderRadius.circular(18),
                  ),

                  child: const Icon(
                    Icons.coffee_maker_outlined,
                    color: orange,
                    size: 34,
                  ),
                ),

                const SizedBox(width: 15),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,

                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          color: blue,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Text(
                        category,
                        style: const TextStyle(
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (description.isNotEmpty) ...[
              const SizedBox(height: 15),

              Text(description),
            ],

            const Divider(height: 28),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(15),

              decoration: BoxDecoration(
                color: stockColor.withValues(
                  alpha: 0.08,
                ),

                borderRadius:
                    BorderRadius.circular(14),
              ),

              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Total Stock',
                      style: TextStyle(
                        color: blue,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                  Text(
                    quantity == null
                        ? 'Unknown'
                        : '$quantity units',

                    style: TextStyle(
                      color: stockColor,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            SizedBox(
              width: double.infinity,
              height: 48,

              child: ElevatedButton(
                onPressed:
                    loading || updating || quantity == null
                        ? null
                        : () => updateStock(item),

                style: ElevatedButton.styleFrom(
                  backgroundColor: orange,
                  foregroundColor: Colors.white,

                  shape: RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(25),
                  ),
                ),

                child: const Text('UPDATE STOCK'),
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
          'Manage Stock',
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
                      loadStock();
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
                await loadStock();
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
                              Icons.inventory_2_outlined,
                              color: Colors.white,
                              size: 45,
                            ),

                            SizedBox(height: 15),

                            Text(
                              'Equipment Inventory',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            SizedBox(height: 8),

                            Text(
                              'Manage equipment stock '
                              'by branch.',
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

                                    loadStock();
                                  },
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

                        const SizedBox(height: 12),

                        ElevatedButton(
                          onPressed: loading || updating
                              ? null
                              : () {
                                  if (branches.isEmpty) {
                                    loadBranches();
                                  } else {
                                    loadStock();
                                  }
                                },

                          child: const Text('TRY AGAIN'),
                        ),
                      ]

                      else if (!loading) ...[
                        Text(
                          '${stock.length} inventory items',
                          style: const TextStyle(
                            color: blue,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 18),

                        if (stock.isEmpty)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.all(25),

                              child: Text(
                                'No stock found for '
                                'this branch.',
                              ),
                            ),
                          ),

                        ...stock.map(stockCard),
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
