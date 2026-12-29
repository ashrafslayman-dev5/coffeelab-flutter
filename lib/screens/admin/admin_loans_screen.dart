
import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../services/session_service.dart';

class AdminLoansScreen extends StatefulWidget {
  const AdminLoansScreen({super.key});

  @override
  State<AdminLoansScreen> createState() =>
      _AdminLoansScreenState();
}

class _AdminLoansScreenState
    extends State<AdminLoansScreen> {
  static const Color blue = Color(0xFF315B98);
  static const Color orange = Color(0xFFE36727);
  static const Color background = Color(0xFFFFF8EF);

  final categoryController = TextEditingController();

  List<Map<String, dynamic>> branches = [];
  List<Map<String, dynamic>> loans = [];

  int? selectedBranchId;
  String selectedStatus = 'All';

  DateTimeRange? selectedDateRange;

  int currentPage = 1;
  int totalPages = 1;
  int totalLoans = 0;

  bool loading = true;
  String? errorMessage;

  Map<String, dynamic> appliedFilters = {};

  final List<String> statuses = [
    'All',
    'Pending',
    'Confirmed',
    'Preparing',
    'Ready',
    'Collected',
    'Returned',
    'Cancelled',
  ];

  @override
  void initState() {
    super.initState();
    initialize();
  }

  List<Map<String, dynamic>> readList(dynamic value) {
    if (value is! List) return [];

    return value
        .whereType<Map>()
        .map(
          (item) => Map<String, dynamic>.from(item),
        )
        .toList();
  }

  int? readInt(dynamic value) {
    return int.tryParse(value.toString());
  }

  bool readBool(dynamic value) {
    return value == true ||
        value == 1 ||
        value == '1';
  }

  // Load branches and loans

  Future<void> initialize() async {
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

      setState(() {
        branches = readList(rawBranches)
            .where(
              (branch) => readInt(branch['id']) != null,
            )
            .toList();
      });

      await loadLoans(page: 1);

    } catch (error) {
      if (!mounted) return;

      setState(() {
        errorMessage = error.toString();
        loading = false;
      });
    }
  }

  // Date formatting

  String filterDate(DateTime date) {
    String two(int value) =>
        value.toString().padLeft(2, '0');

    return '${date.year}-${two(date.month)}-'
        '${two(date.day)}';
  }

  String formatDate(dynamic value) {
    if (value == null ||
        value.toString().isEmpty) {
      return 'Not available';
    }

    final raw = value.toString().trim();

    final normalized = raw.replaceFirst(' ', 'T');

    final hasTimezone = RegExp(
      r'(Z|[+-]\d{2}:?\d{2})$',
      caseSensitive: false,
    ).hasMatch(normalized);

    final date = DateTime.tryParse(
      hasTimezone ? normalized : '${normalized}Z',
    )?.toLocal();

    if (date == null) return raw;

    String two(int number) =>
        number.toString().padLeft(2, '0');

    return '${filterDate(date)} '
        '${two(date.hour)}:${two(date.minute)}';
  }

  // Select date range

  Future<void> pickDateRange() async {
    final result = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
      initialDateRange: selectedDateRange,
      helpText: 'Select loan date range',
    );

    if (result == null || !mounted) return;

    setState(() {
      selectedDateRange = result;
    });
  }

  // Apply selected filters

  Future<void> applyFilters() async {
    if (loading) return;

    FocusScope.of(context).unfocus();

    appliedFilters = {
      if (selectedBranchId != null)
        'branch_id': selectedBranchId,

      if (selectedStatus != 'All')
        'status': selectedStatus,

      if (categoryController.text.trim().isNotEmpty)
        'category': categoryController.text.trim(),

      if (selectedDateRange != null)
        'date_from': filterDate(
          selectedDateRange!.start,
        ),

      if (selectedDateRange != null)
        'date_to': filterDate(
          selectedDateRange!.end,
        ),
    };

    await loadLoans(page: 1);
  }

  // Reset filters

  Future<void> resetFilters() async {
    if (loading) return;

    setState(() {
      selectedBranchId = null;
      selectedStatus = 'All';
      selectedDateRange = null;

      categoryController.clear();

      appliedFilters = {};
    });

    await loadLoans(page: 1);
  }

  // Retrieve loans from Wasmer

  Future<void> loadLoans({
    required int page,
  }) async {
    if (!mounted) return;

    setState(() {
      loading = true;
      errorMessage = null;
    });

    try {
      final token = await SessionService.getToken();

      if (token == null || token.isEmpty) {
        throw Exception(
          'Session expired. Please log in again.',
        );
      }

      final response = await ApiService.post(
        'adminGetLoans.php',
        {
          'token': token,
          'page': page,
          ...appliedFilters,
        },
      );

      if (!mounted) return;

      if (response['success'] != true) {
        throw Exception(
          response['message'] ??
              'Unable to retrieve loans.',
        );
      }

      if (response['loans'] is! List) {
        throw Exception(
          'Invalid loans response from server.',
        );
      }

      final result = readList(response['loans']);

      final serverPages =
          readInt(response['total_pages']) ?? 1;

      setState(() {
        loans = result;

        totalLoans =
            readInt(response['total']) ??
                result.length;

        currentPage =
            readInt(response['page']) ?? page;

        totalPages =
            serverPages < 1 ? 1 : serverPages;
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

  // Status colors

  Color statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange.shade800;

      case 'confirmed':
      case 'preparing':
        return Colors.blue.shade700;

      case 'ready':
      case 'collected':
        return Colors.green.shade700;

      case 'returned':
        return Colors.teal.shade700;

      case 'cancelled':
        return Colors.red.shade700;

      default:
        return Colors.grey;
    }
  }

  // Reusable filter decoration

  InputDecoration filterDecoration(
    String label,
    IconData icon,
  ) {
    return InputDecoration(
      labelText: label,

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
    );
  }

  // Filter section

  Widget filtersCard() {
    return Container(
      padding: const EdgeInsets.all(20),

      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          const Text(
            'Filter Loans',

            style: TextStyle(
              color: blue,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 20),

          InputDecorator(
            decoration: filterDecoration(
              'Loan Status',
              Icons.assignment_outlined,
            ),

            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: selectedStatus,
                isExpanded: true,
                isDense: true,

                items: statuses.map((status) {
                  return DropdownMenuItem<String>(
                    value: status,

                    child: Text(
                      status == 'All'
                          ? 'All statuses'
                          : status,
                    ),
                  );
                }).toList(),

                onChanged: loading
                    ? null
                    : (value) {
                        if (value == null) return;

                        setState(() {
                          selectedStatus = value;
                        });
                      },
              ),
            ),
          ),

          const SizedBox(height: 16),

          InputDecorator(
            decoration: filterDecoration(
              'Laboratory',
              Icons.location_on_outlined,
            ),

            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                value: selectedBranchId ?? 0,
                isExpanded: true,
                isDense: true,

                items: [
                  const DropdownMenuItem<int>(
                    value: 0,
                    child: Text('All branches'),
                  ),

                  ...branches.map((branch) {
                    return DropdownMenuItem<int>(
                      value: readInt(branch['id']),

                      child: Text(
                        branch['name']?.toString() ??
                            'Laboratory',

                        overflow:
                            TextOverflow.ellipsis,
                      ),
                    );
                  }),
                ],

                onChanged: loading
                    ? null
                    : (value) {
                        setState(() {
                          selectedBranchId =
                              value == 0 ? null : value;
                        });
                      },
              ),
            ),
          ),

          const SizedBox(height: 16),

          TextField(
            controller: categoryController,
            enabled: !loading,

            decoration: filterDecoration(
              'Equipment Category (optional)',
              Icons.category_outlined,
            ),
          ),

          const SizedBox(height: 16),

          SizedBox(
            width: double.infinity,

            child: OutlinedButton.icon(
              onPressed:
                  loading ? null : pickDateRange,

              icon: const Icon(
                Icons.calendar_month,
              ),

              label: Text(
                selectedDateRange == null
                    ? 'Select date range'
                    : '${filterDate(selectedDateRange!.start)}'
                        ' to '
                        '${filterDate(selectedDateRange!.end)}',

                textAlign: TextAlign.center,
              ),

              style: OutlinedButton.styleFrom(
                foregroundColor: blue,

                padding: const EdgeInsets.all(16),

                shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(15),
                ),
              ),
            ),
          ),

          const SizedBox(height: 20),

          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed:
                      loading ? null : resetFilters,

                  style: OutlinedButton.styleFrom(
                    foregroundColor: blue,

                    minimumSize: const Size(0, 48),
                  ),

                  child: const Text('RESET'),
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                flex: 2,

                child: ElevatedButton.icon(
                  onPressed:
                      loading ? null : applyFilters,

                  style: ElevatedButton.styleFrom(
                    backgroundColor: orange,
                    foregroundColor: Colors.white,

                    minimumSize: const Size(0, 48),
                  ),

                  icon: const Icon(Icons.search),

                  label: const Text('APPLY FILTERS'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Reusable loan detail row

  Widget detailRow(
    IconData icon,
    String label,
    dynamic value,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 8,
      ),

      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          Icon(
            icon,
            color: orange,
            size: 22,
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [
                Text(
                  label,

                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 12,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  value?.toString() ??
                      'Not available',

                  style: const TextStyle(
                    color: blue,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Reservation details

  Widget loanCard(Map<String, dynamic> loan) {
    final id =
        loan['order_id'] ?? loan['id'] ?? '-';

    final status =
        loan['status']?.toString() ?? 'Unknown';

    final color = statusColor(status);

    final overdue = readBool(
      loan['is_overdue'],
    );

    final items = readList(loan['items']);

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
              spacing: 12,
              runSpacing: 8,

              crossAxisAlignment:
                  WrapCrossAlignment.center,

              children: [
                Text(
                  'Reservation #$id',

                  style: const TextStyle(
                    color: blue,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),

                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),

                    borderRadius:
                        BorderRadius.circular(20),
                  ),

                  child: Text(
                    status,

                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

                if (overdue)
                  const Text(
                    'OVERDUE',

                    style: TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
              ],
            ),

            const Divider(height: 30),

            detailRow(
              Icons.person_outline,
              'Borrower',
              loan['customer_name'] ??
                  loan['user_name'],
            ),

            detailRow(
              Icons.location_on_outlined,
              'Laboratory',
              loan['branch'] ??
                  loan['branch_name'],
            ),

            detailRow(
              Icons.calendar_month,
              'Pickup time',
              formatDate(loan['starts_at']),
            ),

            detailRow(
              Icons.event_available,
              'Return deadline',
              formatDate(loan['return_due_at']),
            ),

            if (loan['returned_at'] != null)
              detailRow(
                Icons.check_circle_outline,
                'Returned at',
                formatDate(loan['returned_at']),
              ),

            detailRow(
              Icons.schedule,
              'Reservation created',
              formatDate(loan['created_at']),
            ),

            const Divider(height: 30),

            const Text(
              'Reserved Equipment',

              style: TextStyle(
                color: blue,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 10),

            if (items.isEmpty)
              const Text(
                'Equipment details unavailable.',
              ),

            ...items.map((item) {
              return ListTile(
                contentPadding: EdgeInsets.zero,

                leading: const Icon(
                  Icons.coffee_maker_outlined,
                  color: orange,
                  size: 30,
                ),

                title: Text(
                  item['name']?.toString() ??
                      'Equipment',
                ),

                subtitle: Text(
                  "Quantity: ${item['quantity'] ?? '-'}",
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  // Pagination

  Widget pagination() {
    if (totalPages <= 1) {
      return const SizedBox.shrink();
    }

    return Row(
      mainAxisAlignment:
          MainAxisAlignment.spaceBetween,

      children: [
        IconButton(
          tooltip: 'Previous page',

          onPressed:
              loading || currentPage <= 1
                  ? null
                  : () => loadLoans(
                        page: currentPage - 1,
                      ),

          icon: const Icon(Icons.chevron_left),
        ),

        Text(
          'Page $currentPage of $totalPages',

          style: const TextStyle(
            color: blue,
            fontWeight: FontWeight.bold,
          ),
        ),

        IconButton(
          tooltip: 'Next page',

          onPressed:
              loading || currentPage >= totalPages
                  ? null
                  : () => loadLoans(
                        page: currentPage + 1,
                      ),

          icon: const Icon(Icons.chevron_right),
        ),
      ],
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
          'All Loans',

          style: TextStyle(
            color: Colors.white,
          ),
        ),

        actions: [
          IconButton(
            onPressed: loading
                ? null
                : () => loadLoans(
                      page: currentPage,
                    ),

            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            if (!loading) {
              await loadLoans(
                page: currentPage,
              );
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
                    maxWidth: 850,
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
                              Icons.assignment_outlined,
                              color: Colors.white,
                              size: 45,
                            ),

                            SizedBox(height: 15),

                            Text(
                              'Loan Management',

                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            SizedBox(height: 8),

                            Text(
                              'View historical, active '
                              'and upcoming equipment loans.',

                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      filtersCard(),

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
                              onPressed: branches.isEmpty
                                  ? initialize
                                  : () => loadLoans(
                                        page: currentPage,
                                      ),

                              child: const Text('TRY AGAIN'),
                            ),
                          ],
                        )

                      else ...[
                        Text(
                          '$totalLoans '
                          '${totalLoans == 1 ? "loan" : "loans"} found',

                          style: const TextStyle(
                            color: blue,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 18),

                        if (loans.isEmpty)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.all(25),

                              child: Text(
                                'No loans match these filters.',
                              ),
                            ),
                          ),

                        ...loans.map(loanCard),

                        pagination(),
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

  @override
  void dispose() {
    categoryController.dispose();

    super.dispose();
  }
}
