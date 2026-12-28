
import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../services/session_service.dart';

class AdminChartsScreen extends StatefulWidget {
  final String mode;

  const AdminChartsScreen({
    super.key,
    this.mode = 'borrowers',
  });

  @override
  State<AdminChartsScreen> createState() =>
      _AdminChartsScreenState();
}

class _AdminChartsScreenState
    extends State<AdminChartsScreen> {
  static const Color blue = Color(0xFF315B98);
  static const Color orange = Color(0xFFE36727);
  static const Color background = Color(0xFFFFF8EF);

  List<Map<String, dynamic>> records = [];

  bool loading = true;
  String? errorMessage;

  bool get isBorrowers =>
      widget.mode == 'borrowers';

  String get screenTitle =>
      isBorrowers
          ? 'Top Borrowers'
          : 'Popular Equipment';

  String get valueLabel =>
      isBorrowers
          ? 'Loans'
          : 'Units';

  String get description =>
      isBorrowers
          ? 'Borrowers ranked by equipment loans.'
          : 'Equipment ranked by borrowed quantities.';

  IconData get screenIcon =>
      isBorrowers
          ? Icons.emoji_events_outlined
          : Icons.trending_up;

  @override
  void initState() {
    super.initState();
    loadStatistics();
  }

  int? readInt(dynamic value) {
    return int.tryParse(value.toString());
  }

  int recordValue(Map<String, dynamic> item) {
    return readInt(
      item[
        isBorrowers
            ? 'total_loans'
            : 'total_units'
      ],
    ) ?? 0;
  }

  int get maximumValue {
    int maximum = 0;

    for (final item in records) {
      final value = recordValue(item);

      if (value > maximum) {
        maximum = value;
      }
    }

    return maximum;
  }

  // Load real statistics from Wasmer

  Future<void> loadStatistics() async {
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
        'adminGetDashboard.php',
        {
          'token': token,
        },
      );

      if (!mounted) return;

      if (response['success'] != true) {
        throw Exception(
          response['message'] ??
              'Unable to retrieve statistics.',
        );
      }

      final key = isBorrowers
          ? 'top_borrowers'
          : 'top_equipment';

      final rawRecords = response[key];

      if (rawRecords is! List) {
        throw Exception(
          'Invalid server response: $key',
        );
      }

      final result = rawRecords
          .whereType<Map>()
          .map(
            (item) => Map<String, dynamic>.from(item),
          )
          .toList();

      final valueKey = isBorrowers
          ? 'total_loans'
          : 'total_units';

      if (result.any(
        (item) =>
            readInt(item[valueKey]) == null ||
            readInt(item[valueKey])! < 0,
      )) {
        throw Exception(
          'Invalid statistics values from server.',
        );
      }

      result.sort(
        (a, b) => recordValue(b).compareTo(
          recordValue(a),
        ),
      );

      setState(() {
        records = result;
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

  // Leading result card

  Widget leadingCard() {
    if (records.isEmpty) {
      return const SizedBox.shrink();
    }

    final item = records.first;

    final name =
        item['name']?.toString() ?? 'Unknown';

    final value = recordValue(item);

    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(24),

      decoration: BoxDecoration(
        color: Colors.white,

        borderRadius:
            BorderRadius.circular(24),

        border: Border.all(
          color: orange.withValues(alpha: 0.25),
        ),
      ),

      child: Column(
        children: [
          Container(
            width: 80,
            height: 80,

            decoration: BoxDecoration(
              color: orange.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),

            child: Icon(
              isBorrowers
                  ? Icons.emoji_events_outlined
                  : Icons.coffee_maker_outlined,

              color: orange,
              size: 45,
            ),
          ),

          const SizedBox(height: 18),

          Text(
            isBorrowers
                ? 'Leading Borrower'
                : 'Leading Equipment',

            style: const TextStyle(
              color: orange,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),

          const SizedBox(height: 10),

          Text(
            name,

            textAlign: TextAlign.center,

            style: const TextStyle(
              color: blue,
              fontSize: 25,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 15),

          Text(
            value.toString(),

            style: const TextStyle(
              color: blue,
              fontSize: 42,
              fontWeight: FontWeight.bold,
            ),
          ),

          Text(
            valueLabel,

            style: const TextStyle(
              color: Colors.grey,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }

  // Horizontal bar chart row

  Widget chartRow(
    Map<String, dynamic> item,
    int index,
  ) {
    final name =
        item['name']?.toString() ?? 'Unknown';

    final value = recordValue(item);

    final maxValue = maximumValue;

    final ratio = maxValue == 0
        ? 0.0
        : (value / maxValue)
            .clamp(0.0, 1.0)
            .toDouble();

    final color = index == 0
        ? orange
        : blue;

    return Padding(
      padding: const EdgeInsets.only(bottom: 24),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,

                alignment: Alignment.center,

                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),

                  borderRadius:
                      BorderRadius.circular(10),
                ),

                child: Text(
                  '#${index + 1}',

                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Text(
                  name,

                  style: const TextStyle(
                    color: blue,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),

              const SizedBox(width: 10),

              Text(
                value.toString(),

                style: TextStyle(
                  color: color,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          ClipRRect(
            borderRadius:
                BorderRadius.circular(10),

            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 22,

              color: color,

              backgroundColor:
                  color.withValues(alpha: 0.10),
            ),
          ),

          if (!isBorrowers &&
              item['total_loans'] != null) ...[
            const SizedBox(height: 7),

            Text(
              "${item['total_loans']} reservations",

              style: const TextStyle(
                color: Colors.grey,
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Chart container

  Widget rankingChart() {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(22),

      decoration: BoxDecoration(
        color: Colors.white,

        borderRadius:
            BorderRadius.circular(24),
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          Text(
            isBorrowers
                ? 'Borrower Ranking'
                : 'Equipment Ranking',

            style: const TextStyle(
              color: blue,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            isBorrowers
                ? 'Number of equipment loans'
                : 'Number of borrowed units',

            style: const TextStyle(
              color: Colors.grey,
            ),
          ),

          const SizedBox(height: 25),

          ...List.generate(
            records.length,
            (index) => chartRow(
              records[index],
              index,
            ),
          ),
        ],
      ),
    );
  }

  // Detailed ranking table

  Widget rankingDetails() {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(20),

      decoration: BoxDecoration(
        color: Colors.white,

        borderRadius:
            BorderRadius.circular(22),
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          const Text(
            'Ranking Details',

            style: TextStyle(
              color: blue,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 18),

          SingleChildScrollView(
            scrollDirection: Axis.horizontal,

            child: DataTable(
              columnSpacing: 25,

              columns: [
                const DataColumn(
                  label: Text('Rank'),
                ),

                DataColumn(
                  label: Text(
                    isBorrowers
                        ? 'Borrower'
                        : 'Equipment',
                  ),
                ),

                DataColumn(
                  label: Text(valueLabel),
                  numeric: true,
                ),

                if (!isBorrowers)
                  const DataColumn(
                    label: Text('Loans'),
                    numeric: true,
                  ),
              ],

              rows: List.generate(
                records.length,
                (index) {
                  final item = records[index];

                  return DataRow(
                    cells: [
                      DataCell(
                        Text('${index + 1}'),
                      ),

                      DataCell(
                        Text(
                          item['name']?.toString() ??
                              'Unknown',
                        ),
                      ),

                      DataCell(
                        Text(
                          recordValue(item).toString(),
                        ),
                      ),

                      if (!isBorrowers)
                        DataCell(
                          Text(
                            item['total_loans']
                                    ?.toString() ??
                                '-',
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Empty statistics screen

  Widget emptyState() {
    return Center(
      child: Column(
        children: [
          const SizedBox(height: 30),

          Icon(
            Icons.bar_chart,
            color: Colors.grey.shade400,
            size: 80,
          ),

          const SizedBox(height: 15),

          const Text(
            'No statistics available.',

            style: TextStyle(
              color: blue,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 10),

          const Text(
            'Statistics will appear when '
            'equipment loans are recorded.',

            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // Main screen

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,

      appBar: AppBar(
        backgroundColor: blue,
        foregroundColor: Colors.white,

        title: Text(
          screenTitle,

          style: const TextStyle(
            color: Colors.white,
          ),
        ),

        actions: [
          IconButton(
            onPressed:
                loading ? null : loadStatistics,

            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            if (!loading) {
              await loadStatistics();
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

                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,

                          children: [
                            Icon(
                              screenIcon,
                              color: Colors.white,
                              size: 45,
                            ),

                            const SizedBox(height: 15),

                            Text(
                              screenTitle,

                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            const SizedBox(height: 8),

                            Text(
                              description,

                              style: const TextStyle(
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
                              onPressed: loadStatistics,

                              child: const Text(
                                'TRY AGAIN',
                              ),
                            ),
                          ],
                        )

                      else if (records.isEmpty)
                        emptyState()

                      else ...[
                        leadingCard(),

                        const SizedBox(height: 20),

                        rankingChart(),

                        const SizedBox(height: 20),

                        rankingDetails(),
                      ],

                      const SizedBox(height: 20),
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
