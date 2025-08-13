import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'add_shipment_screen.dart';
import 'ShipmentDetailsScreen.dart';



class ShipmentsListStyled extends StatefulWidget {
  const ShipmentsListStyled({super.key});

  @override
  State<ShipmentsListStyled> createState() => _ShipmentsListStyledState();
}

class _ShipmentsListStyledState extends State<ShipmentsListStyled> {
  String searchQuery = "";
  String statusFilter = "";

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.blue.shade50,
      appBar: AppBar(
        title: const Text("Dashboard Customer"),
        backgroundColor: Colors.blue.shade800,
      ),
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          children: [
            Row(
              children: [
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const AddShipmentScreen()),
                    );
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.teal),
                  icon: const Icon(Icons.add),
                  label: const Text("Create new order"),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () async {
                    try {
                      // Récupère toutes les commandes avec le statut "Confirmed"
                      final confirmedShipments = await FirebaseFirestore.instance
                          .collection('shipments')
                          .where('status', isEqualTo: 'Confirmed')
                          .get();

                      // Met à jour chaque commande confirmée → Pickup
                      for (var doc in confirmedShipments.docs) {
                        await doc.reference.update({'status': 'Pickup'});
                      }

                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text("${confirmedShipments.docs.length} shipment(s) moved to Pickup."),
                          backgroundColor: Colors.green,
                        ),
                      );
                    } catch (e) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text("Error updating shipments: $e"),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.black87),
                  child: const Text("Pickup"),
                ),
                const Spacer(),
                SizedBox(
                  width: 150,
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: "Tracking ID",
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(horizontal: 8),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 200,
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: "Search tracking",
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onChanged: (value) {
                      setState(() {
                        searchQuery = value.toLowerCase();
                      });
                    },
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.search, color: Colors.white),
                  style: IconButton.styleFrom(backgroundColor: Colors.blue),
                  onPressed: () {},
                ),
                const SizedBox(width: 8),
                DropdownButton<String>(
                  value: statusFilter.isEmpty ? null : statusFilter,
                  hint: const Text("-- Select shipping status --"),
                  items: ["All", "Created", "Pickup", "Confirmed"]
                      .map((status) => DropdownMenuItem(
                    value: status == "All" ? "" : status,
                    child: Text(status),
                  ))
                      .toList(),
                  onChanged: (value) {
                    setState(() {
                      statusFilter = value ?? "";
                    });
                  },
                ),

              ],
            ),
            const SizedBox(height: 15),

            // Tableau des shipments
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('shipments')
                    .orderBy('createdAt', descending: true)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                    return const Center(child: Text("No shipments found"));
                  }

                  // Filtrage
                  final filteredDocs = snapshot.data!.docs.where((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    final matchesSearch = searchQuery.isEmpty ||
                        (data['receiverName'] ?? "")
                            .toString()
                            .toLowerCase()
                            .contains(searchQuery) ||
                        (data['city'] ?? "")
                            .toString()
                            .toLowerCase()
                            .contains(searchQuery);
                    final matchesStatus = statusFilter.isEmpty ||
                        (data['status'] ?? "")
                            .toString()
                            .trim()
                            .toLowerCase() ==
                            statusFilter.trim().toLowerCase();
                    return matchesSearch && matchesStatus;
                  }).toList();

                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      columns: const [
                        DataColumn(label: Text("Name")),
                        DataColumn(label: Text("City")),
                        DataColumn(label: Text("Price")),
                        DataColumn(label: Text("Status")),
                        DataColumn(label: Text("Actions")),
                      ],
                      rows: filteredDocs.map((doc) {
                        final data = doc.data() as Map<String, dynamic>;
                        final rawStatus = (data['status'] ?? '').toString();
                        final statusNormalized = rawStatus.toLowerCase().trim();

                        // DEBUG: affiche le statut dans la console pour vérifier ce qui arrive depuis Firestore
                        // Ouvre la console (debug) et cherche les lignes "DEBUG SHIPMENT"
                        // Exemple: DEBUG SHIPMENT: id=abc statusRaw='Created' normalized='created'
                        // Cela te permettra de savoir si Firestore envoie 'Created' ou autre chose.
                        // Si tu ne vois rien, le stream ne renvoie pas encore de docs.
                        // ignore: avoid_print
                        print("DEBUG SHIPMENT: id=${doc.id} statusRaw='$rawStatus' normalized='$statusNormalized' receiver='${data['receiverName']}'");

                        return DataRow(
                          cells: [
                            DataCell(Text(data['receiverName'] ?? "")),
                            DataCell(Text(data['city'] ?? "")),
                            DataCell(Text("MAD ${data['price'] ?? ''}")),
                            DataCell(_buildStatusChip(rawStatus)),
                            DataCell(Row(
                              children: [
                                // Le menu hamburger (PopupMenuButton) — affiché seulement si statusNormalized == 'created'
                                // Le menu hamburger (PopupMenuButton) — contenu dépend du statut
                                if (statusNormalized == 'created' ||
                                    statusNormalized == 'pickup' ||
                                    statusNormalized == 'confirmed')
                                  PopupMenuButton<String>(
                                    icon: const Icon(Icons.menu),
                                    tooltip: 'Actions',
                                    onSelected: (selected) async {
                                      if (selected == 'confirm') {
                                        await FirebaseFirestore.instance
                                            .collection('shipments')
                                            .doc(doc.id)
                                            .update({'status': 'Confirmed'});
                                      } else if (selected == 'edit') {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => AddShipmentScreen(shipmentId: doc.id),
                                          ),
                                        );
                                      } else if (selected == 'delete') {
                                        final confirm = await showDialog<bool>(
                                          context: context,
                                          builder: (c) => AlertDialog(
                                            title: const Text('Confirm delete'),
                                            content: const Text('Are you sure you want to delete this shipment?'),
                                            actions: [
                                              TextButton(
                                                  onPressed: () => Navigator.of(c).pop(false),
                                                  child: const Text('Cancel')),
                                              TextButton(
                                                  onPressed: () => Navigator.of(c).pop(true),
                                                  child: const Text('Delete')),
                                            ],
                                          ),
                                        ) ?? false;
                                        if (confirm) {
                                          await FirebaseFirestore.instance
                                              .collection('shipments')
                                              .doc(doc.id)
                                              .delete();
                                        }
                                      } else if (selected == 'print') {
                                        // TODO: action d'impression
                                      }
                                    },
                                    itemBuilder: (context) {
                                      if (statusNormalized == 'pickup' ||
                                          statusNormalized == 'confirmed') {
                                        // Cas Pickup ou Confirmed → juste Print Label
                                        return [
                                          const PopupMenuItem(
                                            value: 'print',
                                            child: Row(
                                              children: [
                                                Icon(Icons.print, color: Colors.black87),
                                                SizedBox(width: 8),
                                                Text('Print Label'),
                                              ],
                                            ),
                                          ),
                                        ];
                                      } else {
                                        // Cas Created → toutes les options
                                        return [
                                          const PopupMenuItem(
                                            value: 'confirm',
                                            child: Row(
                                              children: [
                                                Icon(Icons.check_circle, color: Colors.teal),
                                                SizedBox(width: 8),
                                                Text('Confirm Shipment'),
                                              ],
                                            ),
                                          ),
                                          const PopupMenuItem(
                                            value: 'edit',
                                            child: Row(
                                              children: [
                                                Icon(Icons.edit, color: Colors.black54),
                                                SizedBox(width: 8),
                                                Text('Edit Shipment'),
                                              ],
                                            ),
                                          ),
                                          const PopupMenuItem(
                                            value: 'delete',
                                            child: Row(
                                              children: [
                                                Icon(Icons.cancel, color: Colors.red),
                                                SizedBox(width: 8),
                                                Text('Delete Shipment'),
                                              ],
                                            ),
                                          ),
                                          const PopupMenuItem(
                                            value: 'print',
                                            child: Row(
                                              children: [
                                                Icon(Icons.print, color: Colors.black87),
                                                SizedBox(width: 8),
                                                Text('Print Label'),
                                              ],
                                            ),
                                          ),
                                        ];
                                      }
                                    },
                                  ),

                                // Flèche vers détails (toujours visible)
                                IconButton(
                                  icon: const Icon(Icons.arrow_forward_ios),
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => ShipmentDetailsScreen(
                                          shipmentId: doc.id,
                                          shipmentData: data,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            )),
                          ],
                        );
                      }).toList(),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusChip(String status) {
    Color color;
    switch (status) {
      case "Created":
      case "created":
        color = Colors.blue;
        break;
      case "Pickup":
      case "pickup":
        color = Colors.lightBlue;
        break;
      case "Confirmed":
      case "confirmed":
        color = Colors.yellow.shade700;
        break;
      default:
        color = Colors.grey;
    }
    return Chip(
      label: Text(status),
      backgroundColor: color.withOpacity(0.2),
      labelStyle: TextStyle(
        color: color,
        fontWeight: FontWeight.bold,
      ),
    );
  }
}
