
import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../services/session_service.dart';

class RegisterEquipmentScreen extends StatefulWidget {
  const RegisterEquipmentScreen({super.key});

  @override
  State<RegisterEquipmentScreen> createState() =>
      _RegisterEquipmentScreenState();
}

class _RegisterEquipmentScreenState
    extends State<RegisterEquipmentScreen> {
  static const Color blue = Color(0xFF315B98);
  static const Color orange = Color(0xFFE36727);
  static const Color background = Color(0xFFFFF8EF);

  final formKey = GlobalKey<FormState>();

  final nameController = TextEditingController();
  final descriptionController = TextEditingController();
  final categoryController = TextEditingController();
  final quantityController = TextEditingController(
    text: '1',
  );

  List<Map<String, dynamic>> branches = [];

  int? selectedBranchId;

  bool loading = true;
  bool submitting = false;

  String? errorMessage;

  @override
  void initState() {
    super.initState();
    loadBranches();
  }

  int? readInt(dynamic value) {
    return int.tryParse(value.toString());
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }

  // Retrieve branches from Wasmer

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
              'Unable to retrieve branches.',
        );
      }

      final rawBranches =
          response['branches'] ?? response['data'];

      if (rawBranches is! List) {
        throw Exception('Invalid branch response.');
      }

      final result = rawBranches
          .whereType<Map>()
          .map(
            (item) => Map<String, dynamic>.from(item),
          )
          .where(
            (item) => readInt(item['id']) != null,
          )
          .toList();

      setState(() {
        branches = result;

        selectedBranchId = branches.isEmpty
            ? null
            : readInt(branches.first['id']);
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

  // Register equipment

  Future<void> registerEquipment() async {
    if (submitting || loading) return;

    if (formKey.currentState?.validate() != true) {
      return;
    }

    if (selectedBranchId == null) {
      showMessage('Please select a branch.');
      return;
    }

    final name = nameController.text.trim();
    final description = descriptionController.text.trim();
    final category = categoryController.text.trim();

    final quantity = int.parse(
      quantityController.text.trim(),
    );

    final branchId = selectedBranchId!;

    FocusScope.of(context).unfocus();

    setState(() => submitting = true);

    try {
      final token = await SessionService.getToken();

      if (token == null || token.isEmpty) {
        throw Exception(
          'Session expired. Please log in again.',
        );
      }

      final response = await ApiService.post(
        'staffRegisterEquipment.php',
        {
          'token': token,
          'name': name,
          'description': description,
          'category': category,
          'branch_id': branchId,
          'quantity': quantity,
        },
      );

      if (!mounted) return;

      if (response['success'] != true) {
        showMessage(
          response['message']?.toString() ??
              'Equipment registration failed.',
        );

        return;
      }

      final equipmentId =
          response['menu_id'] ?? '-';

      final branchName =
          response['branch'] ?? 'Selected branch';

      nameController.clear();
      descriptionController.clear();
      categoryController.clear();
      quantityController.text = '1';

      formKey.currentState?.reset();

      await showDialog<void>(
        context: context,

        barrierDismissible: false,

        builder: (dialogContext) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),

            title: const Column(
              children: [
                Icon(
                  Icons.check_circle_outline,
                  color: Colors.green,
                  size: 65,
                ),

                SizedBox(height: 15),

                Text(
                  'Equipment Registered',
                  textAlign: TextAlign.center,

                  style: TextStyle(
                    color: blue,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),

            content: Column(
              mainAxisSize: MainAxisSize.min,

              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [
                Text('Equipment ID: $equipmentId'),

                const SizedBox(height: 10),

                Text('Name: $name'),

                const SizedBox(height: 10),

                Text('Category: $category'),

                const SizedBox(height: 10),

                Text('Laboratory: $branchName'),

                const SizedBox(height: 10),

                Text('Initial stock: $quantity units'),

                const SizedBox(height: 15),

                const Text(
                  'Equipment successfully added '
                  'to the inventory.',

                  style: TextStyle(
                    color: Colors.green,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),

            actions: [
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                },

                style: ElevatedButton.styleFrom(
                  backgroundColor: orange,
                  foregroundColor: Colors.white,
                ),

                child: const Text('DONE'),
              ),
            ],
          );
        },
      );

    } catch (error) {
      if (!mounted) return;

      showMessage(
        'Unable to confirm registration. '
        'Check inventory before trying again.',
      );

    } finally {
      if (mounted) {
        setState(() => submitting = false);
      }
    }
  }

  // Reusable input field

  Widget equipmentField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required String? Function(String?) validator,
    int maxLines = 1,
    int? maxLength,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextFormField(
      controller: controller,

      enabled: !submitting,

      maxLines: maxLines,
      maxLength: maxLength,

      keyboardType: keyboardType,

      validator: validator,

      decoration: InputDecoration(
        labelText: label,
        hintText: hint,

        prefixIcon: Icon(
          icon,
          color: orange,
        ),

        filled: true,
        fillColor: background,

        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
        ),

        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),

          borderSide: BorderSide(
            color: orange.withValues(alpha: 0.20),
          ),
        ),

        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),

          borderSide: const BorderSide(
            color: orange,
            width: 2,
          ),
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
          'Register Equipment',

          style: TextStyle(
            color: Colors.white,
          ),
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
                          Icons.add_box_outlined,
                          color: Colors.white,
                          size: 45,
                        ),

                        SizedBox(height: 15),

                        Text(
                          'New Equipment',

                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        SizedBox(height: 8),

                        Text(
                          'Register equipment for '
                          'borrower reservations.',

                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 25),

                  if (loading)
                    const Center(
                      child: CircularProgressIndicator(),
                    )

                  else if (errorMessage != null)
                    Column(
                      children: [
                        Text(
                          errorMessage!,

                          style: const TextStyle(
                            color: Colors.red,
                          ),
                        ),

                        const SizedBox(height: 15),

                        ElevatedButton(
                          onPressed: loadBranches,
                          child: const Text('TRY AGAIN'),
                        ),
                      ],
                    )

                  else
                    Container(
                      width: double.infinity,

                      padding: const EdgeInsets.all(24),

                      decoration: BoxDecoration(
                        color: Colors.white,

                        borderRadius:
                            BorderRadius.circular(24),

                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: 0.05,
                            ),

                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),

                      child: Form(
                        key: formKey,

                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,

                          children: [
                            const Text(
                              'Equipment Information',

                              style: TextStyle(
                                color: blue,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            const SizedBox(height: 25),

                            equipmentField(
                              controller: nameController,

                              label: 'Equipment Name',

                              hint: 'Example: Coffee Grinder',

                              icon: Icons.coffee_maker_outlined,

                              maxLength: 50,

                              validator: (value) {
                                final name =
                                    value?.trim() ?? '';

                                if (name.isEmpty) {
                                  return 'Enter equipment name.';
                                }

                                if (name.runes.length > 50) {
                                  return 'Maximum 50 characters.';
                                }

                                return null;
                              },
                            ),

                            const SizedBox(height: 18),

                            equipmentField(
                              controller: descriptionController,

                              label: 'Description',

                              hint:
                                  'Equipment specifications',

                              icon: Icons.description_outlined,

                              maxLength: 150,

                              maxLines: 3,

                              validator: (value) {
                                final description =
                                    value?.trim() ?? '';

                                if (description.isEmpty) {
                                  return 'Enter a description.';
                                }

                                if (description.runes.length > 150) {
                                  return 'Maximum 150 characters.';
                                }

                                return null;
                              },
                            ),

                            const SizedBox(height: 18),

                            equipmentField(
                              controller: categoryController,

                              label: 'Equipment Category',

                              hint:
                                  'Example: Brewing Equipment',

                              icon: Icons.category_outlined,

                              maxLength: 50,

                              validator: (value) {
                                final category =
                                    value?.trim() ?? '';

                                if (category.isEmpty) {
                                  return 'Enter equipment category.';
                                }

                                if (category.runes.length > 50) {
                                  return 'Maximum 50 characters.';
                                }

                                return null;
                              },
                            ),

                            const SizedBox(height: 18),

                            const Text(
                              'Assigned Laboratory',

                              style: TextStyle(
                                color: blue,
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            const SizedBox(height: 10),

                            DropdownButtonFormField<int>(
                              initialValue: selectedBranchId,

                              isExpanded: true,

                              decoration: InputDecoration(
                                prefixIcon: const Icon(
                                  Icons.location_on_outlined,
                                  color: orange,
                                ),

                                filled: true,
                                fillColor: background,

                                border: OutlineInputBorder(
                                  borderRadius:
                                      BorderRadius.circular(15),
                                ),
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

                              onChanged: submitting
                                  ? null
                                  : (value) {
                                      setState(() {
                                        selectedBranchId = value;
                                      });
                                    },

                              validator: (value) {
                                if (value == null) {
                                  return 'Select a branch.';
                                }

                                return null;
                              },
                            ),

                            const SizedBox(height: 22),

                            equipmentField(
                              controller: quantityController,

                              label: 'Initial Stock Quantity',

                              hint: 'Example: 5',

                              icon: Icons.inventory_2_outlined,

                              keyboardType: TextInputType.number,

                              validator: (value) {
                                final quantity = int.tryParse(
                                  value?.trim() ?? '',
                                );

                                if (quantity == null ||
                                    quantity < 1 ||
                                    quantity > 100000) {
                                  return 'Enter a valid quantity.';
                                }

                                return null;
                              },
                            ),

                            const SizedBox(height: 22),

                            Container(
                              width: double.infinity,

                              padding: const EdgeInsets.all(16),

                              decoration: BoxDecoration(
                                color: Colors.green.withValues(
                                  alpha: 0.08,
                                ),

                                borderRadius:
                                    BorderRadius.circular(15),
                              ),

                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.check_circle_outline,
                                    color: Colors.green,
                                  ),

                                  SizedBox(width: 12),

                                  Expanded(
                                    child: Text(
                                      'Returnable equipment. '
                                      'Available for equipment loans.',

                                      style: TextStyle(
                                        color: Colors.green,
                                        fontWeight: FontWeight.w600,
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

                              child: ElevatedButton(
                                onPressed:
                                    submitting || branches.isEmpty
                                        ? null
                                        : registerEquipment,

                                style: ElevatedButton.styleFrom(
                                  backgroundColor: orange,
                                  foregroundColor: Colors.white,

                                  shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(25),
                                  ),
                                ),

                                child: submitting
                                    ? const SizedBox(
                                        width: 24,
                                        height: 24,

                                        child:
                                            CircularProgressIndicator(
                                          color: Colors.white,
                                          strokeWidth: 2,
                                        ),
                                      )

                                    : const Text(
                                        'REGISTER EQUIPMENT',

                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight:
                                              FontWeight.bold,
                                        ),
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    descriptionController.dispose();
    categoryController.dispose();
    quantityController.dispose();

    super.dispose();
  }
}
